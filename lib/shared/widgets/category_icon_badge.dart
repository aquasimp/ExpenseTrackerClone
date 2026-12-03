import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/utils/category_icons.dart';

class CategoryIconBadge extends StatelessWidget {
  const CategoryIconBadge({
    super.key,
    required this.iconKey,
    required this.color,
    this.size = 42,
    this.iconSize = 20,
    this.borderRadius = 14,
    this.filled = false,
  });

  final String iconKey;
  final Color color;
  final double size;
  final double iconSize;
  final double borderRadius;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: filled ? color : color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(borderRadius),
      ),
      alignment: Alignment.center,
      child: Icon(
        CategoryIcons.fromKey(iconKey),
        size: iconSize,
        color: filled ? Colors.white : color,
      ),
    );
  }
}
