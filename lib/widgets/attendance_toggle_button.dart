import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AttendanceToggleButton extends StatelessWidget {
  final bool isPresent;
  final VoidCallback onTap;

  const AttendanceToggleButton({
    Key? key,
    required this.isPresent,
    required this.onTap,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(24),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutBack,
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: isPresent ? const Color(0xFF10B981) : const Color(0xFFFEF2F2),
            border: Border.all(
              color: isPresent ? const Color(0xFF059669) : const Color(0xFFFECACA),
              width: 2,
            ),
            boxShadow: isPresent
                ? [
                    BoxShadow(
                      color: const Color(0xFF10B981).withValues(alpha: 0.35),
                      blurRadius: 12,
                      spreadRadius: 2,
                    ),
                  ]
                : [
                    BoxShadow(
                      color: const Color(0xFFDC2626).withValues(alpha: 0.08),
                      blurRadius: 4,
                    ),
                  ],
          ),
          child: Center(
            child: Text(
              isPresent ? 'P' : 'A',
              style: GoogleFonts.outfit(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: isPresent ? Colors.white : const Color(0xFFDC2626),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
