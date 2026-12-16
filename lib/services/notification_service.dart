import 'dart:convert';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../data/app_database.dart';

typedef NotificationActionHandler = Future<void> Function(
  String action,
  String? payload,
);

class NotificationService {
  NotificationService(this.database);

  final AppDatabase database;
  final FlutterLocalNotificationsPlugin plugin =
      FlutterLocalNotificationsPlugin();
  NotificationActionHandler? onAction;
  bool _initialized = false;
  Future<void>? _initializing;
  String? lastSchedulingIssue;

  Future<void> initialize({NotificationActionHandler? actionHandler}) async {
    onAction = actionHandler;
    if (_initialized) return;
    final pending = _initializing;
    if (pending != null) {
      await pending;
      return;
    }
    final initialization = _initializePlugin();
    _initializing = initialization;
    try {
      await initialization;
    } finally {
      if (identical(_initializing, initialization)) _initializing = null;
    }
  }

  Future<void> _initializePlugin() async {
    tz_data.initializeTimeZones();
    var localLocation = tz.UTC;
    try {
      final local = await FlutterTimezone.getLocalTimezone();
      localLocation = _locationForIdentifier(local.identifier);
    } catch (_) {
      // Keep UTC as a safe fallback if the platform does not report a zone.
    }
    tz.setLocalLocation(localLocation);
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final action = response.actionId?.isNotEmpty == true
            ? response.actionId!
            : 'open';
        onAction?.call(action, response.payload);
      },
    );
    _initialized = true;
  }

  tz.Location _locationForIdentifier(String identifier) {
    final name = identifier.trim();
    if (name.isEmpty ||
        const {
          'UTC',
          'GMT',
          'GMT0',
          'Greenwich',
          'UCT',
          'Universal',
          'Zulu',
          'Etc/GMT',
          'Etc/GMT0',
          'Etc/UCT',
          'Etc/Universal',
          'Etc/Zulu',
        }.contains(name)) {
      return tz.UTC;
    }
    return tz.timeZoneDatabase.locations[name] ?? tz.UTC;
  }

  Future<bool> notificationsEnabled() async {
    await initialize();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.areNotificationsEnabled() ?? true;
  }

  Future<({bool notifications, bool exact})> requestPermissions() async {
    await initialize();
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (android == null) return (notifications: true, exact: true);
    final notificationOk =
        await android.requestNotificationsPermission() ?? false;
    if (!notificationOk) return (notifications: false, exact: false);
    final exactOk = await android.requestExactAlarmsPermission() ?? false;
    return (notifications: true, exact: exactOk);
  }

  Future<bool> exactAlarmsAllowed() async {
    final android = plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.canScheduleExactNotifications() ?? true;
  }

  Future<String?> schedulingNotice() async {
    final settings = await database.notificationSettings();
    if (settings['enabled'] != 1) return 'remindersOffNotice';
    if (!await notificationsEnabled()) {
      return 'notificationsDeniedNotice';
    }
    if (!await exactAlarmsAllowed()) {
      return 'exactAlarmApproxNotice';
    }
    return null;
  }

  Future<void> rebuildSchedules() async {
    await initialize();
    await database.ensureOccurrences();
    final settings = await database.notificationSettings();
    final medicineEnabled = settings['enabled'] == 1;
    final allowed = await notificationsEnabled();
    if (!allowed) {
      lastSchedulingIssue =
          'Notification permission is off. Reminders are not scheduled.';
      return;
    }
    await plugin.cancelAll();
    lastSchedulingIssue = null;
    final exact = await exactAlarmsAllowed();
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;

    if (medicineEnabled) {
      var count = 0;
      for (var offset = 0; offset < 21 && count < 400; offset++) {
        final day = DateTime.now().add(Duration(days: offset));
        final logs = await database.scheduleForDay(day);
        for (final log in logs) {
          if (count >= 400) break;
          final status = log['status'] as String;
          if (status != 'upcoming' && status != 'snoozed') continue;
          final logId = log['id'] as int;
          final scheduled = DateTime.parse(log['scheduled_at'] as String);
          final snoozeUntil = log['snooze_until'] as String?;
          final requestedTime = status == 'snoozed' && snoozeUntil != null
              ? DateTime.parse(snoozeUntil)
              : scheduled;
          if (requestedTime.isBefore(DateTime.now())) continue;
          final displayTime = TimeOfDayLabel.fromDateTime(scheduled);
          final memberName = log['member_name'] as String;
          final medicineName = log['medicine_name'] as String;
          final food = (log['food'] as String? ?? '').trim();
          final foodReminder = food.isEmpty || food == 'No preference'
              ? ''
              : ' • $food';
          final dose = _doseText(log);
          final payload = jsonEncode({
            'logId': logId,
            'scheduledAt': scheduled.toIso8601String(),
            'medicineId': log['medicine_id'],
          });
          final trigger = _respectQuietHours(requestedTime, settings);
          await plugin.zonedSchedule(
            id: _stableId('medicine:$logId'),
            title: '$medicineName · $dose',
            body: '$memberName • scheduled for $displayTime$foodReminder',
            scheduledDate: tz.TZDateTime.from(trigger, tz.local),
            payload: payload,
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'medication_reminders',
                'Medication reminders',
                channelDescription:
                    'Reminders for medicines entered in your schedule.',
                importance: Importance.high,
                priority: Priority.high,
                playSound: settings['sound_enabled'] == 1,
                enableVibration: settings['vibration_enabled'] == 1,
                actions: const [
                  AndroidNotificationAction(
                    'taken',
                    'Taken',
                    showsUserInterface: true,
                  ),
                  AndroidNotificationAction(
                    'snooze',
                    'Snooze',
                    showsUserInterface: true,
                  ),
                ],
              ),
            ),
            androidScheduleMode: mode,
          );
          count++;
          final repeatMinutes = settings['repeat_minutes'] as int? ?? 0;
          if (status == 'upcoming' && repeatMinutes > 0 && count < 400) {
            final repeatAt = trigger.add(Duration(minutes: repeatMinutes));
            await plugin.zonedSchedule(
              id: _stableId('repeat:$logId'),
              title: 'Reminder · $medicineName',
              body:
                  '$dose for $memberName was not marked taken. If you already took it, record it in the app. Follow your prescription for late-dose instructions.',
              scheduledDate: tz.TZDateTime.from(repeatAt, tz.local),
              payload: payload,
              notificationDetails: const NotificationDetails(
                android: AndroidNotificationDetails(
                  'medication_reminders',
                  'Medication reminders',
                  channelDescription:
                      'Reminders for medicines entered in your schedule.',
                  importance: Importance.high,
                  priority: Priority.high,
                  actions: [
                    AndroidNotificationAction(
                      'taken',
                      'Taken',
                      showsUserInterface: true,
                    ),
                    AndroidNotificationAction(
                      'snooze',
                      'Snooze',
                      showsUserInterface: true,
                    ),
                  ],
                ),
              ),
              androidScheduleMode: mode,
            );
            count++;
          }
        }
      }
      if (!exact) lastSchedulingIssue = 'Reminders are scheduled with approximate timing because exact alarm access is off.';
      await _scheduleRefillReminders(mode);
    }
    await _scheduleWaterReminders(mode);
    await _scheduleHealthFeatureReminders(mode);
  }

  Future<void> cancelHealthFeatureReminders(String featureKey) async {
    await initialize();
    final records = await database.healthRecords(featureKey: featureKey);
    for (final record in records) {
      await plugin.cancel(id: _stableId('health:$featureKey:${record['id']}'));
    }
  }

  Future<void> _scheduleHealthFeatureReminders(AndroidScheduleMode mode) async {
    final members = await database.familyMembers();
    final names = {
      for (final member in members)
        member['id'] as int: member['name'] as String,
    };
    final settings = await database.settings();
    final hindi = settings['locale'] == 'hi';
    for (final featureKey in [
      'appointments',
      'family_calendar',
      'vaccinations',
    ]) {
      if (!await database.healthFeatureEnabled(featureKey)) continue;
      final records = await database.healthRecords(featureKey: featureKey);
      for (final record in records) {
        try {
          final metadata = jsonDecode(record['metadata'] as String) as Map;
          if (metadata['reminder_enabled'] != true) continue;
          final rawAt = metadata['reminder_at'] as String?;
          if (rawAt == null) continue;
          final at = DateTime.parse(rawAt);
          if (!at.isAfter(DateTime.now())) continue;
          final recordId = record['id'] as int;
          final memberName = names[record['member_id'] as int] ?? '';
          final label =
              record['title'] as String? ??
              (hindi ? 'स्वास्थ्य रिमाइंडर' : 'Health reminder');
          await plugin.zonedSchedule(
            id: _stableId('health:$featureKey:$recordId'),
            title: label,
            body: hindi
                ? '$memberName · ${DateFormat('d MMM · HH:mm').format(at)}'
                : '$memberName · ${DateFormat('d MMM · HH:mm').format(at)}',
            scheduledDate: tz.TZDateTime.from(at, tz.local),
            payload: jsonEncode({
              'kind': 'health',
              'feature': featureKey,
              'recordId': recordId,
            }),
            notificationDetails: NotificationDetails(
              android: AndroidNotificationDetails(
                'family_health_events',
                hindi ? 'परिवार स्वास्थ्य रिमाइंडर' : 'Family health reminders',
                channelDescription: hindi
                    ? 'आपके द्वारा तय स्वास्थ्य कार्यक्रमों और टीकाकरण के रिमाइंडर।'
                    : 'Reminders for health events and vaccinations you entered.',
                importance: Importance.defaultImportance,
                priority: Priority.defaultPriority,
              ),
            ),
            androidScheduleMode: mode,
          );
        } catch (_) {
          lastSchedulingIssue =
              'A health event reminder could not be scheduled.';
        }
      }
    }
  }

  Future<void> _scheduleWaterReminders(AndroidScheduleMode mode) async {
    final members = await database.familyMembers();
    var count = 0;
    for (final member in members) {
      final memberId = member['id'] as int;
      final goal = await database.waterGoal(memberId);
      if (goal['reminders_enabled'] != 1) continue;
      final wake = _parseClock(goal['wake_time'] as String);
      final bedtime = _parseClock(goal['bedtime'] as String);
      final interval = (goal['interval_minutes'] as int).clamp(30, 360);
      for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
        final day = DateTime.now().add(Duration(days: dayOffset));
        var at = DateTime(day.year, day.month, day.day, wake.$1, wake.$2);
        final stop = DateTime(
          day.year,
          day.month,
          day.day,
          bedtime.$1,
          bedtime.$2,
        );
        while (at.isBefore(stop) && count < 400) {
          if (at.isAfter(DateTime.now())) {
            await plugin.zonedSchedule(
              id: _stableId('water:$memberId:${at.toIso8601String()}'),
              title: 'Water reminder',
              body:
                  'A gentle reminder for ${member['name']}. Your goal is the one you set in the app.',
              scheduledDate: tz.TZDateTime.from(at, tz.local),
              payload: jsonEncode({'kind': 'water', 'memberId': memberId}),
              notificationDetails: const NotificationDetails(
                android: AndroidNotificationDetails(
                  'water_reminders',
                  'Water reminders',
                  channelDescription: 'Optional water reminders set by you.',
                  importance: Importance.defaultImportance,
                  priority: Priority.defaultPriority,
                ),
              ),
              androidScheduleMode: mode,
            );
            count++;
          }
          at = at.add(Duration(minutes: interval));
        }
      }
    }
  }

  Future<void> _scheduleRefillReminders(AndroidScheduleMode mode) async {
    final now = DateTime.now();
    final medicines = await database.medicines();
    for (final medicine in medicines) {
      final notificationId = _stableId('refill:${medicine['id']}');
      await plugin.cancel(id: notificationId);
      if ((medicine['tracking_enabled'] as int? ?? 1) != 1) continue;
      final stock = (medicine['current_quantity'] as num?)?.toDouble() ?? 0;
      final threshold = (medicine['refill_threshold'] as num?)?.toDouble() ?? 0;
      final warningDays = medicine['warning_days'] as int? ?? 7;
      final schedules = await database.schedulesForMedicine(
        medicine['id'] as int,
      );
      var dailyUse = 0.0;
      for (final schedule in schedules) {
        final interval = schedule['interval_hours'] as int?;
        dailyUse +=
            (medicine['dose'] as num).toDouble() *
            (interval == null || interval <= 0 ? 1 : 24 / interval);
      }
      final daysLeft = dailyUse <= 0 ? double.infinity : stock / dailyUse;
      if (stock > 0 && stock > threshold && daysLeft > warningDays) continue;
      final todayNine = DateTime(now.year, now.month, now.day, 9);
      final nextNine = todayNine.isAfter(now)
          ? todayNine
          : DateTime(now.year, now.month, now.day + 1, 9);
      final amount = stock <= 0
          ? 'No stock remains'
          : '${stock.toStringAsFixed(0)} ${medicine['stock_unit']} remain';
      await plugin.zonedSchedule(
        id: notificationId,
        title: 'Refill reminder · ${medicine['name']}',
        body:
            '$amount for ${medicine['member_name']}. Check the stock section in the app.',
        scheduledDate: tz.TZDateTime.from(nextNine, tz.local),
        payload: jsonEncode({'kind': 'refill', 'medicineId': medicine['id']}),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'refill_reminders',
            'Refill reminders',
            channelDescription:
                'Medicine stock is at or below the level you set.',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
        ),
        androidScheduleMode: mode,
      );
    }
  }

  Future<void> scheduleSnooze(Map<String, Object?> log, int minutes) async {
    await initialize();
    final preferences = await database.notificationSettings();
    if (preferences['enabled'] != 1) {
      lastSchedulingIssue = 'Medication reminders are off. Snooze was saved, but no notification was scheduled.';
      return;
    }
    final allowed = await notificationsEnabled();
    if (!allowed) {
      lastSchedulingIssue = 'Notification permission is off. Snooze was saved, but no alarm was scheduled.';
      return;
    }
    final exact = await exactAlarmsAllowed();
    final at = DateTime.now().add(Duration(minutes: minutes));
    final logId = log['id'] as int;
    final payload = jsonEncode({
      'logId': logId,
      'scheduledAt': log['scheduled_at'],
      'medicineId': log['medicine_id'],
    });
    await plugin.zonedSchedule(
      id: _stableId('medicine:$logId'),
      title: '${log['medicine_name']} reminder',
      body: '${_doseText(log)} for ${log['member_name']}',
      scheduledDate: tz.TZDateTime.from(at, tz.local),
      payload: payload,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'medication_reminders',
          'Medication reminders',
          channelDescription:
              'Reminders for medicines entered in your schedule.',
          importance: Importance.high,
          priority: Priority.high,
          actions: [
            AndroidNotificationAction(
              'taken',
              'Taken',
              showsUserInterface: true,
            ),
            AndroidNotificationAction(
              'snooze',
              'Snooze',
              showsUserInterface: true,
            ),
          ],
        ),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  Future<void> cancelForLog(int logId) async {
    await plugin.cancel(id: _stableId('medicine:$logId'));
    await plugin.cancel(id: _stableId('repeat:$logId'));
  }

  DateTime _respectQuietHours(
    DateTime requested,
    Map<String, Object?> settings,
  ) {
    final start = _parseClock(settings['quiet_start'] as String);
    final end = _parseClock(settings['quiet_end'] as String);
    final minute = requested.hour * 60 + requested.minute;
    final startMinute = start.$1 * 60 + start.$2;
    final endMinute = end.$1 * 60 + end.$2;
    final quiet = startMinute == endMinute
        ? false
        : startMinute < endMinute
        ? minute >= startMinute && minute < endMinute
        : minute >= startMinute || minute < endMinute;
    if (!quiet) return requested;
    final endDay = startMinute > endMinute && minute >= startMinute
        ? requested.add(const Duration(days: 1))
        : requested;
    return DateTime(endDay.year, endDay.month, endDay.day, end.$1, end.$2);
  }

  static (int, int) _parseClock(String value) {
    final pieces = value.split(':');
    return (
      int.tryParse(pieces.first) ?? 8,
      int.tryParse(pieces.length > 1 ? pieces[1] : '0') ?? 0,
    );
  }

  static String _doseText(Map<String, Object?> log) {
    final dose = (log['dose'] as num?)?.toDouble() ?? 1;
    final unit = log['unit'] as String? ?? 'dose';
    final strength = (log['strength'] as String?)?.trim() ?? '';
    return '${dose == dose.roundToDouble() ? dose.toInt() : dose} $unit${strength.isEmpty ? '' : ' · $strength'}';
  }

  static int _stableId(String value) {
    var hash = 0x811c9dc5;
    for (final code in value.codeUnits) {
      hash = ((hash ^ code) * 0x01000193) & 0x7fffffff;
    }
    return hash == 0 ? 1 : hash;
  }
}

class TimeOfDayLabel {
  static String fromDateTime(DateTime date) {
    final hour = date.hour % 12 == 0 ? 12 : date.hour % 12;
    final minute = date.minute.toString().padLeft(2, '0');
    return '$hour:$minute ${date.hour < 12 ? 'AM' : 'PM'}';
  }
}
