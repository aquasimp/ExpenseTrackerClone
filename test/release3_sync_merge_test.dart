import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/services/sync_merge.dart';

void main() {
  setUpAll(() {
    driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  });

  group('Release 3 Cloud Sync & LWW Merge Logic', () {
    test('resolveLwwMerge performs union by ID and resolves conflicts via updatedAt LWW', () {
      final local = [
        // Local-only guest item (should push to cloud)
        const SyncEnvelope(
          id: 'local_only',
          updatedAt: 1000,
          deletedAt: null,
          data: {'id': 'local_only', 'updatedAt': 1000},
        ),
        // Shared item where local is newer (should push)
        const SyncEnvelope(
          id: 'shared_local_newer',
          updatedAt: 2500,
          deletedAt: null,
          data: {'id': 'shared_local_newer', 'updatedAt': 2500},
        ),
        // Shared item where remote is newer (should apply locally)
        const SyncEnvelope(
          id: 'shared_remote_newer',
          updatedAt: 1200,
          deletedAt: null,
          data: {'id': 'shared_remote_newer', 'updatedAt': 1200},
        ),
        // Same timestamp tie -> keep local without redundant overwrite
        const SyncEnvelope(
          id: 'tied',
          updatedAt: 3000,
          deletedAt: null,
          data: {'id': 'tied', 'updatedAt': 3000},
        ),
      ];

      final remote = [
        // Remote-only item (e.g. from another phone -> apply locally)
        const SyncEnvelope(
          id: 'remote_only',
          updatedAt: 1500,
          deletedAt: null,
          data: {'id': 'remote_only', 'updatedAt': 1500},
        ),
        const SyncEnvelope(
          id: 'shared_local_newer',
          updatedAt: 2000,
          deletedAt: null,
          data: {'id': 'shared_local_newer', 'updatedAt': 2000},
        ),
        // Newer remote soft-delete tombstone MUST win over older active local item
        const SyncEnvelope(
          id: 'shared_remote_newer',
          updatedAt: 5000,
          deletedAt: 5000,
          data: {
            'id': 'shared_remote_newer',
            'updatedAt': 5000,
            'deletedAt': 5000,
          },
        ),
        const SyncEnvelope(
          id: 'tied',
          updatedAt: 3000,
          deletedAt: null,
          data: {'id': 'tied', 'updatedAt': 3000},
        ),
      ];

      final plan = resolveLwwMerge(local: local, remote: remote);

      expect(
        plan.applyRemoteToLocal.map((e) => e.id).toSet(),
        {'remote_only', 'shared_remote_newer'},
      );
      expect(
        plan.pushLocalToRemote.map((e) => e.id).toSet(),
        {'local_only', 'shared_local_newer'},
      );
      final appliedDeleted = plan.applyRemoteToLocal
          .firstWhere((e) => e.id == 'shared_remote_newer');
      expect(appliedDeleted.deletedAt, 5000);
    });

    test('AppDatabase applySyncedBatch preserves guest records, applies remote winners cleanly, and incremental cursor skips old rows', () async {
      final db = AppDatabase(NativeDatabase.memory());
      try {
        final guestTxnId = await db.upsertTransaction(
          type: 'expense',
          amountPaise: 50000,
          dateTimeMs: 1700000000000,
          accountId: SeedIds.cashAccountId,
          categoryId: SeedIds.catFood,
          note: 'Guest Coffee',
        );

        // Mark synced at a baseline cursor
        final cursorBeforeRemote = AppDatabase.nowMs();
        await db.setSetting('last_synced_at', cursorBeforeRemote.toString());
        await db.setSetting('pending_changes', 'false');

        // Simulate pulling a newer remote transaction & remote tombstone from another phone
        await db.applySyncedBatch(
          accountsList: [
            SyncSerializers.accountFromMap('bank_cloud', {
              'name': 'ICICI Savings',
              'type': 'bank',
              'openingBalancePaise': 2500000,
              'colorHex': AppColors.catBlue.toARGB32(),
              'billReminderEnabled': false,
              'sortOrder': 1,
              'createdAt': 1000,
              'updatedAt': cursorBeforeRemote + 50,
              'deletedAt': null,
            }),
          ],
          txnsList: [
            SyncSerializers.transactionFromMap('txn_cloud_1', {
              'type': 'income',
              'amountPaise': 1000000,
              'dateTimeMs': 1700000500000,
              'accountId': 'bank_cloud',
              'categoryId': SeedIds.catSalary,
              'note': 'Remote Bonus',
              'tagIdsJson': '[]',
              'createdAt': 1000,
              'updatedAt': cursorBeforeRemote + 50,
              'deletedAt': null,
            }),
          ],
        );

        // applySyncedBatch must NOT re-dirty pending_changes
        expect(await db.getSetting('pending_changes'), 'false');

        final activeTxns = await db.getActiveTransactions();
        expect(activeTxns.length, 2);
        expect(
          activeTxns.map((t) => t.id).toSet(),
          {guestTxnId, 'txn_cloud_1'},
        );

        // Since-cursor incremental query after remote update skips older guest txn
        final newerLocalOnly = await db.getTransactionsSince(cursorBeforeRemote + 100);
        expect(newerLocalOnly, isEmpty);

        // Reset all data on sign-out restores fresh seeded Guest profile
        await db.resetAllData();
        expect(await db.getActiveTransactions(), isEmpty);
        expect(await db.getActiveAccounts(), hasLength(1));
        expect(await db.getSetting('profile_name'), 'Guest User');
      } finally {
        await db.close();
      }
    });
  });
}
