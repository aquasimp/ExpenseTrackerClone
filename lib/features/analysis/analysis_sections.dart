import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class AnalysisBudgetSection extends StatelessWidget {
  const AnalysisBudgetSection({
    super.key,
    required this.monthDate,
    required this.budgets,
    required this.monthTxns,
    required this.currencySymbol,
    required this.periodNoun,
  });

  final DateTime monthDate;
  final List<Budget> budgets;
  final List<Transaction> monthTxns;
  final String currencySymbol;
  final String periodNoun;

  @override
  Widget build(BuildContext context) {
    final monthKey =
        '${monthDate.year}-${monthDate.month.toString().padLeft(2, '0')}';
    final active = budgets
        .where((b) => b.monthKey == 'recurring' || b.monthKey == monthKey)
        .toList(growable: false);

    Budget? overallBudget;
    final categoryBudgets = <String, Budget>{};
    for (final b in active) {
      if (b.categoryId == null) {
        if (overallBudget == null || b.monthKey == monthKey) {
          overallBudget = b;
        }
      } else {
        final prev = categoryBudgets[b.categoryId!];
        if (prev == null || b.monthKey == monthKey) {
          categoryBudgets[b.categoryId!] = b;
        }
      }
    }

    final startMs = DateTime(monthDate.year, monthDate.month, 1).millisecondsSinceEpoch;
    final endMs =
        DateTime(monthDate.year, monthDate.month + 1, 1).millisecondsSinceEpoch;

    var spent = 0;
    for (final t in monthTxns) {
      if (t.type == 'expense' && t.dateTimeMs >= startMs && t.dateTimeMs < endMs) {
        spent += t.amountPaise;
      }
    }

    final targetLimit = overallBudget?.limitPaise ??
        categoryBudgets.values.fold<int>(0, (sum, b) => sum + b.limitPaise);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Budget',
              style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
            ),
            const Spacer(),
            if (active.isNotEmpty)
              TextButton(
                onPressed: () => context.push('/budgets'),
                child: Text(
                  'Manage',
                  style: AppTheme.bodyStyle(
                    size: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (active.isEmpty || targetLimit <= 0)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'No Budget for This $periodNoun?',
                            style: AppTheme.titleStyle(
                              size: 17.5,
                              weight: FontWeight.w700,
                              height: 1.25,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Setting a budget for your spending is a crucial step in achieving your financial goals.',
                            style: AppTheme.bodyStyle(
                              size: 13.5,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    const BudgetCardIllustration(size: 76),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF282D37),
                    foregroundColor: AppColors.textPrimary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                  ),
                  onPressed: () => context.push('/budgets'),
                  child: Text(
                    'Set Up Budget',
                    style: AppTheme.titleStyle(size: 14, weight: FontWeight.w600),
                  ),
                ),
              ],
            ),
          )
        else
          _PopulatedBudgetCard(
            spentPaise: spent,
            limitPaise: targetLimit,
            categoryBudgetCount: categoryBudgets.length,
            hasOverall: overallBudget != null,
            currencySymbol: currencySymbol,
            onTap: () => context.push('/budgets'),
          ),
      ],
    );
  }
}

class _PopulatedBudgetCard extends StatelessWidget {
  const _PopulatedBudgetCard({
    required this.spentPaise,
    required this.limitPaise,
    required this.categoryBudgetCount,
    required this.hasOverall,
    required this.currencySymbol,
    required this.onTap,
  });

  final int spentPaise;
  final int limitPaise;
  final int categoryBudgetCount;
  final bool hasOverall;
  final String currencySymbol;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final pct = (spentPaise * 100 / limitPaise);
    final barColor = pct >= 100
        ? AppColors.expense
        : pct >= 80
            ? AppColors.warning
            : AppColors.income;
    final remaining = limitPaise - spentPaise;

    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      hasOverall
                          ? 'Monthly Budget'
                          : 'Category Budgets ($categoryBudgetCount)',
                      style: AppTheme.titleStyle(
                        size: 16,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: barColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${pct.toStringAsFixed(0)}%',
                      style: AppTheme.amountStyle(
                        size: 12.5,
                        weight: FontWeight.w700,
                        color: barColor,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '${MoneyFormatter.format(spentPaise, symbol: currencySymbol)} / ${MoneyFormatter.format(limitPaise, symbol: currencySymbol)}',
                style: AppTheme.amountStyle(size: 18, weight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (spentPaise / limitPaise).clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: AppColors.scaffoldBg,
                  color: barColor,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                remaining >= 0
                    ? '${MoneyFormatter.format(remaining, symbol: currencySymbol)} remaining this month'
                    : '${MoneyFormatter.format(remaining.abs(), symbol: currencySymbol)} over budget',
                style: AppTheme.bodyStyle(
                  size: 12.5,
                  color: remaining >= 0 ? AppColors.textSecondary : AppColors.expense,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AnalysisPaymentModesSection extends StatefulWidget {
  const AnalysisPaymentModesSection({
    super.key,
    required this.stats,
    required this.currencySymbol,
  });

  final PeriodStatsAndPaymentModes stats;
  final String currencySymbol;

  @override
  State<AnalysisPaymentModesSection> createState() =>
      _AnalysisPaymentModesSectionState();
}

class _AnalysisPaymentModesSectionState
    extends State<AnalysisPaymentModesSection> {
  int _tabIndex = 0; // 0: Spending, 1: Income, 2: Transfers

  IconData _accountIcon(String type) {
    return switch (type) {
      'cash' => Icons.payments_rounded,
      'bank' => Icons.account_balance_rounded,
      'credit_card' => Icons.credit_card_rounded,
      'wallet' => Icons.account_balance_wallet_rounded,
      'savings' => Icons.savings_rounded,
      'investments' => Icons.trending_up_rounded,
      _ => Icons.account_balance_wallet_outlined,
    };
  }

  @override
  Widget build(BuildContext context) {
    final rows = switch (_tabIndex) {
      1 => widget.stats.incomeByAccount,
      2 => widget.stats.transfersByAccount,
      _ => widget.stats.spendingByAccount,
    };
    const labels = ['Spending', 'Income', 'Transfers'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Payment modes',
          style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.scaffoldBg,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Row(
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setState(() => _tabIndex = i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            decoration: BoxDecoration(
                              color: _tabIndex == i
                                  ? AppColors.pillActive
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(22),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              labels[i],
                              style: AppTheme.titleStyle(
                                size: 13.5,
                                weight: _tabIndex == i
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                                color: _tabIndex == i
                                    ? AppColors.textPrimary
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  child: Text(
                    'No ${labels[_tabIndex].toLowerCase()} in this period.',
                    style: AppTheme.bodyStyle(
                      size: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                for (var i = 0; i < rows.length; i++) ...[
                  if (i > 0)
                    const Divider(height: 1, color: AppColors.cardBorder),
                  InkWell(
                    onTap: rows[i].account.id == '_unknown'
                        ? null
                        : () => context.push('/account/${rows[i].account.id}'),
                    borderRadius: BorderRadius.circular(14),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 26,
                            decoration: BoxDecoration(
                              color: Color(rows[i].account.colorHex)
                                  .withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Icon(
                              _accountIcon(rows[i].account.type),
                              size: 17,
                              color: Color(rows[i].account.colorHex),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  rows[i].account.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.titleStyle(
                                    size: 15,
                                    weight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '${rows[i].transactionCount} txn${rows[i].transactionCount == 1 ? '' : 's'}',
                                  style: AppTheme.bodyStyle(
                                    size: 11.5,
                                    color: AppColors.textSubtle,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            MoneyFormatter.format(
                              rows[i].totalPaise,
                              symbol: widget.currencySymbol,
                            ),
                            style: AppTheme.amountStyle(
                              size: 16,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
            ],
          ),
        ),
      ],
    );
  }
}

class AnalysisStatsSection extends StatelessWidget {
  const AnalysisStatsSection({
    super.key,
    required this.stats,
    required this.currencySymbol,
  });

  final PeriodStatsAndPaymentModes stats;
  final String currencySymbol;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Stats',
          style: AppTheme.titleStyle(size: 19, weight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: AppColors.cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'AVERAGE SPENDING',
                style: AppTheme.bodyStyle(
                  size: 12.5,
                  weight: FontWeight.w700,
                  color: AppColors.expense,
                ).copyWith(letterSpacing: 0.6),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatMetricCell(
                      label: 'Per day',
                      value: MoneyFormatter.format(
                        stats.avgSpendingPerDayPaise,
                        symbol: currencySymbol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatMetricCell(
                      label: 'Per transaction',
                      value: MoneyFormatter.format(
                        stats.avgSpendingPerTxnPaise,
                        symbol: currencySymbol,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Text(
                'AVERAGE INCOME',
                style: AppTheme.bodyStyle(
                  size: 12.5,
                  weight: FontWeight.w700,
                  color: AppColors.income,
                ).copyWith(letterSpacing: 0.6),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _StatMetricCell(
                      label: 'Per day',
                      value: MoneyFormatter.format(
                        stats.avgIncomePerDayPaise,
                        symbol: currencySymbol,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatMetricCell(
                      label: 'Per transaction',
                      value: MoneyFormatter.format(
                        stats.avgIncomePerTxnPaise,
                        symbol: currencySymbol,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StatMetricCell extends StatelessWidget {
  const _StatMetricCell({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTheme.bodyStyle(
            size: 13.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTheme.amountStyle(
              size: 21,
              weight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}
