import 'dart:isolate';

import 'package:csv/csv.dart';
import 'package:gist_money/core/utils/date_formatter.dart';
import 'package:gist_money/core/utils/money_formatter.dart';
import 'package:gist_money/data/db/app_database.dart';
import 'package:intl/intl.dart';

class ParsedCsvTransaction {
  const ParsedCsvTransaction({
    required this.rowNumber,
    required this.dateTime,
    required this.type,
    required this.amountPaise,
    required this.categoryName,
    required this.accountName,
    this.toAccountName,
    this.note,
    this.tagNames = const [],
    required this.fingerprint,
  });

  final int rowNumber;
  final DateTime dateTime;
  final String type; // expense | income | transfer
  final int amountPaise;
  final String categoryName;
  final String accountName;
  final String? toAccountName;
  final String? note;
  final List<String> tagNames;
  final String fingerprint;
}

class CsvRowError {
  const CsvRowError({required this.rowNumber, required this.message});
  final int rowNumber;
  final String message;
}

class CsvParseResult {
  const CsvParseResult({
    required this.validRows,
    required this.errors,
    required this.duplicateCount,
    required this.totalDataRows,
  });

  final List<ParsedCsvTransaction> validRows;
  final List<CsvRowError> errors;
  final int duplicateCount;
  final int totalDataRows;
}

abstract final class CsvService {
  static const List<String> templateHeaders = [
    'Date',
    'Time',
    'Type',
    'Amount',
    'Category',
    'Account',
    'Note',
    'Tags',
  ];

  static String generateSampleCsv() {
    final rows = <List<dynamic>>[
      templateHeaders,
      [
        '03 Dec 2026',
        '12:21 PM',
        'Expense',
        '250',
        'Food & Dining',
        'Cash',
        'Lunch with team',
        'business',
      ],
      [
        '03 Dec 2026',
        '06:45 PM',
        'Expense',
        '649',
        'Entertainment',
        'Cash',
        'Netflix monthly plan',
        'amazon',
      ],
      [
        '01 Dec 2026',
        '09:30 AM',
        'Income',
        '45000',
        'Salary',
        'Cash',
        'Monthly salary',
        '',
      ],
    ];
    return csv.encode(rows);
  }

  static String exportTransactionsCsv({
    required List<Transaction> txns,
    required Map<String, Category> categoryMap,
    required Map<String, Account> accountMap,
    required Map<String, Tag> tagMap,
    required List<String> Function(String) decodeTags,
  }) {
    final rows = <List<dynamic>>[
      [...templateHeaders, 'ToAccount'],
    ];

    for (final t in txns) {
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
      final toAccName = t.toAccountId != null
          ? (accountMap[t.toAccountId]?.name ?? '')
          : '';
      final tagNames = decodeTags(t.tagIdsJson)
          .map((id) => tagMap[id]?.name)
          .whereType<String>()
          .join(';');

      rows.add([
        DateFormatter.formatDate(dt),
        DateFormatter.formatTime(dt),
        typeLabel,
        MoneyFormatter.formatPlainInput(t.amountPaise),
        catName,
        accName,
        t.note ?? '',
        tagNames,
        toAccName,
      ]);
    }

    return csv.encode(rows);
  }

  static String buildFingerprint({
    required DateTime dateTime,
    required String type,
    required int amountPaise,
    required String accountKey,
    String? destination,
    String? note,
  }) {
    final minuteEpoch = dateTime.millisecondsSinceEpoch ~/ 60000;
    final cleanNote = (note ?? '').trim().toLowerCase();
    final cleanAcc = accountKey.trim().toLowerCase();
    final target = type == 'transfer' ? (destination ?? '').trim().toLowerCase() : '';
    return '$minuteEpoch|$type|$amountPaise|$cleanAcc|$target|$cleanNote';
  }

  /// Parses CSV content in a background isolate and checks against [existingFingerprints].
  static Future<CsvParseResult> parseCsvInIsolate({
    required String csvText,
    required Set<String> existingFingerprints,
  }) {
    return Isolate.run(
      () => parseCsvSync(csvText: csvText, existingFingerprints: existingFingerprints),
    );
  }

  /// Synchronous parser exposed for direct unit testing and isolate invocation.
  static CsvParseResult parseCsvSync({
    required String csvText,
    Set<String> existingFingerprints = const {},
  }) {
    final stripped = csvText.startsWith('\uFEFF') ? csvText.substring(1) : csvText;
    if (stripped.trim().isEmpty) {
      return const CsvParseResult(
        validRows: [],
        errors: [CsvRowError(rowNumber: 1, message: 'CSV file is empty.')],
        duplicateCount: 0,
        totalDataRows: 0,
      );
    }

    final decoded = csv.decode(stripped);
    if (decoded.isEmpty) {
      return const CsvParseResult(
        validRows: [],
        errors: [CsvRowError(rowNumber: 1, message: 'No rows found in CSV.')],
        duplicateCount: 0,
        totalDataRows: 0,
      );
    }

    final headerRow = decoded.first
        .map((e) => e.toString().trim().toLowerCase())
        .toList(growable: false);
    final colIdx = <String, int>{};
    for (var i = 0; i < headerRow.length; i++) {
      colIdx[headerRow[i]] = i;
    }

    final dateCol = _findCol(colIdx, ['date', 'txn date', 'transaction date']);
    final timeCol = _findCol(colIdx, ['time', 'txn time']);
    final typeCol = _findCol(colIdx, ['type', 'txn type', 'transaction type']);
    final amtCol = _findCol(colIdx, ['amount', 'value']);
    final catCol = _findCol(colIdx, ['category', 'cat']);
    final accCol = _findCol(colIdx, ['account', 'payment mode', 'wallet']);
    final toAccCol = _findCol(colIdx, ['toaccount', 'to account', 'destination']);
    final noteCol = _findCol(colIdx, ['note', 'description', 'memo', 'title']);
    final tagsCol = _findCol(colIdx, ['tags', 'tag']);

    if (dateCol == null || amtCol == null) {
      return const CsvParseResult(
        validRows: [],
        errors: [
          CsvRowError(
            rowNumber: 1,
            message: 'Missing required "Date" or "Amount" column header.',
          ),
        ],
        duplicateCount: 0,
        totalDataRows: 0,
      );
    }

    final seenFingerprints = <String>{...existingFingerprints};
    final validRows = <ParsedCsvTransaction>[];
    final errors = <CsvRowError>[];
    var dupes = 0;

    for (var r = 1; r < decoded.length; r++) {
      final row = decoded[r];
      final rowNum = r + 1;
      if (row.every((c) => c.toString().trim().isEmpty)) {
        continue;
      }

      String cell(int? idx) =>
          (idx != null && idx < row.length) ? row[idx].toString().trim() : '';

      final dateRaw = cell(dateCol);
      final timeRaw = cell(timeCol);
      final parsedDt = _parseDateAndTime(dateRaw, timeRaw);
      if (parsedDt == null) {
        errors.add(
          CsvRowError(
            rowNumber: rowNum,
            message: 'Invalid date or time "$dateRaw $timeRaw".',
          ),
        );
        continue;
      }

      final amtRaw = cell(amtCol);
      final rawType = cell(typeCol).toLowerCase();
      var parsedSigned = MoneyFormatter.parseToPaise(amtRaw, allowNegative: true);
      if (parsedSigned == null || parsedSigned.abs() <= 0) {
        errors.add(CsvRowError(rowNumber: rowNum, message: 'Invalid amount "$amtRaw".'));
        continue;
      }

      late final String type;
      if (rawType.contains('income') || rawType == 'credit' || rawType == 'cr') {
        type = 'income';
      } else if (rawType.contains('transfer')) {
        type = 'transfer';
      } else if (rawType.contains('expense') || rawType == 'debit' || rawType == 'dr') {
        type = 'expense';
      } else if (rawType.isEmpty) {
        type = 'expense';
      } else {
        errors.add(
          CsvRowError(
            rowNumber: rowNum,
            message: 'Unknown type "$rawType" (expected Expense/Income/Transfer).',
          ),
        );
        continue;
      }

      final amountPaise = parsedSigned.abs();
      final catRaw = cell(catCol);
      final categoryName = catRaw.isEmpty ? 'Others' : catRaw;

      var accRaw = cell(accCol);
      var toAccRaw = cell(toAccCol);
      if (type == 'transfer' && accRaw.contains('->') && toAccRaw.isEmpty) {
        final parts = accRaw.split('->');
        accRaw = parts[0].trim();
        if (parts.length > 1) toAccRaw = parts[1].trim();
      }
      final accountName = accRaw.isEmpty ? 'Cash' : accRaw;

      if (type == 'transfer' &&
          (toAccRaw.isEmpty || accountName.toLowerCase() == toAccRaw.toLowerCase())) {
        errors.add(
          CsvRowError(
            rowNumber: rowNum,
            message: 'Transfers need a different destination account.',
          ),
        );
        continue;
      }

      final noteRaw = cell(noteCol);
      final tagsRaw = cell(tagsCol);
      final tagNames = tagsRaw.isEmpty
          ? const <String>[]
          : tagsRaw
                .split(RegExp(r'[;|,]'))
                .map((s) => s.trim().replaceFirst(RegExp(r'^#'), ''))
                .where((s) => s.isNotEmpty)
                .toSet()
                .toList(growable: false);

      final fp = buildFingerprint(
        dateTime: parsedDt,
        type: type,
        amountPaise: amountPaise,
        accountKey: accountName,
        destination: toAccRaw,
        note: noteRaw,
      );

      if (seenFingerprints.contains(fp)) {
        dupes++;
        continue;
      }
      seenFingerprints.add(fp);

      validRows.add(
        ParsedCsvTransaction(
          rowNumber: rowNum,
          dateTime: parsedDt,
          type: type,
          amountPaise: amountPaise,
          categoryName: categoryName,
          accountName: accountName,
          toAccountName: toAccRaw.isEmpty ? null : toAccRaw,
          note: noteRaw.isEmpty ? null : noteRaw,
          tagNames: tagNames,
          fingerprint: fp,
        ),
      );
    }

    return CsvParseResult(
      validRows: validRows,
      errors: errors,
      duplicateCount: dupes,
      totalDataRows: decoded.length - 1,
    );
  }

  static int? _findCol(Map<String, int> cols, List<String> candidates) {
    for (final c in candidates) {
      if (cols.containsKey(c)) return cols[c];
    }
    return null;
  }

  static DateTime? _parseDateAndTime(String dateStr, String timeStr) {
    if (dateStr.isEmpty) return null;
    DateTime? date;

    const datePatterns = [
      'dd MMM yyyy',
      'd MMM yyyy',
      'yyyy-MM-dd',
      'dd/MM/yyyy',
      'd/M/yyyy',
      'dd-MM-yyyy',
      'd-M-yyyy',
      'MMM dd, yyyy',
      'MM/dd/yyyy',
    ];

    for (final p in datePatterns) {
      try {
        date = DateFormat(p, 'en_US').parseStrict(dateStr);
        break;
      } catch (_) {}
    }

    // DateTime.tryParse silently rolls invalid dates into the next month.
    if (date == null && RegExp(r'^\d{4}-\d{2}-\d{2}[T ]').hasMatch(dateStr)) {
      final stamp = DateTime.tryParse(dateStr);
      if (stamp != null &&
          DateFormat('yyyy-MM-dd', 'en_US').format(stamp) == dateStr.substring(0, 10)) {
        if (timeStr.isEmpty) return stamp;
        date = stamp;
      }
    }
    if (date == null) return null;

    var hour = 12;
    var minute = 0;
    if (timeStr.isNotEmpty) {
      DateTime? t;
      const timePatterns = ['hh:mm a', 'h:mm a', 'HH:mm', 'H:mm', 'HH:mm:ss'];
      for (final p in timePatterns) {
        try {
          t = DateFormat(p, 'en_US').parseStrict(timeStr.toUpperCase());
          break;
        } catch (_) {}
      }
      if (t == null) return null;
      hour = t.hour;
      minute = t.minute;
    }

    return DateTime(date.year, date.month, date.day, hour, minute);
  }
}
