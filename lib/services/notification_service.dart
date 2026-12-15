
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_ringtone_player/flutter_ringtone_player.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  final FlutterRingtonePlayer _ringtonePlayer =
      FlutterRingtonePlayer();

  Timer? _vibrationTimer;

  Future<void> initialize() async {
    tzdata.initializeTimeZones();

    final localZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localZone));

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    const settings = InitializationSettings(android: android);

    await _plugin.initialize(settings);

    final androidPlugin = _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.requestNotificationsPermission();
  }

  // Telefonun standart alarm sesini döngülü başlatır.
  Future<void> startIntervalAlarm() async {
    await stopIntervalAlarm();

    try {
      await _ringtonePlayer.playAlarm(
        volume: 1.0,
        looping: true,
        asAlarm: true,
      );

      HapticFeedback.heavyImpact();

      _vibrationTimer = Timer.periodic(
        const Duration(seconds: 2),
        (_) {
          HapticFeedback.heavyImpact();
        },
      );
    } catch (e) {
      // Ses başlatılamazsa uygulama çalışmaya devam eder.
    }
  }

  // Alarm sesini ve titreşimi durdurur.
  Future<void> stopIntervalAlarm() async {
    _vibrationTimer?.cancel();
    _vibrationTimer = null;

    try {
      await _ringtonePlayer.stop();
    } catch (e) {
      // Alarm zaten durmuş olabilir.
    }
  }

  // Günlük antrenman hatırlatıcısı.
  Future<void> scheduleDaily({
    required int hour,
    required int minute,
    required String body,
  }) async {
    await _plugin.cancel(1001);

    final now = tz.TZDateTime.now(tz.local);

    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!next.isAfter(now)) {
      next = next.add(const Duration(days: 1));
    }

    await _plugin.zonedSchedule(
      1001,
      'Koşu Takip',
      body,
      next,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'daily_training_reminder',
          'Günlük antrenman hatırlatması',
          channelDescription: 'Koşu Takip günlük plan hatırlatmaları',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }

  Future<void> cancelDaily() => _plugin.cancel(1001);
}
