import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/features/accounts/accounts_screen.dart';
import 'package:gist_money/shared/widgets/transaction_list_tile.dart';
import 'package:go_router/go_router.dart';

class AccountDetailScreen extends ConsumerWidget {
  const AccountDetailScreen({super.key, required this.accountId});

  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaries = ref.watch(accountSummariesProvider);
    final summary =
        summaries.where((s) => s.account.id == accountId).firstOrNull;
    final showBalance = ref.watch(showBalancesProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);
    final txns =
        ref.watch(transactionsStreamProvider).asData?.value ?? const [];
    final categories =
        ref.watch(categoriesStreamProvider).asData?.value ?? const [];
    final accounts =
        ref.watch(accountsStreamProvider).asData?.value ?? const [];

    if (summary == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Account')),
        body: const Center(child: Text('Account not found')),
      );
    }

    final acc = summary.account;
    final catMap = {for (final c in categories) c.id: c};
    final accMap = {for (final a in accounts) a.id: a};
    final filtered = txns
        .where((t) => t.accountId == acc.id || t.toAccountId == acc.id)
        .toList(growable: false);

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        title: Text(acc.name),
        actions: [
          IconButton(
            onPressed: () => AddEditAccountSheet.show(context, account: acc),
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit account',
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 14),
            child: Container(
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
                    summary.isCreditCard ? 'Current Outstanding' : 'Balance',
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    !showBalance
                        ? '*****'
                        : summary.isCreditCard
                            ? MoneyFormatter.format(
                                summary.outstandingPaise,
                                symbol: currencySymbol,
                              )
                            : MoneyFormatter.format(
                                summary.balancePaise,
                                symbol: currencySymbol,
                              ),
                    style: AppTheme.amountStyle(
                      size: 28,
                      weight: FontWeight.w700,
                    ),
                  ),
                  if (summary.isCreditCard) ...[
                    const SizedBox(height: 6),
                    Text(
                      !showBalance
                          ? 'Available Credit: *****'
                          : 'Available Credit: ${MoneyFormatter.format(summary.availableCreditPaise, symbol: currencySymbol)} / ${MoneyFormatter.format(acc.creditLimitPaise ?? 0, symbol: currencySymbol)}',
                      style: AppTheme.bodyStyle(
                        size: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (summary.outstandingPaise > 0) ...[
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => PayCreditCardBillSheet.show(
                          context,
                          cardSummary: summary,
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.income,
                          foregroundColor: Colors.black,
                        ),
                        icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                        label: const Text('Mark as paid'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No transactions for ${acc.name} yet.',
                      style: AppTheme.bodyStyle(
                        size: 14.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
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
                        currencySymbol: currencySymbol,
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
