import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../constants/app_constants.dart';
import 'notification_ids.dart';

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'service_reminders',
      'Pengingat Servis',
      channelDescription: 'Pengingat servis dan perawatan kendaraan',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  Future<void> init() async {
    tz_data.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      tz.setLocalLocation(tz.getLocation('Asia/Jakarta'));
    }

    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await _plugin.initialize(
      settings: const InitializationSettings(android: android),
    );

    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// Menjadwalkan notifikasi pada tanggal jatuh tempo, jam 08:00 waktu lokal.
  /// Bila waktu tersebut sudah lewat, dilewati (reminder terlambat tampil
  /// sebagai "Terlewat" di layar reminder).
  Future<void> scheduleDateReminder({
    required int reminderId,
    required String title,
    required String body,
    required DateTime dueDate,
  }) async {
    final when = tz.TZDateTime(
      tz.local,
      dueDate.year,
      dueDate.month,
      dueDate.day,
      AppConstants.reminderHour,
    );
    if (!when.isAfter(tz.TZDateTime.now(tz.local))) return;

    await _plugin.zonedSchedule(
      id: NotificationIds.scheduled(reminderId),
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> showOdometerAlert({
    required int reminderId,
    required String title,
    required String body,
  }) {
    return _plugin.show(
      id: NotificationIds.odometerAlert(reminderId),
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  /// Membatalkan kedua notifikasi (terjadwal dan peringatan odometer).
  Future<void> cancelReminder(int reminderId) async {
    await _plugin.cancel(id: NotificationIds.scheduled(reminderId));
    await _plugin.cancel(id: NotificationIds.odometerAlert(reminderId));
  }
}
