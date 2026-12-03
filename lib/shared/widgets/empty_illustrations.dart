import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';

/// Vector recreation of SS4's empty-state scroll with opposing arrows.
class AnalysisEmptyScrollIllustration extends StatelessWidget {
  const AnalysisEmptyScrollIllustration({super.key, this.size = 112});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _ScrollArrowsPainter(),
      ),
    );
  }
}

class _ScrollArrowsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;

    // Back left curl (amber/orange fold)
    final curlPaint = Paint()..color = const Color(0xFFF6B756);
    final curlRect = RRect.fromLTRBAndCorners(
      s * 0.22,
      s * 0.08,
      s * 0.34,
      s * 0.62,
      topLeft: Radius.circular(s * 0.07),
    );
    canvas.drawRRect(curlRect, curlPaint);

    // Main parchment sheet
    final paperPaint = Paint()..color = const Color(0xFFFBEDC0);
    final paperPath = Path()
      ..moveTo(s * 0.28, s * 0.08)
      ..lineTo(s * 0.72, s * 0.08)
      ..quadraticBezierTo(s * 0.78, s * 0.08, s * 0.78, s * 0.16)
      ..lineTo(s * 0.78, s * 0.90)
      ..lineTo(s * 0.36, s * 0.90)
      ..quadraticBezierTo(s * 0.29, s * 0.90, s * 0.29, s * 0.82)
      ..lineTo(s * 0.29, s * 0.14)
      ..quadraticBezierTo(s * 0.29, s * 0.08, s * 0.28, s * 0.08)
      ..close();
    canvas.drawPath(paperPath, paperPaint);

    // Bottom curled roll
    final bottomRollPaint = Paint()..color = const Color(0xFFFAD698);
    final bottomRoll = RRect.fromLTRBR(
      s * 0.33,
      s * 0.83,
      s * 0.84,
      s * 0.94,
      Radius.circular(s * 0.06),
    );
    canvas.drawRRect(bottomRoll, bottomRollPaint);

    // Faint ledger text lines on paper
    final linePaint = Paint()..color = const Color(0xFFEEE1B5);
    void drawLine(double x0, double y, double x1) {
      canvas.drawRRect(
        RRect.fromLTRBR(
            s * x0, s * y, s * x1, s * (y + 0.028), Radius.circular(s * 0.01)),
        linePaint,
      );
    }

    drawLine(0.36, 0.16, 0.50);
    drawLine(0.36, 0.21, 0.50);
    drawLine(0.62, 0.71, 0.71);
    drawLine(0.41, 0.76, 0.71);
    drawLine(0.41, 0.81, 0.71);

    // Blue right arrow
    final bluePaint = Paint()..color = const Color(0xFF4899D0);
    final blueArrow = Path()
      ..moveTo(s * 0.14, s * 0.32)
      ..lineTo(s * 0.52, s * 0.32)
      ..lineTo(s * 0.52, s * 0.25)
      ..lineTo(s * 0.65, s * 0.365)
      ..lineTo(s * 0.52, s * 0.48)
      ..lineTo(s * 0.52, s * 0.41)
      ..lineTo(s * 0.14, s * 0.41)
      ..close();
    canvas.drawPath(blueArrow, bluePaint);

    // Mint green left arrow
    final greenPaint = Paint()..color = const Color(0xFF99D8AB);
    final greenArrow = Path()
      ..moveTo(s * 0.86, s * 0.53)
      ..lineTo(s * 0.49, s * 0.53)
      ..lineTo(s * 0.49, s * 0.46)
      ..lineTo(s * 0.36, s * 0.575)
      ..lineTo(s * 0.49, s * 0.69)
      ..lineTo(s * 0.49, s * 0.62)
      ..lineTo(s * 0.86, s * 0.62)
      ..close();
    canvas.drawPath(greenArrow, greenPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Vector recreation of SS5's dark hero banner ("Import transactions to Gist Money").
class ImportHeroBanner extends StatelessWidget {
  const ImportHeroBanner({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 168),
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.cardBorder),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF1F232A),
            Color(0xFF111317),
            Color(0xFF0B0D10),
          ],
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          children: [
            const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 38,
              child: ColoredBox(color: Color(0xFF16181D)),
            ),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 11,
                    child: SizedBox(
                      height: 172,
                      child: CustomPaint(painter: _ImportHeroPainter()),
                    ),
                  ),
                  Expanded(
                    flex: 10,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(6, 20, 18, 20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Import transactions to',
                            style: AppTheme.bodyStyle(
                              size: 13.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Gist Money',
                            style: AppTheme.titleStyle(
                              size: 21,
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ImportHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Dotted connecting arcs contained completely inside the left illustration slot
    final dotPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.16)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    void drawDashedArc(Rect rect, double start, double sweep) {
      final path = Path()..addArc(rect, start, sweep);
      for (final PathMetric metric in path.computeMetrics()) {
        for (double d = 0; d < metric.length; d += 7) {
          canvas.drawPath(
            metric.extractPath(d, math.min(d + 3, metric.length)),
            dotPaint,
          );
        }
      }
    }

    drawDashedArc(
      Rect.fromCenter(
        center: Offset(w * 0.50, h * 0.62),
        width: w * 0.56,
        height: h * 0.46,
      ),
      -0.4,
      2.6,
    );

    // Floating XLS badge (upper-left)
    _drawFileBadge(canvas, Offset(w * 0.36, h * 0.31), w * 0.115, 'XLS');
    // Floating CSV badge (lower-left)
    _drawFileBadge(canvas, Offset(w * 0.19, h * 0.59), w * 0.135, 'CSV');

    // Stylized mini white phone mockup inside right side of illustration pane only
    final phoneLeft = w * 0.52;
    final phoneRight = w * 0.94;
    final phoneTop = h * 0.12;
    final phoneBottom = h * 0.87;
    final phoneWidth = phoneRight - phoneLeft;
    final phoneRect = RRect.fromLTRBR(
      phoneLeft,
      phoneTop,
      phoneRight,
      phoneBottom,
      const Radius.circular(14),
    );
    canvas.drawRRect(
      phoneRect,
      Paint()..color = const Color(0xFFF3F4F6),
    );
    canvas.drawRRect(
      phoneRect,
      Paint()
        ..color = const Color(0xFF8C919B)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );
    // Dynamic island
    canvas.drawRRect(
      RRect.fromLTRBR(
        phoneLeft + phoneWidth * 0.34,
        phoneTop + 5,
        phoneRight - phoneWidth * 0.34,
        phoneTop + 10.5,
        const Radius.circular(3),
      ),
      Paint()..color = const Color(0xFF121619),
    );

    // Mini transaction lines inside phone
    final colors = [
      AppColors.catGreen,
      AppColors.catBlue,
      AppColors.catAmber,
      AppColors.catCrimson,
    ];
    for (var i = 0; i < 4; i++) {
      final y = phoneTop + 26.0 + i * 21.0;
      if (y + 12 > phoneBottom - 10) break;
      canvas.drawCircle(
        Offset(phoneLeft + 14, y + 6),
        5.0,
        Paint()..color = colors[i],
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          phoneLeft + 24,
          y + 2,
          phoneRight - 14,
          y + 6,
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFD1D5DB),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(
          phoneLeft + 24,
          y + 9,
          phoneRight - 22,
          y + 12,
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFFE5E7EB),
      );
    }
    // Mini dark FAB on mockup
    canvas.drawCircle(
      Offset(phoneRight - 14, phoneBottom - 13),
      6.5,
      Paint()..color = const Color(0xFF121619),
    );
  }

  void _drawFileBadge(Canvas canvas, Offset center, double radius, String label) {
    final safeRadius = radius.clamp(16.0, 27.0);
    canvas.drawCircle(
      center,
      safeRadius,
      Paint()..color = const Color(0xFF282B33),
    );
    canvas.drawCircle(
      center,
      safeRadius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: label,
        style: AppTheme.titleStyle(
          size: safeRadius * 0.44,
          weight: FontWeight.w700,
          color: const Color(0xFFE5E7EB),
        ),
      ),
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Vector recreation of the Budget card illustration ("No Budget for This Month?").
class BudgetCardIllustration extends StatelessWidget {
  const BudgetCardIllustration({super.key, this.size = 76});

  final double size;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: _BudgetIllustrationPainter(),
      ),
    );
  }
}

class _BudgetIllustrationPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;

    // Cream ledger/receipt sheet
    final sheet = RRect.fromLTRBR(
      s * 0.16,
      s * 0.08,
      s * 0.72,
      s * 0.84,
      Radius.circular(s * 0.08),
    );
    canvas.drawRRect(sheet, Paint()..color = const Color(0xFFFBEDC0));

    // Orange top header strip on ledger
    canvas.drawRRect(
      RRect.fromLTRBR(
        s * 0.24,
        s * 0.17,
        s * 0.64,
        s * 0.24,
        Radius.circular(s * 0.03),
      ),
      Paint()..color = const Color(0xFFF6A641),
    );

    // Ledger horizontal bars
    final barPaint = Paint()..color = const Color(0xFFEAD79C);
    for (final y in [0.34, 0.46, 0.58]) {
      canvas.drawRRect(
        RRect.fromLTRBR(
          s * 0.40,
          s * y,
          s * 0.64,
          s * (y + 0.055),
          Radius.circular(s * 0.02),
        ),
        barPaint,
      );
    }

    // Small rupee / dollar symbol on left of ledger
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: '₹',
        style: TextStyle(
          color: const Color(0xFFD9822B),
          fontSize: s * 0.19,
          fontWeight: FontWeight.w800,
        ),
      ),
    )..layout();
    tp.paint(canvas, Offset(s * 0.22, s * 0.34));

    // Stacked golden coins (bottom-left)
    final coinPaint = Paint()..color = const Color(0xFFF5A623);
    final coinBorder = Paint()..color = const Color(0xFFD47B10);
    for (var i = 0; i < 3; i++) {
      final top = s * (0.76 - i * 0.09);
      final rect = Rect.fromLTWH(s * 0.04, top, s * 0.32, s * 0.11);
      canvas.drawOval(rect, coinBorder);
      canvas.drawOval(
        Rect.fromLTWH(s * 0.04, top - s * 0.02, s * 0.32, s * 0.10),
        coinPaint,
      );
    }

    // Green/teal mini calculator (bottom-right)
    final calc = RRect.fromLTRBR(
      s * 0.46,
      s * 0.30,
      s * 0.94,
      s * 0.90,
      Radius.circular(s * 0.10),
    );
    canvas.drawRRect(calc, Paint()..color = const Color(0xFF2EB872));
    // Screen inside calculator
    canvas.drawRRect(
      RRect.fromLTRBR(
        s * 0.53,
        s * 0.37,
        s * 0.87,
        s * 0.49,
        Radius.circular(s * 0.04),
      ),
      Paint()..color = const Color(0xFFDCFCE7),
    );
    // Keypad buttons
    final keyColors = [
      const Color(0xFF6EE7B7),
      const Color(0xFF6EE7B7),
      const Color(0xFF3B82F6),
      const Color(0xFFFBBF24),
    ];
    for (var row = 0; row < 2; row++) {
      for (var col = 0; col < 3; col++) {
        final kx = s * (0.53 + col * 0.12);
        final ky = s * (0.55 + row * 0.14);
        canvas.drawRRect(
          RRect.fromLTRBR(
            kx,
            ky,
            kx + s * 0.095,
            ky + s * 0.10,
            Radius.circular(s * 0.025),
          ),
          Paint()
            ..color = col == 2
                ? keyColors[row == 0 ? 2 : 3]
                : keyColors[0],
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Custom vector art banner for the Home Discover finance guide cards.
class DiscoverCardArt extends StatelessWidget {
  const DiscoverCardArt({super.key, required this.variant});

  final int variant;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: const Size(double.infinity, 114),
        painter: _DiscoverArtPainter(variant: variant),
      ),
    );
  }
}

class _DiscoverArtPainter extends CustomPainter {
  const _DiscoverArtPainter({required this.variant});
  final int variant;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final gradients = [
      [const Color(0xFF28323B), const Color(0xFF19222A)],
      [const Color(0xFF2B2738), const Color(0xFF191824)],
      [const Color(0xFF1E2F2A), const Color(0xFF13201C)],
      [const Color(0xFF332622), const Color(0xFF1F1614)],
    ];
    final colors = gradients[variant % gradients.length];
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, h),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Rect.fromLTWH(0, 0, w, h)),
    );

    if (variant % 4 == 0) {
      // Coin jar + growing leaf motif ("Save more money")
      final jar = RRect.fromLTRBR(
        w * 0.40,
        h * 0.42,
        w * 0.60,
        h * 0.90,
        const Radius.circular(10),
      );
      canvas.drawRRect(
        jar,
        Paint()..color = Colors.white.withValues(alpha: 0.14),
      );
      canvas.drawRRect(
        jar,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6,
      );
      // Coins inside jar
      for (final cx in [0.46, 0.54, 0.50]) {
        canvas.drawCircle(
          Offset(w * cx, h * 0.78),
          6,
          Paint()..color = const Color(0xFFF6B756).withValues(alpha: 0.85),
        );
      }
      canvas.drawCircle(
        Offset(w * 0.52, h * 0.66),
        5.5,
        Paint()..color = const Color(0xFFE2E8F0).withValues(alpha: 0.75),
      );
      // Sprout stem & foliage
      canvas.drawLine(
        Offset(w * 0.50, h * 0.42),
        Offset(w * 0.50, h * 0.25),
        Paint()
          ..color = const Color(0xFF4ADE80)
          ..strokeWidth = 2.2,
      );
      canvas.drawCircle(
        Offset(w * 0.50, h * 0.20),
        14,
        Paint()..color = const Color(0xFF22C55E).withValues(alpha: 0.85),
      );
      canvas.drawCircle(
        Offset(w * 0.44, h * 0.24),
        9,
        Paint()..color = const Color(0xFF4ADE80).withValues(alpha: 0.78),
      );
    } else if (variant % 4 == 1) {
      // Budget wooden-style blocks motif
      final blockPaint = Paint()..color = const Color(0xFFD6B98D);
      final rects = [
        RRect.fromLTRBR(w * 0.26, h * 0.48, w * 0.42, h * 0.84, const Radius.circular(6)),
        RRect.fromLTRBR(w * 0.44, h * 0.32, w * 0.60, h * 0.84, const Radius.circular(6)),
        RRect.fromLTRBR(w * 0.62, h * 0.54, w * 0.78, h * 0.84, const Radius.circular(6)),
      ];
      for (final r in rects) {
        canvas.drawRRect(r, blockPaint);
      }
      for (final entry in [(0.34, 0.66, 'B'), (0.52, 0.58, '₹'), (0.70, 0.69, '%')]) {
        final tp = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: entry.$3,
            style: const TextStyle(
              color: Color(0xFF2A2116),
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
        )..layout();
        tp.paint(canvas, Offset(w * entry.$1 - tp.width / 2, h * entry.$2 - tp.height / 2));
      }
    } else if (variant % 4 == 2) {
      // 50/30/20 stacked bars
      final bars = [
        (0.24, 0.50, AppColors.income),
        (0.45, 0.32, AppColors.catBlue),
        (0.66, 0.22, AppColors.catAmber),
      ];
      for (final b in bars) {
        canvas.drawRRect(
          RRect.fromLTRBR(
            w * b.$1,
            h * (0.85 - b.$2),
            w * (b.$1 + 0.12),
            h * 0.85,
            const Radius.circular(8),
          ),
          Paint()..color = b.$3.withValues(alpha: 0.85),
        );
      }
    } else {
      // Card & bell reminder motif
      canvas.drawRRect(
        RRect.fromLTRBR(w * 0.28, h * 0.26, w * 0.72, h * 0.78, const Radius.circular(12)),
        Paint()..color = const Color(0xFFE06C75).withValues(alpha: 0.26),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(w * 0.28, h * 0.40, w * 0.72, h * 0.49, Radius.zero),
        Paint()..color = Colors.white.withValues(alpha: 0.25),
      );
      canvas.drawCircle(
        Offset(w * 0.68, h * 0.28),
        12,
        Paint()..color = const Color(0xFFF59E0B),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DiscoverArtPainter oldDelegate) =>
      oldDelegate.variant != variant;
}

/// Rounded rectangle with a dashed stroke matching SS5's import drop zone.
class DashedBorderBox extends StatelessWidget {
  const DashedBorderBox({
    super.key,
    required this.child,
    this.radius = 22,
    this.color = const Color(0xFF343944),
    this.padding = const EdgeInsets.all(20),
  });

  final Widget child;
  final double radius;
  final Color color;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      painter: _DashedRRectPainter(radius: radius, color: color),
      child: Padding(padding: padding, child: child),
    );
  }
}

class _DashedRRectPainter extends CustomPainter {
  const _DashedRRectPainter({required this.radius, required this.color});
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromLTRBR(
      0.75,
      0.75,
      size.width - 0.75,
      size.height - 0.75,
      Radius.circular(radius),
    );
    final path = Path()..addRRect(rrect);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.3;

    for (final metric in path.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 10) {
        canvas.drawPath(
          metric.extractPath(d, math.min(d + 5.5, metric.length)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
