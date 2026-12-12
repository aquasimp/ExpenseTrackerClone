import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/features/accounts/account_detail_screen.dart';
import 'package:gist_money/features/accounts/accounts_screen.dart';
import 'package:gist_money/features/analysis/analysis_screen.dart';
import 'package:gist_money/features/budgets/budgets_screen.dart';
import 'package:gist_money/features/categories/categories_screen.dart';
import 'package:gist_money/features/home/home_screen.dart';
import 'package:gist_money/features/import_export/import_transactions_screen.dart';
import 'package:gist_money/features/lending/lending_screen.dart';
import 'package:gist_money/features/more/about_screen.dart';
import 'package:gist_money/features/more/more_screen.dart';
import 'package:gist_money/features/notifications/notifications_screen.dart';
import 'package:gist_money/features/scheduled/scheduled_txns_screen.dart';
import 'package:gist_money/features/security/privacy_security_screen.dart';
import 'package:gist_money/features/settings/settings_screen.dart';
import 'package:gist_money/features/tags/tags_screen.dart';
import 'package:gist_money/features/transactions/add_edit_transaction_screen.dart';
import 'package:gist_money/features/transactions/transactions_screen.dart';
import 'package:gist_money/features/views/views_screens.dart';
import 'package:gist_money/shared/widgets/app_bottom_nav.dart';
import 'package:go_router/go_router.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/home',
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _MainShellScaffold(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/analysis',
                builder: (context, state) => const AnalysisScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/accounts',
                builder: (context, state) => const AccountsScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(path: '/more', builder: (context, state) => const MoreScreen()),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/add-transaction',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final initialType = state.uri.queryParameters['type'];
          return AddEditTransactionScreen(initialType: initialType);
        },
      ),
      GoRoute(
        path: '/edit-transaction/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final id = state.pathParameters['id']!;
          return AddEditTransactionScreen(transactionId: id);
        },
      ),
      GoRoute(
        path: '/transactions',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final focusSearch = state.uri.queryParameters['focus'] == '1';
          return TransactionsScreen(focusSearch: focusSearch);
        },
      ),
      GoRoute(
        path: '/account/:id',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) =>
            AccountDetailScreen(accountId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/categories',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CategoriesScreen(),
      ),
      GoRoute(
        path: '/tags',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const TagsScreen(),
      ),
      GoRoute(
        path: '/import',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ImportTransactionsScreen(),
      ),
      GoRoute(
        path: '/notifications',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const NotificationsScreen(),
      ),
      GoRoute(
        path: '/about',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AboutScreen(),
      ),
      GoRoute(
        path: '/scheduled',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const ScheduledTxnsScreen(),
      ),
      GoRoute(
        path: '/budgets',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const BudgetsScreen(),
      ),
      GoRoute(
        path: '/lending',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const LendingScreen(),
      ),
      GoRoute(
        path: '/views/day',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const DayViewScreen(),
      ),
      GoRoute(
        path: '/views/calendar',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CalendarViewScreen(),
      ),
      GoRoute(
        path: '/views/custom',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CustomViewScreen(),
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SettingsScreen(),
      ),
      GoRoute(
        path: '/privacy-security',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PrivacySecurityScreen(),
      ),
    ],
  );
});

class _MainShellScaffold extends StatefulWidget {
  const _MainShellScaffold({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  State<_MainShellScaffold> createState() => _MainShellScaffoldState();
}

class _MainShellScaffoldState extends State<_MainShellScaffold>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );
  late final _ease = _entrance.drive(CurveTween(curve: Curves.easeOutCubic));
  late int _tab = widget.navigationShell.currentIndex;

  @override
  void didUpdateWidget(_MainShellScaffold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_tab != widget.navigationShell.currentIndex) {
      _tab = widget.navigationShell.currentIndex;
      if (!MediaQuery.disableAnimationsOf(context)) _entrance.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final navigationShell = widget.navigationShell;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: FadeTransition(
              opacity: _ease.drive(Tween(begin: 0.55, end: 1.0)),
              child: SlideTransition(
                position: _ease.drive(
                  Tween(begin: const Offset(0, .025), end: Offset.zero),
                ),
                child: navigationShell,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomNav(
              currentIndex: navigationShell.currentIndex,
              onSelectTab: (idx) {
                navigationShell.goBranch(
                  idx,
                  initialLocation: idx == navigationShell.currentIndex,
                );
              },
              onTapAdd: () => context.push('/add-transaction'),
            ),
          ),
        ],
      ),
    );
  }
}
