import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/csv_service.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';
import 'package:gist_money/shared/widgets/donut_chart_painter.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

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
    final tags = ref.watch(tagsStreamProvider).asData?.value ?? const [];

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};
    final tagMap = {for (final t in tags) t.id: t};

    final range = _currentRange();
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
                        onTap: () => _exportPeriodCsv(
                          periodTxns,
                          catMap,
                          accMap,
                          tagMap,
                          range.title,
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
                padding: const EdgeInsets.only(bottom: 90),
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
                  // Income / Expense / Net summary card
                  _IncomeExpenseNetCard(
                    incomePaise: summary.incomePaise,
                    expensePaise: summary.expensePaise,
                    netPaise: summary.netPaise,
                    currencySymbol: currencySymbol,
                  ),
                  const SizedBox(height: 16),

                  if (summary.categorySlices.isNotEmpty) ...[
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
                    const SizedBox(height: 16),

                    // Ranked category breakdown card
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

                  if (tagTotals.isNotEmpty) ...[
                    const SizedBox(height: 16),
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

  Future<void> _exportPeriodCsv(
    List<Transaction> periodTxns,
    Map<String, Category> catMap,
    Map<String, Account> accMap,
    Map<String, Tag> tagMap,
    String periodTitle,
  ) async {
    if (periodTxns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No transactions in this period to export')),
      );
      return;
    }
    final csvStr = CsvService.exportTransactionsCsv(
      txns: periodTxns,
      categoryMap: catMap,
      accountMap: accMap,
      tagMap: tagMap,
      decodeTags: decodeTagIds,
    );
    final dir = await getTemporaryDirectory();
    final safeTitle = periodTitle.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final path = p.join(dir.path, 'gist_money_$safeTitle.csv');
    await File(path).writeAsString(csvStr);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'text/csv')],
        text: 'Gist Money export ($periodTitle)',
      ),
    );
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

class _IncomeExpenseNetCard extends StatelessWidget {
  const _IncomeExpenseNetCard({
    required this.incomePaise,
    required this.expensePaise,
    required this.netPaise,
    required this.currencySymbol,
  });

  final int incomePaise;
  final int expensePaise;
  final int netPaise;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          _col('Income', incomePaise, AppColors.income),
          Container(width: 1, height: 34, color: AppColors.cardBorder),
          _col('Expense', expensePaise, AppColors.expense),
          Container(width: 1, height: 34, color: AppColors.cardBorder),
          _col(
            'Net',
            netPaise,
            netPaise >= 0 ? AppColors.income : AppColors.expense,
            showPlus: true,
          ),
        ],
      ),
    );
  }

  Widget _col(String label, int amount, Color color, {bool showPlus = false}) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: AppTheme.bodyStyle(size: 12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            MoneyFormatter.format(
              amount,
              symbol: currencySymbol,
              showPlusSign: showPlus,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.amountStyle(
              size: 15,
              weight: FontWeight.w700,
              color: color,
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
