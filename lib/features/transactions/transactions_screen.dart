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
import 'package:gist_money/shared/widgets/transaction_list_tile.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _typeFilter = 'all'; // all | expense | income | transfer
  String? _accountFilter;
  String? _categoryFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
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

    final filtered = txns.where((t) {
      if (_typeFilter != 'all' && t.type != _typeFilter) return false;
      if (_accountFilter != null &&
          t.accountId != _accountFilter &&
          t.toAccountId != _accountFilter) {
        return false;
      }
      if (_categoryFilter != null && t.categoryId != _categoryFilter) {
        return false;
      }
      if (_search.isNotEmpty) {
        final q = _search.toLowerCase();
        final note = (t.note ?? '').toLowerCase();
        final catName = (catMap[t.categoryId]?.name ?? '').toLowerCase();
        final accName = (accMap[t.accountId]?.name ?? '').toLowerCase();
        if (!note.contains(q) && !catName.contains(q) && !accName.contains(q)) {
          return false;
        }
      }
      return true;
    }).toList(growable: false);

    final grouped = _groupByDay(filtered);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            onPressed: () => context.push('/import'),
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Import CSV',
          ),
          IconButton(
            onPressed: filtered.isEmpty
                ? null
                : () => _exportCsv(filtered, catMap, accMap, tagMap),
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Export CSV',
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
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search transactions',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _search.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                        },
                        icon: const Icon(Icons.close_rounded, size: 18),
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final t in [
                  ('all', 'All'),
                  ('expense', 'Expense'),
                  ('income', 'Income'),
                  ('transfer', 'Transfer'),
                ]) ...[
                  ChoiceChip(
                    label: Text(t.$2),
                    selected: _typeFilter == t.$1,
                    selectedColor: AppColors.primaryButtonBg,
                    backgroundColor: AppColors.cardBg,
                    labelStyle: AppTheme.bodyStyle(
                      size: 13,
                      weight: FontWeight.w600,
                      color: _typeFilter == t.$1
                          ? AppColors.primaryButtonFg
                          : AppColors.textSecondary,
                    ),
                    shape: const StadiumBorder(
                      side: BorderSide(color: AppColors.cardBorder),
                    ),
                    onSelected: (_) => setState(() => _typeFilter = t.$1),
                  ),
                  const SizedBox(width: 8),
                ],
                ActionChip(
                  backgroundColor: _accountFilter != null
                      ? AppColors.surfaceElevated
                      : AppColors.cardBg,
                  side: const BorderSide(color: AppColors.cardBorder),
                  shape: const StadiumBorder(),
                  label: Text(
                    _accountFilter == null
                        ? 'Account'
                        : (accMap[_accountFilter]?.name ?? 'Account'),
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: _accountFilter != null
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  onPressed: () => _pickAccountFilter(accounts),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  backgroundColor: _categoryFilter != null
                      ? AppColors.surfaceElevated
                      : AppColors.cardBg,
                  side: const BorderSide(color: AppColors.cardBorder),
                  shape: const StadiumBorder(),
                  label: Text(
                    _categoryFilter == null
                        ? 'Category'
                        : (catMap[_categoryFilter]?.name ?? 'Category'),
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: _categoryFilter != null
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                  onPressed: () => _pickCategoryFilter(categories),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: grouped.isEmpty
                ? Center(
                    child: Text(
                      'No matching transactions',
                      style: AppTheme.bodyStyle(
                        size: 15,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    itemCount: grouped.length,
                    itemBuilder: (_, idx) {
                      final dayGroup = grouped[idx];
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  DateFormatter.formatRelativeDay(dayGroup.day),
                                  style: AppTheme.titleStyle(
                                    size: 14.5,
                                    weight: FontWeight.w600,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                Text(
                                  MoneyFormatter.format(
                                    dayGroup.netPaise,
                                    symbol: currencySymbol,
                                    showPlusSign: true,
                                  ),
                                  style: AppTheme.amountStyle(
                                    size: 13.5,
                                    color: dayGroup.netPaise < 0
                                        ? AppColors.expense
                                        : dayGroup.netPaise > 0
                                            ? AppColors.income
                                            : AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          for (final t in dayGroup.items) ...[
                            TransactionListTile(
                              key: ValueKey(t.id),
                              transaction: t,
                              category: catMap[t.categoryId],
                              account: accMap[t.accountId],
                              toAccount: t.toAccountId != null
                                  ? accMap[t.toAccountId]
                                  : null,
                              currencySymbol: currencySymbol,
                              showTimeInsteadOfDate: true,
                              onTap: () =>
                                  context.push('/edit-transaction/${t.id}'),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  List<_DayGroup> _groupByDay(List<Transaction> list) {
    final map = <DateTime, List<Transaction>>{};
    for (final t in list) {
      final dt = DateTime.fromMillisecondsSinceEpoch(t.dateTimeMs);
      final day = DateTime(dt.year, dt.month, dt.day);
      map.putIfAbsent(day, () => []).add(t);
    }
    return map.entries.map((e) {
      var net = 0;
      for (final t in e.value) {
        if (t.type == 'expense') net -= t.amountPaise;
        if (t.type == 'income') net += t.amountPaise;
      }
      return _DayGroup(day: e.key, items: e.value, netPaise: net);
    }).toList(growable: false);
  }

  Future<void> _pickAccountFilter(List<Account> accounts) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All accounts'),
              onTap: () {
                setState(() => _accountFilter = null);
                Navigator.pop(ctx);
              },
            ),
            for (final a in accounts)
              ListTile(
                title: Text(a.name),
                onTap: () {
                  setState(() => _accountFilter = a.id);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickCategoryFilter(List<Category> categories) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: const Text('All categories'),
              onTap: () {
                setState(() => _categoryFilter = null);
                Navigator.pop(ctx);
              },
            ),
            for (final c in categories)
              ListTile(
                title: Text(c.name),
                onTap: () {
                  setState(() => _categoryFilter = c.id);
                  Navigator.pop(ctx);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _exportCsv(
    List<Transaction> txns,
    Map<String, Category> catMap,
    Map<String, Account> accMap,
    Map<String, Tag> tagMap,
  ) async {
    final csvStr = CsvService.exportTransactionsCsv(
      txns: txns,
      categoryMap: catMap,
      accountMap: accMap,
      tagMap: tagMap,
      decodeTags: decodeTagIds,
    );
    final dir = await getTemporaryDirectory();
    final path = p.join(
      dir.path,
      'gist_money_transactions_${DateTime.now().millisecondsSinceEpoch}.csv',
    );
    await File(path).writeAsString(csvStr);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'text/csv')],
        text: 'Gist Money transactions export',
      ),
    );
  }
}

class _DayGroup {
  const _DayGroup({
    required this.day,
    required this.items,
    required this.netPaise,
  });

  final DateTime day;
  final List<Transaction> items;
  final int netPaise;
}
