import 'package:flutter_test/flutter_test.dart';
import 'package:gist_money/core/utils/money_formatter.dart';

void main() {
  group('MoneyFormatter.format', () {
    test('formats zero and whole rupees without decimals', () {
      expect(MoneyFormatter.format(0), '₹0');
      expect(MoneyFormatter.format(64900), '₹649');
      expect(MoneyFormatter.format(-64900), '-₹649');
      expect(MoneyFormatter.format(1800000), '₹18,000');
      expect(MoneyFormatter.format(-1800000), '-₹18,000');
    });

    test('formats Indian grouping for lakhs and crores', () {
      expect(MoneyFormatter.format(10000000), '₹1,00,000');
      expect(MoneyFormatter.format(123456700), '₹12,34,567');
      expect(MoneyFormatter.format(1000000000), '₹1,00,00,000');
    });

    test('formats non-zero paise accurately', () {
      expect(MoneyFormatter.format(125050), '₹1,250.50');
      expect(MoneyFormatter.format(1005), '₹10.05');
      expect(MoneyFormatter.format(-9999), '-₹99.99');
    });

    test('supports plus sign for positive amounts', () {
      expect(MoneyFormatter.format(4500000, showPlusSign: true), '+₹45,000');
      expect(MoneyFormatter.format(0, showPlusSign: true), '₹0');
      expect(MoneyFormatter.format(-500, showPlusSign: true), '-₹5');
    });
  });

  group('MoneyFormatter.parseToPaise', () {
    test('parses integer, decimal, and formatted strings without float loss', () {
      expect(MoneyFormatter.parseToPaise('649'), 64900);
      expect(MoneyFormatter.parseToPaise('₹1,00,000'), 10000000);
      expect(MoneyFormatter.parseToPaise('19.99'), 1999);
      expect(MoneyFormatter.parseToPaise('10.5'), 1050);
      expect(MoneyFormatter.parseToPaise('0.01'), 1);
      expect(MoneyFormatter.parseToPaise('12.345'), 1235);
    });

    test('rejects invalid and disallowed negative inputs', () {
      expect(MoneyFormatter.parseToPaise(''), isNull);
      expect(MoneyFormatter.parseToPaise('abc'), isNull);
      expect(MoneyFormatter.parseToPaise('-100'), isNull);
      expect(MoneyFormatter.parseToPaise('-100', allowNegative: true), -10000);
    });

    test('rejects values that overflow after converting or rounding to paise', () {
      expect(MoneyFormatter.parseToPaise('92233720368547758.074'), 9223372036854775807);
      expect(MoneyFormatter.parseToPaise('92233720368547758.075'), isNull);
      expect(MoneyFormatter.parseToPaise('184467440737095517'), isNull);
      expect(MoneyFormatter.parseToPaise('.'), isNull);
      final minimum = MoneyFormatter.parseToPaise(
        '-92233720368547758.08',
        allowNegative: true,
      );
      expect(minimum, -9223372036854775807 - 1);
      expect(MoneyFormatter.formatPlainInput(minimum!), '92233720368547758.08');
    });
  });

  group('MoneyFormatter.evaluateCalculatorToPaise', () {
    test('rounds once and rejects overflow', () {
      final calc = MoneyFormatter.evaluateCalculatorToPaise;
      expect(calc('1.005'), 101);
      expect(calc('1÷3×3'), 100);
      expect(calc('1÷(-8)'), -13);
      expect(calc('92233720368547758.075'), isNull);
      expect(calc('1÷(2-2)'), isNull);
    });
    test('evaluates arithmetic expressions accurately', () {
      expect(MoneyFormatter.evaluateCalculatorToPaise('100+250'), 35000);
      expect(MoneyFormatter.evaluateCalculatorToPaise('1000-250.50'), 74950);
      expect(MoneyFormatter.evaluateCalculatorToPaise('45×3+15'), 15000);
      expect(MoneyFormatter.evaluateCalculatorToPaise('100÷4'), 2500);
      expect(MoneyFormatter.evaluateCalculatorToPaise('10÷0'), isNull);
    });
  });
}
