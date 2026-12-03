import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/data/services/notification_service.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class NotificationsScreen extends ConsumerStatefulWidget {
  const NotificationsScreen({super.key});

  @override
  ConsumerState<NotificationsScreen> createState() =>
      _NotificationsScreenState();
}

class _NotificationsScreenState extends ConsumerState<NotificationsScreen> {
  bool? _osEnabled;
  bool _testing = false;
  late Future<List<InAppAlertItem>> _alertsFuture;

  @override
  void initState() {
    super.initState();
    _refreshStatus();
  }

  void _refreshStatus() {
    final db = ref.read(appDatabaseProvider);
    _alertsFuture = AutomationService.computeActiveAlerts(db);
    NotificationService.instance.areNotificationsEnabled().then((ok) {
      if (mounted) setState(() => _osEnabled = ok);
    });
  }

  String _formatReminderTime(String raw, bool use24h) {
    final parts = raw.split(':');
    final h = parts.length == 2 ? (int.tryParse(parts[0]) ?? 20) : 20;
    final m = parts.length == 2 ? (int.tryParse(parts[1]) ?? 30) : 30;
    if (use24h) {
      return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
    }
    final period = h >= 12 ? 'PM' : 'AM';
    final h12 = h % 12 == 0 ? 12 : h % 12;
    return '$h12:${m.toString().padLeft(2, '0')} $period';
  }

  Future<void> _setToggle(String key, bool val, {bool resyncSchedule = false}) async {
    final db = ref.read(appDatabaseProvider);
    if (val) {
      final granted = await NotificationService.instance.ensurePermissionForToggle(true);
      if (mounted) setState(() => _osEnabled = granted);
    }
    await db.setSetting(key, val ? 'true' : 'false');
    await db.setSetting('alerts_configured', 'true');
    if (resyncSchedule) {
      await NotificationService.instance.syncDailyAndWeeklyReminders(db);
    }
    if (mounted) {
      setState(() {
        _alertsFuture = AutomationService.computeActiveAlerts(db);
      });
    }
  }

  Future<void> _pickDailyTime(String currentRaw) async {
    final parts = currentRaw.split(':');
    final initial = TimeOfDay(
      hour: parts.length == 2 ? (int.tryParse(parts[0]) ?? 20) : 20,
      minute: parts.length == 2 ? (int.tryParse(parts[1]) ?? 30) : 30,
    );
    final picked = await showTimePicker(context: context, initialTime: initial);
    if (picked == null || !mounted) return;
    final encoded =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    final db = ref.read(appDatabaseProvider);
    await db.setSetting('notify_daily_time', encoded);
    await db.setSetting('notify_daily_reminder', 'true');
    await db.setSetting('alerts_configured', 'true');
    await NotificationService.instance.ensurePermissionForToggle(true);
    await NotificationService.instance.syncDailyAndWeeklyReminders(db);
    _refreshStatus();
    if (mounted) setState(() {});
  }

  Future<void> _sendTest() async {
    setState(() => _testing = true);
    try {
      final db = ref.read(appDatabaseProvider);
      final granted = await NotificationService.instance.requestPermission();
      await db.setSetting('alerts_configured', 'true');
      await NotificationService.instance.sendTestNotification();
      if (mounted) {
        setState(() => _osEnabled = granted);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              granted
                  ? 'Test notification sent!'
                  : 'Allow notifications in Android Settings to see banners.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsMapProvider);
    final use24h = settings['use_24h_time'] == 'true';
    final dailyOn = settings['notify_daily_reminder'] == 'true';
    final dailyTimeRaw = settings['notify_daily_time'] ?? '20:30';
    final weeklyOn = settings['notify_weekly_digest'] == 'true';
    final notifyBudgets = settings['notify_budgets'] != 'false';
    final notifyScheduled = settings['notify_scheduled'] != 'false';
    final notifyCcBills = settings['notify_cc_bills'] != 'false';
    final notifyLending = settings['notify_lending'] != 'false';

    final osOk = _osEnabled ?? true;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Notifications & alerts')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: osOk ? const Color(0xFF10211A) : AppColors.cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: osOk
                    ? AppColors.income.withValues(alpha: 0.35)
                    : AppColors.warning.withValues(alpha: 0.45),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      osOk
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_off_outlined,
                      color: osOk ? AppColors.income : AppColors.warning,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _osEnabled == null
                            ? 'Checking notification permission...'
                            : osOk
                                ? 'System notifications active'
                                : 'System notifications disabled',
                        style: AppTheme.titleStyle(size: 15.5, weight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  osOk
                      ? 'Budget thresholds, credit card due dates, scheduled transactions, lending dues, and daily reminders are ready.'
                      : 'Grant Android notification permission so you never miss bill dues, budget alerts, or daily reminders.',
                  style: AppTheme.bodyStyle(
                    size: 13,
                    color: AppColors.textSecondary,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (!osOk)
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryButtonBg,
                          foregroundColor: AppColors.primaryButtonFg,
                        ),
                        onPressed: () async {
                          final ok =
                              await NotificationService.instance.requestPermission();
                          if (mounted) setState(() => _osEnabled = ok);
                        },
                        child: const Text('Allow Notifications'),
                      ),
                    OutlinedButton.icon(
                      onPressed: _testing ? null : _sendTest,
                      icon: const Icon(Icons.send_rounded, size: 16),
                      label: Text(_testing ? 'Sending...' : 'Send test alert'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          _SectionHeader('DAILY & WEEKLY REMINDERS'),
          _GroupContainer(
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.alarm_rounded, color: AppColors.accentScheduled),
                title: const Text('Daily Expense Reminder'),
                subtitle: Text(
                  dailyOn
                      ? 'Every day at ${_formatReminderTime(dailyTimeRaw, use24h)}'
                      : 'Get a gentle nudge to log today\'s expenses',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: dailyOn,
                onChanged: (v) =>
                    _setToggle('notify_daily_reminder', v, resyncSchedule: true),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.schedule_rounded),
                title: const Text('Daily Reminder Time'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _formatReminderTime(dailyTimeRaw, use24h),
                      style: AppTheme.bodyStyle(
                        size: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textSubtle,
                      size: 18,
                    ),
                  ],
                ),
                onTap: () => _pickDailyTime(dailyTimeRaw),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.summarize_outlined, color: AppColors.catBlue),
                title: const Text('Weekly Spending Digest'),
                subtitle: Text(
                  'Sunday 7:00 PM check-in for weekly spending & trends',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: weeklyOn,
                onChanged: (v) =>
                    _setToggle('notify_weekly_digest', v, resyncSchedule: true),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _SectionHeader('SMART FINANCIAL ALERTS'),
          _GroupContainer(
            children: [
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.pie_chart_outline_rounded, color: AppColors.accentBudgets),
                title: const Text('Budget Alerts (80% & 100%)'),
                subtitle: Text(
                  'Alert when monthly or category spending hits 80% or 100%',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: notifyBudgets,
                onChanged: (v) => _setToggle('notify_budgets', v),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.event_repeat_rounded, color: AppColors.accentScheduled),
                title: const Text('Scheduled Transaction Alerts'),
                subtitle: Text(
                  'Notify 24h before due date and when auto-recorded',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: notifyScheduled,
                onChanged: (v) => _setToggle('notify_scheduled', v),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.credit_card_rounded, color: AppColors.catAmber),
                title: const Text('Credit Card Due Reminders'),
                subtitle: Text(
                  'Remind 3 days before and on payment due day',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: notifyCcBills,
                onChanged: (v) => _setToggle('notify_cc_bills', v),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.handshake_outlined, color: AppColors.accentLending),
                title: const Text('Lending & Borrowing Dues'),
                subtitle: Text(
                  'Alert 1 day before, on due date, and daily while overdue',
                  style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                ),
                value: notifyLending,
                onChanged: (v) => _setToggle('notify_lending', v),
              ),
            ],
          ),
          const SizedBox(height: 20),

          _SectionHeader('ACTIVE ALERTS & UPCOMING DUES'),
          FutureBuilder<List<InAppAlertItem>>(
            future: _alertsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 20),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final alerts = snapshot.data ?? const [];
              if (alerts.isEmpty) {
                return Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.check_circle_outline_rounded,
                        color: AppColors.income,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'All caught up! No urgent budget warnings or upcoming bills in the next few days.',
                          style: AppTheme.bodyStyle(
                            size: 13.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }
              return _GroupContainer(
                children: [
                  for (var i = 0; i < alerts.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        alerts[i].severity == AlertSeverity.urgent
                            ? Icons.warning_amber_rounded
                            : alerts[i].severity == AlertSeverity.warning
                                ? Icons.notifications_active_outlined
                                : Icons.event_note_rounded,
                        color: alerts[i].severity == AlertSeverity.urgent
                            ? AppColors.expense
                            : alerts[i].severity == AlertSeverity.warning
                                ? AppColors.warning
                                : AppColors.catBlue,
                      ),
                      title: Text(
                        alerts[i].title,
                        style: AppTheme.titleStyle(size: 14.5, weight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        alerts[i].subtitle,
                        style: AppTheme.bodyStyle(
                          size: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceElevated,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          alerts[i].badge,
                          style: AppTheme.bodyStyle(
                            size: 11,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      onTap: () => context.push(alerts[i].route),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text,
        style: AppTheme.bodyStyle(
          size: 12,
          weight: FontWeight.w700,
          color: AppColors.textSecondary,
        ).copyWith(letterSpacing: 0.7),
      ),
    );
  }
}

class _GroupContainer extends StatelessWidget {
  const _GroupContainer({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(children: children),
    );
  }
}
