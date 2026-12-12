import 'package:material_ui/material_ui.dart';
import 'package:gist_money/core/theme/app_colors.dart';
import 'package:gist_money/core/theme/app_theme.dart';

/// Persistent navigation with a raised transaction action.
class AppBottomNav extends StatelessWidget {
  const AppBottomNav({
    super.key,
    required this.currentIndex,
    required this.onSelectTab,
    required this.onTapAdd,
  });

  final int currentIndex;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onTapAdd;

  static const double _barHeight = 68;
  static const double _fabSize = 58;
  static const double _fabOverhang = 22;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;
    final totalHeight = _barHeight + _fabOverhang + bottomInset;

    return SizedBox(
      height: totalHeight,
      child: Stack(
        alignment: Alignment.bottomCenter,
        children: [
          // Top transparent spacer allows underlying scroll content to receive taps
          // except on the protruding FAB button itself.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: _barHeight + bottomInset,
            child: Container(
              decoration: const BoxDecoration(
                color: AppColors.cardBg,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                border: Border(top: BorderSide(color: AppColors.navBorder, width: 1)),
              ),
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Row(
                children: [
                  _NavItem(
                    label: 'Home',
                    icon: Icons.home_rounded,
                    selected: currentIndex == 0,
                    onTap: () => onSelectTab(0),
                  ),
                  _NavItem(
                    label: 'Analysis',
                    icon: Icons.bar_chart_rounded,
                    selected: currentIndex == 1,
                    onTap: () => onSelectTab(1),
                  ),
                  const SizedBox(width: 72),
                  _NavItem(
                    label: 'Accounts',
                    icon: Icons.account_balance_rounded,
                    selected: currentIndex == 2,
                    onTap: () => onSelectTab(2),
                  ),
                  _NavItem(
                    label: 'More',
                    icon: Icons.more_horiz_rounded,
                    selected: currentIndex == 3,
                    onTap: () => onSelectTab(3),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            top: 0,
            child: Tooltip(
              message: 'Add transaction',
              child: Material(
                color: AppColors.navActive,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                elevation: 5,
                child: InkWell(
                  onTap: onTapAdd,
                  customBorder: const CircleBorder(),
                  child: Ink(
                    width: _fabSize,
                    height: _fabSize,
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [Color(0xFFC3FFDA), AppColors.navActive, Color(0xFF3CDECB)],
                      ),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.add_rounded,
                      color: AppColors.primaryButtonFg,
                      size: 28,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.navActive : AppColors.navInactive;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedScale(
                scale: selected ? 1.1 : 1,
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 320),
                curve: Curves.easeOutBack,
                child: AnimatedContainer(
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 200),
                  width: selected ? 46 : 32,
                  height: 30,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: selected ? .12 : 0),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
              ),
              const SizedBox(height: 4),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.bodyStyle(
                    size: 11.5,
                    weight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
