import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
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

  @override
  Widget build(BuildContext context) {
    final profileName = ref.watch(profileNameProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);
    final txnsAsync = ref.watch(transactionsStreamProvider);
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];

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
                  onAddExpense: () => context.push('/add-transaction?type=expense'),
                  onImport: () => context.push('/import'),
                )
              : _HomePopulatedState(
                  topPad: topPad,
                  greeting: greeting,
                  profileName: profileName,
                  currencySymbol: currencySymbol,
                  txns: txns,
                  categories: categories,
                  accounts: accounts,
                  selectedSliceId: _selectedSliceId,
                  onSelectSlice: (slice) {
                    setState(() => _selectedSliceId = slice?.id);
                  },
                ),
    );
  }
}

class _HomeHeader extends StatelessWidget {
  const _HomeHeader({
    required this.greeting,
    required this.profileName,
  });

  final String greeting;
  final String profileName;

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
                  size: 14.5,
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
    required this.onAddExpense,
    required this.onImport,
  });

  final double topPad;
  final String greeting;
  final String profileName;
  final VoidCallback onAddExpense;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 118),
      child: Column(
        children: [
          _HomeHeader(greeting: greeting, profileName: profileName),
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
    required this.txns,
    required this.categories,
    required this.accounts,
    required this.selectedSliceId,
    required this.onSelectSlice,
  });

  final double topPad;
  final String greeting;
  final String profileName;
  final String currencySymbol;
  final List<Transaction> txns;
  final List<Category> categories;
  final List<Account> accounts;
  final String? selectedSliceId;
  final ValueChanged<DonutSliceData?> onSelectSlice;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final monthStart = DateTime(now.year, now.month, 1);
    final monthEnd = DateTime(now.year, now.month + 1, 1);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final summary = computePeriodSummary(
      txns: txns,
      categoryMap: catMap,
      start: monthStart,
      end: monthEnd,
    );

    final slices = _buildDonutSlices(summary.categorySlices);
    final selectedSlice = selectedSliceId == null
        ? null
        : slices.where((s) => s.id == selectedSliceId).firstOrNull;

    final recent = txns.take(12).toList(growable: false);

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _HomeHeader(greeting: greeting, profileName: profileName),
                const SizedBox(height: 16),
                Container(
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
                              color: selectedSlice?.color ??
                                  AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      if (slices.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 42),
                          child: Column(
                            children: [
                              const Icon(
                                Icons.pie_chart_outline_rounded,
                                size: 40,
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
                          height: 244,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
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
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 118),
          sliver: SliverList.separated(
            itemCount: recent.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final t = recent[index];
              return TransactionListTile(
                key: ValueKey(t.id),
                transaction: t,
                category: catMap[t.categoryId],
                account: accMap[t.accountId],
                toAccount: t.toAccountId != null ? accMap[t.toAccountId] : null,
                currencySymbol: currencySymbol,
                onTap: () => context.push('/edit-transaction/${t.id}'),
              );
            },
          ),
        ),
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
