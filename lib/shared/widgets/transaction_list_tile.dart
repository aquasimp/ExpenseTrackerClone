import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/shared/widgets/category_icon_badge.dart';

/// Shared transaction card matching SS6's recent transaction card layout.
class TransactionListTile extends StatelessWidget {
  const TransactionListTile({
    super.key,
    required this.transaction,
    required this.category,
    required this.account,
    this.toAccount,
    required this.currencySymbol,
    this.showTimeInsteadOfDate = false,
    this.onTap,
  });

  final Transaction transaction;
  final Category? category;
  final Account? account;
  final Account? toAccount;
  final String currencySymbol;
  final bool showTimeInsteadOfDate;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isExpense = transaction.type == 'expense';
    final isIncome = transaction.type == 'income';
    final isTransfer = transaction.type == 'transfer';

    final title = (transaction.note != null && transaction.note!.trim().isNotEmpty)
        ? transaction.note!.trim()
        : isTransfer
        ? '${account?.name ?? 'Account'} → ${toAccount?.name ?? 'Account'}'
        : (category?.name ?? 'Others');

    final dt = DateTime.fromMillisecondsSinceEpoch(transaction.dateTimeMs);
    final subtitleLeft = isTransfer ? 'Transfer' : (category?.name ?? 'Others');
    final subtitleRight = showTimeInsteadOfDate
        ? '${account?.name ?? 'Cash'} · ${DateFormatter.formatTime(dt)}'
        : '${account?.name ?? 'Cash'} · ${DateFormatter.formatShortDay(dt)}';

    final amountColor = isExpense
        ? AppColors.expense
        : isIncome
        ? AppColors.income
        : AppColors.textPrimary;

    final signedPaise = isExpense ? -transaction.amountPaise : transaction.amountPaise;
    final formattedAmount = MoneyFormatter.format(
      signedPaise,
      symbol: currencySymbol,
      showPlusSign: isIncome,
    );

    final badgeColor = isTransfer
        ? AppColors.catBlue
        : Color(category?.colorHex ?? AppColors.catAmber.toARGB32());
    final iconKey = isTransfer ? 'bank' : (category?.iconKey ?? 'others');

    return Material(
      color: AppColors.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: const BorderSide(color: AppColors.cardBorder, width: 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(
            children: [
              CategoryIconBadge(
                iconKey: iconKey,
                color: badgeColor,
                size: 42,
                iconSize: 20,
                borderRadius: 13,
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 3,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.titleStyle(size: 15.5, weight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$subtitleLeft · $subtitleRight',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.bodyStyle(size: 12.5, color: AppColors.textSecondary),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 2,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formattedAmount,
                    style: AppTheme.amountStyle(
                      size: 15.5,
                      weight: FontWeight.w600,
                      color: amountColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
