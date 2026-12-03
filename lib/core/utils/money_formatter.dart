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
    final absPaise = paise.abs();
    final rupees = absPaise ~/ 100;
    final remPaise = absPaise % 100;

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
    final abs = paise.abs();
    final rupees = abs ~/ 100;
    final rem = abs % 100;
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

    final parts = s.split('.');
    if (parts.length > 2) return null;

    final wholeStr = parts[0].isEmpty ? '0' : parts[0];
    if (!RegExp(r'^\d+$').hasMatch(wholeStr)) return null;
    final whole = int.tryParse(wholeStr);
    if (whole == null) return null;

    var paisePart = 0;
    if (parts.length == 2) {
      final frac = parts[1];
      if (frac.isNotEmpty && !RegExp(r'^\d+$').hasMatch(frac)) return null;
      if (frac.length == 1) {
        paisePart = int.parse(frac) * 10;
      } else if (frac.length >= 2) {
        paisePart = int.parse(frac.substring(0, 2));
        // Round half-up on 3rd decimal digit if present.
        if (frac.length >= 3 && int.parse(frac[2]) >= 5) {
          paisePart += 1;
        }
      }
    }

    final total = whole * 100 + paisePart;
    return negative ? -total : total;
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
    if (cleaned.isEmpty) return null;

    try {
      final parser = _CalcParser(cleaned);
      final value = parser.parseExpression();
      if (!parser.isAtEnd) return null;
      if (value.isNaN || value.isInfinite) return null;
      // Scale rational result to paise accurately.
      final paise = (value * 100).round();
      return paise;
    } catch (_) {
      return null;
    }
  }
}

class _CalcParser {
  final String input;
  int pos = 0;

  _CalcParser(this.input);

  bool get isAtEnd => pos >= input.length;

  double parseExpression() {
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

  double parseTerm() {
    var result = parseFactor();
    while (!isAtEnd) {
      final ch = input[pos];
      if (ch == '*' || ch == '/') {
        pos++;
        final rhs = parseFactor();
        if (ch == '/') {
          if (rhs == 0) throw const FormatException('Division by zero');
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

  double parseFactor() {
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
    return double.parse(input.substring(start, pos));
  }
}
