import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/providers/release2_providers.dart';
import 'package:gist_money/shared/widgets/export_sheet.dart';
import 'package:gist_money/shared/widgets/transaction_list_tile.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// ---------------------------------------------------------------------------
// 1. DAY VIEW SCREEN
// ---------------------------------------------------------------------------

class DayViewScreen extends ConsumerStatefulWidget {
  const DayViewScreen({super.key});

  @override
  ConsumerState<DayViewScreen> createState() => _DayViewScreenState();
}

class _DayViewScreenState extends ConsumerState<DayViewScreen> {
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _day = DateTime(now.year, now.month, now.day);
  }

  void _shift(int deltaDays) {
    setState(() {
      _day = DateTime(_day.year, _day.month, _day.day + deltaDays);
    });
  }

  @override
  Widget build(BuildContext context) {
    final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);
    final datePattern = ref.watch(dateFormatPatternProvider);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final startMs = _day.millisecondsSinceEpoch;
    final endMs =
        DateTime(_day.year, _day.month, _day.day + 1).millisecondsSinceEpoch;
    final dayTxns = txns
        .where((t) => t.dateTimeMs >= startMs && t.dateTimeMs < endMs)
        .toList(growable: false);

    var income = 0;
    var expense = 0;
    for (final t in dayTxns) {
      if (t.type == 'income') income += t.amountPaise;
      if (t.type == 'expense') expense += t.amountPaise;
    }

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Day View'),
        actions: [
          IconButton(
            tooltip: 'Pick date',
            onPressed: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _day,
                firstDate: DateTime(2015),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(
                  () => _day = DateTime(picked.year, picked.month, picked.day),
                );
              }
            },
            icon: const Icon(Icons.calendar_today_rounded, size: 20),
          ),
          IconButton(
            tooltip: 'Export',
            onPressed: dayTxns.isEmpty
                ? null
                : () => ExportSheet.show(
                      context: context,
                      ref: ref,
                      title: DateFormatter.formatDate(_day),
                      txns: dayTxns,
                    ),
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        shape: const CircleBorder(),
        onPressed: () => context.push('/add-transaction'),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _shift(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            Text(
                              DateFormatter.formatRelativeDay(_day),
                              style: AppTheme.titleStyle(size: 17),
                            ),
                            Text(
                              DateFormatter.formatDate(_day, pattern: datePattern),
                              style: AppTheme.bodyStyle(
                                size: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shift(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Divider(height: 1),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _DayStat(
                        label: 'Income',
                        value: MoneyFormatter.format(income, symbol: symbol),
                        color: AppColors.income,
                      ),
                      _DayStat(
                        label: 'Expense',
                        value: MoneyFormatter.format(expense, symbol: symbol),
                        color: AppColors.expense,
                      ),
                      _DayStat(
                        label: 'Net',
                        value: MoneyFormatter.format(
                          income - expense,
                          symbol: symbol,
                          showPlusSign: true,
                        ),
                        color: (income - expense) >= 0
                            ? AppColors.income
                            : AppColors.expense,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: dayTxns.isEmpty
                ? Center(
                    child: Text(
                      'No transactions recorded on this day.',
                      style: AppTheme.bodyStyle(
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 108),
                    itemCount: dayTxns.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final t = dayTxns[idx];
                      return TransactionListTile(
                        key: ValueKey(t.id),
                        transaction: t,
                        category: catMap[t.categoryId],
                        account: accMap[t.accountId],
                        toAccount: t.toAccountId != null
                            ? accMap[t.toAccountId]
                            : null,
                        currencySymbol: symbol,
                        onTap: () => context.push('/edit-transaction/${t.id}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _DayStat extends StatelessWidget {
  const _DayStat({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: AppTheme.bodyStyle(size: 11.5, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 3),
        Text(value, style: AppTheme.amountStyle(size: 14.5, color: color)),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// 2. CALENDAR VIEW SCREEN
// ---------------------------------------------------------------------------

class CalendarViewScreen extends ConsumerStatefulWidget {
  const CalendarViewScreen({super.key});

  @override
  ConsumerState<CalendarViewScreen> createState() => _CalendarViewScreenState();
}

class _CalendarViewScreenState extends ConsumerState<CalendarViewScreen> {
  late DateTime _month;
  late DateTime _selectedDay;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month, 1);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  void _shiftMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta, 1);
      _selectedDay = _month;
    });
  }

  @override
  Widget build(BuildContext context) {
    final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);
    final firstDow = ref.watch(firstDayOfWeekProvider); // 1=Mon, 7=Sun, 6=Sat

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final expenseByDay = <int, int>{};
    final incomeByDay = <int, int>{};
    final monthStartMs = _month.millisecondsSinceEpoch;
    final monthEndMs =
        DateTime(_month.year, _month.month + 1, 1).millisecondsSinceEpoch;

    for (final t in txns) {
      if (t.dateTimeMs < monthStartMs || t.dateTimeMs >= monthEndMs) continue;
      final d = DateTime.fromMillisecondsSinceEpoch(t.dateTimeMs).day;
      if (t.type == 'expense') {
        expenseByDay[d] = (expenseByDay[d] ?? 0) + t.amountPaise;
      } else if (t.type == 'income') {
        incomeByDay[d] = (incomeByDay[d] ?? 0) + t.amountPaise;
      }
    }

    // Leading blanks based on user's preferred first day of week
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final leadingBlanks = (firstWeekday - firstDow + 7) % 7;
    const dowNames = {
      1: 'Mon',
      2: 'Tue',
      3: 'Wed',
      4: 'Thu',
      5: 'Fri',
      6: 'Sat',
      7: 'Sun',
    };
    final headers = List.generate(
      7,
      (i) => dowNames[((firstDow - 1 + i) % 7) + 1]!,
    );

    final selectedStartMs = _selectedDay.millisecondsSinceEpoch;
    final selectedEndMs = DateTime(
      _selectedDay.year,
      _selectedDay.month,
      _selectedDay.day + 1,
    ).millisecondsSinceEpoch;
    final selectedTxns = txns
        .where((t) =>
            t.dateTimeMs >= selectedStartMs && t.dateTimeMs < selectedEndMs)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('Calendar View')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primaryButtonBg,
        foregroundColor: AppColors.primaryButtonFg,
        shape: const CircleBorder(),
        onPressed: () => context.push('/add-transaction'),
        child: const Icon(Icons.add_rounded),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 14),
              decoration: BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => _shiftMonth(-1),
                        icon: const Icon(Icons.chevron_left_rounded),
                      ),
                      Expanded(
                        child: Text(
                          DateFormatter.formatMonthYear(_month),
                          textAlign: TextAlign.center,
                          style: AppTheme.titleStyle(size: 16),
                        ),
                      ),
                      IconButton(
                        onPressed: () => _shiftMonth(1),
                        icon: const Icon(Icons.chevron_right_rounded),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: headers
                        .map(
                          (h) => Expanded(
                            child: Text(
                              h,
                              textAlign: TextAlign.center,
                              style: AppTheme.bodyStyle(
                                size: 11.5,
                                weight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        )
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      childAspectRatio: 0.92,
                    ),
                    itemCount: leadingBlanks + daysInMonth,
                    itemBuilder: (_, idx) {
                      if (idx < leadingBlanks) {
                        return const SizedBox.shrink();
                      }
                      final day = idx - leadingBlanks + 1;
                      final cellDate = DateTime(_month.year, _month.month, day);
                      final isSelected = _selectedDay.year == cellDate.year &&
                          _selectedDay.month == cellDate.month &&
                          _selectedDay.day == cellDate.day;
                      final exp = expenseByDay[day] ?? 0;
                      final inc = incomeByDay[day] ?? 0;
                      return GestureDetector(
                        onTap: () => setState(() => _selectedDay = cellDate),
                        child: Container(
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.pillActive
                                : AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(12),
                            border: isSelected
                                ? Border.all(
                                    color: AppColors.textPrimary,
                                    width: 1.2,
                                  )
                                : null,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$day',
                                style: AppTheme.amountStyle(
                                  size: 13,
                                  weight: isSelected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  if (inc > 0)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: AppColors.income,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                  if (exp > 0)
                                    Container(
                                      width: 5,
                                      height: 5,
                                      margin: const EdgeInsets.symmetric(
                                        horizontal: 1,
                                      ),
                                      decoration: const BoxDecoration(
                                        color: AppColors.expense,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Text(
                  DateFormatter.formatDate(_selectedDay),
                  style: AppTheme.titleStyle(size: 15),
                ),
                const Spacer(),
                Text(
                  '${selectedTxns.length} item${selectedTxns.length == 1 ? '' : 's'}',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: selectedTxns.isEmpty
                ? Center(
                    child: Text(
                      'No transactions on ${DateFormatter.formatDate(_selectedDay)}',
                      style: AppTheme.bodyStyle(
                        size: 13.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 108),
                    itemCount: selectedTxns.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final t = selectedTxns[idx];
                      return TransactionListTile(
                        key: ValueKey(t.id),
                        transaction: t,
                        category: catMap[t.categoryId],
                        account: accMap[t.accountId],
                        toAccount: t.toAccountId != null
                            ? accMap[t.toAccountId]
                            : null,
                        currencySymbol: symbol,
                        onTap: () => context.push('/edit-transaction/${t.id}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// 3. CUSTOM VIEW SCREEN
// ---------------------------------------------------------------------------

class CustomViewScreen extends ConsumerStatefulWidget {
  const CustomViewScreen({super.key});

  @override
  ConsumerState<CustomViewScreen> createState() => _CustomViewScreenState();
}

class _CustomViewScreenState extends ConsumerState<CustomViewScreen> {
  final _searchCtrl = TextEditingController();
  DateTimeRange? _range;
  final Set<String> _types = {};
  final Set<String> _accountIds = {};
  final Set<String> _categoryIds = {};
  final Set<String> _tagIds = {};
  String _sortBy = 'newest'; // newest | oldest | highest | lowest

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final txns = ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final tags = ref.watch(tagsStreamProvider).asData?.value ?? const [];
    final symbol = ref.watch(currencySymbolProvider);

    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};

    final query = _searchCtrl.text.trim().toLowerCase();
    final startMs = _range != null
        ? DateTime(_range!.start.year, _range!.start.month, _range!.start.day)
            .millisecondsSinceEpoch
        : null;
    final endMs = _range != null
        ? DateTime(_range!.end.year, _range!.end.month, _range!.end.day + 1)
            .millisecondsSinceEpoch
        : null;

    final filtered = txns.where((t) {
      if (_types.isNotEmpty && !_types.contains(t.type)) return false;
      if (startMs != null && t.dateTimeMs < startMs) return false;
      if (endMs != null && t.dateTimeMs >= endMs) return false;
      if (_accountIds.isNotEmpty &&
          !_accountIds.contains(t.accountId) &&
          !_accountIds.contains(t.toAccountId)) {
        return false;
      }
      if (_categoryIds.isNotEmpty &&
          (t.categoryId == null || !_categoryIds.contains(t.categoryId))) {
        return false;
      }
      if (_tagIds.isNotEmpty) {
        final tTags = decodeTagIds(t.tagIdsJson);
        if (!tTags.any(_tagIds.contains)) return false;
      }
      if (query.isNotEmpty) {
        final note = (t.note ?? '').toLowerCase();
        final catName = (catMap[t.categoryId]?.name ?? '').toLowerCase();
        final accName = (accMap[t.accountId]?.name ?? '').toLowerCase();
        if (!note.contains(query) &&
            !catName.contains(query) &&
            !accName.contains(query)) {
          return false;
        }
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      switch (_sortBy) {
        case 'oldest':
          return a.dateTimeMs.compareTo(b.dateTimeMs);
        case 'highest':
          return b.amountPaise.compareTo(a.amountPaise);
        case 'lowest':
          return a.amountPaise.compareTo(b.amountPaise);
        case 'newest':
        default:
          return b.dateTimeMs.compareTo(a.dateTimeMs);
      }
    });

    var totalIn = 0;
    var totalOut = 0;
    for (final t in filtered) {
      if (t.type == 'income') totalIn += t.amountPaise;
      if (t.type == 'expense') totalOut += t.amountPaise;
    }

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Custom View'),
        actions: [
          if (_hasFilters)
            TextButton(
              onPressed: () => setState(() {
                _searchCtrl.clear();
                _range = null;
                _types.clear();
                _accountIds.clear();
                _categoryIds.clear();
                _tagIds.clear();
              }),
              child: const Text('Reset'),
            ),
          IconButton(
            tooltip: 'Export filtered',
            onPressed: filtered.isEmpty
                ? null
                : () => ExportSheet.show(
                      context: context,
                      ref: ref,
                      title: 'Custom View',
                      txns: filtered,
                    ),
            icon: const Icon(Icons.file_download_outlined),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _searchCtrl,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    hintText: 'Search notes, categories, accounts',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ActionChip(
                        avatar: const Icon(Icons.date_range_rounded, size: 16),
                        label: Text(
                          _range == null
                              ? 'Any date'
                              : '${DateFormatter.formatShortDay(_range!.start)} - ${DateFormatter.formatShortDay(_range!.end)}',
                        ),
                        onPressed: () async {
                          final picked = await showDateRangePicker(
                            context: context,
                            firstDate: DateTime(2015),
                            lastDate: DateTime(2100),
                            initialDateRange: _range,
                          );
                          if (picked != null) {
                            setState(() => _range = picked);
                          }
                        },
                      ),
                      const SizedBox(width: 8),
                      ActionChip(
                        avatar: const Icon(Icons.sort_rounded, size: 16),
                        label: Text('Sort: $_sortBy'),
                        onPressed: _pickSort,
                      ),
                      const SizedBox(width: 8),
                      for (final t in ['expense', 'income', 'transfer']) ...[
                        FilterChip(
                          label: Text(t[0].toUpperCase() + t.substring(1)),
                          selected: _types.contains(t),
                          onSelected: (sel) => setState(() {
                            if (sel) {
                              _types.add(t);
                            } else {
                              _types.remove(t);
                            }
                          }),
                        ),
                        const SizedBox(width: 6),
                      ],
                      ActionChip(
                        label: Text(
                          _accountIds.isEmpty
                              ? 'Accounts'
                              : 'Accounts (${_accountIds.length})',
                        ),
                        onPressed: () => _pickMulti(
                          title: 'Filter Accounts',
                          options: [
                            for (final a in accounts) (a.id, a.name),
                          ],
                          selected: _accountIds,
                        ),
                      ),
                      const SizedBox(width: 6),
                      ActionChip(
                        label: Text(
                          _categoryIds.isEmpty
                              ? 'Categories'
                              : 'Categories (${_categoryIds.length})',
                        ),
                        onPressed: () => _pickMulti(
                          title: 'Filter Categories',
                          options: [
                            for (final c in categories) (c.id, c.name),
                          ],
                          selected: _categoryIds,
                        ),
                      ),
                      if (tags.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        ActionChip(
                          label: Text(
                            _tagIds.isEmpty
                                ? 'Tags'
                                : 'Tags (${_tagIds.length})',
                          ),
                          onPressed: () => _pickMulti(
                            title: 'Filter Tags',
                            options: [
                              for (final t in tags) (t.id, t.name),
                            ],
                            selected: _tagIds,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cardBg,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '${filtered.length} result${filtered.length == 1 ? '' : 's'}',
                        style: AppTheme.bodyStyle(
                          size: 13,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'In ${MoneyFormatter.format(totalIn, symbol: symbol)} · Out ${MoneyFormatter.format(totalOut, symbol: symbol)}',
                        style: AppTheme.amountStyle(
                          size: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No transactions match your filters.',
                      style: AppTheme.bodyStyle(
                        size: 14,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) {
                      final t = filtered[idx];
                      return TransactionListTile(
                        key: ValueKey(t.id),
                        transaction: t,
                        category: catMap[t.categoryId],
                        account: accMap[t.accountId],
                        toAccount: t.toAccountId != null
                            ? accMap[t.toAccountId]
                            : null,
                        currencySymbol: symbol,
                        onTap: () => context.push('/edit-transaction/${t.id}'),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  bool get _hasFilters =>
      _searchCtrl.text.isNotEmpty ||
      _range != null ||
      _types.isNotEmpty ||
      _accountIds.isNotEmpty ||
      _categoryIds.isNotEmpty ||
      _tagIds.isNotEmpty;

  Future<void> _pickSort() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final opt in const [
              ('newest', 'Newest first'),
              ('oldest', 'Oldest first'),
              ('highest', 'Highest amount'),
              ('lowest', 'Lowest amount'),
            ])
              ListTile(
                title: Text(opt.$2),
                trailing: _sortBy == opt.$1
                    ? const Icon(Icons.check_rounded, color: AppColors.income)
                    : null,
                onTap: () {
                  setState(() => _sortBy = opt.$1);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickMulti({
    required String title,
    required List<(String id, String name)> options,
    required Set<String> selected,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          return SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
                  child: Row(
                    children: [
                      Text(title, style: AppTheme.titleStyle(size: 17)),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          setState(() => selected.clear());
                          setSheetState(() {});
                        },
                        child: const Text('Clear'),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: options.map((o) {
                      final isChecked = selected.contains(o.$1);
                      return CheckboxListTile(
                        value: isChecked,
                        title: Text(o.$2),
                        onChanged: (v) {
                          setState(() {
                            if (v == true) {
                              selected.add(o.$1);
                            } else {
                              selected.remove(o.$1);
                            }
                          });
                          setSheetState(() {});
                        },
                      );
                    }).toList(growable: false),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
