import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';
import 'package:gist_money/core/utils/category_icons.dart';

class DonutSliceData {
  const DonutSliceData({
    required this.id,
    required this.label,
    required this.amountPaise,
    required this.percentage,
    required this.color,
    required this.iconKey,
  });

  final String id;
  final String label;
  final int amountPaise;
  final double percentage; // 0..100
  final Color color;
  final String iconKey;
}

/// Interactive category donut chart with thick ring segments, round outer icon
/// badges, and colored percentage labels matching SS6.
class SpendingDonutChart extends StatelessWidget {
  const SpendingDonutChart({
    super.key,
    required this.slices,
    this.selectedSliceId,
    this.onSelectSlice,
    this.centerTitle,
    this.centerSubtitle,
    this.height = 250,
    this.cardColor = AppColors.donutCardBg,
  });

  final List<DonutSliceData> slices;
  final String? selectedSliceId;
  final ValueChanged<DonutSliceData?>? onSelectSlice;
  final String? centerTitle;
  final String? centerSubtitle;
  final double height;
  final Color cardColor;

  /// Exact SS6 empty-state demo slices matching the reference screenshot.
  static const List<DonutSliceData> demoEmptySlices = [
    DonutSliceData(
      id: 'demo_home',
      label: 'Utilities',
      amountPaise: 440000,
      percentage: 22,
      color: AppColors.catTerracotta,
      iconKey: 'bath',
    ),
    DonutSliceData(
      id: 'demo_food',
      label: 'Food & Dining',
      amountPaise: 320000,
      percentage: 16,
      color: AppColors.catAmber,
      iconKey: 'utensils',
    ),
    DonutSliceData(
      id: 'demo_shop',
      label: 'Shopping',
      amountPaise: 260000,
      percentage: 13,
      color: AppColors.catBlue,
      iconKey: 'shopping',
    ),
    DonutSliceData(
      id: 'demo_rent',
      label: 'Rent',
      amountPaise: 240000,
      percentage: 12,
      color: AppColors.catDarkTeal,
      iconKey: 'rent',
    ),
    DonutSliceData(
      id: 'demo_bills',
      label: 'Bills',
      amountPaise: 240000,
      percentage: 12,
      color: AppColors.catCrimson,
      iconKey: 'bills',
    ),
    DonutSliceData(
      id: 'demo_ent',
      label: 'Entertainment',
      amountPaise: 260000,
      percentage: 13,
      color: AppColors.catGreen,
      iconKey: 'entertainment',
    ),
    DonutSliceData(
      id: 'demo_travel',
      label: 'Travel',
      amountPaise: 220000,
      percentage: 11,
      color: AppColors.catPurple,
      iconKey: 'travel',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final activeSlice = selectedSliceId == null
        ? null
        : slices.where((s) => s.id == selectedSliceId).firstOrNull;

    return SizedBox(
      height: height,
      width: double.infinity,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, constraints.maxHeight);
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: onSelectSlice == null
                ? null
                : (details) {
                    final tapped = _hitTestSlice(details.localPosition, size);
                    if (tapped?.id == selectedSliceId) {
                      onSelectSlice!(null);
                    } else {
                      onSelectSlice!(tapped);
                    }
                  },
            child: Stack(
              alignment: Alignment.center,
              children: [
                RepaintBoundary(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: 1),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 680),
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, _) => CustomPaint(
                      size: size,
                      painter: _DonutChartPainter(
                        slices: slices,
                        selectedSliceId: activeSlice?.id,
                        gapColor: cardColor,
                        progress: progress,
                      ),
                    ),
                  ),
                ),
                if (activeSlice != null || centerTitle != null || centerSubtitle != null)
                  SizedBox(
                    width: size.shortestSide * .28,
                    height: size.shortestSide * .19,
                    child: AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      child: FittedBox(
                        key: ValueKey(activeSlice?.id),
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              activeSlice?.label ?? (centerSubtitle ?? ''),
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyStyle(
                                size: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (activeSlice != null || centerTitle != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                activeSlice != null
                                    ? '${activeSlice.percentage.round()}%'
                                    : (centerTitle ?? ''),
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTheme.amountStyle(
                                  size: 15,
                                  weight: FontWeight.w700,
                                  color: activeSlice?.color ?? AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  DonutSliceData? _hitTestSlice(Offset pos, Size size) {
    if (slices.isEmpty) return null;
    final center = Offset(size.width / 2, size.height / 2);
    final dx = pos.dx - center.dx;
    final dy = pos.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < size.shortestSide * .17 || dist > size.shortestSide * .5) {
      return null;
    }

    var angle = math.atan2(dy, dx);
    // Normalize relative to -pi/2 top start
    var rel = angle - (-math.pi / 2);
    while (rel < 0) {
      rel += 2 * math.pi;
    }
    while (rel >= 2 * math.pi) {
      rel -= 2 * math.pi;
    }

    final total = slices.fold<double>(0, (sum, s) => sum + s.percentage);
    if (total <= 0) return null;

    var cursor = 0.0;
    for (final s in slices) {
      final sweep = (s.percentage / total) * 2 * math.pi;
      if (rel >= cursor && rel <= cursor + sweep) {
        return s;
      }
      cursor += sweep;
    }
    return null;
  }
}

class _DonutChartPainter extends CustomPainter {
  const _DonutChartPainter({
    required this.slices,
    required this.selectedSliceId,
    required this.gapColor,
    required this.progress,
  });

  final List<DonutSliceData> slices;
  final String? selectedSliceId;
  final Color gapColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (slices.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2);
    final minDim = math.min(size.width, size.height);
    // Keep room for outer badges + percentage text without clipping
    final ringRadius = minDim * 0.215;
    final strokeWidth = minDim * 0.09;
    final badgeOrbit = minDim * .36;
    final badgeRadius = math.min(15.0, minDim * .061);

    final total = slices.fold<double>(0, (sum, s) => sum + s.percentage);
    if (total <= 0) return;

    var startAngle = -math.pi / 2;
    final occupied = <Rect>[];
    var remaining = 2 * math.pi * progress;

    for (final slice in slices) {
      final fullSweep = (slice.percentage / total) * 2 * math.pi;
      final isSelected = selectedSliceId == slice.id;
      final hasSelection = selectedSliceId != null;

      if (remaining <= 0) break;
      final gap = slices.length == 1 ? 0.0 : math.min(.025, fullSweep * .25);
      final sweep = math.min(fullSweep - gap, remaining);
      final drawStart = startAngle + gap / 2;
      remaining -= fullSweep;

      final paintColor = (hasSelection && !isSelected)
          ? slice.color.withValues(alpha: 0.35)
          : slice.color;

      final activeRadius = isSelected ? ringRadius + 4 : ringRadius;
      final activeStroke = isSelected ? strokeWidth + 4 : strokeWidth;

      final arcPaint = Paint()
        ..color = paintColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = activeStroke
        ..strokeCap = StrokeCap.butt;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: activeRadius),
        drawStart,
        sweep,
        false,
        arcPaint,
      );

      // Draw badge + percentage label around the ring
      if (sweep >= fullSweep * .5 && (slice.percentage >= 3.0 || isSelected)) {
        final midAngle = startAngle + fullSweep / 2;
        final cosA = math.cos(midAngle);
        final sinA = math.sin(midAngle);

        final bx = center.dx + badgeOrbit * cosA;
        final by = center.dy + badgeOrbit * sinA;
        final badgeCenter = Offset(bx, by);
        final bounds = Rect.fromCircle(center: badgeCenter, radius: badgeRadius + 2);
        if (!isSelected && occupied.any(bounds.overlaps)) {
          startAngle += fullSweep;
          continue;
        }
        occupied.add(bounds);

        final badgePaint = Paint()..color = paintColor;
        canvas.drawCircle(badgeCenter, badgeRadius, badgePaint);

        if (isSelected) {
          final halo = Paint()
            ..color = Colors.white.withValues(alpha: 0.7)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2;
          canvas.drawCircle(badgeCenter, badgeRadius + 2.5, halo);
        }

        // Draw icon inside circle badge
        final icon = CategoryIcons.fromKey(slice.iconKey);
        final iconPainter = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: String.fromCharCode(icon.codePoint),
            style: TextStyle(
              fontSize: 16,
              fontFamily: icon.fontFamily,
              package: icon.fontPackage,
              color: (hasSelection && !isSelected)
                  ? Colors.white.withValues(alpha: 0.5)
                  : const Color(0xFFE9ECEF),
            ),
          ),
        )..layout();
        iconPainter.paint(
          canvas,
          badgeCenter - Offset(iconPainter.width / 2, iconPainter.height / 2),
        );

        // Draw percentage label radially outward from badge
        final pctStr = '${slice.percentage.round()}%';
        final pctPainter = TextPainter(
          textDirection: TextDirection.ltr,
          text: TextSpan(
            text: pctStr,
            style: AppTheme.amountStyle(
              size: 13.5,
              weight: FontWeight.w600,
              color: Color.lerp(paintColor, Colors.white, 0.34)!,
            ),
          ),
        )..layout();

        final labelDist =
            badgeOrbit +
            badgeRadius +
            5 +
            math.max(pctPainter.width / 2, pctPainter.height / 2);
        var lx = center.dx + labelDist * cosA - pctPainter.width / 2;
        var ly = center.dy + labelDist * sinA - pctPainter.height / 2;

        // Clamp within canvas bounds gently
        lx = lx.clamp(4.0, size.width - pctPainter.width - 4.0);
        ly = ly.clamp(2.0, size.height - pctPainter.height - 2.0);
        final label = Offset(lx, ly) & pctPainter.size;
        if (!occupied.take(occupied.length - 1).any(label.overlaps) &&
            (label.center - badgeCenter).distance > badgeRadius + 7) {
          pctPainter.paint(canvas, label.topLeft);
          occupied.add(label);
        }
        iconPainter.dispose();
        pctPainter.dispose();
      }

      startAngle += fullSweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.slices != slices ||
        oldDelegate.selectedSliceId != selectedSliceId ||
        oldDelegate.gapColor != gapColor;
  }
}
