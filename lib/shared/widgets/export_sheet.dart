import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/export_service.dart';
import 'package:material_ui/material_ui.dart';

/// Shared bottom sheet to export a list of transactions as CSV, Excel (.xlsx), or PDF.
class ExportSheet {
  static Future<void> show({
    required BuildContext context,
    required WidgetRef ref,
    required String title,
    required List<Transaction> txns,
  }) async {
    if (txns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No transactions to export in this view.')),
      );
      return;
    }

    final categories =
        ref.read(categoriesStreamProvider).asData?.value ?? const <Category>[];
    final accounts =
        ref.read(accountsStreamProvider).asData?.value ?? const <Account>[];
    final tags = ref.read(tagsStreamProvider).asData?.value ?? const <Tag>[];
    final currencySymbol = ref.read(currencySymbolProvider);

    final format = await showModalBottomSheet<ExportFormat>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Export Data', style: AppTheme.titleStyle(size: 19)),
                        const SizedBox(height: 2),
                        Text(
                          '$title · ${txns.length} transaction${txns.length == 1 ? '' : 's'}',
                          style: AppTheme.bodyStyle(
                            size: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _FormatOptionTile(
                icon: Icons.table_rows_rounded,
                accent: AppColors.accentCategories,
                title: 'CSV Spreadsheet (.csv)',
                subtitle: 'Universal comma-separated file for Excel & import',
                onTap: () => Navigator.pop(ctx, ExportFormat.csv),
              ),
              const SizedBox(height: 10),
              _FormatOptionTile(
                icon: Icons.grid_on_rounded,
                accent: AppColors.accentTransactions,
                title: 'Excel Workbook (.xlsx)',
                subtitle: 'Formatted spreadsheet with column headers',
                onTap: () => Navigator.pop(ctx, ExportFormat.xlsx),
              ),
              const SizedBox(height: 10),
              _FormatOptionTile(
                icon: Icons.picture_as_pdf_rounded,
                accent: AppColors.accentBudgets,
                title: 'PDF Statement (.pdf)',
                subtitle: 'Clean printable report with totals summary',
                onTap: () => Navigator.pop(ctx, ExportFormat.pdf),
              ),
            ],
          ),
        ),
      ),
    );

    if (format == null || !context.mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Preparing export...'),
        duration: Duration(milliseconds: 900),
      ),
    );

    try {
      await ExportService.exportTransactions(
        format: format,
        title: title,
        currencySymbol: currencySymbol,
        txns: txns,
        categoryMap: {for (final c in categories) c.id: c},
        accountMap: {for (final a in accounts) a.id: a},
        tagMap: {for (final t in tags) t.id: t},
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }
}

class _FormatOptionTile extends StatelessWidget {
  const _FormatOptionTile({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: accent, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: AppTheme.bodyStyle(
                        size: 14,
                        weight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTheme.bodyStyle(
                        size: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
