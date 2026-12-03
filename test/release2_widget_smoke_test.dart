import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/features/budgets/budgets_screen.dart';
import 'package:gist_money/features/lending/lending_screen.dart';
import 'package:gist_money/features/scheduled/scheduled_txns_screen.dart';
import 'package:gist_money/features/security/privacy_security_screen.dart';
import 'package:gist_money/features/settings/settings_screen.dart';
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

  testWidgets('BudgetsScreen Set and Save Budget smoke test', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme(),
          home: const BudgetsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Set'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, '25000');
    await tester.tap(find.text('Save Budget'));
    await tester.pumpAndSettle();

    expect(find.text('₹0 / ₹25,000'), findsOneWidget);
    expect(find.text('₹25,000 remaining'), findsOneWidget);

    await _unmountAndClose(tester, db);
  });

  testWidgets('LendingScreen Add Entry smoke test', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme(),
          home: const LendingScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Rohan');
    await tester.enterText(find.byType(TextField).at(1), '1500');
    await tester.ensureVisible(find.text('Save Entry'));
    await tester.tap(find.text('Save Entry'));
    await tester.pumpAndSettle();

    expect(find.text('Rohan'), findsOneWidget);
    expect(find.text('₹1,500'), findsNWidgets(2));

    await _unmountAndClose(tester, db);
  });

  testWidgets('ScheduledTxnsScreen Add Schedule and Run now smoke test', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme(),
          home: const ScheduledTxnsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Schedule'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), 'Broadband');
    await tester.enterText(find.byType(TextField).at(1), '999');
    await tester.ensureVisible(find.text('Create Schedule'));
    await tester.tap(find.text('Create Schedule'));
    await tester.pumpAndSettle();

    expect(find.text('Broadband'), findsOneWidget);
    expect(find.text('₹999'), findsOneWidget);

    await tester.tap(find.text('Run now'));
    await tester.pumpAndSettle();
    final txns = await db.getActiveTransactions();
    expect(txns.length, 1);
    expect(txns.first.amountPaise, 99900);

    await _unmountAndClose(tester, db);
  });

  testWidgets('PrivacySecurityScreen Set 4-digit PIN smoke test', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme(),
          home: const PrivacySecurityScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Set 4-digit PIN'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).at(0), '2580');
    await tester.enterText(find.byType(TextField).at(1), '2580');
    await tester.ensureVisible(find.text('Save PIN'));
    await tester.tap(find.text('Save PIN'));
    await tester.pumpAndSettle();

    final hash = await db.getSetting('pin_hash');
    expect(hash, isNotNull);
    expect(hash!.length, 64);

    await _unmountAndClose(tester, db);
  });

  testWidgets('SettingsScreen renders cleanly without ListTile Material ink warnings', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          themeMode: ThemeMode.dark,
          darkTheme: AppTheme.darkTheme(),
          home: const SettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Currency Symbol'), findsOneWidget);
    await _unmountAndClose(tester, db);
  });
}
