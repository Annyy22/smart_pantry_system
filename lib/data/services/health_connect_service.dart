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

    return _health.requestAuthorization(_types, permissions: _permissions);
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

    final values = <HealthDataType, List<double>>{};
    for (final point in _health.removeDuplicates(points)) {
      final value = point.value;
      if (value is! NumericHealthValue) continue;
      values
          .putIfAbsent(point.type, () => [])
          .add(value.numericValue.toDouble());
    }

    final imports = <HealthImport>[];
    void add(
      HealthDataType healthType,
      String recordType,
      String unit,
      double Function(List<double>) aggregate,
    ) {
      final source = values[healthType];
      if (source == null || source.isEmpty) return;
      imports.add(
        HealthImport(
          type: recordType,
          value: aggregate(source),
          unit: unit,
          recordedAt: end.toUtc(),
        ),
      );
    }

    add(
      HealthDataType.STEPS,
      'steps',
      'steps',
      (source) => source.fold(0, (total, value) => total + value),
    );
    add(
      HealthDataType.ACTIVE_ENERGY_BURNED,
      'calories_burned',
      'kcal',
      (source) => source.fold(0, (total, value) => total + value),
    );
    add(
      HealthDataType.HEART_RATE,
      'heart_rate',
      'bpm',
      (source) =>
          source.fold(0, (total, value) => total + value) / source.length,
    );
    add(
      HealthDataType.SLEEP_ASLEEP,
      'sleep',
      'hours',
      (source) => source.fold(0, (total, value) => total + value) / 60,
    );

    return imports;
  }

  Future<void> disconnect() async {
    if (_isSupportedPlatform) await _health.revokePermissions();
  }
}
