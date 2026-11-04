import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../models/models.dart';

class LocalNotificationService {
  LocalNotificationService._();

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;
  static bool _permissionRequested = false;

  static Future<void> initialize() async {
    if (_initialized) return;
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings);
    _initialized = true;
  }

  static Future<void> requestPermission() async {
    if (!_initialized || _permissionRequested || kIsWeb) return;
    _permissionRequested = true;
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (error) {
      debugPrint('Notification permission request failed: $error');
    }
  }

  /// Shows a device notification only for a newly-created expired-item alert.
  /// The stable ID updates the same tray notification instead of duplicating it.
  static Future<void> showNewExpiryAlert(
    PantryNotification notification,
  ) async {
    if (!_initialized || notification.type != 'expired') return;

    final age = DateTime.now().difference(notification.createdAt.toLocal());
    if (age.isNegative || age > const Duration(minutes: 3)) return;

    final compactId = notification.id.replaceAll('-', '');
    final id = (int.tryParse(compactId.substring(0, 8), radix: 16) ?? 1) & 0x7fffffff;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'pantry_expiry_alerts',
        'Pantry expiry alerts',
        channelDescription:
            'Alerts when an ingredient in your Smart Pantry has expired.',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      ),
    );

    try {
      await _plugin.show(
        id,
        notification.title,
        notification.message,
        details,
        payload: notification.pantryItemId,
      );
    } catch (error) {
      debugPrint('Could not show Pantry expiry alert: $error');
    }
  }
}
