import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/home_dashboard_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/features/analysis/analysis_screen.dart';
import 'package:gist_money/features/home/home_screen.dart';
import 'package:gist_money/features/import_export/import_transactions_screen.dart';
import 'package:gist_money/features/more/more_screen.dart';
import 'package:gist_money/features/notifications/notifications_screen.dart';
import 'package:gist_money/features/transactions/add_edit_transaction_screen.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _unmountAndClose(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pump(const Duration(milliseconds: 50));
  await tester.runAsync(db.close);
}

void main() {
  setUpAll(() async {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
    await initializeDateFormatting('en_IN');
  });

  group('Analytics Stats, Payment Modes & Home Layout Helpers', () {
    test('computePeriodStatsAndPaymentModes calculates ongoing daily & per-txn averages and payment modes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      try {
        await db.upsertTransaction(
          type: 'expense',
          amountPaise: 50000, // ₹500
          dateTimeMs: DateTime(2026, 12, 3, 12, 0).millisecondsSinceEpoch,
          accountId: SeedIds.cashAccountId,
          categoryId: SeedIds.catFood,
          note: 'Lunch',
        );
        await db.upsertTransaction(
          type: 'income',
          amountPaise: 100000, // ₹1000
          dateTimeMs: DateTime(2026, 12, 2, 10, 0).millisecondsSinceEpoch,
          accountId: SeedIds.cashAccountId,
          categoryId: SeedIds.catSalary,
          note: 'Freelance',
        );

        final txns = await db.getActiveTransactions();
        final accounts = await db.getActiveAccounts();
        final accMap = {for (final a in accounts) a.id: a};

        // Ongoing week 30 Nov - 06 Dec at 03 Dec -> 4 elapsed days
        final weekStats = computePeriodStatsAndPaymentModes(
          periodTxns: txns,
          accountMap: accMap,
          start: DateTime(2026, 11, 30),
          end: DateTime(2026, 12, 7),
          nowOverride: DateTime(2026, 12, 3, 18, 0),
        );
        expect(weekStats.effectiveDays, 4);
        expect(weekStats.avgSpendingPerDayPaise, 12500); // ₹125/day
        expect(weekStats.avgSpendingPerTxnPaise, 50000); // ₹500/txn
        expect(weekStats.avgIncomePerDayPaise, 25000);
        expect(weekStats.avgIncomePerTxnPaise, 100000);
        expect(weekStats.spendingByAccount.single.totalPaise, 50000);
        expect(weekStats.incomeByAccount.single.totalPaise, 100000);
        expect(weekStats.transfersByAccount, isEmpty);

        // Ongoing December 2026 at 03 Dec -> 3 elapsed days
        final monthStats = computePeriodStatsAndPaymentModes(
          periodTxns: txns,
          accountMap: accMap,
          start: DateTime(2026, 12, 1),
          end: DateTime(2027, 1, 1),
          nowOverride: DateTime(2026, 12, 3, 18, 0),
        );
        expect(monthStats.effectiveDays, 3);
        expect(monthStats.avgSpendingPerDayPaise, 16667); // ~₹166.67/day
      } finally {
        await db.close();
      }
    });

    test('Home layout config round-trips order and visibility cleanly', () {
      final custom = [
        const HomeSectionConfig(id: HomeSectionId.discover, visible: true),
        const HomeSectionConfig(id: HomeSectionId.cashFlow, visible: false),
      ];
      final decoded = decodeHomeLayout(encodeHomeLayout(custom));
      expect(decoded.first.id, HomeSectionId.discover);
      expect(decoded[1].id, HomeSectionId.cashFlow);
      expect(decoded[1].visible, isFalse);
      expect(decoded.length, kDefaultHomeLayout.length);
    });

    test('AutomationService.computeActiveAlerts surfaces budget warnings, overdue lending & due CC bills', () async {
      final db = AppDatabase(NativeDatabase.memory());
      try {
        final now = DateTime(2026, 12, 3, 15, 0);
        final monthKey = '2026-12';
        await db.upsertBudget(
          monthKey: monthKey,
          categoryId: null,
          limitPaise: 100000,
        );
        await db.upsertTransaction(
          type: 'expense',
          amountPaise: 85000,
          dateTimeMs: now.millisecondsSinceEpoch,
          accountId: SeedIds.cashAccountId,
          categoryId: SeedIds.catFood,
        );
        await db.upsertLending(
          personName: 'Amit',
          direction: 'lent',
          amountPaise: 50000,
          dateMs: DateTime(2026, 11, 20).millisecondsSinceEpoch,
          dueDateMs: DateTime(2026, 12, 1).millisecondsSinceEpoch,
          reminderEnabled: true,
        );
        await db.upsertAccount(
          name: 'HDFC Card',
          type: 'credit_card',
          openingBalancePaise: -200000,
          colorHex: AppColors.catAmber.toARGB32(),
          creditLimitPaise: 500000,
          statementDay: 20,
          paymentDueDay: 5,
          billReminderEnabled: true,
        );

        final alerts = await AutomationService.computeActiveAlerts(
          db,
          nowOverride: now,
        );
        expect(alerts.any((a) => a.badge == '80% Alert'), isTrue);
        expect(alerts.any((a) => a.badge == 'Overdue'), isTrue);
        expect(alerts.any((a) => a.badge == 'Due Soon'), isTrue);
      } finally {
        await db.close();
      }
    });
  });

  group('UI Parity & Glitch Regression Widget Tests', () {
    testWidgets('Editing an unavailable transaction shows a message instead of a spinner', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.getActiveTransactions();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: const MaterialApp(
            home: AddEditTransactionScreen(transactionId: 'missing-id'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This transaction is no longer available.'), findsOneWidget);
      expect(find.byTooltip('Save transaction'), findsNothing);
      await _unmountAndClose(tester, db);
    });

    testWidgets('ImportTransactionsScreen hero banner renders at 360dp without overlap or overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final db = AppDatabase(NativeDatabase.memory());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppTheme.darkTheme(),
            home: const ImportTransactionsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Import transactions to'), findsOneWidget);
      expect(find.text('Xencia'), findsOneWidget);

      final bannerPaintBox = tester.getRect(
        find.descendant(
          of: find.byType(ImportHeroBanner),
          matching: find.byType(CustomPaint),
        ).first,
      );
      final titleBox = tester.getRect(find.text('Xencia'));
      expect(bannerPaintBox.right <= titleBox.left, isTrue);
      expect(tester.takeException(), isNull);

      await _unmountAndClose(tester, db);
    });

    testWidgets('MoreScreen removes unnecessary rows and keeps Settings, Notifications & About app', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppTheme.darkTheme(),
            home: const MoreScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Notifications & alerts'), findsOneWidget);
      expect(find.text('About app'), findsOneWidget);

      expect(find.text('Invite a friend'), findsNothing);
      expect(find.text('Rate app'), findsNothing);
      expect(find.text('Query/feedback'), findsNothing);
      expect(find.text('FAQs'), findsNothing);

      await _unmountAndClose(tester, db);
    });

    testWidgets('HomeScreen populated renders CASH FLOW, Make it yours, Scheduled, Discover & Customize', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.upsertTransaction(
        type: 'expense',
        amountPaise: 50000,
        dateTimeMs: DateTime.now().millisecondsSinceEpoch,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catFood,
        note: 'Coffee',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppTheme.darkTheme(),
            home: const HomeScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('CASH FLOW'), findsOneWidget);
      expect(find.text('Net Balance'), findsOneWidget);
      expect(find.text('Make it yours'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Ready to Plan Ahead?'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Ready to Plan Ahead?'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Discover'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Discover'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Customize'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Customize'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _unmountAndClose(tester, db);
    });

    testWidgets('AnalysisScreen populated renders Budget, Categories, Payment modes & Stats', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      await db.upsertTransaction(
        type: 'expense',
        amountPaise: 50000,
        dateTimeMs: DateTime.now().millisecondsSinceEpoch,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catFood,
        note: 'Dinner',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppTheme.darkTheme(),
            home: const AnalysisScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Net Balance'), findsOneWidget);
      expect(find.text('Budget'), findsOneWidget);
      expect(find.text('Set Up Budget'), findsOneWidget);
      expect(find.text('Categories'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Payment modes'), 250);
      expect(find.text('Payment modes'), findsOneWidget);

      await tester.scrollUntilVisible(find.text('Stats'), 250);
      expect(find.text('Stats'), findsOneWidget);
      expect(find.text('AVERAGE SPENDING'), findsOneWidget);
      expect(find.text('AVERAGE INCOME'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _unmountAndClose(tester, db);
    });

    testWidgets('NotificationsScreen renders reminder controls cleanly at 360dp', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final db = AppDatabase(NativeDatabase.memory());
      await db.into(db.appSettings).insertOnConflictUpdate(
            AppSettingsCompanion.insert(
              key: 'notify_daily_reminder',
              value: 'true',
            ),
          );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            themeMode: ThemeMode.dark,
            darkTheme: AppTheme.darkTheme(),
            home: const NotificationsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Notifications & alerts'), findsOneWidget);
      expect(find.text('Daily Expense Reminder'), findsOneWidget);
      expect(find.text('Weekly Spending Digest'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Budget Alerts (80% & 100%)'),
        150,
      );
      expect(find.text('Budget Alerts (80% & 100%)'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await _unmountAndClose(tester, db);
    });
  });
}
