import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// A notification ready to schedule: when, and the words.
class ScheduledNotice {
  const ScheduledNotice({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
  });

  final int id;

  /// The phone's local time.
  final DateTime at;
  final String title;
  final String body;

  @override
  bool operator ==(Object other) =>
      other is ScheduledNotice &&
      other.id == id &&
      other.at == at &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(id, at, title, body);
}

/// Reminders on the phone's notification shade. The screens use this
/// interface; tests use a fake, and a phone where notifications can't start
/// gets [NoNotifier].
abstract interface class PhoneNotifier {
  /// False when this phone (or test) has no notifications at all.
  bool get available;

  /// Replaces everything scheduled before with [notices].
  Future<void> replaceAll(List<ScheduledNotice> notices);

  /// Asks Android for permission (Android 13+); true when notifications
  /// are allowed afterwards.
  Future<bool> askPermission();

  /// Whether MeraBiKE may show notifications.
  Future<bool> allowed();

  /// Opens the phone's notification settings for MeraBiKE, for a rider who
  /// declined before (Android then stops asking).
  Future<void> openPhoneSettings();
}

class NoNotifier implements PhoneNotifier {
  const NoNotifier();

  @override
  bool get available => false;

  @override
  Future<void> replaceAll(List<ScheduledNotice> notices) async {}

  @override
  Future<bool> askPermission() async => false;

  @override
  Future<bool> allowed() async => false;

  @override
  Future<void> openPhoneSettings() async {}
}

/// flutter_local_notifications, on one "Reminders" channel. Times are
/// scheduled in the phone's own time zone, inexactly (Android may shift
/// them by a few minutes to save battery: no exact-alarm permission).
class LocalNotifier implements PhoneNotifier {
  LocalNotifier._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  bool get available => true;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription:
          'Papers, service and bike care coming due, and '
          'the monthly report.',
      icon: 'ic_stat_merabike',
      color: _lime,
    ),
  );

  // Palette.lime, the notification's accent.
  static const _lime = Color(0xFFC8F03C);

  /// Null when the plugin or the time-zone data can't start.
  static Future<LocalNotifier?> start() async {
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      try {
        tz.setLocalLocation(tz.getLocation(zone.identifier));
      } on Object {
        // An identifier the database doesn't know: India is the default.
        tz.setLocalLocation(tz.getLocation('Asia/Kolkata'));
      }
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_merabike'),
        ),
      );
      return LocalNotifier._(plugin);
    } on Object {
      return null;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> replaceAll(List<ScheduledNotice> notices) async {
    await _plugin.cancelAll();
    for (final n in notices) {
      await _plugin.zonedSchedule(
        id: n.id,
        scheduledDate: tz.TZDateTime(
          tz.local,
          n.at.year,
          n.at.month,
          n.at.day,
          n.at.hour,
          n.at.minute,
        ),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: n.title,
        body: n.body,
      );
    }
  }

  @override
  Future<bool> askPermission() async =>
      await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> allowed() async =>
      await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<void> openPhoneSettings() async =>
      _android?.openAppNotificationSettings();
}
