import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/money_formatter.dart';

/// Built-in arithmetic calculator bottom sheet for transaction amounts.
class CalculatorSheet extends StatefulWidget {
  const CalculatorSheet({
    super.key,
    this.initialExpression = '',
    this.symbol = MoneyFormatter.defaultSymbol,
  });

  final String initialExpression;
  final String symbol;

  static Future<int?> show(
    BuildContext context, {
    String initial = '',
    String symbol = MoneyFormatter.defaultSymbol,
  }) {
    return showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.cardBg,
      builder: (_) => CalculatorSheet(initialExpression: initial, symbol: symbol),
    );
  }

  @override
  State<CalculatorSheet> createState() => _CalculatorSheetState();
}

class _CalculatorSheetState extends State<CalculatorSheet> {
  late String _expr;
  String? _error;

  @override
  void initState() {
    super.initState();
    _expr = widget.initialExpression == '0' ? '' : widget.initialExpression;
  }

  void _append(String token) {
    setState(() {
      _error = null;
      if (_expr.length >= 256) return;
      if (_expr.isEmpty && ['+', '×', '÷'].contains(token)) return;
      if (_expr.isNotEmpty && _isOp(token) && _isOp(_expr[_expr.length - 1])) {
        _expr = _expr.substring(0, _expr.length - 1) + token;
        return;
      }
      if (token == '.') {
        // Prevent double dot in current operand
        final parts = _expr.split(RegExp(r'[+\-×÷]'));
        if (parts.last.contains('.')) return;
        if (parts.last.isEmpty) {
          _expr += '0.';
          return;
        }
      }
      _expr += token;
    });
  }

  bool _isOp(String ch) => ch == '+' || ch == '-' || ch == '×' || ch == '÷' || ch == '−';

  void _backspace() {
    if (_expr.isEmpty) return;
    setState(() {
      _error = null;
      _expr = _expr.substring(0, _expr.length - 1);
    });
  }

  void _clear() {
    setState(() {
      _error = null;
      _expr = '';
    });
  }

  void _evaluate({bool applyAndClose = false}) {
    if (_expr.isEmpty) {
      if (applyAndClose) Navigator.of(context).pop();
      return;
    }
    final paise = MoneyFormatter.evaluateCalculatorToPaise(_expr);
    if (paise == null || paise < 0) {
      setState(() => _error = 'Invalid expression');
      return;
    }
    if (applyAndClose) {
      Navigator.of(context).pop(paise);
    } else {
      setState(() {
        _error = null;
        _expr = MoneyFormatter.formatPlainInput(paise);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final previewPaise = _expr.isEmpty
        ? null
        : MoneyFormatter.evaluateCalculatorToPaise(_expr);
    final bottomPad = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + bottomPad),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.textSubtle,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
              decoration: BoxDecoration(
                color: AppColors.scaffoldBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.cardBorder),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _expr.isEmpty ? '0' : _expr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.amountStyle(
                      size: 28,
                      weight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _error ??
                        (previewPaise != null && previewPaise >= 0
                            ? '= ${MoneyFormatter.format(previewPaise, symbol: widget.symbol)}'
                            : ''),
                    style: AppTheme.amountStyle(
                      size: 14,
                      color: _error != null ? AppColors.expense : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _buildRow([
              _CalcKey('C', onTap: _clear, accent: AppColors.expense),
              _CalcKey('⌫', onTap: _backspace, accent: AppColors.textSecondary),
              _CalcKey('÷', onTap: () => _append('÷'), accent: AppColors.catBlue),
              _CalcKey('×', onTap: () => _append('×'), accent: AppColors.catBlue),
            ]),
            const SizedBox(height: 10),
            _buildRow([
              _CalcKey('7', onTap: () => _append('7')),
              _CalcKey('8', onTap: () => _append('8')),
              _CalcKey('9', onTap: () => _append('9')),
              _CalcKey('−', onTap: () => _append('-'), accent: AppColors.catBlue),
            ]),
            const SizedBox(height: 10),
            _buildRow([
              _CalcKey('4', onTap: () => _append('4')),
              _CalcKey('5', onTap: () => _append('5')),
              _CalcKey('6', onTap: () => _append('6')),
              _CalcKey('+', onTap: () => _append('+'), accent: AppColors.catBlue),
            ]),
            const SizedBox(height: 10),
            _buildRow([
              _CalcKey('1', onTap: () => _append('1')),
              _CalcKey('2', onTap: () => _append('2')),
              _CalcKey('3', onTap: () => _append('3')),
              _CalcKey('=', onTap: () => _evaluate(), accent: AppColors.income),
            ]),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: _CalcButton(label: '0', onTap: () => _append('0')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _CalcButton(label: '.', onTap: () => _append('.')),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primaryButtonBg,
                      foregroundColor: AppColors.primaryButtonFg,
                      minimumSize: const Size.fromHeight(54),
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    onPressed: () => _evaluate(applyAndClose: true),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Done',
                        style: AppTheme.titleStyle(
                          size: 16,
                          weight: FontWeight.w700,
                          color: AppColors.primaryButtonFg,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRow(List<_CalcKey> keys) {
    return Row(
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          Expanded(
            child: _CalcButton(
              label: keys[i].label,
              onTap: keys[i].onTap,
              textColor: keys[i].accent,
            ),
          ),
        ],
      ],
    );
  }
}

class _CalcKey {
  const _CalcKey(this.label, {required this.onTap, this.accent});
  final String label;
  final VoidCallback onTap;
  final Color? accent;
}

class _CalcButton extends StatelessWidget {
  const _CalcButton({required this.label, required this.onTap, this.textColor});

  final String label;
  final VoidCallback onTap;
  final Color? textColor;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surfaceElevated,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: SizedBox(
          height: 54,
          child: Center(
            child: Text(
              label,
              style: AppTheme.titleStyle(
                size: 20,
                weight: FontWeight.w600,
                color: textColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
