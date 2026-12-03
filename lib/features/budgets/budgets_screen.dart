import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/category_icons.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/shared/widgets/calculator_sheet.dart';
import 'package:material_ui/material_ui.dart';

class BudgetsScreen extends ConsumerStatefulWidget {
  const BudgetsScreen({super.key});

  @override
  ConsumerState<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends ConsumerState<BudgetsScreen> {
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month, 1);
  }

  String get _monthKey =>
      '${_selectedMonth.year}-${_selectedMonth.month.toString().padLeft(2, '0')}';

  void _shiftMonth(int delta) {
    setState(() {
      _selectedMonth = DateTime(
        _selectedMonth.year,
        _selectedMonth.month + delta,
        1,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final budgets = ref.watch(budgetsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);

    final catMap = {for (final c in categories) c.id: c};
    final startMs = _selectedMonth.millisecondsSinceEpoch;
    final endMs = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1)
        .millisecondsSinceEpoch;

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

    final activeForMonth = budgets
        .where((b) => b.monthKey == 'recurring' || b.monthKey == _monthKey)
        .toList(growable: false);

    // Prefer month-specific overall budget if present, otherwise recurring.
    Budget? overallBudget;
    final categoryBudgets = <String, Budget>{};
    for (final b in activeForMonth) {
      if (b.categoryId == null) {
        if (overallBudget == null || b.monthKey == _monthKey) {
          overallBudget = b;
        }
      } else {
        final existing = categoryBudgets[b.categoryId!];
        if (existing == null || b.monthKey == _monthKey) {
          categoryBudgets[b.categoryId!] = b;
        }
      }
    }
    final categoryBudgetList = categoryBudgets.values.toList(growable: false)
      ..sort((a, b) {
        final sa = spentByCategory[a.categoryId] ?? 0;
        final sb = spentByCategory[b.categoryId] ?? 0;
        final pa = a.limitPaise > 0 ? sa / a.limitPaise : 0.0;
        final pb = b.limitPaise > 0 ? sb / b.limitPaise : 0.0;
        return pb.compareTo(pa);
      });

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Budgets'),
        actions: [
          IconButton(
            tooltip: 'Add budget',
            onPressed: () => _openBudgetEditor(
              categories: categories,
              existingOverall: overallBudget,
            ),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          _MonthSwitcherCard(
            label: DateFormatter.formatMonthYear(_selectedMonth),
            onPrev: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
          ),
          const SizedBox(height: 16),
          _OverallBudgetCard(
            budget: overallBudget,
            spentPaise: overallSpent,
            symbol: symbol,
            monthLabel: DateFormatter.formatMonthYear(_selectedMonth),
            onAddOrEdit: () => _openBudgetEditor(
              budget: overallBudget,
              categories: categories,
              forceOverall: overallBudget == null,
            ),
            onDelete: overallBudget == null
                ? null
                : () => _confirmDelete(overallBudget!),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Text(
                'CATEGORY BUDGETS',
                style: AppTheme.bodyStyle(
                  size: 11,
                  weight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ).copyWith(letterSpacing: 1.0),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _openBudgetEditor(
                  categories: categories,
                  forceOverall: false,
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add category limit'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (categoryBudgetList.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.accentBudgets.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.pie_chart_outline_rounded,
                      color: AppColors.accentBudgets,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No category budgets yet',
                    style: AppTheme.titleStyle(size: 16),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Set monthly caps for categories like Food, Shopping, or Travel and get notified at 80% and 100%.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else
            ...categoryBudgetList.map((b) {
              final cat = catMap[b.categoryId];
              final spent = spentByCategory[b.categoryId] ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _CategoryBudgetCard(
                  budget: b,
                  category: cat,
                  spentPaise: spent,
                  symbol: symbol,
                  onTap: () => _openBudgetEditor(
                    budget: b,
                    categories: categories,
                  ),
                  onDelete: () => _confirmDelete(b),
                ),
              );
            }),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openBudgetEditor(
          categories: categories,
          existingOverall: overallBudget,
        ),
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New Budget',
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(Budget b) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete budget?'),
        content: const Text('This removes the budget cap and stops alerts for it.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(appDatabaseProvider).softDeleteBudget(b.id);
    }
  }

  Future<void> _openBudgetEditor({
    Budget? budget,
    Budget? existingOverall,
    required List<Category> categories,
    bool? forceOverall,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => _BudgetEditorSheet(
        budget: budget,
        existingOverall: existingOverall,
        categories: categories,
        forceOverall: forceOverall,
        selectedMonth: _selectedMonth,
        monthKey: _monthKey,
      ),
    );
  }
}

class _MonthSwitcherCard extends StatelessWidget {
  const _MonthSwitcherCard({
    required this.label,
    required this.onPrev,
    required this.onNext,
  });

  final String label;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: onPrev,
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTheme.titleStyle(size: 16, weight: FontWeight.w600),
            ),
          ),
          IconButton(
            onPressed: onNext,
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      ),
    );
  }
}

class _OverallBudgetCard extends StatelessWidget {
  const _OverallBudgetCard({
    required this.budget,
    required this.spentPaise,
    required this.symbol,
    required this.monthLabel,
    required this.onAddOrEdit,
    this.onDelete,
  });

  final Budget? budget;
  final int spentPaise;
  final String symbol;
  final String monthLabel;
  final VoidCallback onAddOrEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    if (budget == null) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppColors.cardBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppColors.cardBorder),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: AppColors.income.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.account_balance_wallet_outlined,
                color: AppColors.income,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Overall Monthly Cap', style: AppTheme.titleStyle(size: 16)),
                  const SizedBox(height: 3),
                  Text(
                    'Spent ${MoneyFormatter.format(spentPaise, symbol: symbol)} in $monthLabel',
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: onAddOrEdit,
              child: const Text('Set'),
            ),
          ],
        ),
      );
    }

    final limit = budget!.limitPaise;
    final ratio = limit > 0 ? (spentPaise / limit) : 0.0;
    final pct = (ratio * 100).round();
    final remaining = limit - spentPaise;
    final color = ratio >= 1.0
        ? AppColors.expense
        : ratio >= 0.8
            ? AppColors.warning
            : AppColors.income;

    return Container(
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Overall Monthly Budget',
                      style: AppTheme.bodyStyle(
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${MoneyFormatter.format(spentPaise, symbol: symbol)} / ${MoneyFormatter.format(limit, symbol: symbol)}',
                      style: AppTheme.amountStyle(size: 20),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(100),
                ),
                child: Text(
                  '$pct%',
                  style: AppTheme.amountStyle(
                    size: 13,
                    weight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 20),
                onSelected: (v) {
                  if (v == 'edit') onAddOrEdit();
                  if (v == 'delete') onDelete?.call();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(100),
            child: LinearProgressIndicator(
              value: ratio.clamp(0.0, 1.0),
              minHeight: 10,
              backgroundColor: AppColors.surfaceElevated,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Text(
                remaining >= 0
                    ? '${MoneyFormatter.format(remaining, symbol: symbol)} remaining'
                    : '${MoneyFormatter.format(remaining.abs(), symbol: symbol)} over budget',
                style: AppTheme.bodyStyle(
                  size: 13,
                  weight: FontWeight.w500,
                  color: remaining >= 0
                      ? AppColors.textSecondary
                      : AppColors.expense,
                ),
              ),
              const Spacer(),
              Text(
                budget!.monthKey == 'recurring' ? 'Recurring' : 'This month',
                style: AppTheme.bodyStyle(
                  size: 12,
                  color: AppColors.textSubtle,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CategoryBudgetCard extends StatelessWidget {
  const _CategoryBudgetCard({
    required this.budget,
    required this.category,
    required this.spentPaise,
    required this.symbol,
    required this.onTap,
    required this.onDelete,
  });

  final Budget budget;
  final Category? category;
  final int spentPaise;
  final String symbol;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final limit = budget.limitPaise;
    final ratio = limit > 0 ? (spentPaise / limit) : 0.0;
    final pct = (ratio * 100).round();
    final remaining = limit - spentPaise;
    final barColor = ratio >= 1.0
        ? AppColors.expense
        : ratio >= 0.8
            ? AppColors.warning
            : AppColors.income;
    final catColor =
        category != null ? Color(category!.colorHex) : AppColors.textSecondary;

    return Material(
      color: AppColors.cardBg,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onDelete,
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.cardBorder),
          ),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: catColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      CategoryIcons.fromKey(category?.iconKey ?? 'others'),
                      color: catColor,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          category?.name ?? 'Category',
                          style: AppTheme.bodyStyle(
                            size: 15,
                            weight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${MoneyFormatter.format(spentPaise, symbol: symbol)} of ${MoneyFormatter.format(limit, symbol: symbol)}',
                          style: AppTheme.bodyStyle(
                            size: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$pct%',
                        style: AppTheme.amountStyle(
                          size: 14,
                          weight: FontWeight.w700,
                          color: barColor,
                        ),
                      ),
                      Text(
                        remaining >= 0
                            ? '${MoneyFormatter.format(remaining, symbol: symbol)} left'
                            : '${MoneyFormatter.format(remaining.abs(), symbol: symbol)} over',
                        style: AppTheme.bodyStyle(
                          size: 11,
                          color: remaining >= 0
                              ? AppColors.textSubtle
                              : AppColors.expense,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0),
                  minHeight: 7,
                  backgroundColor: AppColors.surfaceElevated,
                  valueColor: AlwaysStoppedAnimation(barColor),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BudgetEditorSheet extends ConsumerStatefulWidget {
  const _BudgetEditorSheet({
    required this.budget,
    required this.existingOverall,
    required this.categories,
    required this.forceOverall,
    required this.selectedMonth,
    required this.monthKey,
  });

  final Budget? budget;
  final Budget? existingOverall;
  final List<Category> categories;
  final bool? forceOverall;
  final DateTime selectedMonth;
  final String monthKey;

  @override
  ConsumerState<_BudgetEditorSheet> createState() => _BudgetEditorSheetState();
}

class _BudgetEditorSheetState extends ConsumerState<_BudgetEditorSheet> {
  late final List<Category> _expenseCats;
  late final TextEditingController _amountCtrl;
  late bool _isOverall;
  String? _selectedCatId;
  late bool _isRecurring;
  late bool _alert80;
  late bool _alert100;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _expenseCats = widget.categories
        .where((c) => c.type == 'expense' || c.type == 'both')
        .toList(growable: false);
    _isOverall = widget.forceOverall ??
        (widget.budget != null
            ? widget.budget!.categoryId == null
            : widget.existingOverall == null);
    _selectedCatId = widget.budget?.categoryId ??
        (_expenseCats.isNotEmpty ? _expenseCats.first.id : null);
    _isRecurring =
        widget.budget == null ? true : widget.budget!.monthKey == 'recurring';
    _alert80 = widget.budget?.alertAt80 ?? true;
    _alert100 = widget.budget?.alertAt100 ?? true;
    _amountCtrl = TextEditingController(
      text: widget.budget != null
          ? MoneyFormatter.formatPlainInput(widget.budget!.limitPaise)
          : '',
    );
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final symbol = ref.watch(currencySymbolProvider);

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          18,
          20,
          20 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.budget == null ? 'Create Budget' : 'Edit Budget',
                style: AppTheme.titleStyle(size: 20),
              ),
              const SizedBox(height: 14),
              if (widget.budget == null) ...[
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment(value: true, label: Text('Overall Monthly')),
                    ButtonSegment(value: false, label: Text('Category')),
                  ],
                  selected: {_isOverall},
                  onSelectionChanged: (v) {
                    setState(() {
                      _isOverall = v.first;
                      _error = null;
                    });
                  },
                ),
                const SizedBox(height: 14),
              ],
              if (!_isOverall && _expenseCats.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: _expenseCats.any((c) => c.id == _selectedCatId)
                      ? _selectedCatId
                      : _expenseCats.first.id,
                  decoration: const InputDecoration(labelText: 'Category'),
                  dropdownColor: AppColors.surfaceElevated,
                  items: _expenseCats
                      .map(
                        (c) => DropdownMenuItem(
                          value: c.id,
                          child: Row(
                            children: [
                              Icon(
                                CategoryIcons.fromKey(c.iconKey),
                                size: 18,
                                color: Color(c.colorHex),
                              ),
                              const SizedBox(width: 10),
                              Text(c.name),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: widget.budget != null
                      ? null
                      : (val) => setState(() => _selectedCatId = val),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: AppTheme.amountStyle(size: 18),
                decoration: InputDecoration(
                  labelText: 'Monthly Limit ($symbol)',
                  prefixText: '$symbol ',
                  suffixIcon: IconButton(
                    tooltip: 'Calculator',
                    icon: const Icon(Icons.calculate_outlined),
                    onPressed: () async {
                      final res = await CalculatorSheet.show(
                        context,
                        initial: _amountCtrl.text.trim(),
                      );
                      if (res != null && mounted) {
                        _amountCtrl.text = MoneyFormatter.formatPlainInput(res);
                      }
                    },
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Repeat every month'),
                subtitle: Text(
                  _isRecurring
                      ? 'Applies to all future months'
                      : 'Only for ${DateFormatter.formatMonthYear(widget.selectedMonth)}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                value: _isRecurring,
                onChanged: (v) => setState(() => _isRecurring = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify at 80% used'),
                value: _alert80,
                onChanged: (v) => setState(() => _alert80 = v),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify at 100% limit reached'),
                value: _alert100,
                onChanged: (v) => setState(() => _alert100 = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: AppTheme.bodyStyle(size: 13, color: AppColors.expense),
                ),
              ],
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    widget.budget == null ? 'Save Budget' : 'Update Budget',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final limit = MoneyFormatter.parseToPaise(_amountCtrl.text);
    if (limit == null || limit <= 0) {
      setState(() => _error = 'Enter a valid amount greater than 0.');
      return;
    }
    if (!_isOverall && _selectedCatId == null) {
      setState(() => _error = 'Please choose a category.');
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(appDatabaseProvider);
    await db.upsertBudget(
      id: widget.budget?.id,
      categoryId: _isOverall ? null : _selectedCatId,
      limitPaise: limit,
      monthKey: _isRecurring ? 'recurring' : widget.monthKey,
      alertAt80: _alert80,
      alertAt100: _alert100,
    );
    await AutomationService.evaluateBudgetsForMonth(db, widget.selectedMonth);
    if (mounted) Navigator.pop(context);
  }
}
