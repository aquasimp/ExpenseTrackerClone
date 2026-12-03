import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:go_router/go_router.dart';

class AccountsScreen extends ConsumerWidget {
  const AccountsScreen({super.key});

  static const _groupOrder = [
    ('cash', 'Cash', Icons.payments_rounded, AppColors.accentCash),
    ('bank', 'Bank', Icons.account_balance_rounded, AppColors.catBlue),
    ('credit_card', 'Credit Card', Icons.credit_card_rounded, AppColors.catAmber),
    ('wallet', 'Wallet/UPI', Icons.account_balance_wallet_rounded, AppColors.accentTags),
    ('savings', 'Savings', Icons.savings_rounded, AppColors.catPurple),
    ('investments', 'Investments', Icons.trending_up_rounded, AppColors.income),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showBalance = ref.watch(showBalancesProvider);
    final currencySymbol = ref.watch(currencySymbolProvider);
    final summaries = ref.watch(accountSummariesProvider);
    final availableBalance = ref.watch(totalAvailableBalancePaiseProvider);
    final availableCredit = ref.watch(totalAvailableCreditPaiseProvider);

    final topPad = MediaQuery.viewPaddingOf(context).top;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, topPad + 16, 16, 118),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row matching SS3
            Row(
              children: [
                Text(
                  'All Accounts',
                  style: AppTheme.titleStyle(size: 24, weight: FontWeight.w700),
                ),
                const SizedBox(width: 8),
                InkWell(
                  onTap: () => _showAccountsInfo(context),
                  borderRadius: BorderRadius.circular(12),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.info_outline_rounded,
                      color: AppColors.textSecondary,
                      size: 18,
                    ),
                  ),
                ),
                const Spacer(),
                Material(
                  color: AppColors.cardBg,
                  shape: const StadiumBorder(
                    side: BorderSide(color: AppColors.cardBorder),
                  ),
                  child: InkWell(
                    onTap: () => AddEditAccountSheet.show(context),
                    customBorder: const StadiumBorder(),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Text(
                        '+  Add account',
                        style: AppTheme.titleStyle(
                          size: 14.5,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // "Transactions based balance, act..." + Show balance switch
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Transactions based balance, active accounts',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.bodyStyle(
                      size: 12.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'Show balance',
                  style: AppTheme.bodyStyle(
                    size: 13,
                    weight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 6),
                Transform.scale(
                  scale: 0.88,
                  child: Switch(
                    value: showBalance,
                    onChanged: (val) {
                      ref
                          .read(appDatabaseProvider)
                          .setSetting('show_balances', val ? 'true' : 'false');
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // Two top summary cards: Available Balance & Available Credit
            Row(
              children: [
                Expanded(
                  child: _SummaryBalanceCard(
                    title: 'Available Balance',
                    value: showBalance
                        ? MoneyFormatter.format(
                            availableBalance,
                            symbol: currencySymbol,
                          )
                        : '*****',
                    onInfo: () => _showInfoDialog(
                      context,
                      'Available Balance',
                      'Combined balance across your Cash, Bank, and Wallet/UPI accounts.',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _SummaryBalanceCard(
                    title: 'Available Credit',
                    value: showBalance
                        ? MoneyFormatter.format(
                            availableCredit,
                            symbol: currencySymbol,
                          )
                        : '*****',
                    onInfo: () => _showInfoDialog(
                      context,
                      'Available Credit',
                      'Remaining available spending limit across all your credit cards.',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            // Grouped account sections
            for (final group in _groupOrder) ...[
              Builder(
                builder: (context) {
                  final items = summaries
                      .where((s) => s.account.type == group.$1)
                      .toList(growable: false);
                  if (items.isEmpty) return const SizedBox.shrink();

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(group.$3, color: group.$4, size: 22),
                            const SizedBox(width: 10),
                            Text(
                              group.$2,
                              style: AppTheme.titleStyle(
                                size: 18,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        for (var i = 0; i < items.length; i++) ...[
                          if (i > 0) const SizedBox(height: 10),
                          _AccountCard(
                            summary: items[i],
                            showBalance: showBalance,
                            currencySymbol: currencySymbol,
                            onTap: () =>
                                context.push('/account/${items[i].account.id}'),
                            onLongPress: () => AddEditAccountSheet.show(
                              context,
                              account: items[i].account,
                            ),
                            onPayBill: (items[i].isCreditCard &&
                                    items[i].outstandingPaise > 0)
                                ? () => PayCreditCardBillSheet.show(
                                      context,
                                      cardSummary: items[i],
                                    )
                                : null,
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAccountsInfo(BuildContext context) {
    _showInfoDialog(
      context,
      'Accounts & Balances',
      'Account balances update automatically whenever you record expenses, income, or transfers. Toggle "Show balance" whenever you want privacy in public.',
    );
  }

  void _showInfoDialog(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title, style: AppTheme.titleStyle(size: 18)),
        content: Text(
          body,
          style: AppTheme.bodyStyle(size: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }
}

class _SummaryBalanceCard extends StatelessWidget {
  const _SummaryBalanceCard({
    required this.title,
    required this.value,
    required this.onInfo,
  });

  final String title;
  final String value;
  final VoidCallback onInfo;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 14, 16),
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
              Flexible(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    size: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              GestureDetector(
                onTap: onInfo,
                child: const Icon(
                  Icons.info_outline_rounded,
                  size: 14,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.amountStyle(
              size: 19,
              weight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountCard extends StatelessWidget {
  const _AccountCard({
    required this.summary,
    required this.showBalance,
    required this.currencySymbol,
    required this.onTap,
    required this.onLongPress,
    this.onPayBill,
  });

  final AccountWithBalance summary;
  final bool showBalance;
  final String currencySymbol;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onPayBill;

  @override
  Widget build(BuildContext context) {
    final acc = summary.account;
    final displayBalance = !showBalance
        ? '*****'
        : summary.isCreditCard
            ? MoneyFormatter.format(
                summary.outstandingPaise,
                symbol: currencySymbol,
              )
            : MoneyFormatter.format(
                summary.balancePaise,
                symbol: currencySymbol,
              );

    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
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
                          acc.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.titleStyle(
                            size: 16.5,
                            weight: FontWeight.w500,
                          ),
                        ),
                        if (summary.isCreditCard && showBalance) ...[
                          const SizedBox(height: 3),
                          Text(
                            'Avail. ${MoneyFormatter.format(summary.availableCreditPaise, symbol: currencySymbol)} / ${MoneyFormatter.format(acc.creditLimitPaise ?? 0, symbol: currencySymbol)}',
                            style: AppTheme.bodyStyle(
                              size: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    displayBalance,
                    style: AppTheme.amountStyle(
                      size: 16,
                      weight: FontWeight.w600,
                      color: !showBalance
                          ? AppColors.textPrimary
                          : (summary.isCreditCard && summary.outstandingPaise > 0)
                              ? AppColors.expense
                              : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ],
              ),
              if (onPayBill != null) ...[
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: onPayBill,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      side: const BorderSide(color: AppColors.income),
                      foregroundColor: AppColors.income,
                    ),
                    icon: const Icon(Icons.check_circle_outline_rounded, size: 15),
                    label: const Text('Mark as paid', style: TextStyle(fontSize: 12)),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to record a credit card bill payment as a transfer into the card.
class PayCreditCardBillSheet extends ConsumerStatefulWidget {
  const PayCreditCardBillSheet({super.key, required this.cardSummary});

  final AccountWithBalance cardSummary;

  static Future<void> show(
    BuildContext context, {
    required AccountWithBalance cardSummary,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => PayCreditCardBillSheet(cardSummary: cardSummary),
    );
  }

  @override
  ConsumerState<PayCreditCardBillSheet> createState() =>
      _PayCreditCardBillSheetState();
}

class _PayCreditCardBillSheetState
    extends ConsumerState<PayCreditCardBillSheet> {
  late final TextEditingController _amountCtrl;
  final _noteCtrl = TextEditingController(text: 'Credit card bill payment');
  String? _fromAccountId;
  DateTime _date = DateTime.now();
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController(
      text: MoneyFormatter.formatPlainInput(
        widget.cardSummary.outstandingPaise,
      ),
    );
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
    final accounts = ref.watch(accountsStreamProvider).asData?.value ?? const [];
    final sourceAccounts = accounts
        .where((a) =>
            a.id != widget.cardSummary.account.id && a.type != 'credit_card')
        .toList(growable: false);

    if (_fromAccountId == null && sourceAccounts.isNotEmpty) {
      final defId = ref.read(defaultAccountIdProvider);
      _fromAccountId = sourceAccounts.any((a) => a.id == defId)
          ? defId
          : sourceAccounts.first.id;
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
                'Pay ${widget.cardSummary.account.name} Bill',
                style: AppTheme.titleStyle(size: 19),
              ),
              const SizedBox(height: 4),
              Text(
                'Outstanding: ${MoneyFormatter.format(widget.cardSummary.outstandingPaise, symbol: symbol)}',
                style: AppTheme.bodyStyle(
                  size: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
              if (sourceAccounts.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Text(
                    'Add a Bank, Cash, or Wallet account first to pay from.',
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.warning,
                    ),
                  ),
                )
              else ...[
                DropdownButtonFormField<String>(
                  initialValue: _fromAccountId,
                  decoration: const InputDecoration(labelText: 'Pay From'),
                  dropdownColor: AppColors.surfaceElevated,
                  items: sourceAccounts
                      .map(
                        (a) => DropdownMenuItem(
                          value: a.id,
                          child: Text(a.name),
                        ),
                      )
                      .toList(growable: false),
                  onChanged: (v) => setState(() => _fromAccountId = v),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _amountCtrl,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: AppTheme.amountStyle(size: 18),
                  decoration: InputDecoration(
                    labelText: 'Payment Amount ($symbol)',
                    prefixText: '$symbol ',
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.today_rounded),
                  title: const Text('Payment Date'),
                  subtitle: Text(DateFormatter.formatDate(_date)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2015),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) {
                      setState(() => _date = picked);
                    }
                  },
                ),
                TextField(
                  controller: _noteCtrl,
                  decoration: const InputDecoration(labelText: 'Note'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _error!,
                    style: AppTheme.bodyStyle(
                      size: 13,
                      color: AppColors.expense,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _saving
                        ? null
                        : () async {
                            final amt = MoneyFormatter.parseToPaise(
                              _amountCtrl.text,
                            );
                            if (amt == null || amt <= 0) {
                              setState(
                                () => _error = 'Enter a valid positive amount.',
                              );
                              return;
                            }
                            if (_fromAccountId == null) return;
                            setState(() => _saving = true);
                            await ref.read(appDatabaseProvider).upsertTransaction(
                                  type: 'transfer',
                                  amountPaise: amt,
                                  dateTimeMs: _date.millisecondsSinceEpoch,
                                  accountId: _fromAccountId!,
                                  toAccountId: widget.cardSummary.account.id,
                                  note: _noteCtrl.text.trim(),
                                );
                            if (context.mounted) Navigator.pop(context);
                          },
                    child: const Text('Record Bill Payment'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class AddEditAccountSheet extends ConsumerStatefulWidget {
  const AddEditAccountSheet({super.key, this.account});

  final Account? account;

  static Future<void> show(BuildContext context, {Account? account}) {
    return showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => AddEditAccountSheet(account: account),
    );
  }

  @override
  ConsumerState<AddEditAccountSheet> createState() =>
      _AddEditAccountSheetState();
}

class _AddEditAccountSheetState extends ConsumerState<AddEditAccountSheet> {
  final _nameCtrl = TextEditingController();
  final _openingCtrl = TextEditingController();
  final _limitCtrl = TextEditingController();
  final _statementDayCtrl = TextEditingController();
  final _dueDayCtrl = TextEditingController();

  late String _type;
  late Color _color;
  bool _billReminder = false;
  bool _saving = false;

  static const _types = [
    ('cash', 'Cash'),
    ('bank', 'Bank'),
    ('credit_card', 'Credit Card'),
    ('wallet', 'Wallet/UPI'),
    ('savings', 'Savings'),
    ('investments', 'Investments'),
  ];

  @override
  void initState() {
    super.initState();
    final acc = widget.account;
    _type = acc?.type ?? 'bank';
    _color = acc != null ? Color(acc.colorHex) : AppColors.catBlue;
    _billReminder = acc?.billReminderEnabled ?? false;

    if (acc != null) {
      _nameCtrl.text = acc.name;
      final openPaise = acc.type == 'credit_card'
          ? (-acc.openingBalancePaise).clamp(0, 1 << 60)
          : acc.openingBalancePaise;
      if (openPaise != 0) {
        _openingCtrl.text = MoneyFormatter.formatPlainInput(openPaise);
      }
      if (acc.creditLimitPaise != null && acc.creditLimitPaise! > 0) {
        _limitCtrl.text = MoneyFormatter.formatPlainInput(acc.creditLimitPaise!);
      }
      if (acc.statementDay != null) {
        _statementDayCtrl.text = acc.statementDay.toString();
      }
      if (acc.paymentDueDay != null) {
        _dueDayCtrl.text = acc.paymentDueDay.toString();
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _openingCtrl.dispose();
    _limitCtrl.dispose();
    _statementDayCtrl.dispose();
    _dueDayCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.account != null;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset + bottomPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  isEdit ? 'Edit account' : 'Add account',
                  style: AppTheme.titleStyle(size: 20, weight: FontWeight.w700),
                ),
                if (isEdit && widget.account!.name != 'Cash')
                  IconButton(
                    onPressed: _deleteAccount,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.expense,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text('Account type',
                style: AppTheme.bodyStyle(
                    size: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in _types)
                  ChoiceChip(
                    label: Text(t.$2),
                    selected: _type == t.$1,
                    selectedColor: AppColors.primaryButtonBg,
                    backgroundColor: AppColors.scaffoldBg,
                    labelStyle: AppTheme.bodyStyle(
                      size: 13,
                      weight: FontWeight.w600,
                      color: _type == t.$1
                          ? AppColors.primaryButtonFg
                          : AppColors.textSecondary,
                    ),
                    shape: const StadiumBorder(
                      side: BorderSide(color: AppColors.cardBorder),
                    ),
                    onSelected: (_) => setState(() => _type = t.$1),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Account name',
                hintText: 'e.g. HDFC Savings, SBI Card',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _openingCtrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
              ],
              decoration: InputDecoration(
                labelText: _type == 'credit_card'
                    ? 'Current outstanding (optional)'
                    : 'Opening balance',
                prefixText: '₹ ',
                hintText: '0',
              ),
            ),
            if (_type == 'credit_card') ...[
              const SizedBox(height: 12),
              TextField(
                controller: _limitCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                decoration: const InputDecoration(
                  labelText: 'Credit limit',
                  prefixText: '₹ ',
                  hintText: '100000',
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _statementDayCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Statement day (1-31)',
                        hintText: '15',
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _dueDayCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(
                        labelText: 'Payment due day (1-31)',
                        hintText: '5',
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Credit card bill reminder',
                  style: AppTheme.bodyStyle(size: 14.5),
                ),
                subtitle: Text(
                  'Remind 3 days before and on due day',
                  style: AppTheme.bodyStyle(
                    size: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                value: _billReminder,
                onChanged: (v) => setState(() => _billReminder = v),
              ),
            ],
            const SizedBox(height: 14),
            Text('Colour',
                style: AppTheme.bodyStyle(
                    size: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final c in AppColors.categoryPalette)
                  GestureDetector(
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 30,
                      height: 30,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: _color == c
                            ? Border.all(color: Colors.white, width: 2.5)
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryButtonBg,
                  foregroundColor: AppColors.primaryButtonFg,
                  shape: const StadiumBorder(),
                ),
                onPressed: _saving ? null : _save,
                child: Text(
                  isEdit ? 'Save changes' : 'Create account',
                  style: AppTheme.titleStyle(
                    size: 16,
                    weight: FontWeight.w700,
                    color: AppColors.primaryButtonFg,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter an account name')),
      );
      return;
    }

    final openRaw = _openingCtrl.text.trim();
    final parsedOpen = openRaw.isEmpty
        ? 0
        : (MoneyFormatter.parseToPaise(openRaw, allowNegative: true) ?? 0);
    final storedOpening =
        _type == 'credit_card' ? -parsedOpen.abs() : parsedOpen;

    int? limitPaise;
    int? stmtDay;
    int? dueDay;

    if (_type == 'credit_card') {
      limitPaise = _limitCtrl.text.trim().isEmpty
          ? 0
          : (MoneyFormatter.parseToPaise(_limitCtrl.text) ?? 0);
      if (limitPaise <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid credit limit')),
        );
        return;
      }
      stmtDay = int.tryParse(_statementDayCtrl.text.trim());
      if (stmtDay != null && (stmtDay < 1 || stmtDay > 31)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Statement day must be 1 to 31')),
        );
        return;
      }
      dueDay = int.tryParse(_dueDayCtrl.text.trim());
      if (dueDay != null && (dueDay < 1 || dueDay > 31)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Payment due day must be 1 to 31')),
        );
        return;
      }
    }

    setState(() => _saving = true);
    try {
      final db = ref.read(appDatabaseProvider);
      await db.upsertAccount(
            id: widget.account?.id,
            name: name,
            type: _type,
            openingBalancePaise: storedOpening,
            colorHex: _color.toARGB32(),
            creditLimitPaise: limitPaise,
            statementDay: stmtDay,
            paymentDueDay: dueDay,
            billReminderEnabled: _type == 'credit_card' ? _billReminder : false,
          );
      if (_type == 'credit_card' && _billReminder) {
        await AutomationService.checkCreditCardBillReminders(db);
      }
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteAccount() async {
    final acc = widget.account!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${acc.name}?', style: AppTheme.titleStyle(size: 18)),
        content: Text(
          'This removes the account from active lists. Existing transactions remain in history.',
          style: AppTheme.bodyStyle(size: 14, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.expense,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      await ref.read(appDatabaseProvider).softDeleteAccount(acc.id);
      if (mounted) Navigator.pop(context);
    }
  }
}
