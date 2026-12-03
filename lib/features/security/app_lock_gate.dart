import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/security_service.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps the app UI and presents a dark lock overlay on cold launch / resume when App Lock is enabled.
class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate>
    with WidgetsBindingObserver {
  bool _unlocked = true;
  bool _initialized = false;
  bool _biometricBusy = false;
  String _enteredPin = '';
  String? _pinError;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final lockEnabled = ref.read(appLockEnabledProvider);
    final settings = ref.read(settingsMapProvider);
    final autoLock = settings['auto_lock_on_pause'] != 'false';
    if (!lockEnabled || _biometricBusy) return;

    if (state == AppLifecycleState.paused && autoLock) {
      setState(() {
        _unlocked = false;
        _enteredPin = '';
        _pinError = null;
      });
    } else if (state == AppLifecycleState.resumed && !_unlocked) {
      _tryBiometric();
    }
  }

  Future<void> _tryBiometric() async {
    if (_biometricBusy || !ref.read(biometricEnabledProvider)) return;
    _biometricBusy = true;
    try {
      final ok = await SecurityService.authenticateBiometric();
      if (ok && mounted) {
        setState(() {
          _unlocked = true;
          _enteredPin = '';
          _pinError = null;
        });
      }
    } finally {
      _biometricBusy = false;
    }
  }

  void _onDigit(String digit, String? pinHash) {
    if (_enteredPin.length >= 4) return;
    setState(() {
      _pinError = null;
      _enteredPin += digit;
    });

    if (_enteredPin.length == 4) {
      if (pinHash != null && SecurityService.verifyPin(_enteredPin, pinHash)) {
        setState(() {
          _unlocked = true;
          _enteredPin = '';
          _pinError = null;
        });
      } else {
        setState(() {
          _enteredPin = '';
          _pinError = 'Incorrect PIN. Try again.';
        });
      }
    }
  }

  void _onBackspace() {
    if (_enteredPin.isEmpty) return;
    setState(() {
      _enteredPin = _enteredPin.substring(0, _enteredPin.length - 1);
      _pinError = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final settingsAsync = ref.watch(settingsStreamProvider);
    final settings = settingsAsync.asData?.value ?? const {};
    final lockEnabled = settings['app_lock_enabled'] == 'true';
    final bioEnabled = settings['biometric_enabled'] == 'true';
    final pinHash = settings['pin_hash'];

    // On initial settings load, lock if enabled and has PIN hash configured.
    if (!_initialized && settingsAsync.hasValue) {
      _initialized = true;
      if (lockEnabled && (pinHash?.isNotEmpty == true || bioEnabled)) {
        _unlocked = false;
        if (bioEnabled) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _tryBiometric());
        }
      }
    }

    if (!lockEnabled || _unlocked) {
      return widget.child;
    }

    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            color: AppColors.scaffoldBg,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 64,
                      height: 64,
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: const Icon(
                        Icons.lock_outline_rounded,
                        size: 30,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text('Unlock Gist Money', style: AppTheme.titleStyle(size: 22)),
                    const SizedBox(height: 6),
                    Text(
                      'Enter your 4-digit PIN',
                      style: AppTheme.bodyStyle(
                        size: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(4, (idx) {
                        final filled = idx < _enteredPin.length;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: filled
                                ? AppColors.textPrimary
                                : AppColors.surfaceElevated,
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      height: 20,
                      child: _pinError != null
                          ? Text(
                              _pinError!,
                              style: AppTheme.bodyStyle(
                                size: 13,
                                color: AppColors.expense,
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    const SizedBox(height: 18),
                    _PinKeypad(
                      showBiometric: bioEnabled,
                      onDigit: (d) => _onDigit(d, pinHash),
                      onBackspace: _onBackspace,
                      onBiometric: _tryBiometric,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PinKeypad extends StatelessWidget {
  const _PinKeypad({
    required this.showBiometric,
    required this.onDigit,
    required this.onBackspace,
    required this.onBiometric,
  });

  final bool showBiometric;
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onBiometric;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['1', '2', '3'],
      ['4', '5', '6'],
      ['7', '8', '9'],
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: row
                  .map((d) => _PinKeyBtn(label: d, onTap: () => onDigit(d)))
                  .toList(growable: false),
            ),
          ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            showBiometric
                ? _PinIconBtn(
                    icon: Icons.fingerprint_rounded,
                    onTap: onBiometric,
                  )
                : const SizedBox(width: 72, height: 72),
            _PinKeyBtn(label: '0', onTap: () => onDigit('0')),
            _PinIconBtn(
              icon: Icons.backspace_outlined,
              onTap: onBackspace,
            ),
          ],
        ),
      ],
    );
  }
}

class _PinKeyBtn extends StatelessWidget {
  const _PinKeyBtn({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.cardBg,
      shape: const CircleBorder(side: BorderSide(color: AppColors.cardBorder)),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 72,
          child: Center(
            child: Text(label, style: AppTheme.amountStyle(size: 24)),
          ),
        ),
      ),
    );
  }
}

class _PinIconBtn extends StatelessWidget {
  const _PinIconBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 72,
          height: 72,
          child: Icon(icon, size: 26, color: AppColors.textPrimary),
        ),
      ),
    );
  }
}
