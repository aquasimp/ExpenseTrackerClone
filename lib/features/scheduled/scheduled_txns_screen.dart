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

class ScheduledTxnsScreen extends ConsumerStatefulWidget {
  const ScheduledTxnsScreen({super.key});

  @override
  ConsumerState<ScheduledTxnsScreen> createState() =>
      _ScheduledTxnsScreenState();
}

class _ScheduledTxnsScreenState extends ConsumerState<ScheduledTxnsScreen> {
  String _filter = 'all'; // all | active | paused

  @override
  Widget build(BuildContext context) {
    final rules =
        ref.watch(scheduledTxnsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);
    final datePattern = ref.watch(dateFormatPatternProvider);
    final use24h = ref.watch(use24HourTimeProvider);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final filtered = rules.where((r) {
      if (_filter == 'active') return r.isActive;
      if (_filter == 'paused') return !r.isActive;
      return true;
    }).toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Scheduled Transactions'),
        actions: [
          IconButton(
            tooltip: 'Add schedule',
            onPressed: () => _openEditor(accounts: accounts, categories: categories),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              children: [
                _FilterChipBtn(
                  label: 'All (${rules.length})',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Active',
                  selected: _filter == 'active',
                  onTap: () => setState(() => _filter = 'active'),
                ),
                const SizedBox(width: 8),
                _FilterChipBtn(
                  label: 'Paused',
                  selected: _filter == 'paused',
                  onTap: () => setState(() => _filter = 'paused'),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              color:
                                  AppColors.accentScheduled.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: const Icon(
                              Icons.event_repeat_rounded,
                              color: AppColors.accentScheduled,
                              size: 28,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'No scheduled transactions',
                            style: AppTheme.titleStyle(size: 18),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Automate recurring rent, salary, SIPs, or subscriptions so they record on time.',
                            textAlign: TextAlign.center,
                            style: AppTheme.bodyStyle(
                              size: 13,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 18),
                          FilledButton.icon(
                            onPressed: () => _openEditor(
                              accounts: accounts,
                              categories: categories,
                            ),
                            icon: const Icon(Icons.add_rounded),
                            label: const Text('Schedule a Transaction'),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 12),
                    itemBuilder: (_, idx) {
                      final r = filtered[idx];
                      return _ScheduledCard(
                        rule: r,
                        category: r.categoryId != null ? catMap[r.categoryId] : null,
                        account: accMap[r.accountId],
                        toAccount:
                            r.toAccountId != null ? accMap[r.toAccountId] : null,
                        symbol: symbol,
                        datePattern: datePattern,
                        use24h: use24h,
                        onToggleActive: (active) async {
                          await ref.read(appDatabaseProvider).upsertScheduledTxn(
                                id: r.id,
                                title: r.title,
                                type: r.type,
                                amountPaise: r.amountPaise,
                                accountId: r.accountId,
                                toAccountId: r.toAccountId,
                                categoryId: r.categoryId,
                                note: r.note,
                                frequency: r.frequency,
                                intervalCount: r.intervalCount,
                                nextRunMs: r.nextRunMs,
                                reminderEnabled: r.reminderEnabled,
                                isActive: active,
                              );
                        },
                        onRunNow: () async {
                          final db = ref.read(appDatabaseProvider);
                          await AutomationService.runScheduledTxnNow(db, r);
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Recorded "${r.title}" and updated schedule.'),
                            ),
                          );
                        },
                        onEdit: () => _openEditor(
                          existing: r,
                          accounts: accounts,
                          categories: categories,
                        ),
                        onDelete: () => _confirmDelete(r),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openEditor(accounts: accounts, categories: categories),
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Schedule',
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  Future<void> _confirmDelete(ScheduledTxn r) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "${r.title}"?'),
        content: const Text(
          'Future automatic runs will stop. Already recorded transactions remain untouched.',
        ),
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
      await ref.read(appDatabaseProvider).softDeleteScheduledTxn(r.id);
    }
  }

  Future<void> _openEditor({
    ScheduledTxn? existing,
    required List<Account> accounts,
    required List<Category> categories,
  }) async {
    if (accounts.isEmpty) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => _ScheduledEditorSheet(
        existing: existing,
        accounts: accounts,
        categories: categories,
      ),
    );
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: AppColors.pillActive,
      backgroundColor: AppColors.cardBg,
      labelStyle: AppTheme.bodyStyle(
        size: 13,
        weight: selected ? FontWeight.w600 : FontWeight.w400,
        color: selected ? AppColors.textPrimary : AppColors.textSecondary,
      ),
      side: const BorderSide(color: AppColors.cardBorder),
      showCheckmark: false,
    );
  }
}

class _ScheduledCard extends StatelessWidget {
  const _ScheduledCard({
    required this.rule,
    required this.category,
    required this.account,
    required this.toAccount,
    required this.symbol,
    required this.datePattern,
    required this.use24h,
    required this.onToggleActive,
    required this.onRunNow,
    required this.onEdit,
    required this.onDelete,
  });

  final ScheduledTxn rule;
  final Category? category;
  final Account? account;
  final Account? toAccount;
  final String symbol;
  final String datePattern;
  final bool use24h;
  final ValueChanged<bool> onToggleActive;
  final VoidCallback onRunNow;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final nextDt = DateTime.fromMillisecondsSinceEpoch(rule.nextRunMs);
    final now = DateTime.now();
    final isDueOrOverdue = !nextDt.isAfter(now);
    final color = switch (rule.type) {
      'income' => AppColors.income,
      'transfer' => AppColors.accentTransactions,
      _ => AppColors.expense,
    };
    final freqText = rule.intervalCount == 1
        ? 'Every ${rule.frequency.replaceAll('ly', '')}'
        : 'Every ${rule.intervalCount} ${rule.frequency}';
    final accountLine = rule.type == 'transfer'
        ? '${account?.name ?? 'Account'} -> ${toAccount?.name ?? 'Account'}'
        : (account?.name ?? 'Account');

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  rule.type == 'transfer'
                      ? Icons.swap_horiz_rounded
                      : CategoryIcons.fromKey(category?.iconKey ?? 'others'),
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      rule.title,
                      style: AppTheme.bodyStyle(
                        size: 15,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$freqText · $accountLine',
                      style: AppTheme.bodyStyle(
                        size: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                MoneyFormatter.format(
                  rule.amountPaise,
                  symbol: symbol,
                  showPlusSign: rule.type == 'income',
                ),
                style: AppTheme.amountStyle(size: 16, color: color),
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 15,
                color: isDueOrOverdue
                    ? AppColors.warning
                    : AppColors.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Next: ${DateFormatter.formatDate(nextDt, pattern: datePattern)} · ${DateFormatter.formatTime(nextDt, use24Hour: use24h)}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: isDueOrOverdue
                        ? AppColors.warning
                        : AppColors.textSecondary,
                  ),
                ),
              ),
              Switch.adaptive(
                value: rule.isActive,
                onChanged: onToggleActive,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              OutlinedButton.icon(
                onPressed: onRunNow,
                icon: const Icon(Icons.play_arrow_rounded, size: 17),
                label: const Text('Run now'),
              ),
              const Spacer(),
              IconButton(
                tooltip: 'Edit',
                onPressed: onEdit,
                icon: const Icon(Icons.edit_outlined, size: 20),
              ),
              IconButton(
                tooltip: 'Delete',
                onPressed: onDelete,
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppColors.expense,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ScheduledEditorSheet extends ConsumerStatefulWidget {
  const _ScheduledEditorSheet({
    required this.existing,
    required this.accounts,
    required this.categories,
  });

  final ScheduledTxn? existing;
  final List<Account> accounts;
  final List<Category> categories;

  @override
  ConsumerState<_ScheduledEditorSheet> createState() =>
      _ScheduledEditorSheetState();
}

class _ScheduledEditorSheetState extends ConsumerState<_ScheduledEditorSheet> {
  late String _type;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late String _accountId;
  late String _toAccountId;
  String? _categoryId;
  late String _frequency;
  late int _intervalCount;
  late DateTime _nextRun;
  late bool _reminderEnabled;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final defaultAccId = ref.read(defaultAccountIdProvider);
    _type = ex?.type ?? 'expense';
    _titleCtrl = TextEditingController(text: ex?.title ?? '');
    _amountCtrl = TextEditingController(
      text: ex != null ? MoneyFormatter.formatPlainInput(ex.amountPaise) : '',
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
    _accountId = ex?.accountId ??
        (widget.accounts.any((a) => a.id == defaultAccId)
            ? defaultAccId
            : widget.accounts.first.id);
    _toAccountId = ex?.toAccountId ??
        (widget.accounts.length > 1
            ? widget.accounts[1].id
            : widget.accounts.first.id);
    final initCats = _catsForType(_type);
    _categoryId =
        ex?.categoryId ?? (initCats.isNotEmpty ? initCats.first.id : null);
    _frequency = ex?.frequency ?? 'monthly';
    _intervalCount = ex?.intervalCount ?? 1;
    _nextRun = ex != null
        ? DateTime.fromMillisecondsSinceEpoch(ex.nextRunMs)
        : DateTime.now().add(const Duration(days: 1));
    _reminderEnabled = ex?.reminderEnabled ?? true;
  }

  List<Category> _catsForType(String t) => widget.categories
      .where((c) => c.type == t || c.type == 'both')
      .toList(growable: false);

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final symbol = ref.watch(currencySymbolProvider);
    final matchingCats = _catsForType(_type);
    if (_type != 'transfer' &&
        matchingCats.isNotEmpty &&
        !matchingCats.any((c) => c.id == _categoryId)) {
      _categoryId = matchingCats.first.id;
    }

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
                widget.existing == null
                    ? 'New Scheduled Transaction'
                    : 'Edit Scheduled Transaction',
                style: AppTheme.titleStyle(size: 19),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'expense', label: Text('Expense')),
                  ButtonSegment(value: 'income', label: Text('Income')),
                  ButtonSegment(value: 'transfer', label: Text('Transfer')),
                ],
                selected: {_type},
                onSelectionChanged: (v) => setState(() => _type = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Title (e.g. House Rent, Salary)',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: AppTheme.amountStyle(size: 18),
                decoration: InputDecoration(
                  labelText: 'Amount ($symbol)',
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
              DropdownButtonFormField<String>(
                initialValue: widget.accounts.any((a) => a.id == _accountId)
                    ? _accountId
                    : widget.accounts.first.id,
                decoration: InputDecoration(
                  labelText: _type == 'transfer' ? 'From Account' : 'Account',
                ),
                dropdownColor: AppColors.surfaceElevated,
                items: widget.accounts
                    .map(
                      (a) => DropdownMenuItem(value: a.id, child: Text(a.name)),
                    )
                    .toList(growable: false),
                onChanged: (v) {
                  if (v != null) setState(() => _accountId = v);
                },
              ),
              if (_type == 'transfer') ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: widget.accounts.any((a) => a.id == _toAccountId)
                      ? _toAccountId
                      : widget.accounts.first.id,
                  decoration: const InputDecoration(labelText: 'To Account'),
                  dropdownColor: AppColors.surfaceElevated,
                  items: widget.accounts
                      .map(
                        (a) =>
                            DropdownMenuItem(value: a.id, child: Text(a.name)),
                      )
                      .toList(growable: false),
                  onChanged: (v) {
                    if (v != null) setState(() => _toAccountId = v);
                  },
                ),
              ] else if (matchingCats.isNotEmpty) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: matchingCats.any((c) => c.id == _categoryId)
                      ? _categoryId
                      : matchingCats.first.id,
                  decoration: const InputDecoration(labelText: 'Category'),
                  dropdownColor: AppColors.surfaceElevated,
                  items: matchingCats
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
                              const SizedBox(width: 8),
                              Text(c.name),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<String>(
                      initialValue: _frequency,
                      decoration: const InputDecoration(labelText: 'Frequency'),
                      dropdownColor: AppColors.surfaceElevated,
                      items: const [
                        DropdownMenuItem(value: 'daily', child: Text('Daily')),
                        DropdownMenuItem(
                            value: 'weekly', child: Text('Weekly')),
                        DropdownMenuItem(
                            value: 'monthly', child: Text('Monthly')),
                        DropdownMenuItem(
                            value: 'yearly', child: Text('Yearly')),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _frequency = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _intervalCount,
                      decoration: const InputDecoration(labelText: 'Every'),
                      dropdownColor: AppColors.surfaceElevated,
                      items: [1, 2, 3, 4, 6, 12]
                          .map(
                            (n) =>
                                DropdownMenuItem(value: n, child: Text('${n}x')),
                          )
                          .toList(growable: false),
                      onChanged: (v) {
                        if (v != null) setState(() => _intervalCount = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today_rounded),
                title: const Text('Next run date'),
                subtitle: Text(
                  '${DateFormatter.formatDate(_nextRun)} · ${DateFormatter.formatTime(_nextRun)}',
                ),
                trailing: const Icon(Icons.edit_outlined, size: 18),
                onTap: () async {
                  final pickedDate = await showDatePicker(
                    context: context,
                    initialDate: _nextRun,
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2100),
                  );
                  if (pickedDate == null || !context.mounted) return;
                  final pickedTime = await showTimePicker(
                    context: context,
                    initialTime: TimeOfDay.fromDateTime(_nextRun),
                  );
                  if (!mounted) return;
                  setState(() {
                    _nextRun = DateTime(
                      pickedDate.year,
                      pickedDate.month,
                      pickedDate.day,
                      pickedTime?.hour ?? _nextRun.hour,
                      pickedTime?.minute ?? _nextRun.minute,
                    );
                  });
                },
              ),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Notify when executed'),
                value: _reminderEnabled,
                onChanged: (v) => setState(() => _reminderEnabled = v),
              ),
              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: AppTheme.bodyStyle(size: 13, color: AppColors.expense),
                ),
              ],
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(
                    widget.existing == null ? 'Create Schedule' : 'Save Changes',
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
    final title = _titleCtrl.text.trim();
    final amount = MoneyFormatter.parseToPaise(_amountCtrl.text);
    if (title.isEmpty) {
      setState(() => _error = 'Enter a title.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than 0.');
      return;
    }
    if (_type == 'transfer' && _accountId == _toAccountId) {
      setState(() => _error = 'Choose two different accounts for transfer.');
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(appDatabaseProvider);
    await db.upsertScheduledTxn(
      id: widget.existing?.id,
      title: title,
      type: _type,
      amountPaise: amount,
      accountId: _accountId,
      toAccountId: _type == 'transfer' ? _toAccountId : null,
      categoryId: _type == 'transfer' ? null : _categoryId,
      note: _noteCtrl.text,
      frequency: _frequency,
      intervalCount: _intervalCount,
      nextRunMs: _nextRun.millisecondsSinceEpoch,
      reminderEnabled: _reminderEnabled,
      isActive: widget.existing?.isActive ?? true,
    );
    await AutomationService.runAllChecks(db);
    if (mounted) Navigator.pop(context);
  }
}
