import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Each kind has its own Android channel, so users can mute one kind
/// (e.g. the daily nudge) without losing bill reminders.
enum NotificationKind { bill, budget, reminder, weekly, backup, goal, balance }

class _ChannelSpec {
  const _ChannelSpec(this.id, this.name, this.description, this.importance);
  final String id;
  final String name;
  final String description;
  final Importance importance;
}

class NotificationService {
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _tapController =
      StreamController<String>.broadcast();

  /// Payload of the notification that cold-started the app (if any).
  String? launchPayload;

  String? consumeLaunchPayload() {
    final p = launchPayload;
    launchPayload = null;
    return p;
  }

  /// Emits the payload whenever a notification is tapped while the app is alive.
  Stream<String> get onTap => _tapController.stream;

  static const _brand = Color(0xFF2F6BEA);

  /// res/drawable/ic_stat_notification.xml (white, transparent). If this file
  /// is missing, Android silently drops the notification.
  static const _smallIcon = 'ic_stat_notification';

  // New channel ids (v2): Android never changes a channel after creation, so
  // fresh ids guarantee the importance below actually applies.
  static const _channels = <NotificationKind, _ChannelSpec>{
    NotificationKind.bill: _ChannelSpec(
      'bills_v2',
      'Bills & subscriptions',
      'Reminders for recurring bills and income',
      Importance.high,
    ),
    NotificationKind.budget: _ChannelSpec(
      'budget_v2',
      'Budget alerts',
      'Warnings when a budget is almost used up',
      Importance.high,
    ),
    NotificationKind.reminder: _ChannelSpec(
      'reminder_v2',
      'Daily reminder',
      'A nudge to log your spending',
      Importance.defaultImportance,
    ),
    NotificationKind.weekly: _ChannelSpec(
      'weekly_v2',
      'Weekly review',
      'A weekly prompt to review your spending',
      Importance.defaultImportance,
    ),
    NotificationKind.backup: _ChannelSpec(
      'backup_v2',
      'Backup reminders',
      'Reminders to back up your data',
      Importance.defaultImportance,
    ),
    NotificationKind.goal: _ChannelSpec(
      'goal_v2',
      'Savings goals',
      'Milestones for your savings goals',
      Importance.defaultImportance,
    ),
    NotificationKind.balance: _ChannelSpec(
      'balance_v2',
      'Low balance',
      'Warnings when an account is running low',
      Importance.high,
    ),
  };

  static const _kindLabel = <NotificationKind, String>{
    NotificationKind.bill: 'Bills',
    NotificationKind.budget: 'Budget',
    NotificationKind.reminder: 'Reminder',
    NotificationKind.weekly: 'Weekly review',
    NotificationKind.backup: 'Backup',
    NotificationKind.goal: 'Savings goal',
    NotificationKind.balance: 'Low balance',
  };

  Future<void> init() async {
    tzdata.initializeTimeZones();
    await _configureLocalTimezone();

    const android = AndroidInitializationSettings(_smallIcon);
    const ios = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(android: android, iOS: ios),
      onDidReceiveNotificationResponse: (response) {
        final payload = response.payload;
        if (payload != null && payload.isNotEmpty) {
          _tapController.add(payload);
        }
      },
    );

    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    for (final spec in _channels.values) {
      await androidImpl?.createNotificationChannel(
        AndroidNotificationChannel(
          spec.id,
          spec.name,
          description: spec.description,
          importance: spec.importance,
        ),
      );
    }

    final launch = await _plugin.getNotificationAppLaunchDetails();
    if (launch?.didNotificationLaunchApp ?? false) {
      launchPayload = launch!.notificationResponse?.payload;
    }
  }

  /// The old code did `name as String`, which throws on flutter_timezone 5+
  /// (it returns an object, not a String). The error was swallowed and the
  /// app fell back to UTC, so "9:00" fired at the wrong hour. This handles
  /// both versions and falls back to matching the device's UTC offset.
  Future<void> _configureLocalTimezone() async {
    String? name;
    try {
      final dynamic result = await FlutterTimezone.getLocalTimezone();
      name = result is String ? result : result.identifier as String;
    } catch (e) {
      debugPrint('Timezone lookup failed: $e');
    }

    if (name != null) {
      try {
        tz.setLocalLocation(tz.getLocation(name));
        debugPrint('Notification timezone: $name');
        return;
      } catch (e) {
        debugPrint('Unknown timezone "$name": $e');
      }
    }

    final now = DateTime.now();
    final offsetMs = now.timeZoneOffset.inMilliseconds;
    for (final loc in tz.timeZoneDatabase.locations.values) {
      if (loc.timeZone(now.millisecondsSinceEpoch).offset == offsetMs) {
        tz.setLocalLocation(loc);
        debugPrint('Notification timezone (by offset): ${loc.name}');
        return;
      }
    }
    debugPrint('Notification timezone: falling back to UTC');
  }

  /// Ask when the user turns a reminder on (not on app start).
  Future<bool> requestPermission() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();

    final a = await android?.requestNotificationsPermission();
    final i =
        await ios?.requestPermissions(alert: true, badge: true, sound: true);
    return (a ?? true) && (i ?? true);
  }

  /// Whether the OS currently lets this app show notifications.
  Future<bool> areEnabled() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    return await android?.areNotificationsEnabled() ?? true;
  }

  Future<int> pendingCount() async =>
      (await _plugin.pendingNotificationRequests()).length;

  NotificationDetails _details(
      NotificationKind kind, String title, String body) {
    final spec = _channels[kind]!;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        spec.id,
        spec.name,
        channelDescription: spec.description,
        importance: spec.importance,
        priority: spec.importance == Importance.high
            ? Priority.high
            : Priority.defaultPriority,
        icon: _smallIcon,
        color: _brand,
        category: AndroidNotificationCategory.reminder,
        visibility: NotificationVisibility.public,
        ticker: title,
        styleInformation: BigTextStyleInformation(
          body,
          contentTitle: title,
          summaryText: _kindLabel[kind],
        ),
      ),
      iOS: DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
        threadIdentifier: spec.id,
      ),
    );
  }

  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime when,
    String? payload,
    NotificationKind kind = NotificationKind.bill,
    DateTimeComponents? repeat,
  }) {
    return _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: when,
      notificationDetails: _details(kind, title, body),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: repeat,
      payload: payload,
    );
  }

  /// Shows a notification immediately (budget alerts, tests).
  Future<void> showNow({
    required int id,
    required String title,
    required String body,
    String? payload,
    NotificationKind kind = NotificationKind.bill,
  }) {
    return _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: _details(kind, title, body),
      payload: payload,
    );
  }

  Future<void> showTest() => showNow(
        id: 9000000,
        title: 'Notifications are working',
        body: 'You will get bill reminders, budget alerts and more here.',
        payload: 'test',
      );

  /// Goes through the same scheduling path as real reminders.
  Future<void> scheduleTest(Duration after) => schedule(
        id: 9000001,
        title: 'Scheduled test',
        body: 'This one was scheduled ${after.inSeconds} seconds ago.',
        when: tz.TZDateTime.now(tz.local).add(after),
        payload: 'test',
      );

  Future<void> cancel(int id) => _plugin.cancel(id: id);

  Future<void> cancelAll() => _plugin.cancelAll();

  /// Cancels only pending notifications whose id is in [from, to).
  Future<void> cancelRange(int from, int to) async {
    final pending = await _plugin.pendingNotificationRequests();
    for (final p in pending) {
      if (p.id >= from && p.id < to) await _plugin.cancel(id: p.id);
    }
  }
}
