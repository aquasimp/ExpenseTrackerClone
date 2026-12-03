import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/router/app_router.dart';

class GistMoneyApp extends ConsumerWidget {
  const GistMoneyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'Gist Money',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: AppTheme.darkTheme(),
      theme: AppTheme.darkTheme(),
      routerConfig: router,
    );
  }
}
