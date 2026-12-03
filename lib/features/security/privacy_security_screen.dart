import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/security_service.dart';
import 'package:material_ui/material_ui.dart';

class PrivacySecurityScreen extends ConsumerStatefulWidget {
  const PrivacySecurityScreen({super.key});

  @override
  ConsumerState<PrivacySecurityScreen> createState() =>
      _PrivacySecurityScreenState();
}

class _PrivacySecurityScreenState extends ConsumerState<PrivacySecurityScreen> {
  bool _biometricsSupported = false;

  @override
  void initState() {
    super.initState();
    _checkBiometrics();
  }

  Future<void> _checkBiometrics() async {
    final supported = await SecurityService.canUseBiometrics();
    if (mounted) {
      setState(() => _biometricsSupported = supported);
    }
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.read(appDatabaseProvider);
    final settings = ref.watch(settingsMapProvider);
    final lockEnabled = ref.watch(appLockEnabledProvider);
    final bioEnabled = ref.watch(biometricEnabledProvider);
    final showBalances = ref.watch(showBalancesProvider);
    final hasPin = (settings['pin_hash']?.isNotEmpty == true);
    final autoLock = settings['auto_lock_on_pause'] != 'false';

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Privacy & Security')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 40),
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: (lockEnabled
                            ? AppColors.income
                            : AppColors.textSecondary)
                        .withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    lockEnabled
                        ? Icons.verified_user_rounded
                        : Icons.shield_outlined,
                    color:
                        lockEnabled ? AppColors.income : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lockEnabled
                            ? 'App Lock Active'
                            : 'App Lock Off',
                        style: AppTheme.titleStyle(size: 16.5),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        lockEnabled
                            ? (bioEnabled
                                ? 'Protected with Biometrics & 4-digit PIN'
                                : 'Protected with 4-digit PIN')
                            : 'Enable PIN & biometric lock to protect financial records.',
                        style: AppTheme.bodyStyle(
                          size: 12.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Material(
            color: AppColors.cardBg,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AppColors.cardBorder),
            ),
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: const Icon(Icons.lock_outline_rounded),
                  title: const Text('Enable App Lock'),
                  subtitle: Text(
                    hasPin ? 'PIN configured' : 'Requires setting a 4-digit PIN',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  value: lockEnabled,
                  onChanged: (val) async {
                    if (val && !hasPin) {
                      final created = await _openSetPinSheet(context);
                      if (created) {
                        await db.setSetting('app_lock_enabled', 'true');
                      }
                    } else {
                      await db.setSetting(
                        'app_lock_enabled',
                        val ? 'true' : 'false',
                      );
                    }
                  },
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.pin_outlined),
                  title: Text(hasPin ? 'Change 4-digit PIN' : 'Set 4-digit PIN'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => _openSetPinSheet(context),
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  secondary: const Icon(Icons.fingerprint_rounded),
                  title: const Text('Biometric Unlock'),
                  subtitle: Text(
                    _biometricsSupported
                        ? 'Use Fingerprint or Face Unlock'
                        : 'No biometrics enrolled on this device',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  value: bioEnabled,
                  onChanged: !_biometricsSupported
                      ? null
                      : (val) async {
                          if (val) {
                            if (!hasPin) {
                              final created = await _openSetPinSheet(context);
                              if (!created) return;
                            }
                            final ok =
                                await SecurityService.authenticateBiometric();
                            if (!ok) return;
                            await db.setSetting('app_lock_enabled', 'true');
                            await db.setSetting('biometric_enabled', 'true');
                          } else {
                            await db.setSetting('biometric_enabled', 'false');
                          }
                        },
                ),
                const Divider(height: 1),
                SwitchListTile.adaptive(
                  secondary: const Icon(Icons.phonelink_lock_rounded),
                  title: const Text('Lock When Minimized'),
                  value: autoLock,
                  onChanged: lockEnabled
                      ? (v) => db.setSetting(
                            'auto_lock_on_pause',
                            v ? 'true' : 'false',
                          )
                      : null,
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Material(
            color: AppColors.cardBg,
            clipBehavior: Clip.antiAlias,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: AppColors.cardBorder),
            ),
            child: SwitchListTile.adaptive(
              secondary: const Icon(Icons.visibility_off_outlined),
              title: const Text('Hide Balances Across Accounts'),
              subtitle: Text(
                'Masks figures behind ***** until toggled on',
                style: AppTheme.bodyStyle(
                  size: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              value: !showBalances,
              onChanged: (hide) =>
                  db.setSetting('show_balances', hide ? 'false' : 'true'),
            ),
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surfaceSubtle,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: AppColors.textSecondary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All financial records and PIN hashes are stored locally on your device. Gist Money never runs third-party analytics or ad trackers.',
                    style: AppTheme.bodyStyle(
                      size: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<bool> _openSetPinSheet(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => const _SetPinSheet(),
    );

    if (saved == true && mounted) {
      setState(() {});
      messenger.showSnackBar(
        const SnackBar(content: Text('4-digit PIN saved.')),
      );
    }
    return saved == true;
  }
}

class _SetPinSheet extends ConsumerStatefulWidget {
  const _SetPinSheet();

  @override
  ConsumerState<_SetPinSheet> createState() => _SetPinSheetState();
}

class _SetPinSheetState extends ConsumerState<_SetPinSheet> {
  final _pin1Ctrl = TextEditingController();
  final _pin2Ctrl = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _pin1Ctrl.dispose();
    _pin2Ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Set 4-Digit PIN', style: AppTheme.titleStyle(size: 19)),
            const SizedBox(height: 12),
            TextField(
              controller: _pin1Ctrl,
              maxLength: 4,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'New PIN (4 digits)',
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _pin2Ctrl,
              maxLength: 4,
              obscureText: true,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Confirm PIN',
                counterText: '',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: AppTheme.bodyStyle(size: 13, color: AppColors.expense),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: const Text('Save PIN'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final p1 = _pin1Ctrl.text.trim();
    final p2 = _pin2Ctrl.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(p1)) {
      setState(() => _error = 'PIN must be exactly 4 digits.');
      return;
    }
    if (p1 != p2) {
      setState(() => _error = 'PINs do not match.');
      return;
    }
    setState(() => _saving = true);
    final hash = SecurityService.hashPin(p1);
    await ref.read(appDatabaseProvider).setSetting('pin_hash', hash);
    if (mounted) Navigator.pop(context, true);
  }
}
