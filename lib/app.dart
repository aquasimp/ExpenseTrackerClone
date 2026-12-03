import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/data/services/notification_service.dart';
import 'package:gist_money/features/security/app_lock_gate.dart';
import 'package:gist_money/router/app_router.dart';
import 'package:material_ui/material_ui.dart';

class GistMoneyApp extends ConsumerStatefulWidget {
  const GistMoneyApp({super.key});

  @override
  ConsumerState<GistMoneyApp> createState() => _GistMoneyAppState();
}

class _GistMoneyAppState extends ConsumerState<GistMoneyApp> {
  @override
  void initState() {
    super.initState();
    unawaited(_initBackgroundAutomation());
  }

  Future<void> _initBackgroundAutomation() async {
    try {
      await NotificationService.instance.init();
      await AutomationService.registerBackgroundSchedule();
      final db = ref.read(appDatabaseProvider);
      await AutomationService.runAllChecks(db);
    } catch (_) {
      // Non-fatal in headless test environments
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Gist Money',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme(),
      theme: AppTheme.darkTheme(),
      routerConfig: router,
      builder: (context, child) {
        return AppLockGate(child: child ?? const SizedBox.shrink());
      },
    );
  }
}
