import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

class HealthImport {
  const HealthImport({
    required this.type,
    required this.value,
    required this.unit,
    required this.recordedAt,
  });

  final String type;
  final double value;
  final String unit;
  final DateTime recordedAt;
}

class HealthConnectService {
  HealthConnectService() {
    if (_isSupportedPlatform) _health.configure();
  }

  final Health _health = Health();

  static const _types = [
    HealthDataType.STEPS,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.HEART_RATE,
    HealthDataType.SLEEP_ASLEEP,
  ];

  static const _permissions = [
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
    HealthDataAccess.READ,
  ];

  bool get _isSupportedPlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  Future<bool> requestAccess() async {
    if (!_isSupportedPlatform) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final activityPermission = await Permission.activityRecognition.request();
      if (!activityPermission.isGranted) return false;
    }

    // Health Connect may already have granted these permissions. Calling
    // requestAuthorization again can return false on some Android versions
    // even though access is still valid, so verify the current grants first.
    final existing = await _health.hasPermissions(
      _types,
      permissions: _permissions,
    );
    if (existing == true) return true;

    return await _health.requestAuthorization(
          _types,
          permissions: _permissions,
        ) ||
        await _health.hasPermissions(_types, permissions: _permissions) == true;
  }

  /// Checks existing grants without opening the permission dialog.
  Future<bool> hasAccess() async {
    if (!_isSupportedPlatform) return false;
    if (defaultTargetPlatform == TargetPlatform.android) {
      final activityPermission = await Permission.activityRecognition.status;
      if (!activityPermission.isGranted) return false;
    }
    return await _health.hasPermissions(
          _types,
          permissions: _permissions,
        ) ==
        true;
  }

  Future<List<HealthImport>> readLast24Hours() async {
    if (!_isSupportedPlatform) return const [];
    final end = DateTime.now();
    final start = end.subtract(const Duration(hours: 24));
    final points = await _health.getHealthDataFromTypes(
      types: _types,
      startTime: start,
      endTime: end,
    );

    final imports = <HealthImport>[];
    final cleanPoints = _health.removeDuplicates(points);

    // Aggregate Steps (sum)
    final steps = cleanPoints.where((p) => p.type == HealthDataType.STEPS);
    if (steps.isNotEmpty) {
      double total = 0;
      for (final p in steps) {
        final v = p.value;
        if (v is NumericHealthValue) total += v.numericValue.toDouble();
      }
      imports.add(HealthImport(
        type: 'steps',
        value: total,
        unit: 'steps',
        recordedAt: end.toUtc(),
      ));
    }

    // Aggregate Calories (sum)
    final calories = cleanPoints
        .where((p) => p.type == HealthDataType.ACTIVE_ENERGY_BURNED);
    if (calories.isNotEmpty) {
      double total = 0;
      for (final p in calories) {
        final v = p.value;
        if (v is NumericHealthValue) total += v.numericValue.toDouble();
      }
      imports.add(HealthImport(
        type: 'calories_burned',
        value: total,
        unit: 'kcal',
        recordedAt: end.toUtc(),
      ));
    }

    // Aggregate Heart Rate (average)
    final heartRate = cleanPoints.where((p) => p.type == HealthDataType.HEART_RATE);
    if (heartRate.isNotEmpty) {
      double sum = 0;
      int count = 0;
      for (final p in heartRate) {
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
        ));
      }
    }

    // Aggregate Sleep (total hours)
    final sleep = cleanPoints.where((p) => p.type == HealthDataType.SLEEP_ASLEEP);
    if (sleep.isNotEmpty) {
      double totalMinutes = 0;
      for (final p in sleep) {
        // Sleep data points in Health Connect typically represent the interval
        totalMinutes += p.dateTo.difference(p.dateFrom).inMinutes;
      }
      imports.add(HealthImport(
        type: 'sleep',
        value: totalMinutes / 60,
        unit: 'hours',
        recordedAt: end.toUtc(),
      ));
    }

    return imports;
  }

  Future<void> disconnect() async {
    if (_isSupportedPlatform) await _health.revokePermissions();
  }
}
