import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Representation of an individual item in the bottom navigation bar.
class FloatingNavItem {
  final IconData icon;
  final String label;

  const FloatingNavItem({
    required this.icon,
    required this.label,
  });
}

/// A clean, modern white bottom navigation bar with rounded top corners.
///
/// Features:
/// - Docked directly at the bottom with white background (`Colors.white`)
/// - Rounded top corners: `BorderRadius.only(topLeft: Radius.circular(28), topRight: Radius.circular(28))`
/// - Subtle elevation shadow above: `BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 16, offset: Offset(0, -4))`
/// - Safe area wrapping for edge-to-edge screens (iPhones & gesture navigation)
/// - Equal distribution (`MainAxisAlignment.spaceAround`) with vertical icon + label stack
/// - Active state: Deep charcoal/black (`#1E1E24`) icon and `FontWeight.w700` label
/// - Inactive state: Light muted grey (`#9E9EA7`) icon and `FontWeight.w500` label
/// - Light tactile bounce animation and haptic feedback on tap
class FloatingBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<FloatingNavItem> items;

  const FloatingBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(28),
          topRight: Radius.circular(28),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 16,
            offset: const Offset(0, -4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.02),
            blurRadius: 6,
            offset: const Offset(0, -2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        bottom: true,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 10, left: 8, right: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: List.generate(items.length, (index) {
              return Expanded(
                child: _NavBarTabItem(
                  item: items[index],
                  isSelected: index == currentIndex,
                  onTap: () => onTap(index),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }
}

class _NavBarTabItem extends StatefulWidget {
  final FloatingNavItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavBarTabItem({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_NavBarTabItem> createState() => _NavBarTabItemState();
}

class _NavBarTabItemState extends State<_NavBarTabItem> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    const activeColor = Color(0xFF1E1E24); // Deep charcoal/black
    const inactiveColor = Color(0xFF9E9EA7); // Light muted grey

    final currentColor = widget.isSelected ? activeColor : inactiveColor;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedScale(
        scale: _isPressed ? 0.90 : 1.0,
        duration: const Duration(milliseconds: 140),
        curve: Curves.easeOutCubic,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Top Icon (size: 23)
            TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: currentColor),
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              builder: (context, color, _) {
                return Icon(
                  widget.item.icon,
                  size: 23,
                  color: color ?? currentColor,
                );
              },
            ),
            const SizedBox(height: 5), // 5px gap
            // Bottom Label
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              style: GoogleFonts.inter(
                fontSize: 11.5,
                fontWeight: widget.isSelected ? FontWeight.w700 : FontWeight.w500,
                color: currentColor,
                letterSpacing: -0.1,
              ),
              child: Text(
                widget.item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
