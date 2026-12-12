/// Integer minor-unit (paise) currency formatting, parsing, and calculator math.
/// Money is NEVER represented or accumulated as IEEE floating-point doubles.
abstract final class MoneyFormatter {
  static const String defaultSymbol = '₹';

  /// Formats [paise] using Indian numbering grouping (e.g. `₹1,00,000`).
  /// Whole rupees omit `.00`; fractional paise render with 2 decimals.
  static String format(
    int paise, {
    String symbol = defaultSymbol,
    bool showPlusSign = false,
    bool forceDecimals = false,
  }) {
    final isNegative = paise < 0;
    final rupees = (paise ~/ 100).abs();
    final remPaise = paise.remainder(100).abs();

    final grouped = _formatIndianInt(rupees);
    final decimalPart = (remPaise != 0 || forceDecimals)
        ? '.${remPaise.toString().padLeft(2, '0')}'
        : '';

    final prefix = isNegative
        ? '-'
        : (showPlusSign && paise > 0)
        ? '+'
        : '';
    return '$prefix$symbol$grouped$decimalPart';
  }

  /// Formats [paise] without currency symbol for text fields (e.g. `1250` or `1250.50`).
  static String formatPlainInput(int paise) {
    final rupees = (paise ~/ 100).abs();
    final rem = paise.remainder(100).abs();
    if (rem == 0) return rupees.toString();
    final remStr = rem.toString().padLeft(2, '0');
    if (rem % 10 == 0) {
      return '$rupees.${remStr[0]}';
    }
    return '$rupees.$remStr';
  }

  /// Parses a user/CSV amount string into integer paise without double precision loss.
  /// Returns `null` if invalid or negative when [allowNegative] is false.
  static int? parseToPaise(String raw, {bool allowNegative = false}) {
    var s = raw.trim();
    if (s.isEmpty) return null;

    // Strip currency symbols, spaces, and grouping commas.
    s = s.replaceAll(RegExp(r'[₹$€£,\s]'), '');
    if (s.isEmpty) return null;

    var negative = false;
    if (s.startsWith('-')) {
      negative = true;
      s = s.substring(1);
    } else if (s.startsWith('+')) {
      s = s.substring(1);
    }
    if (negative && !allowNegative) return null;
    if (s.isEmpty) return null;

    if (!RegExp(r'^\d*\.?\d*$').hasMatch(s) || s == '.') return null;

    final parts = s.split('.');
    final fraction = parts.length == 2 ? parts[1] : '';
    final minorUnits = fraction.padRight(2, '0').substring(0, 2);
    var magnitude = BigInt.parse('${parts[0]}$minorUnits');
    if (fraction.length > 2 && int.parse(fraction[2]) >= 5) {
      magnitude += BigInt.one;
    }
    final signed = negative ? -magnitude : magnitude;
    // Parse the rounded value to reject amounts outside SQLite's integer range.
    return int.tryParse(signed.toString());
  }

  static String _formatIndianInt(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;

    final lastThree = s.substring(s.length - 3);
    var rest = s.substring(0, s.length - 3);
    final groups = <String>[];
    while (rest.length > 2) {
      groups.add(rest.substring(rest.length - 2));
      rest = rest.substring(0, rest.length - 2);
    }
    if (rest.isNotEmpty) {
      groups.add(rest);
    }
    return '${groups.reversed.join(',')},$lastThree';
  }

  /// Evaluates a simple arithmetic expression (supporting +, -, *, /, parentheses)
  /// and returns exact integer paise (rounded half-up to nearest paisa).
  /// Used by the built-in calculator sheet.
  static int? evaluateCalculatorToPaise(String expr) {
    final cleaned = expr
        .replaceAll('×', '*')
        .replaceAll('÷', '/')
        .replaceAll('−', '-')
        .replaceAll(',', '')
        .replaceAll(' ', '');
    if (cleaned.isEmpty || cleaned.length > 256) return null;

    try {
      final parser = _CalcParser(cleaned);
      final value = parser.parseExpression();
      if (!parser.isAtEnd) return null;
      return value.roundToPaise();
    } catch (_) {
      return null;
    }
  }
}

// Keep fractional paise until the entire expression has been evaluated.
class _Fraction {
  final BigInt n;
  final BigInt d;
  _Fraction(this.n, this.d);

  factory _Fraction.decimal(String value) {
    final parts = value.split('.');
    return _Fraction(
      BigInt.parse(parts.join()),
      BigInt.from(10).pow(parts.length == 2 ? parts.last.length : 0),
    );
  }
  _Fraction operator -() => _Fraction(-n, d);
  _Fraction operator +(_Fraction b) => _Fraction(n * b.d + b.n * d, d * b.d);
  _Fraction operator -(_Fraction b) => this + (-b);
  _Fraction operator *(_Fraction b) => _Fraction(n * b.n, d * b.d);
  _Fraction operator /(_Fraction b) {
    if (b.n == BigInt.zero) throw const FormatException('Division by zero');
    return _Fraction(n * b.d, d * b.n);
  }

  int? roundToPaise() {
    final amount = (n.abs() * BigInt.from(100) + d.abs() ~/ BigInt.two) ~/ d.abs();
    return int.tryParse((n.isNegative == d.isNegative ? amount : -amount).toString());
  }
}

class _CalcParser {
  final String input;
  int pos = 0;

  _CalcParser(this.input);

  bool get isAtEnd => pos >= input.length;

  _Fraction parseExpression() {
    var result = parseTerm();
    while (!isAtEnd) {
      final ch = input[pos];
      if (ch == '+' || ch == '-') {
        pos++;
        final rhs = parseTerm();
        result = ch == '+' ? result + rhs : result - rhs;
      } else {
        break;
      }
    }
    return result;
  }

  _Fraction parseTerm() {
    var result = parseFactor();
    while (!isAtEnd) {
      final ch = input[pos];
      if (ch == '*' || ch == '/') {
        pos++;
        final rhs = parseFactor();
        if (ch == '/') {
          result = result / rhs;
        } else {
          result = result * rhs;
        }
      } else {
        break;
      }
    }
    return result;
  }

  _Fraction parseFactor() {
    if (isAtEnd) throw const FormatException('Unexpected end');
    final ch = input[pos];
    if (ch == '+') {
      pos++;
      return parseFactor();
    }
    if (ch == '-') {
      pos++;
      return -parseFactor();
    }
    if (ch == '(') {
      pos++;
      final val = parseExpression();
      if (isAtEnd || input[pos] != ')') {
        throw const FormatException('Missing closing parenthesis');
      }
      pos++;
      return val;
    }

    final start = pos;
    var hasDot = false;
    while (!isAtEnd) {
      final c = input[pos];
      if (c.codeUnitAt(0) >= 48 && c.codeUnitAt(0) <= 57) {
        pos++;
      } else if (c == '.' && !hasDot) {
        hasDot = true;
        pos++;
      } else {
        break;
      }
    }
    if (pos == start) throw const FormatException('Expected number');
    return _Fraction.decimal(input.substring(start, pos));
  }
}
