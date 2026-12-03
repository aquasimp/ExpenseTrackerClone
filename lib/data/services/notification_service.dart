import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

abstract final class NotificationChannels {
  static const String budgetsId = 'gist_money_budgets';
  static const String scheduledId = 'gist_money_scheduled';
  static const String creditCardId = 'gist_money_credit_cards';
  static const String lendingId = 'gist_money_lending';
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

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
          description: 'Due date reminders for lent or borrowed amounts',
          importance: Importance.defaultImportance,
        ),
      );
    }

    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await init();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    final granted = await androidImpl?.requestNotificationsPermission();
    return granted ?? true;
  }

  Future<void> show({
    required int id,
    required String channelId,
    required String channelName,
    required String title,
    required String body,
  }) async {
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
  }
}
