import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: androidInit);
    try {
      await _plugin.initialize(settings);
      final androidImpl =
          _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.requestNotificationsPermission();
      const channel = AndroidNotificationChannel(
        'three_monkeys_menu',
        'Three Monkeys Kitchen Updates',
        description: 'Daily menu alerts, subscription updates & delivery notifications',
        importance: Importance.high,
      );
      await androidImpl?.createNotificationChannel(channel);
      _initialized = true;
    } catch (e) {
      debugPrint('Notification init error: $e');
    }
  }

  Future<void> showMenuPush({
    required int id,
    required String title,
    required String body,
  }) async {
    await init();
    const androidDetails = AndroidNotificationDetails(
      'three_monkeys_menu',
      'Three Monkeys Kitchen Updates',
      channelDescription: 'Daily menu alerts, subscription updates & delivery notifications',
      importance: Importance.max,
      priority: Priority.high,
      ticker: 'Three Monkeys Kitchen',
    );
    const details = NotificationDetails(android: androidDetails);
    try {
      await _plugin.show(id, title, body, details);
    } catch (e) {
      debugPrint('Notification show error: $e');
    }
  }
}
