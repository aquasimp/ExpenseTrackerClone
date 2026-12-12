import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/cloud_sync_service.dart';
import 'package:gist_money/data/services/drive_backup_service.dart';
import 'package:gist_money/data/services/notification_service.dart';
import 'package:gist_money/shared/widgets/export_sheet.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _currencies = [
    ('₹', 'Indian Rupee (₹)'),
    ('\$', 'US Dollar (\$)'),
    ('€', 'Euro (€)'),
    ('£', 'British Pound (£)'),
    ('¥', 'Japanese Yen (¥)'),
    ('د.إ', 'UAE Dirham (د.إ)'),
  ];

  static const _dateFormats = [
    ('dd MMM yyyy', '03 Dec 2026'),
    ('dd/MM/yyyy', '03/12/2026'),
    ('MM/dd/yyyy', '12/03/2026'),
    ('yyyy-MM-dd', '2026-12-03'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(appDatabaseProvider);
    final settings = ref.watch(settingsMapProvider);
    final accounts = ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);
    final defaultAccountId = ref.watch(defaultAccountIdProvider);
    final firstDow = ref.watch(firstDayOfWeekProvider);
    final firstDom = ref.watch(firstDayOfMonthProvider);
    final dateFmt = ref.watch(dateFormatPatternProvider);
    final use24h = ref.watch(use24HourTimeProvider);

    final notifyBudgets = settings['notify_budgets'] != 'false';
    final notifyScheduled = settings['notify_scheduled'] != 'false';
    final notifyCcBills = settings['notify_cc_bills'] != 'false';
    final notifyLending = settings['notify_lending'] != 'false';
    final firebaseUid = settings['firebase_uid'];
    final userEmail = settings['user_email'];
    final isSignedIn = firebaseUid != null && firebaseUid.isNotEmpty;
    final lastSyncedMs = int.tryParse(settings['last_synced_at'] ?? '');
    final pendingChanges = settings['pending_changes'] == 'true';

    final defaultAccountName = accounts
            .where((a) => a.id == defaultAccountId)
            .firstOrNull
            ?.name ??
        'Cash';

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 48),
        children: [
          _SectionLabel('ACCOUNT & CLOUD SYNC'),
          _SettingsGroupCard(
            children: [
              if (!isSignedIn) ...[
                ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('Guest Mode (Local Only)'),
                  subtitle: Text(
                    'Sign in with Google to sync automatically across devices.',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.login_rounded, color: AppColors.income),
                  title: const Text('Sign in with Google'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _signInGoogle(context, ref),
                ),
              ] else ...[
                ListTile(
                  leading: const Icon(
                    Icons.cloud_done_outlined,
                    color: AppColors.income,
                  ),
                  title: Text(userEmail ?? 'Google Account'),
                  subtitle: Text(
                    pendingChanges
                        ? 'Changes waiting to sync'
                        : lastSyncedMs != null
                            ? 'Last synced ${DateFormatter.formatLastSynced(lastSyncedMs)}'
                            : 'Ready to sync',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.sync_rounded),
                  title: const Text('Backup now'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _backupNow(context, ref),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: AppColors.warning,
                  ),
                  title: const Text('Sign out'),
                  subtitle: Text(
                    'Wipes local device copy after ensuring backup completes.',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  onTap: () => _signOut(context, ref),
                ),
              ],
            ],
          ),
          const SizedBox(height: 20),
          _SectionLabel('GENERAL'),
          _SettingsGroupCard(
            children: [
              _SettingsRow(
                icon: Icons.currency_rupee_rounded,
                title: 'Currency Symbol',
                trailing: symbol,
                onTap: () => _pickOption<String>(
                  context,
                  title: 'Select Currency Symbol',
                  current: symbol,
                  options: _currencies,
                  onSelected: (val) => db.setSetting('currency_symbol', val),
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.account_balance_wallet_outlined,
                title: 'Default Account',
                trailing: defaultAccountName,
                onTap: accounts.isEmpty
                    ? null
                    : () => _pickOption<String>(
                          context,
                          title: 'Default Account',
                          current: defaultAccountId,
                          options: [
                            for (final a in accounts) (a.id, a.name),
                          ],
                          onSelected: (val) =>
                              db.setSetting('default_account_id', val),
                        ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.view_week_outlined,
                title: 'First Day of Week',
                trailing: switch (firstDow) {
                  7 => 'Sunday',
                  6 => 'Saturday',
                  _ => 'Monday',
                },
                onTap: () => _pickOption<int>(
                  context,
                  title: 'First Day of Week',
                  current: firstDow,
                  options: const [
                    (1, 'Monday'),
                    (7, 'Sunday'),
                    (6, 'Saturday'),
                  ],
                  onSelected: (val) =>
                      db.setSetting('first_day_of_week', val.toString()),
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.calendar_month_outlined,
                title: 'Reporting month starts',
                trailing: 'Day $firstDom',
                onTap: () => _pickOption<int>(
                  context,
                  title: 'Reporting month starts',
                  current: firstDom,
                  options: [
                    for (final d in [1, 5, 10, 15, 20, 25, 28])
                      (d, 'Day $d'),
                  ],
                  onSelected: (val) =>
                      db.setSetting('first_day_of_month', val.toString()),
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.date_range_outlined,
                title: 'Date Format',
                trailing: _dateFormats
                        .where((d) => d.$1 == dateFmt)
                        .firstOrNull
                        ?.$2 ??
                    dateFmt,
                onTap: () => _pickOption<String>(
                  context,
                  title: 'Date Format',
                  current: dateFmt,
                  options: _dateFormats,
                  onSelected: (val) => db.setSetting('date_format', val),
                ),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.access_time_rounded),
                title: const Text('Use 24-hour Time'),
                subtitle: Text(
                  use24h ? '14:25' : '02:25 PM',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                value: use24h,
                onChanged: (v) =>
                    db.setSetting('use_24h_time', v ? 'true' : 'false'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionLabel('NOTIFICATIONS & REMINDERS'),
          _SettingsGroupCard(
            children: [
              _SettingsRow(
                icon: Icons.notifications_none_rounded,
                title: 'Personalised Alerts Center',
                trailing: 'Open',
                onTap: () => context.push('/notifications'),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.alarm_rounded),
                title: const Text('Daily Expense Reminder'),
                subtitle: Text(
                  settings['notify_daily_reminder'] == 'true'
                      ? 'Active at ${settings['notify_daily_time'] ?? '20:30'}'
                      : 'Off',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                value: settings['notify_daily_reminder'] == 'true',
                onChanged: (v) async {
                  if (v) {
                    await NotificationService.instance
                        .ensurePermissionForToggle(true);
                  }
                  await db.setSetting(
                    'notify_daily_reminder',
                    v ? 'true' : 'false',
                  );
                  await db.setSetting('alerts_configured', 'true');
                  await NotificationService.instance
                      .syncDailyAndWeeklyReminders(db);
                },
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.pie_chart_outline_rounded),
                title: const Text('Budget Alerts (80% & 100%)'),
                value: notifyBudgets,
                onChanged: (v) async {
                  await NotificationService.instance.ensurePermissionForToggle(v);
                  await db.setSetting('notify_budgets', v ? 'true' : 'false');
                  await db.setSetting('alerts_configured', 'true');
                },
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.event_repeat_rounded),
                title: const Text('Scheduled Transactions'),
                value: notifyScheduled,
                onChanged: (v) async {
                  await NotificationService.instance.ensurePermissionForToggle(v);
                  await db.setSetting('notify_scheduled', v ? 'true' : 'false');
                  await db.setSetting('alerts_configured', 'true');
                },
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.credit_card_rounded),
                title: const Text('Credit Card Due Reminders'),
                subtitle: Text(
                  'Alerts 3 days before and on bill due date',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                value: notifyCcBills,
                onChanged: (v) async {
                  await NotificationService.instance.ensurePermissionForToggle(v);
                  await db.setSetting('notify_cc_bills', v ? 'true' : 'false');
                  await db.setSetting('alerts_configured', 'true');
                },
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                secondary: const Icon(Icons.handshake_outlined),
                title: const Text('Lending Due & Overdue Alerts'),
                value: notifyLending,
                onChanged: (v) async {
                  await NotificationService.instance.ensurePermissionForToggle(v);
                  await db.setSetting('notify_lending', v ? 'true' : 'false');
                  await db.setSetting('alerts_configured', 'true');
                },
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.notifications_active_outlined,
                title: 'Allow System Notifications',
                trailing: 'Check',
                onTap: () async {
                  final ok =
                      await NotificationService.instance.requestPermission();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          ok
                              ? 'Notifications permission enabled.'
                              : 'Enable notifications in Android App Settings.',
                        ),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionLabel('DATA & PORTABILITY'),
          _SettingsGroupCard(
            children: [
              _SettingsRow(
                icon: Icons.shield_outlined,
                title: 'Privacy & App Lock',
                trailing: settings['app_lock_enabled'] == 'true' ? 'On' : 'Off',
                onTap: () => context.push('/privacy-security'),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.file_upload_outlined,
                title: 'Import Transactions (CSV)',
                onTap: () => context.push('/import'),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.file_download_outlined,
                title: 'Export All Transactions (CSV / XLSX / PDF)',
                onTap: () => ExportSheet.show(
                  context: context,
                  ref: ref,
                  title: 'All Transactions',
                  txns: txns,
                ),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.add_to_drive_rounded,
                title: 'Backup to Google Drive',
                trailing: settings['last_drive_backup_at'] != null
                    ? DateFormatter.formatLastSynced(
                        int.tryParse(settings['last_drive_backup_at']!) ?? 0,
                      )
                    : null,
                onTap: () => _backupToDrive(context, ref),
              ),
              const Divider(height: 1),
              _SettingsRow(
                icon: Icons.cloud_download_outlined,
                title: 'Restore from Google Drive',
                onTap: () => _restoreFromDrive(context, ref),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _SectionLabel('DANGER ZONE'),
          _SettingsGroupCard(
            children: [
              ListTile(
                leading: const Icon(
                  Icons.delete_forever_rounded,
                  color: AppColors.expense,
                ),
                title: Text(
                  'Delete All Data',
                  style: AppTheme.bodyStyle(
                    size: 15,
                    weight: FontWeight.w600,
                    color: AppColors.expense,
                  ),
                ),
                subtitle: Text(
                  'Wipes all local transactions, accounts, budgets, and resets to default.',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                onTap: () => _confirmResetAll(context, ref),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _pickOption<T>(
    BuildContext context, {
    required String title,
    required T current,
    required List<(T value, String label)> options,
    required Future<void> Function(T value) onSelected,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(title, style: AppTheme.titleStyle(size: 18)),
                ),
              ),
              for (final opt in options)
                ListTile(
                  title: Text(opt.$2),
                  trailing: opt.$1 == current
                      ? const Icon(Icons.check_rounded, color: AppColors.income)
                      : null,
                  onTap: () async {
                    await onSelected(opt.$1);
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmResetAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete all local data?'),
        content: const Text(
          'All transactions, custom categories, accounts, budgets, schedules, and lending entries will be permanently deleted on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            child: const Text('Delete Everything'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(appDatabaseProvider).resetAllData();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All local data has been reset.')),
      );
      context.go('/home');
    }
  }

  Future<void> _signInGoogle(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CloudSyncService.instance.signInWithGoogle(
        ref.read(appDatabaseProvider),
      );
      messenger.showSnackBar(
        const SnackBar(content: Text('Signed in and synced cleanly.')),
      );
    } on SignInCancelledException {
      // User dismissed Google account picker
    } on FirebaseNotConfiguredException catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Firebase Setup Needed'),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sign-in failed: $e')));
    }
  }

  Future<void> _backupNow(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CloudSyncService.instance.syncNow(ref.read(appDatabaseProvider));
      messenger.showSnackBar(
        const SnackBar(content: Text('Cloud backup completed.')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sync failed: $e')));
    }
  }

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sign out?'),
        content: const Text(
          'Pending changes will be synced first. Once verified, local data on this device will reset to a fresh Guest profile.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign out'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await CloudSyncService.instance.signOut(ref.read(appDatabaseProvider));
      if (context.mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Signed out and returned to Guest mode.')),
        );
        context.go('/home');
      }
    } on SyncBlockedSignOutException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Sign out error: $e')));
    }
  }

  Future<void> _backupToDrive(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Backing up snapshot to Google Drive (appDataFolder)...'),
        duration: Duration(seconds: 1),
      ),
    );
    try {
      final meta = await DriveBackupService.instance.backupToDrive(
        ref.read(appDatabaseProvider),
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${meta.name} to Google Drive (${meta.sizeBytes ?? 0} bytes).',
          ),
        ),
      );
    } on SignInCancelledException {
      // User dismissed Google account picker
    } on FirebaseNotConfiguredException catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Google Setup Needed'),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Google Drive backup failed: $e')),
      );
    }
  }

  Future<void> _restoreFromDrive(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final latest = await DriveBackupService.instance.findLatestDriveBackup();
      if (latest == null) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('No Xencia backup found in Google Drive appDataFolder.'),
          ),
        );
        return;
      }
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Restore from Google Drive?'),
          content: Text(
            'Found ${latest.name}'
            '${latest.modifiedTimeIso != null ? ' (updated ${latest.modifiedTimeIso})' : ''}. '
            'Restoring merges records using last-write-wins without deleting newer local edits.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restore'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      final applied = await DriveBackupService.instance.restoreLatestFromDrive(
        ref.read(appDatabaseProvider),
        latest.fileId,
      );
      messenger.showSnackBar(
        SnackBar(
          content: Text('Restored $applied record updates from Google Drive.'),
        ),
      );
    } on SignInCancelledException {
      // User dismissed Google account picker
    } on FirebaseNotConfiguredException catch (e) {
      if (!context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Google Setup Needed'),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      messenger.showSnackBar(
        SnackBar(content: Text('Google Drive restore failed: $e')),
      );
    }
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text,
        style: AppTheme.bodyStyle(
          size: 11,
          weight: FontWeight.w600,
          color: AppColors.textSecondary,
        ).copyWith(letterSpacing: 1.0),
      ),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Column(children: children),
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.title,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (trailing != null)
            Text(
              trailing!,
              style: AppTheme.bodyStyle(
                size: 13.5,
                color: AppColors.textSecondary,
              ),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSubtle),
        ],
      ),
      onTap: onTap,
    );
  }
}
