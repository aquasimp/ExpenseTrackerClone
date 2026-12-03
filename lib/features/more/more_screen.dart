import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profileName = ref.watch(profileNameProvider);
    final settings = ref.watch(settingsMapProvider);
    final lastSyncedRaw = settings['last_synced_at'];
    final pendingChanges = settings['pending_changes'] == 'true';
    final lastSyncedMs =
        lastSyncedRaw != null ? int.tryParse(lastSyncedRaw) : null;

    final isSyncedUpToDate = lastSyncedMs != null && !pendingChanges;
    final topPad = MediaQuery.viewPaddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 118),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Profile + Backup Card matching SS2
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
                    child: Row(
                      children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: const BoxDecoration(
                            color: Color(0xFF3E4556),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.person_rounded,
                            color: Color(0xFFE7EAF0),
                            size: 34,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      profileName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTheme.titleStyle(
                                        size: 20,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  InkWell(
                                    onTap: () => _renameProfile(
                                      context,
                                      ref,
                                      profileName,
                                    ),
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: const BoxDecoration(
                                        color: AppColors.surfaceElevated,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.edit_outlined,
                                        size: 14,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              GestureDetector(
                                onTap: () => _handleSignInTap(context),
                                child: Text(
                                  'Sign in',
                                  style: AppTheme.bodyStyle(
                                    size: 15,
                                    weight: FontWeight.w500,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        InkWell(
                          onTap: () => context.push('/privacy-security'),
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: const BoxDecoration(
                              color: AppColors.surfaceElevated,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.shield_rounded,
                              color: AppColors.textPrimary,
                              size: 20,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.cardBorder),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                    child: Row(
                      children: [
                        Icon(
                          isSyncedUpToDate
                              ? Icons.check_circle_outline_rounded
                              : Icons.warning_amber_rounded,
                          color: isSyncedUpToDate
                              ? AppColors.income
                              : AppColors.textPrimary,
                          size: 22,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            isSyncedUpToDate
                                ? 'All changes backed up · last synced ${DateFormatter.formatLastSynced(lastSyncedMs)}'
                                : "Your data hasn't been backed up in a while.",
                            style: AppTheme.bodyStyle(
                              size: 13.5,
                              color: AppColors.textSecondary,
                              height: 1.35,
                            ),
                          ),
                        ),
                        if (!isSyncedUpToDate) ...[
                          const SizedBox(width: 10),
                          InkWell(
                            onTap: () => _handleBackupTap(context),
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 4,
                              ),
                              child: Text(
                                'Backup now',
                                style: AppTheme.titleStyle(
                                  size: 15,
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // 2-column × 3-row feature grid matching SS2 (with Lending & Borrowing replacing Go Premium)
            Row(
              children: [
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.format_list_bulleted_rounded,
                    iconColor: AppColors.accentTransactions,
                    label: 'Transactions',
                    onTap: () => context.push('/transactions'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.event_repeat_rounded,
                    iconColor: AppColors.accentScheduled,
                    label: 'Scheduled Txns',
                    onTap: () => context.push('/scheduled'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.account_balance_wallet_rounded,
                    iconColor: AppColors.accentBudgets,
                    label: 'Budgets',
                    onTap: () => context.push('/budgets'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.category_outlined,
                    iconColor: AppColors.accentCategories,
                    label: 'Categories',
                    onTap: () => context.push('/categories'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.tag_rounded,
                    iconColor: AppColors.accentTags,
                    label: 'Tags',
                    onTap: () => context.push('/tags'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _FeaturePillTile(
                    icon: Icons.handshake_outlined,
                    iconColor: AppColors.accentLending,
                    label: 'Lending & Borrowing',
                    onTap: () => context.push('/lending'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            Text(
              'Views',
              style: AppTheme.titleStyle(size: 16.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _ViewSquareTile(
                    icon: Icons.view_agenda_outlined,
                    label: 'Day',
                    onTap: () => context.push('/views/day'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ViewSquareTile(
                    icon: Icons.calendar_month_outlined,
                    label: 'Calendar',
                    onTap: () => context.push('/views/calendar'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ViewSquareTile(
                    icon: Icons.tune_rounded,
                    label: 'Custom',
                    onTap: () => context.push('/views/custom'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 22),
            Text(
              'More options',
              style: AppTheme.titleStyle(size: 16.5, weight: FontWeight.w600),
            ),
            const SizedBox(height: 12),

            // More options list card matching SS1
            Container(
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  _MoreOptionRow(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: () => context.push('/settings'),
                  ),
                  _rowDivider(),
                  _MoreOptionRow(
                    icon: Icons.campaign_outlined,
                    label: 'Invite a friend',
                    onTap: _inviteFriend,
                  ),
                  _rowDivider(),
                  _MoreOptionRow(
                    icon: Icons.star_outline_rounded,
                    label: 'Rate app',
                    onTap: () => _rateApp(context),
                  ),
                  _rowDivider(),
                  _MoreOptionRow(
                    icon: Icons.chat_outlined,
                    label: 'Query/feedback',
                    onTap: () => _sendFeedback(context),
                  ),
                  _rowDivider(),
                  _MoreOptionRow(
                    icon: Icons.help_outline_rounded,
                    label: 'FAQs',
                    onTap: () => context.push('/faqs'),
                  ),
                  _rowDivider(),
                  _MoreOptionRow(
                    icon: Icons.info_outline_rounded,
                    label: 'About app',
                    onTap: () => context.push('/about'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rowDivider() =>
      const Divider(height: 1, indent: 16, endIndent: 16, color: AppColors.cardBorder);

  Future<void> _renameProfile(
    BuildContext context,
    WidgetRef ref,
    String current,
  ) async {
    final ctrl = TextEditingController(text: current);
    final updated = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Your name', style: AppTheme.titleStyle(size: 18)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(hintText: 'Enter your name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryButtonBg,
              foregroundColor: AppColors.primaryButtonFg,
            ),
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (updated != null && updated.isNotEmpty) {
      await ref.read(appDatabaseProvider).setSetting('profile_name', updated);
    }
  }

  void _handleSignInTap(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Local Guest mode is active. Google Sign-In & cloud sync are enabled in Release 3.',
        ),
      ),
    );
  }

  void _handleBackupTap(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Your data is stored locally on device. Sign in (Release 3) for automatic Firestore backup, or export CSV from Transactions/Analysis.',
        ),
      ),
    );
  }

  Future<void> _inviteFriend() async {
    await SharePlus.instance.share(
      ShareParams(
        text:
            'Track your daily expenses, budgets, and accounts effortlessly with Gist Money!',
      ),
    );
  }

  Future<void> _rateApp(BuildContext context) async {
    final marketUri = Uri.parse('market://details?id=com.gistmoney.gist_money');
    final webUri = Uri.parse(
      'https://play.google.com/store/apps/details?id=com.gistmoney.gist_money',
    );
    if (await canLaunchUrl(marketUri)) {
      await launchUrl(marketUri, mode: LaunchMode.externalApplication);
    } else if (await canLaunchUrl(webUri)) {
      await launchUrl(webUri, mode: LaunchMode.externalApplication);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Play Store listing opens once published.')),
      );
    }
  }

  Future<void> _sendFeedback(BuildContext context) async {
    final mailUri = Uri(
      scheme: 'mailto',
      path: 'support@gistmoney.app',
      queryParameters: {'subject': 'Gist Money Feedback'},
    );
    if (await canLaunchUrl(mailUri)) {
      await launchUrl(mailUri);
    } else {
      await Clipboard.setData(
        const ClipboardData(text: 'support@gistmoney.app'),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Copied support email: support@gistmoney.app'),
          ),
        );
      }
    }
  }
}

class _FeaturePillTile extends StatelessWidget {
  const _FeaturePillTile({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      shape: const StadiumBorder(
        side: BorderSide(color: AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: SizedBox(
          height: 58,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(icon, color: iconColor, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.titleStyle(
                      size: 13.5,
                      weight: FontWeight.w500,
                      height: 1.15,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewSquareTile extends StatelessWidget {
  const _ViewSquareTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: AppColors.textPrimary, size: 22),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.titleStyle(size: 14.5, weight: FontWeight.w500),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreOptionRow extends StatelessWidget {
  const _MoreOptionRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        child: Row(
          children: [
            Icon(icon, color: AppColors.textSecondary, size: 22),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                label,
                style: AppTheme.titleStyle(size: 16, weight: FontWeight.w500),
              ),
            ),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
