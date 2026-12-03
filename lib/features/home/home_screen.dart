import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/home_dashboard_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/features/home/home_dashboard_sections.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';
import 'package:gist_money/shared/widgets/donut_chart_painter.dart';
import 'package:gist_money/shared/widgets/transaction_list_tile.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  String? _selectedSliceId;
  CashFlowRange _cashFlowRange = CashFlowRange.thisMonth;

  @override
  Widget build(BuildContext context) {
    final profileName = ref.watch(profileNameProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);
    final settings = ref.watch(settingsMapProvider);
    final txnsAsync = ref.watch(transactionsStreamProvider);
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final scheduledRules =
        ref.watch(scheduledTxnsStreamProvider).asData?.value ?? const [];
    final firstDow = ref.watch(firstDayOfWeekProvider);
    final datePattern = ref.watch(dateFormatPatternProvider);
    final cashFlowVisible = ref.watch(homeCashFlowVisibleProvider);
    final layout = ref.watch(homeLayoutProvider);

    final txns = txnsAsync.asData?.value ?? const [];
    final isLoading = txnsAsync.isLoading && !txnsAsync.hasValue;

    final now = DateTime.now();
    final greeting = DateFormatter.greetingForHour(now.hour);
    final topPad = MediaQuery.viewPaddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : txns.isEmpty
              ? _HomeEmptyState(
                  topPad: topPad,
                  greeting: greeting,
                  profileName: profileName,
                  onSearch: () => context.push('/transactions?focus=1'),
                  onAddExpense: () => context.push('/add-transaction?type=expense'),
                  onImport: () => context.push('/import'),
                )
              : _HomePopulatedState(
                  topPad: topPad,
                  greeting: greeting,
                  profileName: profileName,
                  currencySymbol: currencySymbol,
                  settings: settings,
                  txns: txns,
                  categories: categories,
                  accounts: accounts,
                  scheduledRules: scheduledRules,
                  firstDow: firstDow,
                  datePattern: datePattern,
                  cashFlowVisible: cashFlowVisible,
                  cashFlowRange: _cashFlowRange,
                  layout: layout,
                  selectedSliceId: _selectedSliceId,
                  onSelectRange: (r) => setState(() => _cashFlowRange = r),
                  onToggleCashFlowVisibility: () {
                    ref.read(appDatabaseProvider).setSetting(
                          'cash_flow_visible',
                          cashFlowVisible ? 'false' : 'true',
                        );
                  },
                  onSearch: () => context.push('/transactions?focus=1'),
                  onSelectSlice: (slice) {
                    setState(() => _selectedSliceId = slice?.id);
                  },
                  onCustomize: () => showCustomizeHomeSheet(context, ref, layout),
                ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.profileName,
    required this.onSearch,
  });

  final String greeting;
  final String profileName;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            color: Color(0xFF3E4556),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.person_rounded,
            color: Color(0xFFE7EAF0),
            size: 30,
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                greeting,
                style: AppTheme.bodyStyle(
                  size: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                profileName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.titleStyle(
                  size: 22,
                  weight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: onSearch,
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
              Icons.search_rounded,
              color: AppColors.textPrimary,
              size: 20,
            ),
          ),
        ),
      ],
    );
  }
}

/// Exact visual replication of SS6 when the user has 0 transactions.
class _HomeEmptyState extends StatelessWidget {
  const _HomeEmptyState({
    required this.topPad,
    required this.greeting,
    required this.profileName,
    required this.onSearch,
    required this.onAddExpense,
    required this.onImport,
  });

  final double topPad;
  final String greeting;
  final String profileName;
  final VoidCallback onSearch;
  final VoidCallback onAddExpense;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 118),
      child: Column(
        children: [
          _HomeHeader(
            greeting: greeting,
            profileName: profileName,
            onSearch: onSearch,
          ),
          const SizedBox(height: 16),
          // Dimmed preview donut card + stacked demo transaction cards with bottom fade
          Stack(
            children: [
              Column(
                children: [
                  Opacity(
                    opacity: 0.72,
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.donutCardBg,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: AppColors.cardBorder.withValues(alpha: 0.7),
                        ),
                      ),
                      child: const SpendingDonutChart(
                        slices: SpendingDonutChart.demoEmptySlices,
                        height: 238,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _DemoStackedCards(),
                ],
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                height: 98,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.scaffoldBg.withValues(alpha: 0.0),
                          AppColors.scaffoldBg.withValues(alpha: 0.80),
                          AppColors.scaffoldBg,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Start with your first expense.',
            textAlign: TextAlign.center,
            style: AppTheme.titleStyle(
              size: 22,
              weight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              'Add something you spent today and start seeing your spending take shape.',
              textAlign: TextAlign.center,
              style: AppTheme.bodyStyle(
                size: 14.5,
                color: AppColors.textSecondary,
                height: 1.4,
              ),
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryButtonBg,
                foregroundColor: AppColors.primaryButtonFg,
                shape: const StadiumBorder(),
              ),
              onPressed: onAddExpense,
              child: Text(
                '+  Add an expense',
                style: AppTheme.titleStyle(
                  size: 16.5,
                  weight: FontWeight.w700,
                  color: AppColors.primaryButtonFg,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onImport,
            style: TextButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            ),
            child: Text(
              'Import transactions',
              style: AppTheme.titleStyle(
                size: 15,
                weight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DemoStackedCards extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 176,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            top: 98,
            left: 28,
            right: 28,
            child: Opacity(
              opacity: 0.42,
              child: _demoCard(
                iconKey: 'utensils',
                color: AppColors.catAmber,
                title: 'Groceries',
                subtitle: '',
                amount: '-₹2,400',
              ),
            ),
          ),
          Positioned(
            top: 52,
            left: 14,
            right: 14,
            child: Opacity(
              opacity: 0.65,
              child: _demoCard(
                iconKey: 'rent',
                color: AppColors.catDarkTeal,
                title: 'Housing',
                subtitle: 'Rent',
                amount: '-₹18,000',
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Opacity(
              opacity: 0.88,
              child: _demoCard(
                iconKey: 'entertainment',
                color: AppColors.catGreen,
                title: 'Netflix',
                subtitle: 'Entertainment',
                amount: '-₹649',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _demoCard({
    required String iconKey,
    required Color color,
    required String title,
    required String subtitle,
    required String amount,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          CategoryIconBadge(
            iconKey: iconKey,
            color: color,
            size: 40,
            iconSize: 19,
            borderRadius: 12,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTheme.titleStyle(size: 15.5, weight: FontWeight.w600),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    subtitle,
                    style: AppTheme.bodyStyle(
                      size: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            amount,
            style: AppTheme.amountStyle(
              size: 15.5,
              weight: FontWeight.w600,
              color: AppColors.expense,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomePopulatedState extends StatelessWidget {
  const _HomePopulatedState({
    required this.topPad,
    required this.greeting,
    required this.profileName,
    required this.currencySymbol,
    required this.settings,
    required this.txns,
    required this.categories,
    required this.accounts,
    required this.scheduledRules,
    required this.firstDow,
    required this.datePattern,
    required this.cashFlowVisible,
    required this.cashFlowRange,
    required this.layout,
    required this.selectedSliceId,
    required this.onSelectRange,
    required this.onToggleCashFlowVisibility,
    required this.onSearch,
    required this.onSelectSlice,
    required this.onCustomize,
  });

  final double topPad;
  final String greeting;
  final String profileName;
  final String currencySymbol;
  final Map<String, String> settings;
  final List<Transaction> txns;
  final List<Category> categories;
  final List<Account> accounts;
  final List<ScheduledTxn> scheduledRules;
  final int firstDow;
  final String datePattern;
  final bool cashFlowVisible;
  final CashFlowRange cashFlowRange;
  final List<HomeSectionConfig> layout;
  final String? selectedSliceId;
  final ValueChanged<CashFlowRange> onSelectRange;
  final VoidCallback onToggleCashFlowVisibility;
  final VoidCallback onSearch;
  final ValueChanged<DonutSliceData?> onSelectSlice;
  final VoidCallback onCustomize;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final cfBounds = resolveCashFlowRange(
      cashFlowRange,
      firstDayOfWeek: firstDow,
      nowOverride: now,
    );
    final cfSummary = computePeriodSummary(
      txns: txns,
      categoryMap: catMap,
      start: cfBounds.start,
      end: cfBounds.end,
    );

    final monthSummary = computePeriodSummary(
      txns: txns,
      categoryMap: catMap,
      start: monthStart,
      end: monthEnd,
    );

    final slices = _buildDonutSlices(monthSummary.categorySlices);
    final selectedSlice = selectedSliceId == null
        ? null
        : slices.where((s) => s.id == selectedSliceId).firstOrNull;

    final checklist = evaluateMakeItYoursChecklist(
      settings: settings,
      categories: categories,
      accounts: accounts,
      txns: txns,
      profileName: profileName,
    );

    final recent = txns.take(6).toList(growable: false);
    final children = <Widget>[
      _HomeHeader(
        greeting: greeting,
        profileName: profileName,
        onSearch: onSearch,
      ),
    ];

    for (final sec in layout) {
      if (!sec.visible) continue;
      final widget = switch (sec.id) {
        HomeSectionId.cashFlow => CashFlowSummaryCard(
            spendingPaise: cfSummary.expensePaise,
            incomePaise: cfSummary.incomePaise,
            netPaise: cfSummary.netPaise,
            currencySymbol: currencySymbol,
            balancesVisible: cashFlowVisible,
            onToggleVisibility: onToggleCashFlowVisibility,
            selectedRange: cashFlowRange,
            onSelectRange: onSelectRange,
            onTapNetBalance: () => _showNetBalanceBreakdown(context, cfSummary),
          ),
        HomeSectionId.makeItYours => MakeItYoursCard(items: checklist),
        HomeSectionId.categoryDonut => _buildDonutCard(
            now,
            monthSummary,
            slices,
            selectedSlice,
          ),
        HomeSectionId.recentTxns => _buildRecentSection(
            context,
            recent,
            catMap,
            accMap,
          ),
        HomeSectionId.scheduled => HomeScheduledCard(
            rules: scheduledRules,
            catMap: catMap,
            currencySymbol: currencySymbol,
            datePattern: datePattern,
          ),
        HomeSectionId.discover => const HomeDiscoverSection(),
      };
      children.add(const SizedBox(height: 18));
      children.add(widget);
    }

    children.addAll([
      const SizedBox(height: 22),
      Center(
        child: Material(
          color: const Color(0xFF232730),
          shape: const StadiumBorder(
            side: BorderSide(color: AppColors.cardBorder),
          ),
          child: InkWell(
            onTap: onCustomize,
            customBorder: const StadiumBorder(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.notes_rounded,
                    size: 18,
                    color: AppColors.textPrimary,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Customize',
                    style: AppTheme.titleStyle(size: 15, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);

    return ListView(
      padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 118),
      children: children,
    );
  }

  void _showNetBalanceBreakdown(BuildContext context, PeriodSummary summary) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          24 + MediaQuery.viewPaddingOf(ctx).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Net Cash Flow (${cashFlowRange.label})',
              style: AppTheme.titleStyle(size: 18, weight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            Text(
              'Net Balance = Income (${MoneyFormatter.format(summary.incomePaise, symbol: currencySymbol)}) − Spending (${MoneyFormatter.format(summary.expensePaise, symbol: currencySymbol)}) = ${MoneyFormatter.format(summary.netPaise, symbol: currencySymbol, showPlusSign: true)}.',
              style: AppTheme.bodyStyle(
                size: 14,
                color: AppColors.textSecondary,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 46,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryButtonBg,
                  foregroundColor: AppColors.primaryButtonFg,
                  shape: const StadiumBorder(),
                ),
                onPressed: () {
                  Navigator.pop(ctx);
                  context.go('/analysis');
                },
                child: const Text('Open Full Analysis'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDonutCard(
    DateTime now,
    PeriodSummary summary,
    List<DonutSliceData> slices,
    DonutSliceData? selectedSlice,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.donutCardBg,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                DateFormatter.formatMonthYear(now),
                style: AppTheme.titleStyle(
                  size: 16,
                  weight: FontWeight.w600,
                ),
              ),
              Text(
                selectedSlice != null
                    ? '${selectedSlice.label}: ${MoneyFormatter.format(selectedSlice.amountPaise, symbol: currencySymbol)}'
                    : 'Spent: ${MoneyFormatter.format(summary.expensePaise, symbol: currencySymbol)}',
                style: AppTheme.amountStyle(
                  size: 14,
                  weight: FontWeight.w600,
                  color: selectedSlice?.color ?? AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (slices.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 34),
              child: Column(
                children: [
                  const Icon(
                    Icons.pie_chart_outline_rounded,
                    size: 38,
                    color: AppColors.textSubtle,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No expenses in ${DateFormatter.formatMonthYear(now)}',
                    style: AppTheme.bodyStyle(
                      size: 14,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            SpendingDonutChart(
              slices: slices,
              selectedSliceId: selectedSliceId,
              onSelectSlice: onSelectSlice,
              centerSubtitle: 'Total spent',
              centerTitle: MoneyFormatter.format(
                summary.expensePaise,
                symbol: currencySymbol,
              ),
              height: 238,
            ),
        ],
      ),
    );
  }

  Widget _buildRecentSection(
    BuildContext context,
    List<Transaction> recent,
    Map<String, Category> catMap,
    Map<String, Account> accMap,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent transactions',
              style: AppTheme.titleStyle(
                size: 18,
                weight: FontWeight.w600,
              ),
            ),
            TextButton(
              onPressed: () => context.push('/transactions'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.textSecondary,
              ),
              child: Text(
                'See all',
                style: AppTheme.bodyStyle(
                  size: 13.5,
                  weight: FontWeight.w500,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        for (var i = 0; i < recent.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          TransactionListTile(
            key: ValueKey(recent[i].id),
            transaction: recent[i],
            category: catMap[recent[i].categoryId],
            account: accMap[recent[i].accountId],
            toAccount: recent[i].toAccountId != null
                ? accMap[recent[i].toAccountId]
                : null,
            currencySymbol: currencySymbol,
            onTap: () => context.push('/edit-transaction/${recent[i].id}'),
          ),
        ],
      ],
    );
  }

  List<DonutSliceData> _buildDonutSlices(List<CategorySliceSummary> list) {
    if (list.isEmpty) return const [];
    if (list.length <= 7) {
      return list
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
          .toList(growable: false);
    }

    final top = list.take(6).toList();
    final rest = list.skip(6);
    final restTotal = rest.fold<int>(0, (sum, s) => sum + s.totalPaise);
    final restFrac = rest.fold<double>(0, (sum, s) => sum + s.fraction);
    return [
      ...top.map(
        (s) => DonutSliceData(
          id: s.category.id,
          label: s.category.name,
          amountPaise: s.totalPaise,
          percentage: s.fraction * 100,
          color: Color(s.category.colorHex),
          iconKey: s.category.iconKey,
        ),
      ),
      DonutSliceData(
        id: '_other_slice',
        label: 'Other categories',
        amountPaise: restTotal,
        percentage: restFrac * 100,
        color: AppColors.textSecondary,
        iconKey: 'others',
      ),
    ];
  }
}
