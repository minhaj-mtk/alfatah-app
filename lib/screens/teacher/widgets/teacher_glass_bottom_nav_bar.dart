import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../teacher_theme.dart';

/// Floating Glass Pill Bottom Navigation Bar strictly docked at the bottom of Scaffold.
class TeacherGlassBottomNavBar extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const TeacherGlassBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final isSmall = screenWidth < 380;

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: isSmall ? 8 : 16,
          right: isSmall ? 8 : 16,
          bottom: 10,
        ),
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(36),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF112F1C).withValues(alpha: 0.12),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavTab(
                icon: Icons.grid_view_rounded,
                label: 'Dashboard',
                isActive: currentIndex == 0,
                onTap: () => onTap(0),
              ),
              _buildNavTab(
                icon: Icons.calendar_today_outlined,
                label: 'My Classes',
                isActive: currentIndex == 1,
                onTap: () => onTap(1),
              ),
              _buildNavTab(
                icon: Icons.star_border_rounded,
                label: 'Student Marks',
                isActive: currentIndex == 2,
                onTap: () => onTap(2),
              ),
              _buildNavTab(
                icon: Icons.people_outline_rounded,
                label: 'All Students',
                isActive: currentIndex == 3,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavTab({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: isActive ? const Color(0xFFE5EEE6) : Colors.transparent,
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(
                  icon,
                  size: 18,
                  color: isActive
                      ? TeacherTheme.forestDeepGreen
                      : const Color(0xFF94A3B8),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  maxLines: 1,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: isActive ? FontWeight.w800 : FontWeight.w600,
                    color: isActive
                        ? TeacherTheme.forestDeepGreen
                        : const Color(0xFF64748B),
                    letterSpacing: -0.2,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Container(
              width: isActive ? 6 : 0,
              height: isActive ? 3 : 0,
              decoration: BoxDecoration(
                color: const Color(0xFF1D4225),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            if (!isActive) const SizedBox(height: 3),
          ],
        ),
      ),
    );
  }
}
