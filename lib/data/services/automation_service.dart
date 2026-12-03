import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/services/cloud_sync_service.dart';
import 'package:gist_money/data/services/notification_service.dart';
import 'package:workmanager/workmanager.dart';

const String kPeriodicAutomationTask = 'gist_money_periodic_automation';
const String kPeriodicAutomationUniqueName = 'gist_money_periodic_automation_v1';

@pragma('vm:entry-point')
void gistWorkmanagerDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    DartPluginRegistrant.ensureInitialized();
    WidgetsFlutterBinding.ensureInitialized();
    final db = AppDatabase();
    try {
      if (taskName == kCloudSyncTask) {
        return await CloudSyncService.instance.runBackgroundSync(db);
      }
      await AutomationService.runAllChecks(db);
      await CloudSyncService.instance.runBackgroundSync(db);
      return true;
    } catch (_) {
      return false;
    } finally {
      await db.close();
    }
  });
}

enum AlertSeverity { info, warning, urgent }

class InAppAlertItem {
  const InAppAlertItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.badge,
    required this.route,
    required this.severity,
  });

  final String id;
  final String title;
  final String subtitle;
  final String badge;
  final String route;
  final AlertSeverity severity;
}

abstract final class AutomationService {
  static Future<void> registerBackgroundSchedule() async {
    await Workmanager().initialize(gistWorkmanagerDispatcher);
    await Workmanager().registerPeriodicTask(
      kPeriodicAutomationUniqueName,
      kPeriodicAutomationTask,
      frequency: const Duration(hours: 6),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
    );
  }

  static Future<void> runAllChecks(AppDatabase db) async {
    await processDueScheduledTransactions(db);
    await checkUpcomingScheduledReminders(db);
    await evaluateBudgetsForMonth(db, DateTime.now());
    await checkCreditCardBillReminders(db);
    await checkLendingDueReminders(db);
  }

  /// Sends a heads-up notification for scheduled transactions due in the next 24h.
  static Future<void> checkUpcomingScheduledReminders(AppDatabase db) async {
    final notifyEnabled = (await db.getSetting('notify_scheduled')) != 'false';
    if (!notifyEnabled) return;

    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final rules = await db.getActiveScheduledTxns();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final tomorrowMs = nowMs + const Duration(hours: 24).inMilliseconds;

    for (final rule in rules) {
      if (!rule.isActive || !rule.reminderEnabled) continue;
      if (rule.nextRunMs <= nowMs || rule.nextRunMs > tomorrowMs) continue;

      final key = 'sched_pre_${rule.id}_${rule.nextRunMs}';
      if ((await db.getSetting(key)) == '1') continue;

      await db.setSetting(key, '1');
      final dt = DateTime.fromMillisecondsSinceEpoch(rule.nextRunMs);
      await NotificationService.instance.show(
        id: (rule.id.hashCode ^ 0x45) & 0x7FFFFFFF,
        channelId: NotificationChannels.scheduledId,
        channelName: 'Scheduled Transactions',
        title: 'Upcoming ${rule.type}: ${rule.title}',
        body:
            '${MoneyFormatter.format(rule.amountPaise, symbol: symbol)} scheduled for ${DateFormatter.formatDate(dt)}.',
      );
    }
  }

  static DateTime computeNextRun(DateTime current, String frequency, int interval) {
    final step = interval < 1 ? 1 : interval;
    switch (frequency) {
      case 'daily':
        return DateTime(
          current.year,
          current.month,
          current.day + step,
          current.hour,
          current.minute,
        );
      case 'weekly':
        return DateTime(
          current.year,
          current.month,
          current.day + 7 * step,
          current.hour,
          current.minute,
        );
      case 'yearly':
        return _safeDate(
          current.year + step,
          current.month,
          current.day,
          current.hour,
          current.minute,
        );
      case 'monthly':
      default:
        final totalMonths = current.year * 12 + (current.month - 1) + step;
        final nextYear = totalMonths ~/ 12;
        final nextMonth = (totalMonths % 12) + 1;
        return _safeDate(
          nextYear,
          nextMonth,
          current.day,
          current.hour,
          current.minute,
        );
    }
  }

  static DateTime _safeDate(int year, int month, int day, int hour, int minute) {
    final lastDay = DateTime(year, month + 1, 0).day;
    final clampedDay = day > lastDay ? lastDay : day;
    return DateTime(year, month, clampedDay, hour, minute);
  }

  /// Processes any active scheduled transactions whose nextRunMs <= now.
  static Future<int> processDueScheduledTransactions(AppDatabase db) async {
    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final notifyEnabled = (await db.getSetting('notify_scheduled')) != 'false';
    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final rules = await db.getActiveScheduledTxns();
    var created = 0;

    for (final rule in rules) {
      if (!rule.isActive || rule.nextRunMs > nowMs) continue;

      var cursor = DateTime.fromMillisecondsSinceEpoch(rule.nextRunMs);
      var guard = 0;
      while (cursor.millisecondsSinceEpoch <= nowMs && guard < 12) {
        await db.upsertTransaction(
          type: rule.type,
          amountPaise: rule.amountPaise,
          dateTimeMs: cursor.millisecondsSinceEpoch,
          accountId: rule.accountId,
          toAccountId: rule.toAccountId,
          categoryId: rule.categoryId,
          note: rule.note ?? rule.title,
          scheduledTxnId: rule.id,
        );
        created++;
        cursor = computeNextRun(cursor, rule.frequency, rule.intervalCount);
        guard++;
      }

      // If still behind by >12 intervals, jump cursor forward past now.
      while (cursor.millisecondsSinceEpoch <= nowMs) {
        cursor = computeNextRun(cursor, rule.frequency, rule.intervalCount);
      }

      await db.advanceScheduledTxnNextRun(rule.id, cursor.millisecondsSinceEpoch);

      if (notifyEnabled && rule.reminderEnabled) {
        await NotificationService.instance.show(
          id: rule.id.hashCode & 0x7FFFFFFF,
          channelId: NotificationChannels.scheduledId,
          channelName: 'Scheduled Transactions',
          title: 'Scheduled ${rule.type}: ${rule.title}',
          body:
              '${MoneyFormatter.format(rule.amountPaise, symbol: symbol)} recorded automatically.',
        );
      }
    }

    return created;
  }

  /// Manually executes a single scheduled rule right now and advances its next run date.
  static Future<void> runScheduledTxnNow(
    AppDatabase db,
    ScheduledTxn rule,
  ) async {
    final now = DateTime.now();
    await db.upsertTransaction(
      type: rule.type,
      amountPaise: rule.amountPaise,
      dateTimeMs: now.millisecondsSinceEpoch,
      accountId: rule.accountId,
      toAccountId: rule.toAccountId,
      categoryId: rule.categoryId,
      note: rule.note ?? rule.title,
      scheduledTxnId: rule.id,
    );

    final base = DateTime.fromMillisecondsSinceEpoch(rule.nextRunMs);
    var nextRun = computeNextRun(
      base.isAfter(now) ? base : now,
      rule.frequency,
      rule.intervalCount,
    );
    while (!nextRun.isAfter(now)) {
      nextRun = computeNextRun(nextRun, rule.frequency, rule.intervalCount);
    }
    await db.advanceScheduledTxnNextRun(rule.id, nextRun.millisecondsSinceEpoch);
    if (rule.type == 'expense') {
      await evaluateBudgetsForMonth(db, now);
    }
  }

  /// Evaluates all active budgets for [referenceDate]'s month and alerts at 80% / 100%.
  static Future<void> evaluateBudgetsForMonth(
    AppDatabase db,
    DateTime referenceDate,
  ) async {
    final notifyEnabled = (await db.getSetting('notify_budgets')) != 'false';
    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final monthKey =
        '${referenceDate.year}-${referenceDate.month.toString().padLeft(2, '0')}';

    final allBudgets = await db.getActiveBudgets();
    if (allBudgets.isEmpty) return;

    final startMs =
        DateTime(referenceDate.year, referenceDate.month, 1).millisecondsSinceEpoch;
    final endMs = DateTime(referenceDate.year, referenceDate.month + 1, 1)
        .millisecondsSinceEpoch;

    final txns = await db.getActiveTransactions();
    final cats = await db.getActiveCategories();
    final catMap = {for (final c in cats) c.id: c};

    var overallSpent = 0;
    final spentByCategory = <String, int>{};
    for (final t in txns) {
      if (t.type != 'expense') continue;
      if (t.dateTimeMs < startMs || t.dateTimeMs >= endMs) continue;
      overallSpent += t.amountPaise;
      if (t.categoryId != null) {
        spentByCategory[t.categoryId!] =
            (spentByCategory[t.categoryId!] ?? 0) + t.amountPaise;
      }
    }

    for (final b in allBudgets) {
      if (b.monthKey != 'recurring' && b.monthKey != monthKey) continue;
      if (b.limitPaise <= 0) continue;

      final spent = b.categoryId == null
          ? overallSpent
          : (spentByCategory[b.categoryId!] ?? 0);
      final pct = (spent * 100) / b.limitPaise;

      final prevTier =
          (b.lastNotifiedMonth == monthKey) ? b.lastNotifiedTier : 0;

      var newTier = prevTier;
      if (pct >= 100 && b.alertAt100 && prevTier < 100) {
        newTier = 100;
      } else if (pct >= 80 && b.alertAt80 && prevTier < 80) {
        newTier = 80;
      }

      if (newTier > prevTier) {
        await db.updateBudgetNotified(
          id: b.id,
          tier: newTier,
          monthKey: monthKey,
        );
        if (notifyEnabled) {
          final label = b.categoryId == null
              ? 'Monthly budget'
              : (catMap[b.categoryId!]?.name ?? 'Category budget');
          final title = newTier >= 100
              ? '$label limit reached (100%)'
              : '$label reached 80%';
          final body =
              'Spent ${MoneyFormatter.format(spent, symbol: symbol)} of ${MoneyFormatter.format(b.limitPaise, symbol: symbol)}.';
          await NotificationService.instance.show(
            id: (b.id.hashCode ^ newTier) & 0x7FFFFFFF,
            channelId: NotificationChannels.budgetsId,
            channelName: 'Budget Alerts',
            title: title,
            body: body,
          );
        }
      }
    }
  }

  /// Notifies 3 days before and on the payment due day for credit cards.
  static Future<void> checkCreditCardBillReminders(AppDatabase db) async {
    final notifyEnabled = (await db.getSetting('notify_cc_bills')) != 'false';
    if (!notifyEnabled) return;

    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final accounts = await db.getActiveAccounts();
    final cards = accounts
        .where((a) =>
            a.type == 'credit_card' &&
            a.billReminderEnabled &&
            a.paymentDueDay != null)
        .toList(growable: false);
    if (cards.isEmpty) return;

    final txns = await db.getActiveTransactions();
    final deltas = <String, int>{};
    for (final t in txns) {
      if (t.type == 'expense') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
      } else if (t.type == 'income') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) + t.amountPaise;
      } else if (t.type == 'transfer') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
        if (t.toAccountId != null) {
          deltas[t.toAccountId!] =
              (deltas[t.toAccountId!] ?? 0) + t.amountPaise;
        }
      }
    }

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final card in cards) {
      final balance = card.openingBalancePaise + (deltas[card.id] ?? 0);
      final outstanding = (-balance).clamp(0, 1 << 60);
      if (outstanding <= 0) continue;

      final dueDate = nextDueDateForDay(today, card.paymentDueDay!);
      final daysUntil = dueDate.difference(today).inDays;
      if (daysUntil != 0 && daysUntil != 3) continue;

      final cycleKey =
          'cc_notified_${card.id}_${DateFormatter.formatIsoDate(dueDate)}_$daysUntil';
      if ((await db.getSetting(cycleKey)) == '1') continue;

      await db.setSetting(cycleKey, '1');
      final whenText = daysUntil == 0 ? 'due today' : 'due in 3 days';
      await NotificationService.instance.show(
        id: (card.id.hashCode ^ daysUntil) & 0x7FFFFFFF,
        channelId: NotificationChannels.creditCardId,
        channelName: 'Credit Card Bills',
        title: '${card.name} bill $whenText',
        body:
            'Outstanding amount: ${MoneyFormatter.format(outstanding, symbol: symbol)}.',
      );
    }
  }

  static DateTime nextDueDateForDay(DateTime today, int dueDay) {
    final thisMonthLast = DateTime(today.year, today.month + 1, 0).day;
    final thisDue = DateTime(
      today.year,
      today.month,
      dueDay > thisMonthLast ? thisMonthLast : dueDay,
    );
    if (!thisDue.isBefore(today)) return thisDue;

    final nextMonthLast = DateTime(today.year, today.month + 2, 0).day;
    return DateTime(
      today.year,
      today.month + 1,
      dueDay > nextMonthLast ? nextMonthLast : dueDay,
    );
  }

  /// Checks pending/partial lending records with due dates today, tomorrow, or overdue.
  static Future<void> checkLendingDueReminders(
    AppDatabase db, {
    DateTime? nowOverride,
  }) async {
    final notifyEnabled = (await db.getSetting('notify_lending')) != 'false';
    if (!notifyEnabled) return;

    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final items = await db.getActiveLendings();
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);

    for (final l in items) {
      if (l.status == 'settled' || !l.reminderEnabled || l.dueDateMs == null) {
        continue;
      }
      final dueDt = DateTime.fromMillisecondsSinceEpoch(l.dueDateMs!);
      final dueDay = DateTime(dueDt.year, dueDt.month, dueDt.day);
      final diffDays = dueDay.difference(today).inDays;
      if (diffDays > 1) continue;

      final remaining = (l.amountPaise - l.paidPaise).clamp(0, 1 << 60);
      if (remaining <= 0) continue;

      final sentKey =
          'lend_notified_${l.id}_${DateFormatter.formatIsoDate(today)}';
      if ((await db.getSetting(sentKey)) == '1') continue;

      await db.setSetting(sentKey, '1');
      final action = l.direction == 'lent'
          ? 'Collect from ${l.personName}'
          : 'Pay ${l.personName}';
      final dueTxt = diffDays < 0
          ? 'overdue by ${diffDays.abs()}d'
          : diffDays == 0
              ? 'due today'
              : 'due tomorrow';
      await NotificationService.instance.show(
        id: l.id.hashCode & 0x7FFFFFFF,
        channelId: NotificationChannels.lendingId,
        channelName: 'Lending & Borrowing',
        title: '$action ($dueTxt)',
        body:
            'Remaining: ${MoneyFormatter.format(remaining, symbol: symbol)}.',
      );
    }
  }

  /// Computes live actionable financial alerts for the in-app Alerts & Reminders view.
  static Future<List<InAppAlertItem>> computeActiveAlerts(
    AppDatabase db, {
    DateTime? nowOverride,
  }) async {
    final alerts = <InAppAlertItem>[];
    final now = nowOverride ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final symbol = (await db.getSetting('currency_symbol')) ?? '₹';
    final monthKey =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';

    final budgets = await db.getActiveBudgets();
    final txns = await db.getActiveTransactions();
    final cats = await db.getActiveCategories();
    final accounts = await db.getActiveAccounts();
    final scheduled = await db.getActiveScheduledTxns();
    final lendings = await db.getActiveLendings();
    final catMap = {for (final c in cats) c.id: c};

    // 1. Budget threshold warnings (80% & 100%)
    final monthStartMs = DateTime(now.year, now.month, 1).millisecondsSinceEpoch;
    final monthEndMs = DateTime(now.year, now.month + 1, 1).millisecondsSinceEpoch;
    var overallSpent = 0;
    final spentByCat = <String, int>{};
    final deltas = <String, int>{};

    for (final t in txns) {
      if (t.type == 'expense') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
        if (t.dateTimeMs >= monthStartMs && t.dateTimeMs < monthEndMs) {
          overallSpent += t.amountPaise;
          if (t.categoryId != null) {
            spentByCat[t.categoryId!] =
                (spentByCat[t.categoryId!] ?? 0) + t.amountPaise;
          }
        }
      } else if (t.type == 'income') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) + t.amountPaise;
      } else if (t.type == 'transfer') {
        deltas[t.accountId] = (deltas[t.accountId] ?? 0) - t.amountPaise;
        if (t.toAccountId != null) {
          deltas[t.toAccountId!] = (deltas[t.toAccountId!] ?? 0) + t.amountPaise;
        }
      }
    }

    for (final b in budgets) {
      if (b.monthKey != 'recurring' && b.monthKey != monthKey) continue;
      if (b.limitPaise <= 0) continue;
      final spent =
          b.categoryId == null ? overallSpent : (spentByCat[b.categoryId!] ?? 0);
      final pct = (spent * 100) / b.limitPaise;
      if (pct >= 80) {
        final label = b.categoryId == null
            ? 'Monthly Budget'
            : (catMap[b.categoryId!]?.name ?? 'Category Budget');
        alerts.add(
          InAppAlertItem(
            id: 'budget_${b.id}',
            title: pct >= 100
                ? '$label exceeded (${pct.round()}%)'
                : '$label at ${pct.round()}%',
            subtitle:
                '${MoneyFormatter.format(spent, symbol: symbol)} of ${MoneyFormatter.format(b.limitPaise, symbol: symbol)} spent',
            badge: pct >= 100 ? 'Limit Reached' : '80% Alert',
            route: '/budgets',
            severity: pct >= 100 ? AlertSeverity.urgent : AlertSeverity.warning,
          ),
        );
      }
    }

    // 2. Credit card due within 7 days
    for (final card in accounts) {
      if (card.type != 'credit_card' ||
          !card.billReminderEnabled ||
          card.paymentDueDay == null) {
        continue;
      }
      final balance = card.openingBalancePaise + (deltas[card.id] ?? 0);
      final outstanding = (-balance).clamp(0, 1 << 60);
      if (outstanding <= 0) continue;
      final dueDate = nextDueDateForDay(today, card.paymentDueDay!);
      final daysUntil = dueDate.difference(today).inDays;
      if (daysUntil <= 7) {
        alerts.add(
          InAppAlertItem(
            id: 'cc_${card.id}',
            title: daysUntil == 0
                ? '${card.name} bill due today'
                : '${card.name} bill due in $daysUntil day${daysUntil == 1 ? '' : 's'}',
            subtitle:
                'Outstanding: ${MoneyFormatter.format(outstanding, symbol: symbol)} · Due ${DateFormatter.formatDate(dueDate)}',
            badge: daysUntil <= 3 ? 'Due Soon' : 'Upcoming Bill',
            route: '/account/${card.id}',
            severity:
                daysUntil <= 1 ? AlertSeverity.urgent : AlertSeverity.warning,
          ),
        );
      }
    }

    // 3. Lending / Borrowing overdue or due within 3 days
    for (final l in lendings) {
      if (l.status == 'settled' || l.dueDateMs == null) continue;
      final remaining = (l.amountPaise - l.paidPaise).clamp(0, 1 << 60);
      if (remaining <= 0) continue;
      final dueDt = DateTime.fromMillisecondsSinceEpoch(l.dueDateMs!);
      final dueDay = DateTime(dueDt.year, dueDt.month, dueDt.day);
      final diffDays = dueDay.difference(today).inDays;
      if (diffDays <= 3) {
        final action = l.direction == 'lent'
            ? 'Collect from ${l.personName}'
            : 'Pay ${l.personName}';
        alerts.add(
          InAppAlertItem(
            id: 'lending_${l.id}',
            title: diffDays < 0
                ? '$action · ${diffDays.abs()}d overdue'
                : diffDays == 0
                    ? '$action · due today'
                    : '$action · due in ${diffDays}d',
            subtitle:
                'Remaining: ${MoneyFormatter.format(remaining, symbol: symbol)}',
            badge: diffDays < 0 ? 'Overdue' : 'Lending Due',
            route: '/lending',
            severity:
                diffDays <= 0 ? AlertSeverity.urgent : AlertSeverity.warning,
          ),
        );
      }
    }

    // 4. Scheduled txns due within 48h
    final horizonMs = now.add(const Duration(hours: 48)).millisecondsSinceEpoch;
    for (final s in scheduled) {
      if (!s.isActive || s.nextRunMs > horizonMs) continue;
      final dt = DateTime.fromMillisecondsSinceEpoch(s.nextRunMs);
      alerts.add(
        InAppAlertItem(
          id: 'sched_${s.id}',
          title: 'Scheduled ${s.type}: ${s.title}',
          subtitle:
              '${MoneyFormatter.format(s.amountPaise, symbol: symbol)} on ${DateFormatter.formatDate(dt)}',
          badge: 'Upcoming',
          route: '/scheduled',
          severity: AlertSeverity.info,
        ),
      );
    }

    alerts.sort((a, b) => b.severity.index.compareTo(a.severity.index));
    return alerts;
  }
}
