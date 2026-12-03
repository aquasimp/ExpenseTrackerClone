import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/services/drive_backup_service.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  test('DriveBackupService builds portable JSON and restores with LWW merge without losing local edits', () async {
    final sourceDb = AppDatabase(NativeDatabase.memory());
    final targetDb = AppDatabase(NativeDatabase.memory());

    try {
      await sourceDb.setSetting('currency_symbol', '\$');
      await sourceDb.upsertTransaction(
        id: 'drive_txn_1',
        type: 'expense',
        amountPaise: 125000,
        dateTimeMs: DateTime(2026, 12, 2, 18, 0).millisecondsSinceEpoch,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catShopping,
        note: 'Bookstore',
      );
      await sourceDb.upsertBudget(
        id: 'drive_budget_1',
        limitPaise: 3000000,
      );
      await sourceDb.upsertLending(
        id: 'drive_lending_1',
        personName: 'Maya',
        direction: 'borrowed',
        amountPaise: 200000,
        dateMs: DateTime(2026, 12, 1).millisecondsSinceEpoch,
      );

      final backupJson =
          await DriveBackupService.instance.buildBackupJson(sourceDb);

      // Existing local transaction on targetDb should NOT be lost during restore!
      await targetDb.upsertTransaction(
        id: 'target_local_txn',
        type: 'income',
        amountPaise: 500000,
        dateTimeMs: DateTime(2026, 12, 3, 9, 0).millisecondsSinceEpoch,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catSalary,
        note: 'Freelance',
      );

      final applied = await DriveBackupService.instance
          .restoreFromBackupJson(targetDb, backupJson);

      expect(applied, greaterThanOrEqualTo(3));
      expect(await targetDb.getSetting('currency_symbol'), '\$');

      final mergedTxns = await targetDb.getActiveTransactions();
      expect(mergedTxns.map((t) => t.id).toSet(), {'drive_txn_1', 'target_local_txn'});

      final mergedBudgets = await targetDb.getActiveBudgets();
      expect(mergedBudgets.map((b) => b.id), contains('drive_budget_1'));

      final mergedLendings = await targetDb.getActiveLendings();
      expect(mergedLendings.map((l) => l.personName), contains('Maya'));
    } finally {
      await sourceDb.close();
      await targetDb.close();
    }
  });
}
