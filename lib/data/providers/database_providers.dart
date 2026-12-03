import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final settingsStreamProvider = StreamProvider<Map<String, String>>((ref) {
  return ref.watch(appDatabaseProvider).watchAllSettings();
});

final settingsMapProvider = Provider<Map<String, String>>((ref) {
  return ref.watch(settingsStreamProvider).asData?.value ?? const {};
});

final showBalancesProvider = Provider<bool>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['show_balances'] == 'true';
});

final profileNameProvider = Provider<String>((ref) {
  final map = ref.watch(settingsMapProvider);
  final name = map['profile_name']?.trim();
  return (name == null || name.isEmpty) ? 'Guest User' : name;
});

final currencySymbolProvider = Provider<String>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['currency_symbol'] ?? '₹';
});

final defaultAccountIdProvider = Provider<String>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['default_account_id'] ?? SeedIds.cashAccountId;
});

final accountsStreamProvider = StreamProvider<List<Account>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveAccounts();
});

final categoriesStreamProvider = StreamProvider<List<Category>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveCategories();
});

final tagsStreamProvider = StreamProvider<List<Tag>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveTags();
});

final transactionsStreamProvider = StreamProvider<List<Transaction>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveTransactions();
});

class AccountWithBalance {
  const AccountWithBalance({
    required this.account,
    required this.balancePaise,
  });

  final Account account;
  final int balancePaise;

  bool get isCreditCard => account.type == 'credit_card';

  /// For credit cards, balance starts at 0 (or -openingOutstanding) and expenses subtract from it.
  int get outstandingPaise => isCreditCard ? (-balancePaise).clamp(0, 1 << 60) : 0;

  int get availableCreditPaise {
    if (!isCreditCard) return 0;
    final limit = account.creditLimitPaise ?? 0;
    return limit + balancePaise;
  }
}

final accountSummariesProvider = Provider<List<AccountWithBalance>>((ref) {
  final accounts = ref.watch(accountsStreamProvider).asData?.value ?? const [];
  final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];

  final deltas = <String, int>{};
  for (final txn in txns) {
    switch (txn.type) {
      case 'expense':
        deltas[txn.accountId] = (deltas[txn.accountId] ?? 0) - txn.amountPaise;
      case 'income':
        deltas[txn.accountId] = (deltas[txn.accountId] ?? 0) + txn.amountPaise;
      case 'transfer':
        deltas[txn.accountId] = (deltas[txn.accountId] ?? 0) - txn.amountPaise;
        if (txn.toAccountId != null) {
          deltas[txn.toAccountId!] =
              (deltas[txn.toAccountId!] ?? 0) + txn.amountPaise;
        }
    }
  }

  return accounts
      .map(
        (acc) => AccountWithBalance(
          account: acc,
          balancePaise: acc.openingBalancePaise + (deltas[acc.id] ?? 0),
        ),
      )
      .toList(growable: false);
});

final totalAvailableBalancePaiseProvider = Provider<int>((ref) {
  final summaries = ref.watch(accountSummariesProvider);
  var total = 0;
  for (final item in summaries) {
    final t = item.account.type;
    if (t == 'cash' || t == 'bank' || t == 'wallet') {
      total += item.balancePaise;
    }
  }
  return total;
});

final totalAvailableCreditPaiseProvider = Provider<int>((ref) {
  final summaries = ref.watch(accountSummariesProvider);
  var total = 0;
  for (final item in summaries) {
    if (item.isCreditCard) {
      total += item.availableCreditPaise;
    }
  }
  return total;
});

/// Helper to decode `tagIdsJson` safely.
List<String> decodeTagIds(String jsonStr) {
  try {
    final decoded = jsonDecode(jsonStr);
    if (decoded is List) {
      return decoded.whereType<String>().toList(growable: false);
    }
  } catch (_) {}
  return const [];
}

class CategorySliceSummary {
  const CategorySliceSummary({
    required this.category,
    required this.totalPaise,
    required this.fraction,
    required this.transactionCount,
  });

  final Category category;
  final int totalPaise;
  final double fraction;
  final int transactionCount;
}

class PeriodSummary {
  const PeriodSummary({
    required this.incomePaise,
    required this.expensePaise,
    required this.transactionCount,
    required this.categorySlices,
  });

  final int incomePaise;
  final int expensePaise;
  final int transactionCount;
  final List<CategorySliceSummary> categorySlices;

  int get netPaise => incomePaise - expensePaise;
}

PeriodSummary computePeriodSummary({
  required List<Transaction> txns,
  required Map<String, Category> categoryMap,
  required DateTime start,
  required DateTime end,
}) {
  final startMs = start.millisecondsSinceEpoch;
  final endMs = end.millisecondsSinceEpoch;

  var income = 0;
  var expense = 0;
  var count = 0;
  final catTotals = <String, int>{};
  final catCounts = <String, int>{};

  for (final t in txns) {
    if (t.dateTimeMs < startMs || t.dateTimeMs >= endMs) continue;
    count++;
    if (t.type == 'income') {
      income += t.amountPaise;
    } else if (t.type == 'expense') {
      expense += t.amountPaise;
      final catId = t.categoryId ?? SeedIds.catOthers;
      catTotals[catId] = (catTotals[catId] ?? 0) + t.amountPaise;
      catCounts[catId] = (catCounts[catId] ?? 0) + 1;
    }
  }

  final fallbackCat = Category(
    id: SeedIds.catOthers,
    name: 'Others',
    type: 'both',
    iconKey: 'others',
    colorHex: 0xFF9EA2AA,
    isDefault: true,
    sortOrder: 99,
    createdAt: 0,
    updatedAt: 0,
    deletedAt: null,
  );

  final slices = catTotals.entries.map((e) {
    final cat = categoryMap[e.key] ?? fallbackCat;
    return CategorySliceSummary(
      category: cat,
      totalPaise: e.value,
      fraction: expense > 0 ? e.value / expense : 0,
      transactionCount: catCounts[e.key] ?? 0,
    );
  }).toList()
    ..sort((a, b) => b.totalPaise.compareTo(a.totalPaise));

  return PeriodSummary(
    incomePaise: income,
    expensePaise: expense,
    transactionCount: count,
    categorySlices: slices,
  );
}
