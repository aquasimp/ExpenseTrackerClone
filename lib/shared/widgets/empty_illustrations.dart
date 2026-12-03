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
      height: 176,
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
            Positioned.fill(
              child: CustomPaint(painter: _ImportHeroPainter()),
            ),
            Positioned(
              right: 20,
              top: 0,
              bottom: 0,
              child: SizedBox(
                width: 158,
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
                    const SizedBox(height: 2),
                    Text(
                      'Gist Money',
                      style: AppTheme.titleStyle(
                        size: 22,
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
    );
  }
}

class _ImportHeroPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Subtle dark floor horizon
    final floorPaint = Paint()..color = const Color(0xFF16181D);
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.78, size.width, size.height * 0.22),
      floorPaint,
    );

    // Dotted connecting arcs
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
      Rect.fromCenter(center: const Offset(102, 108), width: 112, height: 84),
      -0.4,
      2.6,
    );

    // Floating XLS badge (upper-left)
    _drawFileBadge(canvas, const Offset(82, 54), 22, 'XLS');
    // Floating CSV badge (lower-left)
    _drawFileBadge(canvas, const Offset(48, 102), 26, 'CSV');

    // Stylized mini white phone mockup
    final phoneRect = RRect.fromLTRBR(
      118,
      20,
      194,
      152,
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
        ..strokeWidth = 2.4,
    );
    // Dynamic island
    canvas.drawRRect(
      RRect.fromLTRBR(144, 25, 168, 31, const Radius.circular(3)),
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
      final y = 48.0 + i * 22.0;
      canvas.drawCircle(Offset(132, y + 6), 5.5, Paint()..color = colors[i]);
      canvas.drawRRect(
        RRect.fromLTRBR(142, y + 2, 174, y + 6, const Radius.circular(2)),
        Paint()..color = const Color(0xFFD1D5DB),
      );
      canvas.drawRRect(
        RRect.fromLTRBR(142, y + 9, 164, y + 12, const Radius.circular(2)),
        Paint()..color = const Color(0xFFE5E7EB),
      );
    }
    // Mini dark FAB on mockup
    canvas.drawCircle(
      const Offset(180, 138),
      7,
      Paint()..color = const Color(0xFF121619),
    );
  }

  void _drawFileBadge(Canvas canvas, Offset center, double radius, String label) {
    canvas.drawCircle(
      center,
      radius,
      Paint()..color = const Color(0xFF282B33),
    );
    canvas.drawCircle(
      center,
      radius,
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
          size: radius * 0.44,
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
