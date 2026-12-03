import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:gist_money/data/providers/database_providers.dart';
import 'package:gist_money/data/services/csv_service.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

enum ExportFormat { csv, xlsx, pdf }

class ExportRowPayload {
  const ExportRowPayload({
    required this.dateStr,
    required this.timeStr,
    required this.typeLabel,
    required this.amountPaise,
    required this.categoryName,
    required this.accountName,
    required this.toAccountName,
    required this.note,
    required this.tags,
  });

  final String dateStr;
  final String timeStr;
  final String typeLabel;
  final int amountPaise;
  final String categoryName;
  final String accountName;
  final String toAccountName;
  final String note;
  final String tags;
}

abstract final class ExportService {
  static Future<void> exportTransactions({
    required ExportFormat format,
    required String title,
    required String currencySymbol,
    required List<Transaction> txns,
    required Map<String, Category> categoryMap,
    required Map<String, Account> accountMap,
    required Map<String, Tag> tagMap,
  }) async {
    final dir = await getTemporaryDirectory();
    final safe = title.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');

    if (format == ExportFormat.csv) {
      final csvText = await Isolate.run(() {
        return CsvService.exportTransactionsCsv(
          txns: txns,
          categoryMap: categoryMap,
          accountMap: accountMap,
          tagMap: tagMap,
          decodeTags: decodeTagIds,
        );
      });
      final path = p.join(dir.path, 'gist_money_$safe.csv');
      await File(path).writeAsString(csvText);
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: 'text/csv')],
          text: 'Gist Money export ($title)',
        ),
      );
      return;
    }

    final rows = txns.map((t) {
      final dt = DateTime.fromMillisecondsSinceEpoch(t.dateTimeMs);
      final typeLabel = switch (t.type) {
        'income' => 'Income',
        'transfer' => 'Transfer',
        _ => 'Expense',
      };
      final catName = t.type == 'transfer'
          ? 'Transfer'
          : (categoryMap[t.categoryId]?.name ?? 'Others');
      final accName = accountMap[t.accountId]?.name ?? 'Cash';
      final toAccName =
          t.toAccountId != null ? (accountMap[t.toAccountId]?.name ?? '') : '';
      final tags = decodeTagIds(t.tagIdsJson)
          .map((id) => tagMap[id]?.name)
          .whereType<String>()
          .join('; ');

      return ExportRowPayload(
        dateStr: DateFormatter.formatDate(dt),
        timeStr: DateFormatter.formatTime(dt),
        typeLabel: typeLabel,
        amountPaise: t.amountPaise,
        categoryName: catName,
        accountName: accName,
        toAccountName: toAccName,
        note: t.note ?? '',
        tags: tags,
      );
    }).toList(growable: false);

    if (format == ExportFormat.xlsx) {
      final bytes = await Isolate.run(() => _buildXlsxBytes(title, rows));
      final path = p.join(dir.path, 'gist_money_$safe.xlsx');
      await File(path).writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile(
              path,
              mimeType:
                  'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
            ),
          ],
          text: 'Gist Money XLSX export ($title)',
        ),
      );
      return;
    }

    final pdfBytes = await Isolate.run(
      () => _buildPdfBytes(title, currencySymbol, rows),
    );
    final path = p.join(dir.path, 'gist_money_$safe.pdf');
    await File(path).writeAsBytes(pdfBytes, flush: true);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(path, mimeType: 'application/pdf')],
        text: 'Gist Money PDF report ($title)',
      ),
    );
  }

  static Uint8List _buildXlsxBytes(String title, List<ExportRowPayload> rows) {
    final excel = Excel.createExcel();
    final sheetName = 'Transactions';
    final defaultSheet = excel.getDefaultSheet();
    if (defaultSheet != null && defaultSheet != sheetName) {
      excel.rename(defaultSheet, sheetName);
    }
    final sheet = excel[sheetName];

    sheet.appendRow([
      TextCellValue('Date'),
      TextCellValue('Time'),
      TextCellValue('Type'),
      TextCellValue('Amount'),
      TextCellValue('Category'),
      TextCellValue('Account'),
      TextCellValue('ToAccount'),
      TextCellValue('Note'),
      TextCellValue('Tags'),
    ]);

    var totalIncome = 0;
    var totalExpense = 0;
    for (final r in rows) {
      if (r.typeLabel == 'Income') totalIncome += r.amountPaise;
      if (r.typeLabel == 'Expense') totalExpense += r.amountPaise;
      sheet.appendRow([
        TextCellValue(r.dateStr),
        TextCellValue(r.timeStr),
        TextCellValue(r.typeLabel),
        DoubleCellValue(r.amountPaise / 100.0),
        TextCellValue(r.categoryName),
        TextCellValue(r.accountName),
        TextCellValue(r.toAccountName),
        TextCellValue(r.note),
        TextCellValue(r.tags),
      ]);
    }

    final summarySheet = excel['Summary'];
    summarySheet.appendRow([TextCellValue('Report'), TextCellValue(title)]);
    summarySheet.appendRow(
        [TextCellValue('Transactions'), IntCellValue(rows.length)]);
    summarySheet.appendRow(
        [TextCellValue('Total Income'), DoubleCellValue(totalIncome / 100.0)]);
    summarySheet.appendRow([
      TextCellValue('Total Expense'),
      DoubleCellValue(totalExpense / 100.0),
    ]);
    summarySheet.appendRow([
      TextCellValue('Net'),
      DoubleCellValue((totalIncome - totalExpense) / 100.0),
    ]);

    final encoded = excel.encode();
    return Uint8List.fromList(encoded ?? const <int>[]);
  }

  static Future<Uint8List> _buildPdfBytes(
    String title,
    String currencySymbol,
    List<ExportRowPayload> rows,
  ) {
    final pdf = pw.Document();
    var income = 0;
    var expense = 0;
    for (final r in rows) {
      if (r.typeLabel == 'Income') income += r.amountPaise;
      if (r.typeLabel == 'Expense') expense += r.amountPaise;
    }

    // Use ASCII-safe currency prefix in default PDF Helvetica font if ₹ isn't supported.
    final pdfSym = currencySymbol == '₹' ? 'INR ' : '$currencySymbol ';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Text(
            'Gist Money — Transaction Report',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Period: $title   |   ${rows.length} transactions',
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey200,
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Income: ${MoneyFormatter.format(income, symbol: pdfSym)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Expense: ${MoneyFormatter.format(expense, symbol: pdfSym)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
                pw.Text(
                  'Net: ${MoneyFormatter.format(income - expense, symbol: pdfSym, showPlusSign: true)}',
                  style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              fontSize: 9,
              color: PdfColors.white,
            ),
            headerDecoration: const pw.BoxDecoration(
              color: PdfColors.blueGrey800,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 5,
            ),
            headers: ['Date', 'Type', 'Category', 'Account', 'Note', 'Amount'],
            data: rows.map((r) {
              final amt = MoneyFormatter.format(
                r.typeLabel == 'Expense' ? -r.amountPaise : r.amountPaise,
                symbol: pdfSym,
                showPlusSign: r.typeLabel == 'Income',
              );
              return [
                r.dateStr,
                r.typeLabel,
                r.categoryName,
                r.toAccountName.isEmpty
                    ? r.accountName
                    : '${r.accountName} -> ${r.toAccountName}',
                r.note,
                amt,
              ];
            }).toList(growable: false),
          ),
        ],
      ),
    );

    return pdf.save();
  }
}
