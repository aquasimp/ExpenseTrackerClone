import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';

enum HomeSectionId { cashFlow, makeItYours, categoryDonut, recentTxns, scheduled, discover }

class HomeSectionConfig {
  const HomeSectionConfig({required this.id, required this.visible});

  final HomeSectionId id;
  final bool visible;

  String get title => switch (id) {
    HomeSectionId.cashFlow => 'Cash Flow Summary',
    HomeSectionId.makeItYours => 'Make It Yours Checklist',
    HomeSectionId.categoryDonut => 'Spending Donut',
    HomeSectionId.recentTxns => 'Recent Transactions',
    HomeSectionId.scheduled => 'Scheduled Transactions',
    HomeSectionId.discover => 'Discover Tips',
  };

  Map<String, dynamic> toJson() => {'id': id.name, 'visible': visible};
}

const List<HomeSectionConfig> kDefaultHomeLayout = [
  HomeSectionConfig(id: HomeSectionId.cashFlow, visible: true),
  HomeSectionConfig(id: HomeSectionId.makeItYours, visible: true),
  HomeSectionConfig(id: HomeSectionId.categoryDonut, visible: true),
  HomeSectionConfig(id: HomeSectionId.recentTxns, visible: true),
  HomeSectionConfig(id: HomeSectionId.scheduled, visible: true),
  HomeSectionConfig(id: HomeSectionId.discover, visible: true),
];

List<HomeSectionConfig> decodeHomeLayout(String? rawJson) {
  if (rawJson == null || rawJson.trim().isEmpty) {
    return List<HomeSectionConfig>.from(kDefaultHomeLayout);
  }
  try {
    final decoded = jsonDecode(rawJson);
    if (decoded is! List) {
      return List<HomeSectionConfig>.from(kDefaultHomeLayout);
    }
    final result = <HomeSectionConfig>[];
    final seen = <HomeSectionId>{};
    for (final entry in decoded) {
      if (entry is! Map) continue;
      final idStr = entry['id'];
      final vis = entry['visible'];
      final id = HomeSectionId.values.where((e) => e.name == idStr).firstOrNull;
      if (id != null && !seen.contains(id)) {
        seen.add(id);
        result.add(HomeSectionConfig(id: id, visible: vis != false));
      }
    }
    for (final fallback in kDefaultHomeLayout) {
      if (!seen.contains(fallback.id)) {
        result.add(fallback);
      }
    }
    return result;
  } catch (_) {
    return List<HomeSectionConfig>.from(kDefaultHomeLayout);
  }
}

String encodeHomeLayout(List<HomeSectionConfig> items) =>
    jsonEncode([for (final item in items) item.toJson()]);

final homeLayoutProvider = Provider<List<HomeSectionConfig>>((ref) {
  final settings = ref.watch(settingsMapProvider);
  return decodeHomeLayout(settings['home_layout_config']);
});

final homeCashFlowVisibleProvider = Provider<bool>((ref) {
  final settings = ref.watch(settingsMapProvider);
  return settings['cash_flow_visible'] != 'false';
});

enum CashFlowRange { thisWeek, thisMonth, thisYear }

extension CashFlowRangeLabel on CashFlowRange {
  String get label => switch (this) {
    CashFlowRange.thisWeek => 'This Week',
    CashFlowRange.thisMonth => 'This Month',
    CashFlowRange.thisYear => 'This Year',
  };
}

({DateTime start, DateTime end}) resolveCashFlowRange(
  CashFlowRange range, {
  int firstDayOfWeek = 1,
  int firstDayOfMonth = 1,
  DateTime? nowOverride,
}) {
  final now = nowOverride ?? DateTime.now();
  switch (range) {
    case CashFlowRange.thisWeek:
      final today = DateTime(now.year, now.month, now.day);
      final delta = (today.weekday - firstDayOfWeek + 7) % 7;
      final start = DateTime(today.year, today.month, today.day - delta);
      return (start: start, end: DateTime(start.year, start.month, start.day + 7));
    case CashFlowRange.thisMonth:
      final day = firstDayOfMonth.clamp(1, 28);
      final month = now.day < day ? now.month - 1 : now.month;
      return (
        start: DateTime(now.year, month, day),
        end: DateTime(now.year, month + 1, day),
      );
    case CashFlowRange.thisYear:
      return (start: DateTime(now.year, 1, 1), end: DateTime(now.year + 1, 1, 1));
  }
}

class MakeItYoursItem {
  const MakeItYoursItem({
    required this.id,
    required this.title,
    required this.completed,
    required this.route,
  });

  final String id;
  final String title;
  final bool completed;
  final String route;
}

List<MakeItYoursItem> evaluateMakeItYoursChecklist({
  required Map<String, String> settings,
  required List<Category> categories,
  required List<Account> accounts,
  required List<Transaction> txns,
  required String profileName,
}) {
  final catDone = settings['categories_customized'] == 'true' || categories.length > 12;
  final accDone = settings['accounts_customized'] == 'true' || accounts.length > 1;
  final alertsDone =
      settings['alerts_configured'] == 'true' ||
      settings['notify_daily_reminder'] == 'true' ||
      settings['notify_weekly_digest'] == 'true';
  final firstTxnDone = txns.isNotEmpty;
  final profileDone =
      profileName != 'Guest User' || (settings['firebase_uid'] ?? '').isNotEmpty;

  return [
    MakeItYoursItem(
      id: 'categories',
      title: 'Make categories yours',
      completed: catDone,
      route: '/categories',
    ),
    MakeItYoursItem(
      id: 'accounts',
      title: 'Add your accounts',
      completed: accDone,
      route: '/accounts',
    ),
    MakeItYoursItem(
      id: 'alerts',
      title: 'Enable personalised alerts',
      completed: alertsDone,
      route: '/notifications',
    ),
    MakeItYoursItem(
      id: 'first_txn',
      title: 'Log your first transaction',
      completed: firstTxnDone,
      route: '/add-transaction?type=expense',
    ),
    MakeItYoursItem(
      id: 'profile',
      title: 'Personalise profile or sign in',
      completed: profileDone,
      route: '/settings',
    ),
  ];
}
