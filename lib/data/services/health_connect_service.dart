import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

class HealthImport {
  const HealthImport({
    required this.type,
    required this.value,
    required this.unit,
    required this.recordedAt,
    this.sourceNames = const [],
    this.sampleCount = 0,
  });

  final String type;
  final double value;
  final String unit;
  final DateTime recordedAt;
  final List<String> sourceNames;
  final int sampleCount;
}

class HealthConnectService {
  HealthConnectService();

  final Health _health = Health();
  Future<void>? _configuration;

  Future<void> _ensureConfigured() async {
    if (!_isSupportedPlatform) return;
    final pending = _configuration ??= _health.configure();
    try {
      await pending;
    } catch (_) {
      // Allow a later connect/sync attempt to retry configuration.
      _configuration = null;
      rethrow;
    }
  }

  static const _types = [
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_UNKNOWN,
    HealthDataType.SLEEP_SESSION,
  ];

  static final _permissions = List<HealthDataAccess>.filled(
    _types.length,
    HealthDataAccess.READ,
  );

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  // These are the four metrics the Health dashboard promises to show.
  // Sleep may be supplied as a single asleep/session record or as stages.
  static const Map<String, List<HealthDataType>> _requiredMetrics = {
    'Steps': [HealthDataType.STEPS],
    'Calories burned': [HealthDataType.ACTIVE_ENERGY_BURNED],
    'Heart rate': [HealthDataType.HEART_RATE],
    'Sleep': [
      HealthDataType.SLEEP_ASLEEP,
      HealthDataType.SLEEP_DEEP,
      HealthDataType.SLEEP_LIGHT,
      HealthDataType.SLEEP_REM,
      HealthDataType.SLEEP_UNKNOWN,
      HealthDataType.SLEEP_SESSION,
    ],
  };

  Future<bool> requestAccess() async {
    if (!_isSupportedPlatform) return false;
    await _ensureConfigured();

    // Always submit the complete permission request. This lets a user grant
    // metrics that were skipped or denied during an earlier partial request.
    final requested = await _health.requestAuthorization(
      _types,
      permissions: _permissions,
    );
    if (!requested && defaultTargetPlatform == TargetPlatform.android) {
      return false;
    }
    return hasAccess();
  }

  Future<List<String>> missingRequiredMetrics() async {
    final missing = <String>[];
    for (final entry in _requiredMetrics.entries) {
      var granted = false;
      for (final type in entry.value) {
        if (await _hasTypeAccess(type)) {
          granted = true;
          break;
        }
      }
      if (!granted) missing.add(entry.key);
    }
    return missing;
  }

  /// Checks existing grants without opening the permission dialog.
  Future<bool> _hasTypeAccess(HealthDataType type) async {
    await _ensureConfigured();
    final result = await _health.hasPermissions(
      [type],
      permissions: [HealthDataAccess.READ],
    );
    // Health Connect on Android reports an explicit grant state. A null
    // result must not be treated as permission granted on Android.
    // HealthKit intentionally returns null for READ checks on iOS.
    if (result != null) return result;
    return defaultTargetPlatform == TargetPlatform.iOS;
  }

  Future<bool> hasAccess() async {
    if (!_isSupportedPlatform) return false;
    return (await missingRequiredMetrics()).isEmpty;
  }

  Future<List<HealthImport>> readCurrentDay() async {
    if (!_isSupportedPlatform) return const [];
    await _ensureConfigured();
    final end = DateTime.now();
    // Match the phone's local calendar-day view instead of a rolling 24-hour
    // window. The old rolling window included part of yesterday's activity.
    final start = DateTime(end.year, end.month, end.day);
    // Sleep usually crosses midnight, so include the preceding evening.
    final sleepStart = start.subtract(const Duration(hours: 18));
    final imports = <HealthImport>[];
    final pointsByType = <HealthDataType, List<HealthDataPoint>>{};

    // Query each type independently. A denied or unsupported data type must
    // not prevent steps or other permitted metrics from syncing.
    for (final type in _types) {
      try {
        if (!await _hasTypeAccess(type)) continue;
        final isSleepType = type.name.startsWith('SLEEP_');
        final points = await _health.getHealthDataFromTypes(
          types: [type],
          startTime: isSleepType ? sleepStart : start,
          endTime: end,
        );
        pointsByType[type] = _health.removeDuplicates(points);
      } catch (error) {
        debugPrint('Health Connect read failed for $type: $error');
      }
    }

    final cleanPoints = pointsByType.values.expand((points) => points).toList();

    // Steps: use the platform total where available. On Android this uses
    // Health Connect's aggregate read, which reconciles overlapping activity
    // records according to the user's Data sources & priority settings.
    final steps = cleanPoints.where((p) => p.type == HealthDataType.STEPS);
    int? aggregateSteps;
    try {
      aggregateSteps = await _health.getTotalStepsInInterval(start, end);
    } catch (error) {
      debugPrint('Health Connect aggregate steps read failed: $error');
    }
    if ((aggregateSteps ?? 0) > 0 || steps.isNotEmpty) {
      double total = aggregateSteps?.toDouble() ?? 0;
      if (aggregateSteps == null && steps.isNotEmpty) {
        for (final p in steps) {
          final v = p.value;
          if (v is NumericHealthValue) total += v.numericValue.toDouble();
        }
      }
      imports.add(HealthImport(
        type: 'steps',
        value: total,
        unit: 'steps',
        recordedAt: end.toUtc(),
        sourceNames: steps.map((p) => p.sourceName).where((name) => name.isNotEmpty).toSet().toList(),
        sampleCount: steps.length,
      ));
    }

    // Active energy: request the platform aggregate on Android rather than
    // manually adding raw records from every contributing app. This mirrors
    // the aggregate view exposed by Health Connect more closely.
    final rawCalories = cleanPoints
        .where((p) => p.type == HealthDataType.ACTIVE_ENERGY_BURNED)
        .toList();
    List<HealthDataPoint> caloriePoints = rawCalories;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final aggregated = await _health.getHealthAggregateDataFromTypes(
          types: [HealthDataType.ACTIVE_ENERGY_BURNED],
          startDate: start,
          endDate: end,
        );
        if (aggregated.isNotEmpty) caloriePoints = aggregated;
      } catch (error) {
        debugPrint('Health Connect aggregate calories read failed: $error');
      }
    }
    if (caloriePoints.isNotEmpty) {
      double total = 0;
      for (final p in caloriePoints) {
        final v = p.value;
        if (v is NumericHealthValue) total += v.numericValue.toDouble();
      }
      imports.add(HealthImport(
        type: 'calories_burned',
        value: total,
        unit: 'kcal',
        recordedAt: end.toUtc(),
        sourceNames: rawCalories.map((p) => p.sourceName).where((name) => name.isNotEmpty).toSet().toList(),
        sampleCount: rawCalories.length,
      ));
    }

    // Heart rate: prefer the platform aggregate average on Android. Averaging
    // every raw point equally can bias the result toward whichever source
    // writes samples most frequently.
    final rawHeartRate = cleanPoints
        .where((p) => p.type == HealthDataType.HEART_RATE)
        .toList();
    List<HealthDataPoint> heartRatePoints = rawHeartRate;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        final aggregated = await _health.getHealthAggregateDataFromTypes(
          types: [HealthDataType.HEART_RATE],
          startDate: start,
          endDate: end,
        );
        if (aggregated.isNotEmpty) heartRatePoints = aggregated;
      } catch (error) {
        debugPrint('Health Connect aggregate heart-rate read failed: $error');
      }
    }
    if (heartRatePoints.isNotEmpty) {
      double sum = 0;
      int count = 0;
      for (final p in heartRatePoints) {
        final v = p.value;
        if (v is NumericHealthValue) {
          sum += v.numericValue.toDouble();
          count++;
        }
      }
      if (count > 0) {
        imports.add(HealthImport(
          type: 'heart_rate',
          value: sum / count,
          unit: 'bpm',
          recordedAt: end.toUtc(),
          sourceNames: rawHeartRate.map((p) => p.sourceName).where((name) => name.isNotEmpty).toSet().toList(),
          sampleCount: rawHeartRate.length,
        ));
      }
    }

    // Aggregate Sleep. Many Android wearables publish staged sleep
    // (deep/light/REM) rather than SLEEP_ASLEEP. Prefer staged records to avoid
    // counting the same sleep interval twice; fall back to asleep or session.
    final rawSleepPoints = cleanPoints
        .where((p) => p.type.name.startsWith('SLEEP_'))
        .toList();
    final stagedTypes = {
      HealthDataType.SLEEP_DEEP,
      HealthDataType.SLEEP_LIGHT,
      HealthDataType.SLEEP_REM,
      HealthDataType.SLEEP_UNKNOWN,
    };
    var sleepPoints = cleanPoints;
    if (defaultTargetPlatform == TargetPlatform.android) {
      try {
        sleepPoints = await _health.getHealthAggregateDataFromTypes(
          types: [
            HealthDataType.SLEEP_ASLEEP,
            HealthDataType.SLEEP_DEEP,
            HealthDataType.SLEEP_LIGHT,
            HealthDataType.SLEEP_REM,
            HealthDataType.SLEEP_UNKNOWN,
            HealthDataType.SLEEP_SESSION,
          ],
          startDate: sleepStart,
          endDate: end,
        );
      } catch (error) {
        debugPrint('Health Connect aggregate sleep read failed: $error');
      }
    }
    var sleep = sleepPoints.where((p) => stagedTypes.contains(p.type)).toList();
    if (sleep.isEmpty) {
      sleep = sleepPoints
          .where((p) => p.type == HealthDataType.SLEEP_ASLEEP)
          .toList();
    }
    if (sleep.isEmpty) {
      sleep = sleepPoints
          .where((p) => p.type == HealthDataType.SLEEP_SESSION)
          .toList();
    }
    if (sleep.isNotEmpty) {
      final totalMinutes = sleep.fold<int>(
        0,
        (total, point) =>
            total + point.dateTo.difference(point.dateFrom).inMinutes,
      );
      if (totalMinutes > 0) {
        imports.add(HealthImport(
          type: 'sleep',
          value: totalMinutes / 60,
          unit: 'hours',
          recordedAt: end.toUtc(),
          sourceNames: rawSleepPoints.map((p) => p.sourceName).where((name) => name.isNotEmpty).toSet().toList(),
          sampleCount: rawSleepPoints.length,
        ));
      }
    }

    debugPrint(
      'Health Connect sync: '
      'steps=${pointsByType[HealthDataType.STEPS]?.length ?? 0}, '
      'calories=${pointsByType[HealthDataType.ACTIVE_ENERGY_BURNED]?.length ?? 0}, '
      'heartRate=${pointsByType[HealthDataType.HEART_RATE]?.length ?? 0}, '
      'sleep=${sleep.length}, window=${start.toIso8601String()}..${end.toIso8601String()}, '
      'sources=${cleanPoints.map((p) => p.sourceName).where((name) => name.isNotEmpty).toSet().join('|')}, '
      'imported=${imports.map((item) => item.type).join(',')}',
    );
    return imports;
  }

  Future<void> disconnect() async {
    if (_isSupportedPlatform) await _health.revokePermissions();
  }
}
