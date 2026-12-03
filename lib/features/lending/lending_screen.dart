import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/shared/widgets/calculator_sheet.dart';
import 'package:material_ui/material_ui.dart';

class LendingScreen extends ConsumerStatefulWidget {
  const LendingScreen({super.key});

  @override
  ConsumerState<LendingScreen> createState() => _LendingScreenState();
}

class _LendingScreenState extends ConsumerState<LendingScreen> {
  String _filter = 'all'; // all | lent | borrowed | settled
  bool _groupByPerson = false;

  @override
  Widget build(BuildContext context) {
    final lendings = ref.watch(lendingsStreamProvider).asData?.value ?? const [];
    final repayments =
        ref.watch(lendingRepaymentsStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);
    final datePattern = ref.watch(dateFormatPatternProvider);

    var willGetPaise = 0;
    var youOwePaise = 0;
    for (final l in lendings) {
      if (l.status == 'settled') continue;
      final remaining = (l.amountPaise - l.paidPaise).clamp(0, 1 << 60);
      if (l.direction == 'lent') {
        willGetPaise += remaining;
      } else {
        youOwePaise += remaining;
      }
    }

    final repaymentsByLending = <String, List<LendingRepayment>>{};
    for (final r in repayments) {
      repaymentsByLending.putIfAbsent(r.lendingId, () => []).add(r);
    }

    final filtered = lendings.where((l) {
      switch (_filter) {
        case 'lent':
          return l.direction == 'lent' && l.status != 'settled';
        case 'borrowed':
          return l.direction == 'borrowed' && l.status != 'settled';
        case 'settled':
          return l.status == 'settled';
        default:
          return true;
      }
    }).toList(growable: false);

    final personNames = lendings
        .map((l) => l.personName)
        .toSet()
        .toList(growable: false)
      ..sort();

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Lending & Borrowing'),
        actions: [
          IconButton(
            tooltip: _groupByPerson ? 'Show individual records' : 'Group by person',
            onPressed: () => setState(() => _groupByPerson = !_groupByPerson),
            icon: Icon(
              _groupByPerson
                  ? Icons.view_agenda_outlined
                  : Icons.people_outline_rounded,
            ),
          ),
          IconButton(
            tooltip: 'Add entry',
            onPressed: () => _openLendingEditor(suggestions: personNames),
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
        children: [
          Row(
            children: [
              Expanded(
                child: _LendingSummaryCard(
                  title: 'You will get',
                  amount: MoneyFormatter.format(willGetPaise, symbol: symbol),
                  accent: AppColors.income,
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _LendingSummaryCard(
                  title: 'You owe',
                  amount: MoneyFormatter.format(youOwePaise, symbol: symbol),
                  accent: AppColors.expense,
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterPill(
                  label: 'All (${lendings.length})',
                  selected: _filter == 'all',
                  onTap: () => setState(() => _filter = 'all'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Lent',
                  selected: _filter == 'lent',
                  onTap: () => setState(() => _filter = 'lent'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Borrowed',
                  selected: _filter == 'borrowed',
                  onTap: () => setState(() => _filter = 'borrowed'),
                ),
                const SizedBox(width: 8),
                _FilterPill(
                  label: 'Settled',
                  selected: _filter == 'settled',
                  onTap: () => setState(() => _filter = 'settled'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (filtered.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: AppColors.accentLending.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.handshake_outlined,
                      color: AppColors.accentLending,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text('No lending entries here', style: AppTheme.titleStyle(size: 17)),
                  const SizedBox(height: 6),
                  Text(
                    'Track money you lent or borrowed, record partial repayments, and set due-date reminders.',
                    textAlign: TextAlign.center,
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else if (_groupByPerson)
            ..._buildGroupedByPerson(
              filtered,
              repaymentsByLending,
              accounts,
              symbol,
              datePattern,
              personNames,
            )
          else
            ...filtered.map(
              (l) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _LendingCard(
                  item: l,
                  repayments: repaymentsByLending[l.id] ?? const [],
                  symbol: symbol,
                  datePattern: datePattern,
                  onRecordRepayment: () =>
                      _openRepaymentSheet(l, accounts: accounts),
                  onEdit: () => _openLendingEditor(
                    existing: l,
                    suggestions: personNames,
                  ),
                  onDelete: () => _confirmDelete(l),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openLendingEditor(suggestions: personNames),
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'Add Entry',
          style: TextStyle(fontFamily: 'Outfit', fontWeight: FontWeight.w600),
        ),
      ),
    );
  }

  List<Widget> _buildGroupedByPerson(
    List<Lending> items,
    Map<String, List<LendingRepayment>> repaymentsByLending,
    List<Account> accounts,
    String symbol,
    String datePattern,
    List<String> personNames,
  ) {
    final byPerson = <String, List<Lending>>{};
    for (final l in items) {
      byPerson.putIfAbsent(l.personName, () => []).add(l);
    }
    return byPerson.entries.map((entry) {
      var net = 0; // + means they owe you, - means you owe them
      for (final l in entry.value) {
        final rem = (l.amountPaise - l.paidPaise).clamp(0, 1 << 60);
        net += l.direction == 'lent' ? rem : -rem;
      }
      final netColor = net >= 0 ? AppColors.income : AppColors.expense;
      final netLabel = net == 0
          ? 'Settled'
          : net > 0
              ? 'Owes you ${MoneyFormatter.format(net, symbol: symbol)}'
              : 'You owe ${MoneyFormatter.format(net.abs(), symbol: symbol)}';

      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Container(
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
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: netColor.withValues(alpha: 0.16),
                    child: Text(
                      entry.key.isNotEmpty ? entry.key[0].toUpperCase() : '?',
                      style: AppTheme.titleStyle(size: 16, color: netColor),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(entry.key, style: AppTheme.titleStyle(size: 16)),
                  ),
                  Text(
                    netLabel,
                    style: AppTheme.amountStyle(
                      size: 14,
                      color: net == 0 ? AppColors.textSecondary : netColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ...entry.value.map(
                (l) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: _LendingCard(
                    item: l,
                    repayments: repaymentsByLending[l.id] ?? const [],
                    symbol: symbol,
                    datePattern: datePattern,
                    compact: true,
                    onRecordRepayment: () =>
                        _openRepaymentSheet(l, accounts: accounts),
                    onEdit: () => _openLendingEditor(
                      existing: l,
                      suggestions: personNames,
                    ),
                    onDelete: () => _confirmDelete(l),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }).toList(growable: false);
  }

  Future<void> _confirmDelete(Lending l) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete entry with ${l.personName}?'),
        content: const Text('This removes the entry and its repayment log.'),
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
      await ref.read(appDatabaseProvider).softDeleteLending(l.id);
    }
  }

  Future<void> _openLendingEditor({
    Lending? existing,
    required List<String> suggestions,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => _LendingEditorSheet(
        existing: existing,
        suggestions: suggestions,
      ),
    );
  }

  Future<void> _openRepaymentSheet(
    Lending item, {
    required List<Account> accounts,
  }) async {
    final remaining = (item.amountPaise - item.paidPaise).clamp(0, 1 << 60);
    if (remaining <= 0) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => _RepaymentSheet(
        item: item,
        remainingPaise: remaining,
        accounts: accounts,
      ),
    );
  }
}

class _LendingSummaryCard extends StatelessWidget {
  const _LendingSummaryCard({
    required this.title,
    required this.amount,
    required this.accent,
    required this.icon,
  });

  final String title;
  final String amount;
  final Color accent;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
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
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: accent, size: 16),
              ),
              const SizedBox(width: 8),
              Text(
                title,
                style: AppTheme.bodyStyle(
                  size: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            amount,
            style: AppTheme.amountStyle(size: 20, color: accent),
          ),
        ],
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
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

class _LendingCard extends StatelessWidget {
  const _LendingCard({
    required this.item,
    required this.repayments,
    required this.symbol,
    required this.datePattern,
    required this.onRecordRepayment,
    required this.onEdit,
    required this.onDelete,
    this.compact = false,
  });

  final Lending item;
  final List<LendingRepayment> repayments;
  final String symbol;
  final String datePattern;
  final VoidCallback onRecordRepayment;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isLent = item.direction == 'lent';
    final accent = isLent ? AppColors.income : AppColors.expense;
    final remaining = (item.amountPaise - item.paidPaise).clamp(0, 1 << 60);
    final ratio =
        item.amountPaise > 0 ? (item.paidPaise / item.amountPaise).clamp(0.0, 1.0) : 0.0;
    final date = DateTime.fromMillisecondsSinceEpoch(item.dateMs);
    final due = item.dueDateMs != null
        ? DateTime.fromMillisecondsSinceEpoch(item.dueDateMs!)
        : null;
    final overdue = due != null &&
        item.status != 'settled' &&
        DateTime(due.year, due.month, due.day).isBefore(
          DateTime(DateTime.now().year, DateTime.now().month, DateTime.now().day),
        );

    final statusColor = switch (item.status) {
      'settled' => AppColors.income,
      'partial' => AppColors.warning,
      _ => AppColors.textSecondary,
    };

    return Container(
      padding: EdgeInsets.all(compact ? 12 : 16),
      decoration: BoxDecoration(
        color: compact ? AppColors.surfaceElevated : AppColors.cardBg,
        borderRadius: BorderRadius.circular(compact ? 16 : 22),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  isLent ? 'LENT' : 'BORROWED',
                  style: AppTheme.bodyStyle(
                    size: 10,
                    weight: FontWeight.w700,
                    color: accent,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (!compact)
                Expanded(
                  child: Text(
                    item.personName,
                    style: AppTheme.titleStyle(size: 16),
                  ),
                )
              else
                Expanded(
                  child: Text(
                    DateFormatter.formatDate(date, pattern: datePattern),
                    style: AppTheme.bodyStyle(
                      size: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  item.status.toUpperCase(),
                  style: AppTheme.bodyStyle(
                    size: 10,
                    weight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
              PopupMenuButton<String>(
                icon: const Icon(Icons.more_vert_rounded, size: 19),
                onSelected: (v) {
                  if (v == 'edit') onEdit();
                  if (v == 'delete') onDelete();
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Text(
                MoneyFormatter.format(remaining, symbol: symbol),
                style: AppTheme.amountStyle(size: 20, color: accent),
              ),
              const SizedBox(width: 6),
              Text(
                item.paidPaise > 0
                    ? 'remaining of ${MoneyFormatter.format(item.amountPaise, symbol: symbol)}'
                    : 'total',
                style: AppTheme.bodyStyle(
                  size: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          if (item.paidPaise > 0) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: AppColors.surfaceElevated,
                valueColor: AlwaysStoppedAnimation(
                  item.status == 'settled' ? AppColors.income : AppColors.warning,
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              if (!compact)
                Text(
                  'Date: ${DateFormatter.formatDate(date, pattern: datePattern)}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              if (due != null)
                Text(
                  overdue
                      ? 'Overdue (${DateFormatter.formatDate(due, pattern: datePattern)})'
                      : 'Due: ${DateFormatter.formatDate(due, pattern: datePattern)}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: overdue ? AppColors.expense : AppColors.textSecondary,
                  ),
                ),
            ],
          ),
          if (item.note != null && item.note!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              item.note!,
              style: AppTheme.bodyStyle(
                size: 12,
                color: AppColors.textSubtle,
              ),
            ),
          ],
          if (repayments.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Repayments (${repayments.length})',
              style: AppTheme.bodyStyle(
                size: 11,
                weight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            ...repayments.take(3).map((r) {
              final rDt = DateTime.fromMillisecondsSinceEpoch(r.dateMs);
              return Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text(
                  '• ${MoneyFormatter.format(r.amountPaise, symbol: symbol)} on ${DateFormatter.formatDate(rDt, pattern: datePattern)}${r.note != null ? ' — ${r.note}' : ''}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              );
            }),
          ],
          if (item.status != 'settled') ...[
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: OutlinedButton.icon(
                onPressed: onRecordRepayment,
                icon: const Icon(Icons.payments_outlined, size: 17),
                label: Text(
                  isLent ? 'Record Collection' : 'Record Repayment',
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _LendingEditorSheet extends ConsumerStatefulWidget {
  const _LendingEditorSheet({
    required this.existing,
    required this.suggestions,
  });

  final Lending? existing;
  final List<String> suggestions;

  @override
  ConsumerState<_LendingEditorSheet> createState() =>
      _LendingEditorSheetState();
}

class _LendingEditorSheetState extends ConsumerState<_LendingEditorSheet> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  late String _direction;
  late DateTime _date;
  DateTime? _dueDate;
  late bool _reminderEnabled;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.personName ?? '');
    _amountCtrl = TextEditingController(
      text: ex != null ? MoneyFormatter.formatPlainInput(ex.amountPaise) : '',
    );
    _noteCtrl = TextEditingController(text: ex?.note ?? '');
    _direction = ex?.direction ?? 'lent';
    _date = ex != null
        ? DateTime.fromMillisecondsSinceEpoch(ex.dateMs)
        : DateTime.now();
    _dueDate = ex?.dueDateMs != null
        ? DateTime.fromMillisecondsSinceEpoch(ex!.dueDateMs!)
        : null;
    _reminderEnabled = ex?.reminderEnabled ?? true;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _amountCtrl.dispose();
    _noteCtrl.dispose();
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
                widget.existing == null ? 'New Lending Entry' : 'Edit Entry',
                style: AppTheme.titleStyle(size: 19),
              ),
              const SizedBox(height: 14),
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'lent', label: Text('I Lent')),
                  ButtonSegment(value: 'borrowed', label: Text('I Borrowed')),
                ],
                selected: {_direction},
                onSelectionChanged: (v) => setState(() => _direction = v.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Person Name'),
              ),
              if (widget.suggestions.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: widget.suggestions.take(5).map((name) {
                    return ActionChip(
                      label: Text(name),
                      onPressed: () => setState(() => _nameCtrl.text = name),
                    );
                  }).toList(growable: false),
                ),
              ],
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
              const SizedBox(height: 8),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.today_rounded),
                title: const Text('Date'),
                subtitle: Text(DateFormatter.formatDate(_date)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _date = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.event_available_rounded),
                title: const Text('Due Date (optional)'),
                subtitle: Text(
                  _dueDate == null
                      ? 'Not set'
                      : DateFormatter.formatDate(_dueDate!),
                ),
                trailing: _dueDate != null
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => setState(() => _dueDate = null),
                      )
                    : null,
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _dueDate ?? _date.add(const Duration(days: 7)),
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _dueDate = picked);
                  }
                },
              ),
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
              ),
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Due date notification reminder'),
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
                    widget.existing == null ? 'Save Entry' : 'Update Entry',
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
    final name = _nameCtrl.text.trim();
    final amount = MoneyFormatter.parseToPaise(_amountCtrl.text);
    if (name.isEmpty) {
      setState(() => _error = 'Enter a person name.');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than 0.');
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(appDatabaseProvider);
    await db.upsertLending(
          id: widget.existing?.id,
          personName: name,
          direction: _direction,
          amountPaise: amount,
          dateMs: _date.millisecondsSinceEpoch,
          dueDateMs: _dueDate?.millisecondsSinceEpoch,
          note: _noteCtrl.text,
          reminderEnabled: _reminderEnabled,
        );
    if (_reminderEnabled) {
      await AutomationService.checkLendingDueReminders(db);
    }
    if (mounted) Navigator.pop(context);
  }
}

class _RepaymentSheet extends ConsumerStatefulWidget {
  const _RepaymentSheet({
    required this.item,
    required this.remainingPaise,
    required this.accounts,
  });

  final Lending item;
  final int remainingPaise;
  final List<Account> accounts;

  @override
  ConsumerState<_RepaymentSheet> createState() => _RepaymentSheetState();
}

class _RepaymentSheetState extends ConsumerState<_RepaymentSheet> {
  late final TextEditingController _amountCtrl;
  late final TextEditingController _noteCtrl;
  DateTime _date = DateTime.now();
  late bool _linkAccount;
  String? _selectedAccountId;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: MoneyFormatter.formatPlainInput(widget.remainingPaise),
    );
    _noteCtrl = TextEditingController();
    _linkAccount = widget.accounts.isNotEmpty;
    if (widget.accounts.isNotEmpty) {
      final def = ref.read(defaultAccountIdProvider);
      _selectedAccountId = widget.accounts.any((a) => a.id == def)
          ? def
          : widget.accounts.first.id;
    }
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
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
                widget.item.direction == 'lent'
                    ? 'Collect from ${widget.item.personName}'
                    : 'Repay ${widget.item.personName}',
                style: AppTheme.titleStyle(size: 19),
              ),
              const SizedBox(height: 4),
              Text(
                'Remaining: ${MoneyFormatter.format(widget.remainingPaise, symbol: symbol)}',
                style: AppTheme.bodyStyle(
                  size: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: _amountCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                style: AppTheme.amountStyle(size: 18),
                decoration: InputDecoration(
                  labelText: 'Repayment Amount ($symbol)',
                  prefixText: '$symbol ',
                ),
              ),
              const SizedBox(height: 10),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.today_rounded),
                title: const Text('Repayment Date'),
                subtitle: Text(DateFormatter.formatDate(_date)),
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime(2015),
                    lastDate: DateTime(2100),
                  );
                  if (picked != null && mounted) {
                    setState(() => _date = picked);
                  }
                },
              ),
              if (widget.accounts.isNotEmpty) ...[
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    widget.item.direction == 'lent'
                        ? 'Add income transaction to account'
                        : 'Add expense transaction to account',
                  ),
                  value: _linkAccount,
                  onChanged: (v) => setState(() => _linkAccount = v),
                ),
                if (_linkAccount) ...[
                  DropdownButtonFormField<String>(
                    initialValue:
                        _selectedAccountId ?? widget.accounts.first.id,
                    decoration: const InputDecoration(labelText: 'Account'),
                    dropdownColor: AppColors.surfaceElevated,
                    items: widget.accounts
                        .map(
                          (a) =>
                              DropdownMenuItem(value: a.id, child: Text(a.name)),
                        )
                        .toList(growable: false),
                    onChanged: (v) => setState(() => _selectedAccountId = v),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
              TextField(
                controller: _noteCtrl,
                decoration: const InputDecoration(labelText: 'Note (optional)'),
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
                  child: const Text('Record Repayment'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    final amt = MoneyFormatter.parseToPaise(_amountCtrl.text);
    if (amt == null || amt <= 0) {
      setState(() => _error = 'Enter a valid positive amount.');
      return;
    }
    if (amt > widget.remainingPaise) {
      setState(() => _error = 'Amount exceeds remaining balance.');
      return;
    }
    setState(() => _saving = true);
    final db = ref.read(appDatabaseProvider);
    await db.recordLendingRepayment(
      lendingId: widget.item.id,
      amountPaise: amt,
      dateMs: _date.millisecondsSinceEpoch,
      note: _noteCtrl.text,
      linkedAccountId: _linkAccount ? _selectedAccountId : null,
    );
    if (_linkAccount && widget.item.direction == 'borrowed') {
      await AutomationService.evaluateBudgetsForMonth(db, _date);
    }
    if (mounted) Navigator.pop(context);
  }
}
