import 'package:flutter/services.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/features/home/home_screen.dart';
import 'package:gist_money/features/analysis/analysis_screen.dart';
import 'package:gist_money/features/accounts/accounts_screen.dart';
import 'package:gist_money/features/more/more_screen.dart';
import 'package:gist_money/features/transactions/transactions_screen.dart';
import 'package:gist_money/features/budgets/budgets_screen.dart';
import 'package:gist_money/features/settings/settings_screen.dart';
import 'package:gist_money/features/notifications/notifications_screen.dart';
import 'package:gist_money/features/lending/lending_screen.dart';
import 'package:gist_money/features/categories/categories_screen.dart';
import 'package:gist_money/features/tags/tags_screen.dart';
import 'package:gist_money/features/scheduled/scheduled_txns_screen.dart';
import 'package:gist_money/features/import_export/import_transactions_screen.dart';
import 'package:gist_money/features/transactions/add_edit_transaction_screen.dart';
import 'package:gist_money/shared/widgets/calculator_sheet.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
    for (final family in ['Inter', 'Outfit']) {
      final loader = FontLoader(family);
      for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
        loader.addFont(rootBundle.load('assets/fonts/$family-$weight.ttf'));
      }
      await loader.load();
    }
  });
  for (final screen in const [
    HomeScreen(),
    AnalysisScreen(),
    AccountsScreen(),
    MoreScreen(),
    TransactionsScreen(),
    BudgetsScreen(),
    SettingsScreen(),
    NotificationsScreen(),
    LendingScreen(),
    CategoriesScreen(),
    TagsScreen(),
    ScheduledTxnsScreen(),
    ImportTransactionsScreen(),
    AddEditTransactionScreen(),
    CalculatorSheet(),
  ]) {
    testWidgets('Compact layout with large amounts on ${screen.runtimeType}', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      await db.upsertTransaction(
        type: 'expense',
        amountPaise: 12345678901,
        dateTimeMs: DateTime.now().millisecondsSinceEpoch,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catFood,
        note: 'A long transaction title for compact screens',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [appDatabaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            theme: AppTheme.darkTheme(),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(320, 640),
                textScaler: TextScaler.linear(1.25),
              ),
              child: Scaffold(body: screen),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final list = find.byType(Scrollable);
      if (list.evaluate().isNotEmpty) {
        for (var i = 0; i < 5; i++) {
          await tester.drag(list.first, const Offset(0, -380), warnIfMissed: false);
          await tester.pumpAndSettle();
        }
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 50));
    });
  }
}
