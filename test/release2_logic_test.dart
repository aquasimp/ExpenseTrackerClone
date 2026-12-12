import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/data/services/security_service.dart';

void main() {
  group('Release 2 Domain Logic', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test(
      'computeAdvancedAnalytics calculates cumulative, prediction, average, and comparison',
      () {
        final decStart = DateTime(2026, 12, 1);
        final decEnd = DateTime(2027, 1, 1);
        final novStart = DateTime(2026, 11, 1);
        final novEnd = DateTime(2026, 12, 1);

        final txns = [
          Transaction(
            id: 't1',
            type: 'expense',
            amountPaise: 10000, // ₹100 on Dec 1
            dateTimeMs: DateTime(2026, 12, 1, 10).millisecondsSinceEpoch,
            accountId: SeedIds.cashAccountId,
            toAccountId: null,
            categoryId: SeedIds.catFood,
            note: null,
            tagIdsJson: '[]',
            scheduledTxnId: null,
            lendingId: null,
            createdAt: 0,
            updatedAt: 0,
            deletedAt: null,
          ),
          Transaction(
            id: 't2',
            type: 'expense',
            amountPaise: 20000, // ₹200 on Dec 3
            dateTimeMs: DateTime(2026, 12, 3, 15).millisecondsSinceEpoch,
            accountId: SeedIds.cashAccountId,
            toAccountId: null,
            categoryId: SeedIds.catFood,
            note: null,
            tagIdsJson: '[]',
            scheduledTxnId: null,
            lendingId: null,
            createdAt: 0,
            updatedAt: 0,
            deletedAt: null,
          ),
          // Income should not count toward expense buckets
          Transaction(
            id: 't3',
            type: 'income',
            amountPaise: 500000,
            dateTimeMs: DateTime(2026, 12, 2).millisecondsSinceEpoch,
            accountId: SeedIds.cashAccountId,
            toAccountId: null,
            categoryId: SeedIds.catSalary,
            note: null,
            tagIdsJson: '[]',
            scheduledTxnId: null,
            lendingId: null,
            createdAt: 0,
            updatedAt: 0,
            deletedAt: null,
          ),
          // Previous month spend on Nov 10
          Transaction(
            id: 'p1',
            type: 'expense',
            amountPaise: 90000,
            dateTimeMs: DateTime(2026, 11, 10).millisecondsSinceEpoch,
            accountId: SeedIds.cashAccountId,
            toAccountId: null,
            categoryId: SeedIds.catFood,
            note: null,
            tagIdsJson: '[]',
            scheduledTxnId: null,
            lendingId: null,
            createdAt: 0,
            updatedAt: 0,
            deletedAt: null,
          ),
        ];

        final analytics = computeAdvancedAnalytics(
          allTxns: txns,
          start: decStart,
          end: decEnd,
          prevStart: novStart,
          prevEnd: novEnd,
          byMonthBuckets: false,
          nowOverride: DateTime(2026, 12, 5, 12),
        );

        expect(analytics.bucketCount, 31);
        expect(analytics.elapsedBuckets, 5);
        expect(analytics.dailyExpensePaise[0], 10000);
        expect(analytics.dailyExpensePaise[2], 20000);
        expect(analytics.cumulativeExpensePaise[4], 30000);
        expect(analytics.averageDailyPaise, 6000); // ₹300 / 5 elapsed days = ₹60
        expect(analytics.predictedTotalPaise, greaterThanOrEqualTo(30000));
        expect(analytics.prevCumulativeExpensePaise.last, 90000);
      },
    );

    test('AutomationService.computeNextRun handles month-end & leap-year clamping', () {
      final jan31 = DateTime(2026, 1, 31, 9, 30);
      final feb = AutomationService.computeNextRun(jan31, 'monthly', 1);
      expect(feb.year, 2026);
      expect(feb.month, 2);
      expect(feb.day, 28);
      expect(feb.hour, 9);

      final leapFeb29 = DateTime(2024, 2, 29, 8, 0);
      final nextYear = AutomationService.computeNextRun(leapFeb29, 'yearly', 1);
      expect(nextYear.year, 2025);
      expect(nextYear.month, 2);
      expect(nextYear.day, 28);
    });

    test('Lending & partial repayments update status and link transactions', () async {
      final lendingId = await db.upsertLending(
        personName: 'Aarav',
        direction: 'lent',
        amountPaise: 50000, // ₹500
        dateMs: DateTime(2026, 12, 1).millisecondsSinceEpoch,
        note: 'Dinner split',
      );

      await db.recordLendingRepayment(
        lendingId: lendingId,
        amountPaise: 20000, // ₹200 partial
        dateMs: DateTime(2026, 12, 2).millisecondsSinceEpoch,
        linkedAccountId: SeedIds.cashAccountId,
      );

      var items = await db.getActiveLendings();
      expect(items.first.paidPaise, 20000);
      expect(items.first.status, 'partial');

      final txns = await db.getActiveTransactions();
      expect(txns.length, 1);
      expect(txns.first.type, 'income');
      expect(txns.first.lendingId, lendingId);

      await db.recordLendingRepayment(
        lendingId: lendingId,
        amountPaise: 30000, // Remaining ₹300
        dateMs: DateTime(2026, 12, 3).millisecondsSinceEpoch,
      );

      items = await db.getActiveLendings();
      expect(items.first.paidPaise, 50000);
      expect(items.first.status, 'settled');
    });

    test('Overdue batches retain missed days and never duplicate a day', () async {
      final today = DateTime.now();
      await db.upsertScheduledTxn(
        title: 'Daily',
        type: 'expense',
        amountPaise: 123,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catFood,
        frequency: 'daily',
        reminderEnabled: false,
        nextRunMs: DateTime(today.year, today.month, today.day - 14).millisecondsSinceEpoch,
      );
      expect(await AutomationService.processDueScheduledTransactions(db), 12);
      expect(await AutomationService.processDueScheduledTransactions(db), 3);
      expect(await AutomationService.processDueScheduledTransactions(db), 0);
      expect(
        (await db.getActiveTransactions()).map((t) => t.dateTimeMs).toSet(),
        hasLength(15),
      );
    });

    test(
      'Scheduled transaction manual run creates transaction and advances schedule',
      () async {
        final id = await db.upsertScheduledTxn(
          title: 'Rent',
          type: 'expense',
          amountPaise: 1500000, // ₹15,000
          accountId: SeedIds.cashAccountId,
          categoryId: SeedIds.catRent,
          frequency: 'monthly',
          intervalCount: 1,
          nextRunMs: DateTime(2026, 12, 1, 9, 0).millisecondsSinceEpoch,
        );

        final rules = await db.getActiveScheduledTxns();
        final rule = rules.firstWhere((r) => r.id == id);
        expect(await AutomationService.runScheduledTxnNow(db, rule), isTrue);
        expect(await AutomationService.runScheduledTxnNow(db, rule), isFalse);

        final txns = await db.getActiveTransactions();
        expect(txns.length, 1);
        expect(txns.first.amountPaise, 1500000);
        expect(txns.first.scheduledTxnId, id);

        final updatedRule = (await db.getActiveScheduledTxns()).firstWhere(
          (r) => r.id == id,
        );
        expect(updatedRule.nextRunMs, greaterThan(DateTime.now().millisecondsSinceEpoch));
      },
    );

    test('SecurityService hashes and verifies 4-digit PINs safely', () {
      final hash = SecurityService.hashPin('2580');
      expect(hash, isNot('2580'));
      expect(SecurityService.verifyPin('2580', hash), isTrue);
      expect(SecurityService.verifyPin('1234', hash), isFalse);
    });
  });
}
