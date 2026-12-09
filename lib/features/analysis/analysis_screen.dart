import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/features/analysis/analysis_sections.dart';
import 'package:gist_money/features/home/home_dashboard_sections.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';
import 'package:gist_money/shared/widgets/donut_chart_painter.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:gist_money/shared/widgets/export_sheet.dart';

enum AnalysisPeriodMode { week, month, year, custom }

class AnalysisScreen extends ConsumerStatefulWidget {
  const AnalysisScreen({super.key});

  @override
  ConsumerState<AnalysisScreen> createState() => _AnalysisScreenState();
}

class _AnalysisScreenState extends ConsumerState<AnalysisScreen> {
  AnalysisPeriodMode _mode = AnalysisPeriodMode.month;
  DateTime _anchor = DateTime.now();
  DateTimeRange? _customRange;
  String? _selectedSliceId;
  bool _compareWithPrev = false;

  ({DateTime start, DateTime end, String title}) _currentRange() {
    final now = DateTime.now();
    switch (_mode) {
      case AnalysisPeriodMode.week:
        final weekday = _anchor.weekday; // 1=Mon..7=Sun
        final start = DateTime(_anchor.year, _anchor.month, _anchor.day)
            .subtract(Duration(days: weekday - 1));
        final end = start.add(const Duration(days: 7));
        final endInclusive = end.subtract(const Duration(days: 1));
        return (
          start: start,
          end: end,
          title:
              '${DateFormatter.formatShortDay(start)} - ${DateFormatter.formatDate(endInclusive)}',
        );
      case AnalysisPeriodMode.month:
        final start = DateTime(_anchor.year, _anchor.month, 1);
        final end = DateTime(_anchor.year, _anchor.month + 1, 1);
        return (
          start: start,
          end: end,
          title: DateFormatter.formatMonthYear(start),
        );
      case AnalysisPeriodMode.year:
        final start = DateTime(_anchor.year, 1, 1);
        final end = DateTime(_anchor.year + 1, 1, 1);
        return (
          start: start,
          end: end,
          title: '${_anchor.year}',
        );
      case AnalysisPeriodMode.custom:
        final range = _customRange ??
            DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: DateTime(now.year, now.month, now.day),
            );
        final start =
            DateTime(range.start.year, range.start.month, range.start.day);
        final end =
            DateTime(range.end.year, range.end.month, range.end.day + 1);
        return (
          start: start,
          end: end,
          title:
              '${DateFormatter.formatShortDay(range.start)} - ${DateFormatter.formatDate(range.end)}',
        );
    }
  }

  void _stepPeriod(int delta) {
    setState(() {
      _selectedSliceId = null;
      switch (_mode) {
        case AnalysisPeriodMode.week:
          _anchor = _anchor.add(Duration(days: 7 * delta));
        case AnalysisPeriodMode.month:
          _anchor = DateTime(_anchor.year, _anchor.month + delta, 1);
        case AnalysisPeriodMode.year:
          _anchor = DateTime(_anchor.year + delta, 1, 1);
        case AnalysisPeriodMode.custom:
          final r = _currentRange();
          final span = r.end.difference(r.start).inDays;
          _customRange = DateTimeRange(
            start: r.start.add(Duration(days: span * delta)),
            end: r.end
                .subtract(const Duration(days: 1))
                .add(Duration(days: span * delta)),
          );
      }
    });
  }

  Future<void> _selectMode(AnalysisPeriodMode next) async {
    if (next == AnalysisPeriodMode.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
        initialDateRange: _customRange ??
            DateTimeRange(
              start: DateTime(now.year, now.month, 1),
              end: DateTime(now.year, now.month, now.day),
            ),
      );
      if (picked != null && mounted) {
        setState(() {
          _customRange = picked;
          _mode = AnalysisPeriodMode.custom;
          _selectedSliceId = null;
        });
      }
      return;
    }
    setState(() {
      _mode = next;
      _selectedSliceId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final currencySymbol = ref.watch(currencySymbolProvider);
    final txns =
        ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final budgets =
        ref.watch(budgetsStreamProvider).asData?.value ?? const [];
    final tags = ref.watch(tagsStreamProvider).asData?.value ?? const [];

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};
    final tagMap = {for (final t in tags) t.id: t};

    final range = _currentRange();
    final prevRange = _previousRange(range);
    final periodTxns = txns
        .where((t) =>
            t.dateTimeMs >= range.start.millisecondsSinceEpoch &&
            t.dateTimeMs < range.end.millisecondsSinceEpoch)
        .toList(growable: false);

    final summary = computePeriodSummary(
      txns: periodTxns,
      categoryMap: catMap,
      start: range.start,
      end: range.end,
    );

    final analytics = computeAdvancedAnalytics(
      allTxns: txns,
      start: range.start,
      end: range.end,
      prevStart: prevRange.start,
      prevEnd: prevRange.end,
      byMonthBuckets: _mode == AnalysisPeriodMode.year,
    );

    final statsAndModes = computePeriodStatsAndPaymentModes(
      periodTxns: periodTxns,
      accountMap: accMap,
      start: range.start,
      end: range.end,
    );

    final periodNoun = switch (_mode) {
      AnalysisPeriodMode.week => 'Week',
      AnalysisPeriodMode.month => 'Month',
      AnalysisPeriodMode.year => 'Year',
      AnalysisPeriodMode.custom => 'Period',
    };

    final tagTotals = _computeTagTotals(periodTxns, tagMap);
    final topPad = MediaQuery.viewPaddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 0),
            sliver: SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Analysis',
                        style: AppTheme.titleStyle(
                          size: 26,
                          weight: FontWeight.w700,
                        ),
                      ),
                      InkWell(
                        onTap: () => ExportSheet.show(
                          context: context,
                          ref: ref,
                          title: range.title,
                          txns: periodTxns,
                        ),
                        customBorder: const CircleBorder(),
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: AppColors.cardBg,
                            shape: BoxShape.circle,
                            border: Border.all(color: AppColors.cardBorder),
                          ),
                          child: const Icon(
                            Icons.download_rounded,
                            color: AppColors.textPrimary,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Segmented Week | Month | Year | Custom matching SS4
                  _PeriodModeBar(
                    selected: _mode,
                    onSelect: _selectMode,
                  ),
                  const SizedBox(height: 14),

                  // Period switcher card matching SS4
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.cardBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          onPressed: () => _stepPeriod(-1),
                          icon: const Icon(
                            Icons.chevron_left_rounded,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                range.title,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.titleStyle(
                                  size: 18,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${summary.transactionCount} TRANSACTION${summary.transactionCount == 1 ? '' : 'S'}',
                                style: AppTheme.bodyStyle(
                                  size: 11.5,
                                  weight: FontWeight.w500,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => _stepPeriod(1),
                          icon: const Icon(
                            Icons.chevron_right_rounded,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (periodTxns.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: 90 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AnalysisEmptyScrollIllustration(size: 112),
                    const SizedBox(height: 20),
                    Text(
                      'No transactions',
                      style: AppTheme.bodyStyle(
                        size: 17,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 118),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  // SPENDING / INCOME / Net Balance summary card matching reference SS2
                  CashFlowSummaryCard(
                    showHeaderRow: false,
                    spendingPaise: summary.expensePaise,
                    incomePaise: summary.incomePaise,
                    netPaise: summary.netPaise,
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 22),

                  // Budget status / Setup prompt matching reference SS2
                  AnalysisBudgetSection(
                    monthDate: DateTime(range.start.year, range.start.month, 1),
                    budgets: budgets,
                    monthTxns: txns,
                    currencySymbol: currencySymbol,
                    periodNoun: periodNoun,
                  ),
                  const SizedBox(height: 22),

                  // Categories section matching reference SS2
                  Text(
                    'Categories',
                    style: AppTheme.titleStyle(
                      size: 19,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (summary.categorySlices.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Text(
                        'No category expenses recorded in this period.',
                        style: AppTheme.bodyStyle(
                          size: 14,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.donutCardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Spending by category',
                            style: AppTheme.titleStyle(
                              size: 16.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SpendingDonutChart(
                            slices: summary.categorySlices
                                .take(7)
                                .map(
                                  (s) => DonutSliceData(
                                    id: s.category.id,
                                    label: s.category.name,
                                    amountPaise: s.totalPaise,
                                    percentage: s.fraction * 100,
                                    color: Color(s.category.colorHex),
                                    iconKey: s.category.iconKey,
                                  ),
                                )
                                .toList(growable: false),
                            selectedSliceId: _selectedSliceId,
                            onSelectSlice: (s) =>
                                setState(() => _selectedSliceId = s?.id),
                            centerSubtitle: 'Total spent',
                            centerTitle: MoneyFormatter.format(
                              summary.expensePaise,
                              symbol: currencySymbol,
                            ),
                            height: 244,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Category breakdown',
                            style: AppTheme.titleStyle(
                              size: 16.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 14),
                          for (var i = 0;
                              i < summary.categorySlices.length;
                              i++) ...[
                            if (i > 0) const SizedBox(height: 14),
                            _CategoryRankRow(
                              slice: summary.categorySlices[i],
                              currencySymbol: currencySymbol,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),

                  // Financial Trends section (unlocked, zero paywall)
                  Text(
                    'Financial Trends',
                    style: AppTheme.titleStyle(
                      size: 19,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _TotalSpendingChartCard(
                    analytics: analytics,
                    totalSpentPaise: summary.expensePaise,
                    periodTitle: range.title,
                    compareLabel: prevRange.label,
                    compareWithPrev: _compareWithPrev,
                    isPeriodOngoing: DateTime.now().isBefore(range.end),
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 14),
                  _PeriodSpendingBarCard(
                    analytics: analytics,
                    title: _mode == AnalysisPeriodMode.year
                        ? 'Month-wise spending'
                        : 'Day-wise spending',
                    compareWithPrev: _compareWithPrev,
                    compareLabel: prevRange.label,
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 12),
                  _CompareToggleCard(
                    label: 'Compare with ${prevRange.label}',
                    value: _compareWithPrev,
                    onChanged: (v) => setState(() => _compareWithPrev = v),
                  ),
                  const SizedBox(height: 22),

                  // Payment modes card matching reference SS1 & SS5
                  AnalysisPaymentModesSection(
                    stats: statsAndModes,
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 22),

                  // Stats (Average Spending & Average Income) matching reference SS1 & SS5
                  AnalysisStatsSection(
                    stats: statsAndModes,
                    currencySymbol: currencySymbol,
                  ),

                  if (tagTotals.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.cardBg,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Tag-wise spending',
                            style: AppTheme.titleStyle(
                              size: 16.5,
                              weight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (var i = 0; i < tagTotals.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: Color(tagTotals[i].tag.colorHex),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    tagTotals[i].tag.emoji != null
                                        ? '${tagTotals[i].tag.name} ${tagTotals[i].tag.emoji}'
                                        : tagTotals[i].tag.name,
                                    style: AppTheme.bodyStyle(size: 14.5),
                                  ),
                                ),
                                Text(
                                  MoneyFormatter.format(
                                    tagTotals[i].amountPaise,
                                    symbol: currencySymbol,
                                  ),
                                  style: AppTheme.amountStyle(
                                    size: 14.5,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ]),
              ),
            ),
        ],
      ),
    );
  }

  ({DateTime start, DateTime end, String label}) _previousRange(
    ({DateTime start, DateTime end, String title}) current,
  ) {
    switch (_mode) {
      case AnalysisPeriodMode.week:
        final prevStart = current.start.subtract(const Duration(days: 7));
        return (
          start: prevStart,
          end: current.start,
          label: 'previous week',
        );
      case AnalysisPeriodMode.month:
        final prevStart =
            DateTime(current.start.year, current.start.month - 1, 1);
        return (
          start: prevStart,
          end: current.start,
          label: DateFormatter.formatMonthYear(prevStart),
        );
      case AnalysisPeriodMode.year:
        final prevStart = DateTime(current.start.year - 1, 1, 1);
        return (
          start: prevStart,
          end: current.start,
          label: '${prevStart.year}',
        );
      case AnalysisPeriodMode.custom:
        final span = current.end.difference(current.start);
        final prevStart = current.start.subtract(span);
        return (
          start: prevStart,
          end: current.start,
          label: 'previous period',
        );
    }
  }

  List<({Tag tag, int amountPaise})> _computeTagTotals(
    List<Transaction> periodTxns,
    Map<String, Tag> tagMap,
  ) {
    final totals = <String, int>{};
    for (final t in periodTxns) {
      if (t.type != 'expense') continue;
      for (final tagId in decodeTagIds(t.tagIdsJson)) {
        if (!tagMap.containsKey(tagId)) continue;
        totals[tagId] = (totals[tagId] ?? 0) + t.amountPaise;
      }
    }
    return totals.entries
        .map((e) => (tag: tagMap[e.key]!, amountPaise: e.value))
        .toList()
      ..sort((a, b) => b.amountPaise.compareTo(a.amountPaise));
  }
}

class _PeriodModeBar extends StatelessWidget {
  const _PeriodModeBar({
    required this.selected,
    required this.onSelect,
  });

  final AnalysisPeriodMode selected;
  final ValueChanged<AnalysisPeriodMode> onSelect;

  @override
  Widget build(BuildContext context) {
    const items = [
      (AnalysisPeriodMode.week, 'Week'),
      (AnalysisPeriodMode.month, 'Month'),
      (AnalysisPeriodMode.year, 'Year'),
      (AnalysisPeriodMode.custom, 'Custom'),
    ];
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(item.$1),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: selected == item.$1
                        ? AppColors.pillActive
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    item.$2,
                    style: AppTheme.titleStyle(
                      size: 14,
                      weight: selected == item.$1
                          ? FontWeight.w600
                          : FontWeight.w500,
                      color: selected == item.$1
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _CategoryRankRow extends StatelessWidget {
  const _CategoryRankRow({
    required this.slice,
    required this.currencySymbol,
  });

  final CategorySliceSummary slice;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final color = Color(slice.category.colorHex);
    final pct = (slice.fraction * 100).toStringAsFixed(1);

    return Column(
      children: [
        Row(
          children: [
            CategoryIconBadge(
              iconKey: slice.category.iconKey,
              color: color,
              size: 38,
              iconSize: 18,
              borderRadius: 12,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    slice.category.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.titleStyle(
                      size: 15,
                      weight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '${slice.transactionCount} txn${slice.transactionCount == 1 ? '' : 's'} · $pct%',
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              MoneyFormatter.format(slice.totalPaise, symbol: currencySymbol),
              style: AppTheme.amountStyle(
                size: 15,
                weight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: slice.fraction.clamp(0.0, 1.0),
            minHeight: 6,
            backgroundColor: AppColors.scaffoldBg,
            color: color,
          ),
        ),
      ],
    );
  }
}

String _compactAxisRupees(double rupees, String symbol) {
  if (rupees >= 100000) {
    final l = rupees / 100000;
    return '$symbol${l.toStringAsFixed(l >= 10 ? 0 : 1)}L';
  }
  if (rupees >= 1000) {
    final k = rupees / 1000;
    return '$symbol${k.toStringAsFixed(k >= 10 ? 0 : 1)}k';
  }
  if (rupees == 0) return '0';
  return '$symbol${rupees.round()}';
}

class _TotalSpendingChartCard extends StatelessWidget {
  const _TotalSpendingChartCard({
    required this.analytics,
    required this.totalSpentPaise,
    required this.periodTitle,
    required this.compareLabel,
    required this.compareWithPrev,
    required this.isPeriodOngoing,
    required this.currencySymbol,
  });

  final AdvancedAnalyticsData analytics;
  final int totalSpentPaise;
  final String periodTitle;
  final String compareLabel;
  final bool compareWithPrev;
  final bool isPeriodOngoing;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    final actualCount = analytics.elapsedBuckets.clamp(1, analytics.bucketCount);
    final actualSpots = <FlSpot>[
      for (var i = 0; i < actualCount; i++)
        FlSpot(i.toDouble(), analytics.cumulativeExpensePaise[i] / 100.0),
    ];

    final predSpots = <FlSpot>[
      if (actualCount < analytics.bucketCount)
        for (var i = actualCount - 1; i < analytics.bucketCount; i++)
          FlSpot(i.toDouble(), analytics.predictionPointsPaise[i] / 100.0),
    ];

    final prevSpots = <FlSpot>[
      if (compareWithPrev)
        for (var i = 0; i < analytics.bucketCount; i++)
          FlSpot(i.toDouble(), analytics.prevCumulativeExpensePaise[i] / 100.0),
    ];

    var maxRupees = 100.0;
    for (final p in analytics.cumulativeExpensePaise) {
      maxRupees = math.max(maxRupees, p / 100.0);
    }
    for (final p in analytics.predictionPointsPaise) {
      maxRupees = math.max(maxRupees, p / 100.0);
    }
    if (compareWithPrev) {
      for (final p in analytics.prevCumulativeExpensePaise) {
        maxRupees = math.max(maxRupees, p / 100.0);
      }
    }
    final topY = (maxRupees * 1.18).ceilToDouble();
    final yInterval = math.max(1.0, topY / 3.0);
    final xStep = analytics.bucketCount > 16
        ? 5.0
        : analytics.bucketCount > 8
            ? 2.0
            : 1.0;

    final prevTotal = analytics.prevCumulativeExpensePaise.isNotEmpty
        ? analytics.prevCumulativeExpensePaise.last
        : 0;
    final deltaPaise = totalSpentPaise - prevTotal;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total spending',
                      style: AppTheme.titleStyle(
                        size: 16.5,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (compareWithPrev) ...[
                      const SizedBox(height: 2),
                      Text(
                        deltaPaise == 0
                            ? 'Same as $compareLabel'
                            : deltaPaise > 0
                                ? '+${MoneyFormatter.format(deltaPaise, symbol: currencySymbol)} vs $compareLabel'
                                : '-${MoneyFormatter.format(deltaPaise.abs(), symbol: currencySymbol)} vs $compareLabel',
                        style: AppTheme.bodyStyle(
                          size: 12,
                          color: deltaPaise > 0
                              ? AppColors.expense
                              : AppColors.income,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Text(
                MoneyFormatter.format(totalSpentPaise, symbol: currencySymbol),
                style: AppTheme.amountStyle(
                  size: 17,
                  weight: FontWeight.w700,
                  color: AppColors.income,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          RepaintBoundary(
            child: SizedBox(
              height: 190,
              child: LineChart(
                LineChartData(
                  minX: 0,
                  maxX: math.max(1.0, (analytics.bucketCount - 1).toDouble()),
                  minY: 0,
                  maxY: topY,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.cardBorder,
                      strokeWidth: 0.9,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        interval: yInterval,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            _compactAxisRupees(val, currencySymbol),
                            style: AppTheme.bodyStyle(
                              size: 10,
                              color: AppColors.textSubtle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 24,
                        interval: xStep,
                        getTitlesWidget: (val, meta) {
                          final idx = val.round();
                          if (idx < 0 || idx >= analytics.bucketLabels.length) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              analytics.bucketLabels[idx],
                              style: AppTheme.bodyStyle(
                                size: 10,
                                color: AppColors.textSubtle,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineTouchData: LineTouchData(
                    touchTooltipData: LineTouchTooltipData(
                      getTooltipColor: (_) => AppColors.surfaceElevated,
                      getTooltipItems: (touchedSpots) {
                        return touchedSpots.map((spot) {
                          final paise = (spot.y * 100).round();
                          final idx = spot.x.round().clamp(
                                0,
                                analytics.bucketLabels.length - 1,
                              );
                          final label = analytics.bucketLabels[idx];
                          return LineTooltipItem(
                            '$label: ${MoneyFormatter.format(paise, symbol: currencySymbol)}',
                            AppTheme.bodyStyle(
                              size: 12,
                              weight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          );
                        }).toList(growable: false);
                      },
                    ),
                  ),
                  lineBarsData: [
                    if (prevSpots.isNotEmpty)
                      LineChartBarData(
                        spots: prevSpots,
                        color: AppColors.textSubtle,
                        barWidth: 1.8,
                        dashArray: [4, 4],
                        dotData: const FlDotData(show: false),
                      ),
                    if (predSpots.isNotEmpty)
                      LineChartBarData(
                        spots: predSpots,
                        color: AppColors.textSecondary.withValues(alpha: 0.75),
                        barWidth: 2,
                        dashArray: [6, 5],
                        dotData: const FlDotData(show: false),
                      ),
                    LineChartBarData(
                      spots: actualSpots,
                      color: AppColors.income,
                      barWidth: 2.5,
                      isStrokeCapRound: true,
                      dotData: FlDotData(
                        show: true,
                        getDotPainter: (spot, _, _, _) => FlDotCirclePainter(
                          radius: actualSpots.length > 15 ? 2.4 : 3.4,
                          color: AppColors.income,
                          strokeWidth: 1.2,
                          strokeColor: AppColors.cardBg,
                        ),
                      ),
                      belowBarData: BarAreaData(
                        show: true,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            AppColors.income.withValues(alpha: 0.22),
                            AppColors.income.withValues(alpha: 0.0),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(
                Icons.auto_graph_rounded,
                size: 16,
                color: AppColors.income,
              ),
              const SizedBox(width: 6),
              Text(
                'Prediction',
                style: AppTheme.titleStyle(
                  size: 13.5,
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            isPeriodOngoing
                ? 'Based on your past trends, your total spending by the end of $periodTitle will be ${MoneyFormatter.format(analytics.predictedTotalPaise, symbol: currencySymbol)}.'
                : 'Total spending in $periodTitle finished at ${MoneyFormatter.format(totalSpentPaise, symbol: currencySymbol)}.',
            style: AppTheme.bodyStyle(
              size: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _PeriodSpendingBarCard extends StatelessWidget {
  const _PeriodSpendingBarCard({
    required this.analytics,
    required this.title,
    required this.compareWithPrev,
    required this.compareLabel,
    required this.currencySymbol,
  });

  final AdvancedAnalyticsData analytics;
  final String title;
  final bool compareWithPrev;
  final String compareLabel;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    var maxRupees = 100.0;
    for (final d in analytics.dailyExpensePaise) {
      maxRupees = math.max(maxRupees, d / 100.0);
    }
    if (compareWithPrev) {
      for (final d in analytics.prevDailyExpensePaise) {
        maxRupees = math.max(maxRupees, d / 100.0);
      }
    }
    final avgRupees = analytics.averageDailyPaise / 100.0;
    maxRupees = math.max(maxRupees, avgRupees);
    final topY = (maxRupees * 1.18).ceilToDouble();
    final yInterval = math.max(1.0, topY / 3.0);
    final rodWidth = analytics.bucketCount > 20
        ? (compareWithPrev ? 3.5 : 5.5)
        : (compareWithPrev ? 8.0 : 13.0);
    final xLabelMod = analytics.bucketCount > 20
        ? 5
        : analytics.bucketCount > 10
            ? 2
            : 1;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: AppTheme.titleStyle(
                    size: 16.5,
                    weight: FontWeight.w600,
                  ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.surfaceElevated,
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  'Average: ${MoneyFormatter.format(analytics.averageDailyPaise, symbol: currencySymbol)}',
                  style: AppTheme.bodyStyle(
                    size: 11.5,
                    weight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          if (compareWithPrev) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                _LegendDot(color: AppColors.income, label: 'Current'),
                const SizedBox(width: 14),
                _LegendDot(
                  color: AppColors.textSubtle.withValues(alpha: 0.75),
                  label: compareLabel,
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          RepaintBoundary(
            child: SizedBox(
              height: 185,
              child: BarChart(
                BarChartData(
                  minY: 0,
                  maxY: topY,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    horizontalInterval: yInterval,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.cardBorder,
                      strokeWidth: 0.9,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  extraLinesData: ExtraLinesData(
                    horizontalLines: [
                      if (analytics.averageDailyPaise > 0)
                        HorizontalLine(
                          y: avgRupees,
                          color: AppColors.textSecondary.withValues(alpha: 0.85),
                          strokeWidth: 1.3,
                          dashArray: [5, 4],
                          label: HorizontalLineLabel(
                            show: true,
                            alignment: Alignment.topRight,
                            labelResolver: (_) => 'AVERAGE',
                            style: AppTheme.bodyStyle(
                              size: 9.5,
                              weight: FontWeight.w700,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                    ],
                  ),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 48,
                        interval: yInterval,
                        getTitlesWidget: (val, meta) => SideTitleWidget(
                          meta: meta,
                          child: Text(
                            _compactAxisRupees(val, currencySymbol),
                            style: AppTheme.bodyStyle(
                              size: 10,
                              color: AppColors.textSubtle,
                            ),
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 22,
                        getTitlesWidget: (val, meta) {
                          final idx = val.toInt();
                          if (idx < 0 ||
                              idx >= analytics.bucketLabels.length ||
                              idx % xLabelMod != 0) {
                            return const SizedBox.shrink();
                          }
                          return SideTitleWidget(
                            meta: meta,
                            child: Text(
                              analytics.bucketLabels[idx],
                              style: AppTheme.bodyStyle(
                                size: 10,
                                color: AppColors.textSubtle,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barTouchData: BarTouchData(
                    touchTooltipData: BarTouchTooltipData(
                      getTooltipColor: (_) => AppColors.surfaceElevated,
                      getTooltipItem: (group, _, rod, _) {
                        final idx = group.x;
                        final label = idx >= 0 &&
                                idx < analytics.bucketLabels.length
                            ? analytics.bucketLabels[idx]
                            : '';
                        final paise = (rod.toY * 100).round();
                        return BarTooltipItem(
                          '$label: ${MoneyFormatter.format(paise, symbol: currencySymbol)}',
                          AppTheme.bodyStyle(
                            size: 12,
                            weight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        );
                      },
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < analytics.bucketCount; i++)
                      BarChartGroupData(
                        x: i,
                        barsSpace: 2,
                        barRods: [
                          BarChartRodData(
                            toY: analytics.dailyExpensePaise[i] / 100.0,
                            color: AppColors.income,
                            width: rodWidth,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                          if (compareWithPrev)
                            BarChartRodData(
                              toY: analytics.prevDailyExpensePaise[i] / 100.0,
                              color:
                                  AppColors.textSubtle.withValues(alpha: 0.65),
                              width: rodWidth,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTheme.bodyStyle(
            size: 11.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _CompareToggleCard extends StatelessWidget {
  const _CompareToggleCard({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.compare_arrows_rounded,
            size: 20,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              label,
              style: AppTheme.bodyStyle(
                size: 14.5,
                weight: FontWeight.w500,
              ),
            ),
          ),
          Switch.adaptive(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
