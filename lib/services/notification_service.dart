import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../models/app_settings.dart';

/// Diagnostic snapshot of notification permissions, timezone, and OS-pending
/// scheduled requests for Developer Mode inspection.
class NotificationDiagnostics {
  final String timezone;
  final bool notificationsEnabled;
  final bool exactAlarmsAllowed;
  final List<PendingNotificationRequest> pendingRequests;

  const NotificationDiagnostics({
    required this.timezone,
    required this.notificationsEnabled,
    required this.exactAlarmsAllowed,
    required this.pendingRequests,
  });
}

/// Handles scheduling multiple daily Awrad reminders and auto-cancelling
/// today's reminders when all daily tasks are completed.
class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  static const int reminderIdBase = 1000;
  static const int maxRemindersToClear = 50;
  static const int testNotificationId = 1999;
  static const String channelId = 'awrad_daily_reminders';
  static const String channelName = 'Daily Awrad Reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  Future<void>? _initFuture;
  Future<void> _syncQueue = Future<void>.value();

  /// Pure helper for computing the next trigger timestamp.
  /// If [skipToday] is true (e.g., all today's tasks are already done),
  /// schedules for tomorrow at [hour]:[minute].
  static tz.TZDateTime computeNextTrigger({
    required tz.Location location,
    required int hour,
    required int minute,
    required bool skipToday,
    DateTime? now,
  }) {
    final base = now != null
        ? tz.TZDateTime.from(now, location)
        : tz.TZDateTime.now(location);
    var scheduled = tz.TZDateTime(
      location,
      base.year,
      base.month,
      base.day,
      hour,
      minute,
    );
    if (skipToday || !scheduled.isAfter(base)) {
      scheduled = scheduled.add(const Duration(days: 1));
    }
    return scheduled;
  }

  Future<void> init() async {
    if (kIsWeb || _initialized) return;
    if (_initFuture != null) return _initFuture;

    _initFuture = _doInit();
    try {
      await _initFuture;
    } finally {
      if (!_initialized) {
        _initFuture = null;
      }
    }
  }

  Future<void> _refreshLocalTimezone() async {
    try {
      final tzInfo = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(tzInfo.identifier));
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService timezone refresh failed: $e');
      }
    }
  }

  Future<void> _doInit() async {
    try {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.UTC);
      await _refreshLocalTimezone();

      const androidInit = AndroidInitializationSettings('ic_stat_awrad');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(settings: initSettings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          channelId,
          channelName,
          description: 'Daily reminders for your remaining Awrad tasks',
          importance: Importance.high,
        ),
      );

      _initialized = true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService init skipped: $e');
      }
    }
  }

  Future<bool> arePermissionsGranted() async {
    if (kIsWeb) return true;
    if (!_initialized) await init();
    if (!_initialized) return false;

    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        return await androidImpl.areNotificationsEnabled() ?? false;
      }

      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosImpl != null) {
        final perms = await iosImpl.checkPermissions();
        return perms?.isEnabled ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermissions() async {
    if (kIsWeb) return false;
    if (!_initialized) await init();
    if (!_initialized) return false;

    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        return await androidImpl.requestNotificationsPermission() ?? false;
      }

      final iosImpl = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      if (iosImpl != null) {
        return await iosImpl.requestPermissions(
              alert: true,
              badge: true,
              sound: true,
            ) ??
            false;
      }

      return true;
    } catch (_) {
      return false;
    }
  }

  /// Returns whether the OS allows scheduling exact alarms for on-time
  /// reminders. Always returns `true` on platforms without an exact-alarm
  /// permission gate (e.g., iOS, macOS, web).
  Future<bool> canScheduleExactAlarms() async {
    if (kIsWeb) return true;
    if (!_initialized) await init();
    if (!_initialized) return false;

    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        return await androidImpl.canScheduleExactNotifications() ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Opens the Android "Alarms & reminders" permission screen when needed
  /// so scheduled notifications can fire at the exact configured minute.
  Future<bool> requestExactAlarmsPermission() async {
    if (kIsWeb) return true;
    if (!_initialized) await init();
    if (!_initialized) return false;

    try {
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        return await androidImpl.requestExactAlarmsPermission() ?? false;
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  NotificationDetails _buildDetails() {
    const androidDetails = AndroidNotificationDetails(
      channelId,
      channelName,
      channelDescription: 'Daily reminders for your remaining Awrad tasks',
      importance: Importance.high,
      priority: Priority.high,
    );
    const darwinDetails = DarwinNotificationDetails();
    return const NotificationDetails(
      android: androidDetails,
      iOS: darwinDetails,
      macOS: darwinDetails,
    );
  }

  /// Syncs all configured [reminders] with the OS scheduler.
  /// - General reminders (`taskId == null`) skip today when all Awrad are done.
  /// - Wird-specific reminders skip today as soon as that specific Wird is done.
  ///
  /// Calls are serialized so rapid state updates cannot interleave `cancel` and
  /// `zonedSchedule` operations.
  Future<void> syncReminders({
    required List<ReminderTime> reminders,
    required int remainingAwradCount,
    Map<String, String> taskTitlesById = const {},
    Set<String> doneTaskIds = const {},
  }) {
    final next = _syncQueue.then(
      (_) => _performSyncReminders(
        reminders: reminders,
        remainingAwradCount: remainingAwradCount,
        taskTitlesById: taskTitlesById,
        doneTaskIds: doneTaskIds,
      ),
    );
    _syncQueue = next.catchError((_) {});
    return next;
  }

  Future<void> _performSyncReminders({
    required List<ReminderTime> reminders,
    required int remainingAwradCount,
    required Map<String, String> taskTitlesById,
    required Set<String> doneTaskIds,
  }) async {
    if (kIsWeb) return;
    if (!_initialized) await init();
    if (!_initialized) return;

    try {
      await _refreshLocalTimezone();
      final canExact = await canScheduleExactAlarms();
      if (!canExact && kDebugMode) {
        debugPrint(
          'NotificationService: exact alarms not permitted; falling back to inexact mode.',
        );
      }

      for (int i = 0; i < maxRemindersToClear; i++) {
        await _plugin.cancel(id: reminderIdBase + i);
      }

      for (int i = 0; i < reminders.length && i < maxRemindersToClear; i++) {
        final reminder = reminders[i];
        if (!reminder.enabled) continue;

        final linkedTitle = reminder.taskId != null
            ? taskTitlesById[reminder.taskId!]
            : null;
        final isSpecificWird = reminder.taskId != null && linkedTitle != null;

        final skipToday = isSpecificWird
            ? doneTaskIds.contains(reminder.taskId)
            : remainingAwradCount == 0;

        final scheduled = computeNextTrigger(
          location: tz.local,
          hour: reminder.hour,
          minute: reminder.minute,
          skipToday: skipToday,
        );

        final body = isSpecificWird
            ? 'Time for: $linkedTitle'
            : (remainingAwradCount > 0
                ? 'You have $remainingAwradCount Awrad remaining today. Tap to open.'
                : 'Time for your daily Awrad.');

        if (canExact) {
          try {
            await _plugin.zonedSchedule(
              id: reminderIdBase + i,
              title: 'Daily Awrad Reminder',
              body: body,
              scheduledDate: scheduled,
              notificationDetails: _buildDetails(),
              androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
              matchDateTimeComponents: DateTimeComponents.time,
              payload: '${scheduled.toIso8601String()} | exact',
            );
            continue;
          } catch (e) {
            if (kDebugMode) {
              debugPrint(
                'NotificationService exact schedule failed, falling back to inexact: $e',
              );
            }
          }
        }

        await _plugin.zonedSchedule(
          id: reminderIdBase + i,
          title: 'Daily Awrad Reminder',
          body: body,
          scheduledDate: scheduled,
          notificationDetails: _buildDetails(),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: '${scheduled.toIso8601String()} | inexact',
        );
      }
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService sync failed: $e');
      }
    }
  }

  /// Returns the current timezone, permission state, and OS-pending
  /// scheduled notification requests for Developer Mode inspection.
  Future<NotificationDiagnostics> getDiagnostics() async {
    if (kIsWeb) {
      return const NotificationDiagnostics(
        timezone: 'web',
        notificationsEnabled: true,
        exactAlarmsAllowed: true,
        pendingRequests: [],
      );
    }
    if (!_initialized) await init();
    if (!_initialized) {
      return const NotificationDiagnostics(
        timezone: 'uninitialized',
        notificationsEnabled: false,
        exactAlarmsAllowed: false,
        pendingRequests: [],
      );
    }

    await _refreshLocalTimezone();
    final notificationsEnabled = await arePermissionsGranted();
    final exactAlarmsAllowed = await canScheduleExactAlarms();
    List<PendingNotificationRequest> pending = const [];
    try {
      pending = await _plugin.pendingNotificationRequests();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService pendingNotificationRequests failed: $e');
      }
    }

    return NotificationDiagnostics(
      timezone: tz.local.name,
      notificationsEnabled: notificationsEnabled,
      exactAlarmsAllowed: exactAlarmsAllowed,
      pendingRequests: pending,
    );
  }

  Future<bool> sendTestNotification({required int remainingAwradCount}) async {
    if (kIsWeb) return false;
    if (!_initialized) await init();
    if (!_initialized) return false;

    var granted = await arePermissionsGranted();
    if (!granted) {
      granted = await requestPermissions();
    }
    if (!granted) return false;

    final body = remainingAwradCount > 0
        ? 'You have $remainingAwradCount Awrad remaining today. Tap to open.'
        : 'All Awrad completed for today!';

    try {
      await _plugin.show(
        id: testNotificationId,
        title: 'Daily Awrad Reminder',
        body: body,
        notificationDetails: _buildDetails(),
      );
      return true;
    } catch (e) {
      if (kDebugMode) {
        debugPrint('NotificationService test notification failed: $e');
      }
      return false;
    }
  }
}
