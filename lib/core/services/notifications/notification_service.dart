import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One local notification to ring at [at].
class PlannedNotification {
  final DateTime at;
  final String title;
  final String body;
  final String payload;
  const PlannedNotification({required this.at, required this.title, required this.body, required this.payload});
}

/// Local notifications on this phone: setup, permissions, scheduling.
/// Knows nothing about notes — callers decide what rings when.
class NotificationService {
  NotificationService._();
  static final NotificationService I = NotificationService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  String _icon = 'ic_stat_notesgo';

  static bool get supported =>
      !kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS);

  /// iOS keeps only the 64 soonest pending notifications; Android allows ~500.
  static int get maxPending => defaultTargetPlatform == TargetPlatform.iOS ? 60 : 300;

  static const _channel = AndroidNotificationDetails(
    'reminders',
    'Reminders',
    channelDescription: 'Reminders you set on your notes',
    importance: Importance.high,
    priority: Priority.high,
    icon: 'ic_stat_notesgo',
    color: Color(0xFF8B4513),
  );

  Future<void> _initPlugin(String icon, void Function(String? payload) onTap) => _plugin.initialize(
        InitializationSettings(
          android: AndroidInitializationSettings(icon),
          iOS: const DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) => onTap(r.payload),
      );

  NotificationDetails _details(String body) => NotificationDetails(
        android: AndroidNotificationDetails(
          _channel.channelId,
          _channel.channelName,
          channelDescription: _channel.channelDescription,
          importance: _channel.importance,
          priority: _channel.priority,
          icon: _icon,
          color: _channel.color,
          styleInformation: BigTextStyleInformation(body),
        ),
        iOS: const DarwinNotificationDetails(),
      );

  /// Sets up time zones and the plugin. [onTap] gets the payload of a tapped
  /// notification. Returns the payload of the notification that launched
  /// the app, if any. Throws if notifications can't be set up.
  Future<String?> init({required void Function(String? payload) onTap}) async {
    tzdata.initializeTimeZones();
    try {
      await _initPlugin('ic_stat_notesgo', onTap);
    } catch (e) {
      // Icon missing (e.g. stripped from a release build): use the app icon.
      debugPrint('NotesGo: reminder icon unavailable, using app icon ($e)');
      _icon = '@mipmap/ic_launcher';
      await _initPlugin(_icon, onTap);
    }
    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      return launch?.notificationResponse?.payload;
    }
    return null;
  }

  Future<void> cancelAll() => _plugin.cancelAll();

  /// Schedules the soonest [maxPending] of [items] (ids from 1). Does not
  /// cancel what is already scheduled — call [cancelAll] first.
  Future<void> schedule(List<PlannedNotification> items) async {
    final sorted = [...items]..sort((a, b) => a.at.compareTo(b.at));
    final mode = await _scheduleMode();
    var id = 1;
    for (final p in sorted.take(maxPending)) {
      await _plugin.zonedSchedule(
        id++,
        p.title,
        p.body,
        tz.TZDateTime.from(p.at.toUtc(), tz.UTC),
        _details(p.body),
        androidScheduleMode: mode,
        payload: p.payload,
      );
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  Future<AndroidScheduleMode> _scheduleMode() async {
    final exact = await canUseExactTimes();
    return exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
  }

  /// Exact alarms (Android 12+ needs the "Alarms & reminders" permission).
  Future<bool> canUseExactTimes() async {
    if (!supported) return false;
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    try {
      return await _android?.canScheduleExactNotifications() ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Opens the Android "Alarms & reminders" permission screen.
  Future<void> requestExactAlarms() async {
    try {
      await _android?.requestExactAlarmsPermission();
    } catch (_) {}
  }

  /// null = unknown / unsupported.
  Future<bool?> notificationsAllowed() async {
    if (!supported) return null;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _android?.areNotificationsEnabled();
      }
      final p = await _ios?.checkPermissions();
      return p?.isEnabled;
    } catch (_) {
      return null;
    }
  }

  /// Asks for notification permission.
  Future<bool> askPermission() async {
    if (!supported) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        return await _android?.requestNotificationsPermission() ?? false;
      }
      return await _ios?.requestPermissions(alert: true, badge: true, sound: true) ?? false;
    } catch (_) {
      return false;
    }
  }
}

final notificationServiceProvider = Provider<NotificationService>((ref) => NotificationService.I);
