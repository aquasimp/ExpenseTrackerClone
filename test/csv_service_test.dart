import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/data/services/csv_service.dart';

void main() {
  group('CsvService', () {
    test('generates and parses sample CSV cleanly', () {
      final sample = CsvService.generateSampleCsv();
      final result = CsvService.parseCsvSync(csvText: sample);

      expect(result.errors, isEmpty);
      expect(result.duplicateCount, 0);
      expect(result.validRows.length, 3);

      expect(result.validRows[0].type, 'expense');
      expect(result.validRows[0].amountPaise, 25000);
      expect(result.validRows[0].categoryName, 'Food & Dining');
      expect(result.validRows[0].accountName, 'Cash');
      expect(result.validRows[0].tagNames, ['business']);

      expect(result.validRows[2].type, 'income');
      expect(result.validRows[2].amountPaise, 4500000);
      expect(result.validRows[2].categoryName, 'Salary');
    });

    test('skips duplicates both in-file and against existing fingerprints', () {
      const csvInput = '''
Date,Time,Type,Amount,Category,Account,Note,Tags
03 Dec 2026,12:21 PM,Expense,649,Entertainment,Cash,Netflix,amazon
03 Dec 2026,12:21 PM,Expense,649,Entertainment,Cash,Netflix,amazon
03 Dec 2026,01:00 PM,Expense,120,Food & Dining,Cash,Coffee,
''';

      final firstPass = CsvService.parseCsvSync(csvText: csvInput);
      expect(firstPass.validRows.length, 2);
      expect(firstPass.duplicateCount, 1);

      final existing = firstPass.validRows.map((r) => r.fingerprint).toSet();
      final secondPass = CsvService.parseCsvSync(
        csvText: csvInput,
        existingFingerprints: existing,
      );
      expect(secondPass.validRows, isEmpty);
      expect(secondPass.duplicateCount, 3);
    });

    test('rejects bad dates, times and transfers but keeps distinct destinations', () {
      final result = CsvService.parseCsvSync(
        csvText: '''
Date,Time,Type,Amount,Account,ToAccount
2026-02-30,12:00,Expense,20,Cash,
2026-03-01,wrong,Expense,20,Cash,
2026-03-01,12:00,Transfer,20,Cash,
2026-03-01,12:00,Transfer,20,Cash,cash
2026-03-01,12:00,Transfer,20,Cash,Bank
2026-03-01,12:00,Transfer,20,Cash,Wallet
''',
      );
      expect(result.errors, hasLength(4));
      expect(result.validRows.map((r) => r.toAccountName), ['Bank', 'Wallet']);
    });

    test('reports invalid rows without aborting valid rows', () {
      const csvInput = '''
Date,Time,Type,Amount,Category,Account,Note,Tags
bad-date,12:00 PM,Expense,100,Others,Cash,Invalid date,
03 Dec 2026,12:00 PM,Expense,0,Others,Cash,Zero amount,
03 Dec 2026,12:00 PM,Expense,"₹1,500.50",Shopping,Bank,Jacket,vacation;business
''';

      final result = CsvService.parseCsvSync(csvText: csvInput);
      expect(result.errors.length, 2);
      expect(result.validRows.length, 1);
      expect(result.validRows.first.amountPaise, 150050);
      expect(result.validRows.first.tagNames, ['vacation', 'business']);
    });
  });
}
