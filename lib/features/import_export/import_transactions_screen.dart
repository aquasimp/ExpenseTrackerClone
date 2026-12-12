import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/db/seed_ids.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/automation_service.dart';
import 'package:gist_money/data/services/csv_service.dart';
import 'package:gist_money/shared/widgets/empty_illustrations.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ImportTransactionsScreen extends ConsumerStatefulWidget {
  const ImportTransactionsScreen({super.key});

  @override
  ConsumerState<ImportTransactionsScreen> createState() =>
      _ImportTransactionsScreenState();
}

class _ImportTransactionsScreenState
    extends ConsumerState<ImportTransactionsScreen> {
  bool _showDetails = false;
  bool _busy = false;
  double? _importProgress;

  @override
  Widget build(BuildContext context) {
    final bottomPad = MediaQuery.viewPaddingOf(context).bottom;

    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            // Top bar matching SS5
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
              child: Row(
                children: [
                  InkWell(
                    onTap: () => context.pop(),
                    customBorder: const CircleBorder(),
                    child: Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        color: AppColors.surfaceElevated,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.arrow_back_rounded,
                        color: AppColors.textPrimary,
                        size: 20,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Import transactions',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.titleStyle(
                        size: 21,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ImportHeroBanner(),
                    const SizedBox(height: 22),
                    Text(
                      'Preparing Your File for Import',
                      style: AppTheme.titleStyle(
                        size: 20,
                        weight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Before we begin importing your transactions, please ensure your file is in CSV format and follows the guidelines below. This ensures a smooth and efficient import process.',
                      style: AppTheme.bodyStyle(
                        size: 14.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Note: If you have your transactions in an Excel file, please export it to CSV format before proceeding.',
                      style: AppTheme.bodyStyle(
                        size: 14.5,
                        color: AppColors.textSecondary,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Underlined dashed link matching SS5
                    InkWell(
                      onTap: _downloadSampleCsv,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: CustomPaint(
                          painter: _DashedUnderlinePainter(),
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 3),
                            child: Text(
                              'Download a sample CSV file.',
                              style: AppTheme.titleStyle(
                                size: 17,
                                weight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // "See more details" rounded pill + expandable column spec
                    Material(
                      color: AppColors.cardBg,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: const BorderSide(color: AppColors.cardBorder),
                      ),
                      child: InkWell(
                        onTap: () => setState(() => _showDetails = !_showDetails),
                        borderRadius: BorderRadius.circular(24),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 14,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'See more details',
                                style: AppTheme.titleStyle(
                                  size: 15.5,
                                  weight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                _showDetails
                                    ? Icons.keyboard_arrow_up_rounded
                                    : Icons.keyboard_arrow_down_rounded,
                                color: AppColors.textSecondary,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_showDetails) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.cardBg,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.cardBorder),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Required & Supported Columns',
                              style: AppTheme.titleStyle(
                                size: 15,
                                weight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const _ColSpecRow('Date', 'Required (e.g. 03 Dec 2026 or 2026-12-03)'),
                            const _ColSpecRow('Time', 'Optional (e.g. 12:21 PM or 14:30)'),
                            const _ColSpecRow('Type', 'Expense, Income, or Transfer'),
                            const _ColSpecRow('Amount', 'Required positive number (e.g. 649 or 1250.50)'),
                            const _ColSpecRow('Category', 'Matches existing or creates new (default: Others)'),
                            const _ColSpecRow('Account', 'Matches existing or creates new (default: Cash)'),
                            const _ColSpecRow('Note', 'Optional description'),
                            const _ColSpecRow('Tags', 'Optional semicolon/comma separated tags'),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // Bottom drop-zone card matching SS5
            Container(
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(16, 16, 16, 18 + bottomPad),
              decoration: const BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
                border: Border(
                  top: BorderSide(color: AppColors.cardBorder),
                ),
              ),
              child: DashedBorderBox(
                radius: 22,
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.download_for_offline_outlined,
                          size: 30,
                          color: AppColors.textSecondary,
                        ),
                        const SizedBox(width: 14),
                        Flexible(
                          child: Text(
                            'Select a CSV file to\nimport transactions',
                            style: AppTheme.bodyStyle(
                              size: 16,
                              color: AppColors.textSecondary,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),
                    if (_importProgress != null) ...[
                      LinearProgressIndicator(
                        value: _importProgress,
                        color: AppColors.income,
                        backgroundColor: AppColors.scaffoldBg,
                      ),
                      const SizedBox(height: 12),
                    ],
                    SizedBox(
                      width: 170,
                      height: 48,
                      child: FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primaryButtonBg,
                          foregroundColor: AppColors.primaryButtonFg,
                          shape: const StadiumBorder(),
                        ),
                        onPressed: _busy ? null : _pickAndParseCsv,
                        child: _busy
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: AppColors.primaryButtonFg,
                                ),
                              )
                            : Text(
                                'Select File',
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
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _downloadSampleCsv() async {
    final csvText = CsvService.generateSampleCsv();
    final dir = await getTemporaryDirectory();
    final filePath = p.join(dir.path, 'gist_money_sample_import.csv');
    await File(filePath).writeAsString(csvText);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(filePath, mimeType: 'text/csv')],
        text: 'Sample CSV template for Xencia import',
      ),
    );
  }

  Future<void> _pickAndParseCsv() async {
    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
      );
      if (picked == null) return;

      final String csvContent;
      if (picked.path != null) {
        csvContent = await File(picked.path!).readAsString();
      } else {
        final bytes = await picked.readAsBytes();
        csvContent = utf8.decode(bytes, allowMalformed: true);
      }

      final db = ref.read(appDatabaseProvider);
      final existingTxns = await db.getActiveTransactions();
      final existingAccs = await db.getActiveAccounts();
      final accNamesById = {for (final a in existingAccs) a.id: a.name};

      final existingFingerprints = existingTxns.map((t) {
        return CsvService.buildFingerprint(
          dateTime: DateTime.fromMillisecondsSinceEpoch(t.dateTimeMs),
          type: t.type,
          amountPaise: t.amountPaise,
          accountKey: accNamesById[t.accountId] ?? 'Cash',
          destination: accNamesById[t.toAccountId],
          note: t.note,
        );
      }).toSet();

      final result = await CsvService.parseCsvInIsolate(
        csvText: csvContent,
        existingFingerprints: existingFingerprints,
      );

      if (!mounted) return;
      await _showPreviewSheet(result);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to read CSV: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showPreviewSheet(CsvParseResult result) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
            child: SizedBox(
              height: MediaQuery.sizeOf(ctx).height * 0.72,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Import preview',
                    style: AppTheme.titleStyle(size: 20, weight: FontWeight.w700),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _statPill(
                        '${result.validRows.length} ready',
                        AppColors.income,
                      ),
                      if (result.duplicateCount > 0)
                        _statPill(
                          '${result.duplicateCount} duplicates skipped',
                          AppColors.warning,
                        ),
                      if (result.errors.isNotEmpty)
                        _statPill(
                          '${result.errors.length} invalid',
                          AppColors.expense,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      children: [
                        if (result.errors.isNotEmpty) ...[
                          Text(
                            'Validation errors',
                            style: AppTheme.titleStyle(
                              size: 14,
                              weight: FontWeight.w600,
                              color: AppColors.expense,
                            ),
                          ),
                          const SizedBox(height: 6),
                          for (final err in result.errors.take(15))
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                'Row ${err.rowNumber}: ${err.message}',
                                style: AppTheme.bodyStyle(
                                  size: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ),
                          const Divider(height: 20),
                        ],
                        for (final row in result.validRows.take(30))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              row.note ?? row.categoryName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyStyle(
                                size: 14,
                                weight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              '${DateFormatter.formatDate(row.dateTime)} · ${row.categoryName} · ${row.accountName}',
                              style: AppTheme.bodyStyle(
                                size: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            trailing: Text(
                              MoneyFormatter.format(
                                row.type == 'expense'
                                    ? -row.amountPaise
                                    : row.amountPaise,
                                showPlusSign: row.type == 'income',
                              ),
                              style: AppTheme.amountStyle(
                                size: 14,
                                weight: FontWeight.w600,
                                color: row.type == 'expense'
                                    ? AppColors.expense
                                    : AppColors.income,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            side: const BorderSide(color: AppColors.cardBorder),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.primaryButtonBg,
                            foregroundColor: AppColors.primaryButtonFg,
                            minimumSize: const Size.fromHeight(48),
                            shape: const StadiumBorder(),
                          ),
                          onPressed: result.validRows.isEmpty
                              ? null
                              : () => Navigator.pop(ctx, true),
                          child: Text(
                            'Import ${result.validRows.length}',
                            style: AppTheme.titleStyle(
                              size: 15,
                              weight: FontWeight.w700,
                              color: AppColors.primaryButtonFg,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    if (confirmed == true && mounted) {
      await _bulkImport(result.validRows);
    }
  }

  Widget _statPill(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style: AppTheme.bodyStyle(
          size: 12.5,
          weight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Future<void> _bulkImport(List<ParsedCsvTransaction> rows) async {
    setState(() => _importProgress = 0.05);
    final db = ref.read(appDatabaseProvider);

    final accounts = await db.getActiveAccounts();
    final categories = await db.getActiveCategories();
    final tags = await db.getActiveTags();

    final accByName = {for (final a in accounts) a.name.toLowerCase(): a.id};
    final catByName = {for (final c in categories) c.name.toLowerCase(): c.id};
    final tagByName = {for (final t in tags) t.name.toLowerCase(): t.id};

    final now = AppDatabase.nowMs();
    final txnCompanions = <TransactionsCompanion>[];
    final tagCompanions = <TransactionTagsCompanion>[];

    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];

      var accId = accByName[r.accountName.toLowerCase()];
      if (accId == null) {
        await db.upsertAccount(
          name: r.accountName,
          type: 'bank',
          openingBalancePaise: 0,
          colorHex: AppColors.catBlue.toARGB32(),
        );
        final updatedAccs = await db.getActiveAccounts();
        accId = updatedAccs
                .where((a) => a.name.toLowerCase() == r.accountName.toLowerCase())
                .firstOrNull
                ?.id ??
            SeedIds.cashAccountId;
        accByName[r.accountName.toLowerCase()] = accId;
      }

      String? toAccId;
      if (r.type == 'transfer' && r.toAccountName != null) {
        toAccId = accByName[r.toAccountName!.toLowerCase()];
        if (toAccId == null) {
          await db.upsertAccount(
            name: r.toAccountName!,
            type: 'bank',
            openingBalancePaise: 0,
            colorHex: AppColors.catGreen.toARGB32(),
          );
          final updatedAccs = await db.getActiveAccounts();
          toAccId = updatedAccs
              .where((a) =>
                  a.name.toLowerCase() == r.toAccountName!.toLowerCase())
              .firstOrNull
              ?.id;
          if (toAccId != null) {
            accByName[r.toAccountName!.toLowerCase()] = toAccId;
          }
        }
      }

      String? catId;
      if (r.type != 'transfer') {
        catId = catByName[r.categoryName.toLowerCase()];
        if (catId == null) {
          catId = await db.upsertCategory(
            name: r.categoryName,
            type: r.type == 'income' ? 'income' : 'expense',
            iconKey: 'others',
            colorHex: AppColors
                .categoryPalette[i % AppColors.categoryPalette.length]
                .toARGB32(),
          );
          catByName[r.categoryName.toLowerCase()] = catId;
        }
      }

      final rowTagIds = <String>[];
      for (final tagName in r.tagNames) {
        var tId = tagByName[tagName.toLowerCase()];
        if (tId == null) {
          tId = await db.upsertTag(
            name: tagName,
            colorHex: AppColors.accentTags.toARGB32(),
          );
          tagByName[tagName.toLowerCase()] = tId;
        }
        rowTagIds.add(tId);
      }

      final txnId = AppDatabase.newId();
      txnCompanions.add(
        TransactionsCompanion.insert(
          id: txnId,
          type: r.type,
          amountPaise: r.amountPaise,
          dateTimeMs: r.dateTime.millisecondsSinceEpoch,
          accountId: accId,
          toAccountId: Value(toAccId),
          categoryId: Value(catId),
          note: Value(r.note),
          tagIdsJson: Value(jsonEncode(rowTagIds)),
          createdAt: now,
          updatedAt: now,
        ),
      );
      for (final tId in rowTagIds) {
        tagCompanions.add(
          TransactionTagsCompanion.insert(
            transactionId: txnId,
            tagId: tId,
            updatedAt: now,
          ),
        );
      }

      if (mounted && i % 20 == 0) {
        setState(() => _importProgress = 0.1 + 0.7 * (i / rows.length));
      }
    }

    await db.bulkInsertTransactions(txnCompanions, tagCompanions);
    await AutomationService.evaluateBudgetsForMonth(db, DateTime.now());
    if (!mounted) return;
    setState(() => _importProgress = null);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Imported ${rows.length} transactions')),
    );
    context.pop();
  }
}

class _ColSpecRow extends StatelessWidget {
  const _ColSpecRow(this.name, this.desc);
  final String name;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: RichText(
        text: TextSpan(
          children: [
            TextSpan(
              text: '$name: ',
              style: AppTheme.bodyStyle(
                size: 13,
                weight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            TextSpan(
              text: desc,
              style: AppTheme.bodyStyle(
                size: 13,
                color: AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DashedUnderlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.textPrimary
      ..strokeWidth = 1.6;
    final y = size.height - 1;
    for (double x = 0; x < size.width; x += 9) {
      final x2 = (x + 5).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(x2, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
