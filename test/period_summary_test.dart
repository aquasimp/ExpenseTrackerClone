import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/home_dashboard_providers.dart';

void main() {
  test('Reporting months and weeks cross year boundaries', () {
    final date = DateTime(2026, 1, 2);
    final m = resolveCashFlowRange(
      CashFlowRange.thisMonth,
      firstDayOfMonth: 5,
      nowOverride: date,
    );
    expect(m.start, DateTime(2025, 12, 5));
    expect(m.end, DateTime(2026, 1, 5));
    final w = resolveCashFlowRange(
      CashFlowRange.thisWeek,
      firstDayOfWeek: 7,
      nowOverride: date,
    );
    expect(w.start, DateTime(2025, 12, 28));
    expect(w.end, DateTime(2026, 1, 4));
  });
  group('AppDatabase & Money Math', () {
    late AppDatabase db;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
    });

    tearDown(() async {
      await db.close();
    });

    test('seeds default Cash account, 12 categories, and 3 starter tags', () async {
      final accounts = await db.getActiveAccounts();
      final categories = await db.getActiveCategories();
      final tags = await db.getActiveTags();

      expect(accounts.length, 1);
      expect(accounts.first.id, SeedIds.cashAccountId);
      expect(accounts.first.name, 'Cash');
      expect(accounts.first.type, 'cash');
      expect(categories.length, 12);
      expect(tags.length, 3);
    });

    test('computes period summary and credit card balances accurately', () async {
      await db.upsertAccount(
        id: 'card_1',
        name: 'HDFC Millennia',
        type: 'credit_card',
        openingBalancePaise: -100000, // ₹1,000 existing due
        colorHex: AppColors.catAmber.toARGB32(),
        creditLimitPaise: 10000000, // ₹1,00,000 limit
        statementDay: 15,
        paymentDueDay: 5,
        billReminderEnabled: true,
      );

      final dec3 = DateTime(2026, 12, 3, 12, 21).millisecondsSinceEpoch;
      await db.upsertTransaction(
        type: 'expense',
        amountPaise: 64900, // ₹649
        dateTimeMs: dec3,
        accountId: 'card_1',
        categoryId: SeedIds.catEntertainment,
        note: 'Netflix',
      );
      await db.upsertTransaction(
        type: 'income',
        amountPaise: 4500000, // ₹45,000
        dateTimeMs: dec3,
        accountId: SeedIds.cashAccountId,
        categoryId: SeedIds.catSalary,
        note: 'Salary',
      );
      await db.upsertTransaction(
        type: 'transfer',
        amountPaise: 100000, // Pay ₹1,000 card bill from Cash
        dateTimeMs: dec3,
        accountId: SeedIds.cashAccountId,
        toAccountId: 'card_1',
      );

      final txns = await db.getActiveTransactions();
      final cats = await db.getActiveCategories();
      final catMap = {for (final c in cats) c.id: c};

      final summary = computePeriodSummary(
        txns: txns,
        categoryMap: catMap,
        start: DateTime(2026, 12, 1),
        end: DateTime(2027, 1, 1),
      );

      expect(summary.incomePaise, 4500000);
      expect(summary.expensePaise, 64900);
      expect(summary.netPaise, 4435100);
      expect(summary.transactionCount, 3);
      expect(summary.categorySlices.length, 1);
      expect(summary.categorySlices.first.category.name, 'Entertainment');

      // Verify cash and card balances via same invariant
      final accs = await db.getActiveAccounts();
      final deltas = <String, int>{};
      for (final t in txns) {
        if (t.type == 'expense') {
          deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
        } else if (t.type == 'income') {
          deltas[t.accountId] = (deltas[t.accountId] ?? 0) + t.amountPaise;
        } else if (t.type == 'transfer') {
          deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
          if (t.toAccountId != null) {
            deltas[t.toAccountId!] = (deltas[t.toAccountId!] ?? 0) + t.amountPaise;
          }
        }
      }
      final byId = {
        for (final a in accs)
          a.id: AccountWithBalance(
            account: a,
            balancePaise: a.openingBalancePaise + (deltas[a.id] ?? 0),
          ),
      };

      expect(byId[SeedIds.cashAccountId]!.balancePaise, 4400000); // ₹44,000
      expect(byId['card_1']!.outstandingPaise, 64900); // ₹649
      expect(byId['card_1']!.availableCreditPaise, 9935100); // ₹99,351
    });
  });
}
