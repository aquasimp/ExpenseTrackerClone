import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';

class FaqsScreen extends StatelessWidget {
  const FaqsScreen({super.key});

  static const _faqs = [
    (
      'Is my financial data stored privately on my device?',
      'Yes. Gist Money is local-first: every account, transaction, category, and receipt image is stored on your phone in an encrypted-ready local SQLite database. Receipt images never leave your device.'
    ),
    (
      'How do tags help organize my spending?',
      'Tags let you group transactions across different categories — for example tracking every meal, cab, and ticket under a single trip tag or separating business expenses from personal spending.'
    ),
    (
      'How do account balances work?',
      'Each account starts from its opening balance and automatically updates whenever you record expenses, income, or account-to-account transfers. You can mask all balances anytime using the "Show balance" toggle on the Accounts tab.'
    ),
    (
      'How do credit card limits and bill payments work?',
      'Spending on a credit card reduces your Available Credit and increases your outstanding balance. Recording a Transfer from your bank account to your credit card pays down the balance and restores Available Credit.'
    ),
    (
      'How do I import transactions from Excel or another app?',
      'Export your spreadsheet to CSV format, open Import transactions from the Home empty state or Transactions toolbar, download the sample CSV template if needed, and select your CSV file. Duplicate rows are automatically skipped.'
    ),
    (
      'How can I use Gist Money across multiple phones?',
      'Sign in with Google from the More tab to sync your transactions, accounts, categories, tags, budgets, scheduled transactions, and lending records securely to your private cloud account.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(title: const Text('FAQs')),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: _faqs.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, idx) {
          final item = _faqs[idx];
          return Container(
            decoration: BoxDecoration(
              color: AppColors.cardBg,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: AppColors.cardBorder),
            ),
            child: Theme(
              data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
                childrenPadding:
                    const EdgeInsets.fromLTRB(18, 0, 18, 16),
                title: Text(
                  item.$1,
                  style: AppTheme.titleStyle(size: 15.5, weight: FontWeight.w600),
                ),
                children: [
                  Text(
                    item.$2,
                    style: AppTheme.bodyStyle(
                      size: 14,
                      color: AppColors.textSecondary,
                      height: 1.45,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
