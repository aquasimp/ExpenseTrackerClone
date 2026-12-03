import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';

final budgetsStreamProvider = StreamProvider<List<Budget>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveBudgets();
});

final scheduledTxnsStreamProvider = StreamProvider<List<ScheduledTxn>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveScheduledTxns();
});

final lendingsStreamProvider = StreamProvider<List<Lending>>((ref) {
  return ref.watch(appDatabaseProvider).watchActiveLendings();
});

final lendingRepaymentsStreamProvider =
    StreamProvider<List<LendingRepayment>>((ref) {
  return ref.watch(appDatabaseProvider).watchAllLendingRepayments();
});

final dateFormatPatternProvider = Provider<String>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['date_format'] ?? 'dd MMM yyyy';
});

final use24HourTimeProvider = Provider<bool>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['use_24h_time'] == 'true';
});

final firstDayOfWeekProvider = Provider<int>((ref) {
  final map = ref.watch(settingsMapProvider);
  return int.tryParse(map['first_day_of_week'] ?? '') ?? 1;
});

final firstDayOfMonthProvider = Provider<int>((ref) {
  final map = ref.watch(settingsMapProvider);
  return int.tryParse(map['first_day_of_month'] ?? '') ?? 1;
});

final appLockEnabledProvider = Provider<bool>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['app_lock_enabled'] == 'true';
});

final biometricEnabledProvider = Provider<bool>((ref) {
  final map = ref.watch(settingsMapProvider);
  return map['biometric_enabled'] == 'true';
});

class AdvancedAnalyticsData {
  const AdvancedAnalyticsData({
    required this.bucketCount,
    required this.elapsedBuckets,
    required this.bucketLabels,
    required this.dailyExpensePaise,
    required this.cumulativeExpensePaise,
    required this.predictionPointsPaise,
    required this.predictedTotalPaise,
    required this.averageDailyPaise,
    required this.prevDailyExpensePaise,
    required this.prevCumulativeExpensePaise,
  });

  final int bucketCount;
  final int elapsedBuckets; // buckets up to "now" (1..bucketCount)
  final List<String> bucketLabels;
  final List<int> dailyExpensePaise;
  final List<int> cumulativeExpensePaise;
  final List<int> predictionPointsPaise; // length = bucketCount, projected after elapsedBuckets
  final int predictedTotalPaise;
  final int averageDailyPaise;
  final List<int> prevDailyExpensePaise;
  final List<int> prevCumulativeExpensePaise;
}

/// Computes cumulative spending, average daily spending, predicted period-end
/// total (using current daily run-rate + historical previous-months baseline),
/// and previous-period comparison overlay.
AdvancedAnalyticsData computeAdvancedAnalytics({
  required List<Transaction> allTxns,
  required DateTime start,
  required DateTime end,
  required DateTime prevStart,
  required DateTime prevEnd,
  required bool byMonthBuckets, // true when Mode == Year
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();

  late final int bucketCount;
  late final List<String> labels;
  late final List<DateTime> bucketStarts;
  late final List<DateTime> bucketEnds;

  if (byMonthBuckets) {
    bucketCount = 12;
    const monthNames = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    labels = monthNames;
    bucketStarts = List.generate(12, (i) => DateTime(start.year, i + 1, 1));
    bucketEnds = List.generate(12, (i) => DateTime(start.year, i + 2, 1));
  } else {
    final days = math.max(1, end.difference(start).inDays);
    bucketCount = days;
    labels = List.generate(days, (i) {
      final d = start.add(Duration(days: i));
      return d.day.toString();
    });
    bucketStarts = List.generate(
      days,
      (i) => DateTime(start.year, start.month, start.day + i),
    );
    bucketEnds = List.generate(
      days,
      (i) => DateTime(start.year, start.month, start.day + i + 1),
    );
  }

  final daily = List<int>.filled(bucketCount, 0);
  final prevDaily = List<int>.filled(bucketCount, 0);

  for (final t in allTxns) {
    if (t.type != 'expense') continue;
    final dtMs = t.dateTimeMs;

    if (dtMs >= start.millisecondsSinceEpoch &&
        dtMs < end.millisecondsSinceEpoch) {
      for (var i = 0; i < bucketCount; i++) {
        if (dtMs >= bucketStarts[i].millisecondsSinceEpoch &&
            dtMs < bucketEnds[i].millisecondsSinceEpoch) {
          daily[i] += t.amountPaise;
          break;
        }
      }
    }

    if (dtMs >= prevStart.millisecondsSinceEpoch &&
        dtMs < prevEnd.millisecondsSinceEpoch) {
      final dt = DateTime.fromMillisecondsSinceEpoch(dtMs);
      final idx = byMonthBuckets
          ? (dt.month - 1).clamp(0, bucketCount - 1)
          : dt.difference(prevStart).inDays.clamp(0, bucketCount - 1);
      prevDaily[idx] += t.amountPaise;
    }
  }

  final cumulative = List<int>.filled(bucketCount, 0);
  final prevCumulative = List<int>.filled(bucketCount, 0);
  var runSum = 0;
  var prevRunSum = 0;
  for (var i = 0; i < bucketCount; i++) {
    runSum += daily[i];
    cumulative[i] = runSum;
    prevRunSum += prevDaily[i];
    prevCumulative[i] = prevRunSum;
  }

  // Determine elapsed buckets up to now
  var elapsed = bucketCount;
  if (now.isBefore(start)) {
    elapsed = 1;
  } else if (now.isBefore(end)) {
    for (var i = 0; i < bucketCount; i++) {
      if (!now.isBefore(bucketStarts[i])) {
        elapsed = i + 1;
      }
    }
  }
  elapsed = elapsed.clamp(1, bucketCount);

  final currentSpent = cumulative[elapsed - 1];
  final avgElapsedPerBucket = currentSpent / elapsed;

  // Historical baseline from previous period's full spend (if non-zero)
  final prevTotal = prevCumulative.last;
  final avgDivisor = now.isBefore(end) ? elapsed : bucketCount;
  final averageDailyPaise =
      avgDivisor > 0 ? (currentSpent / avgDivisor).round() : 0;

  // Blend current run-rate projection with historical pattern when available
  final runRateTotal = (avgElapsedPerBucket * bucketCount).round();
  final int predictedTotalPaise;
  if (!now.isBefore(end)) {
    predictedTotalPaise = currentSpent;
  } else if (prevTotal > 0 && elapsed < bucketCount) {
    final remainingPrev =
        (prevTotal - prevCumulative[math.min(elapsed - 1, bucketCount - 1)])
            .clamp(0, 1 << 60);
    final historyBasedTotal = currentSpent + remainingPrev;
    // Weight run-rate by elapsed progress, blended with historical remainder
    final w = elapsed / bucketCount;
    predictedTotalPaise =
        ((runRateTotal * (0.4 + 0.6 * w)) + (historyBasedTotal * (0.6 - 0.6 * w)))
            .round();
  } else {
    predictedTotalPaise = runRateTotal;
  }

  final predictionPoints = List<int>.filled(bucketCount, 0);
  for (var i = 0; i < bucketCount; i++) {
    if (i < elapsed) {
      predictionPoints[i] = cumulative[i];
    } else {
      final frac = (i - (elapsed - 1)) / (bucketCount - elapsed);
      predictionPoints[i] =
          (currentSpent + (predictedTotalPaise - currentSpent) * frac).round();
    }
  }

  return AdvancedAnalyticsData(
    bucketCount: bucketCount,
    elapsedBuckets: elapsed,
    bucketLabels: labels,
    dailyExpensePaise: daily,
    cumulativeExpensePaise: cumulative,
    predictionPointsPaise: predictionPoints,
    predictedTotalPaise: math.max(currentSpent, predictedTotalPaise),
    averageDailyPaise: averageDailyPaise,
    prevDailyExpensePaise: prevDaily,
    prevCumulativeExpensePaise: prevCumulative,
  );
}

class AccountModeTotal {
  const AccountModeTotal({
    required this.account,
    required this.totalPaise,
    required this.transactionCount,
  });

  final Account account;
  final int totalPaise;
  final int transactionCount;
}

class PeriodStatsAndPaymentModes {
  const PeriodStatsAndPaymentModes({
    required this.effectiveDays,
    required this.avgSpendingPerDayPaise,
    required this.avgSpendingPerTxnPaise,
    required this.avgIncomePerDayPaise,
    required this.avgIncomePerTxnPaise,
    required this.spendingByAccount,
    required this.incomeByAccount,
    required this.transfersByAccount,
  });

  final int effectiveDays;
  final int avgSpendingPerDayPaise;
  final int avgSpendingPerTxnPaise;
  final int avgIncomePerDayPaise;
  final int avgIncomePerTxnPaise;
  final List<AccountModeTotal> spendingByAccount;
  final List<AccountModeTotal> incomeByAccount;
  final List<AccountModeTotal> transfersByAccount;
}

PeriodStatsAndPaymentModes computePeriodStatsAndPaymentModes({
  required List<Transaction> periodTxns,
  required Map<String, Account> accountMap,
  required DateTime start,
  required DateTime end,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  final startDay = DateTime(start.year, start.month, start.day);
  final endDay = DateTime(end.year, end.month, end.day);
  final totalDays = math.max(1, endDay.difference(startDay).inDays);

  final int effectiveDays;
  if (!now.isBefore(start) && now.isBefore(end)) {
    final today = DateTime(now.year, now.month, now.day);
    effectiveDays = (today.difference(startDay).inDays + 1).clamp(1, totalDays);
  } else {
    effectiveDays = totalDays;
  }

  var totalSpending = 0;
  var expenseCount = 0;
  var totalIncome = 0;
  var incomeCount = 0;

  final spendMap = <String, int>{};
  final spendCount = <String, int>{};
  final incomeMap = <String, int>{};
  final incomeAccCount = <String, int>{};
  final transferMap = <String, int>{};
  final transferCount = <String, int>{};

  for (final t in periodTxns) {
    switch (t.type) {
      case 'expense':
        totalSpending += t.amountPaise;
        expenseCount++;
        spendMap[t.accountId] = (spendMap[t.accountId] ?? 0) + t.amountPaise;
        spendCount[t.accountId] = (spendCount[t.accountId] ?? 0) + 1;
      case 'income':
        totalIncome += t.amountPaise;
        incomeCount++;
        incomeMap[t.accountId] = (incomeMap[t.accountId] ?? 0) + t.amountPaise;
        incomeAccCount[t.accountId] = (incomeAccCount[t.accountId] ?? 0) + 1;
      case 'transfer':
        transferMap[t.accountId] =
            (transferMap[t.accountId] ?? 0) + t.amountPaise;
        transferCount[t.accountId] = (transferCount[t.accountId] ?? 0) + 1;
    }
  }

  List<AccountModeTotal> buildList(
    Map<String, int> totals,
    Map<String, int> counts,
  ) {
    final fallbackAccount = Account(
      id: '_unknown',
      name: 'Other Account',
      type: 'cash',
      openingBalancePaise: 0,
      colorHex: 0xFF9EA2AA,
      creditLimitPaise: null,
      statementDay: null,
      paymentDueDay: null,
      billReminderEnabled: false,
      sortOrder: 99,
      createdAt: 0,
      updatedAt: 0,
      deletedAt: null,
    );
    return totals.entries.map((e) {
      return AccountModeTotal(
        account: accountMap[e.key] ?? fallbackAccount,
        totalPaise: e.value,
        transactionCount: counts[e.key] ?? 0,
      );
    }).toList()
      ..sort((a, b) => b.totalPaise.compareTo(a.totalPaise));
  }

  return PeriodStatsAndPaymentModes(
    effectiveDays: effectiveDays,
    avgSpendingPerDayPaise: (totalSpending / effectiveDays).round(),
    avgSpendingPerTxnPaise:
        expenseCount > 0 ? (totalSpending / expenseCount).round() : 0,
    avgIncomePerDayPaise: (totalIncome / effectiveDays).round(),
    avgIncomePerTxnPaise:
        incomeCount > 0 ? (totalIncome / incomeCount).round() : 0,
    spendingByAccount: buildList(spendMap, spendCount),
    incomeByAccount: buildList(incomeMap, incomeAccCount),
    transfersByAccount: buildList(transferMap, transferCount),
  );
}
