import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

abstract final class NotificationChannels {
  static const String budgetsId = 'gist_money_budgets';
  static const String scheduledId = 'gist_money_scheduled';
  static const String creditCardId = 'gist_money_credit_cards';
  static const String lendingId = 'gist_money_lending';
  static const String remindersId = 'gist_money_reminders';
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const int kDailyReminderId = 900101;
  static const int kWeeklyDigestId = 900102;
  static const int kTestNotificationId = 900199;

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  void _configureLocalTimezone() {
    tz_data.initializeTimeZones();
    final targetOffset = DateTime.now().timeZoneOffset;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    tz.Location? matched;
    // Prefer canonical Indian zone when device offset matches +05:30, else find any matching offset.
    final kolkata = tz.timeZoneDatabase.locations['Asia/Kolkata'];
    if (kolkata != null && kolkata.timeZone(nowMs).offset == targetOffset) {
      matched = kolkata;
    } else {
      for (final loc in tz.timeZoneDatabase.locations.values) {
        if (loc.timeZone(nowMs).offset == targetOffset) {
          matched = loc;
          break;
        }
      }
    }
    tz.setLocalLocation(matched ?? tz.UTC);
  }

  Future<void> init() async {
    if (_initialized) return;
    _configureLocalTimezone();

    try {
      const initSettings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: initSettings);

      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      if (androidImpl != null) {
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            NotificationChannels.budgetsId,
            'Budget Alerts',
            description: 'Alerts when spending reaches 80% or 100% of a budget',
            importance: Importance.high,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            NotificationChannels.scheduledId,
            'Scheduled Transactions',
            description: 'Reminders for recurring expenses, income, and bills',
            importance: Importance.defaultImportance,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            NotificationChannels.creditCardId,
            'Credit Card Bills',
            description: 'Bill payment reminders 3 days before and on due date',
            importance: Importance.high,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            NotificationChannels.lendingId,
            'Lending & Borrowing',
            description:
                'Due date and overdue reminders for lent or borrowed amounts',
            importance: Importance.defaultImportance,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            NotificationChannels.remindersId,
            'Daily & Weekly Reminders',
            description:
                'Daily expense logging reminders and weekly spending summaries',
            importance: Importance.defaultImportance,
          ),
        );
      }

      _initialized = true;
    } catch (_) {
      // Safe no-op in headless widget/unit test bindings
    }
  }

  Future<bool> areNotificationsEnabled() async {
    try {
      await init();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await androidImpl?.areNotificationsEnabled() ?? true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPermission() async {
    try {
      await init();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    } catch (_) {
      return false;
    }
  }

  /// Ensures notification permission is requested when enabling any alert.
  Future<bool> ensurePermissionForToggle(bool enabled) async {
    if (!enabled) return true;
    final already = await areNotificationsEnabled();
    if (already) return true;
    return requestPermission();
  }

  Future<void> show({
    required int id,
    required String channelId,
    required String channelName,
    required String title,
    required String body,
  }) async {
    try {
      await init();
      final details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          importance: channelId == NotificationChannels.budgetsId ||
                  channelId == NotificationChannels.creditCardId
              ? Importance.high
              : Importance.defaultImportance,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
      );
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {
      // Safe no-op in headless widget/unit tests
    }
  }

  Future<void> sendTestNotification() async {
    await show(
      id: kTestNotificationId,
      channelId: NotificationChannels.remindersId,
      channelName: 'Daily & Weekly Reminders',
      title: 'Gist Money alerts are active',
      body: 'You will receive budget warnings, bill due alerts, and scheduled reminders here.',
    );
  }

  /// Syncs recurring inexact daily log reminder & Sunday weekly digest schedules from settings.
  Future<void> syncDailyAndWeeklyReminders(AppDatabase db) async {
    try {
      await init();
      final dailyOn = (await db.getSetting('notify_daily_reminder')) == 'true';
      final timeRaw = (await db.getSetting('notify_daily_time')) ?? '20:30';
      final weeklyOn = (await db.getSetting('notify_weekly_digest')) == 'true';

      if (dailyOn) {
        final parts = timeRaw.split(':');
        final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 20) : 20;
        final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 30) : 30;
        final now = tz.TZDateTime.now(tz.local);
        var scheduled = tz.TZDateTime(
          tz.local,
          now.year,
          now.month,
          now.day,
          hour.clamp(0, 23),
          minute.clamp(0, 59),
        );
        if (!scheduled.isAfter(now)) {
          scheduled = scheduled.add(const Duration(days: 1));
        }
        await _plugin.zonedSchedule(
          id: kDailyReminderId,
          title: 'Log today\'s expenses',
          body: 'Take 10 seconds to record any cash or UPI spending in Gist Money.',
          scheduledDate: scheduled,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              NotificationChannels.remindersId,
              'Daily & Weekly Reminders',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              icon: '@mipmap/ic_launcher',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      } else {
        await _plugin.cancel(id: kDailyReminderId);
      }

      if (weeklyOn) {
        final now = tz.TZDateTime.now(tz.local);
        var sunday = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19, 0);
        while (sunday.weekday != DateTime.sunday || !sunday.isAfter(now)) {
          sunday = sunday.add(const Duration(days: 1));
        }
        await _plugin.zonedSchedule(
          id: kWeeklyDigestId,
          title: 'Weekly Spending Check-in',
          body: 'Open Analysis in Gist Money to review this week\'s cash flow and category totals.',
          scheduledDate: sunday,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              NotificationChannels.remindersId,
              'Daily & Weekly Reminders',
              importance: Importance.defaultImportance,
              priority: Priority.defaultPriority,
              icon: '@mipmap/ic_launcher',
            ),
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
        );
      } else {
        await _plugin.cancel(id: kWeeklyDigestId);
      }
    } catch (_) {
      // Safe no-op in headless widget/unit tests
    }
  }
}
