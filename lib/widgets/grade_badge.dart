import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class GradeBadge extends StatelessWidget {
  final String grade;
  final double fontSize;
  final EdgeInsetsGeometry padding;

  const GradeBadge({
    super.key,
    required this.grade,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  });

  Color get _color {
    switch (grade.toUpperCase()) {
      case 'A+':
        return const Color(0xFF059669); // Emerald green
      case 'A':
        return const Color(0xFF10B981); // Light green
      case 'B+':
        return const Color(0xFF0284C7); // Sky blue
      case 'B':
        return const Color(0xFF0EA5E9); // Light blue
      case 'C+':
        return const Color(0xFFD97706); // Amber
      case 'C':
        return const Color(0xFFF59E0B); // Light amber
      case 'D+':
        return const Color(0xFFEA580C); // Orange
      case 'D':
        return const Color(0xFFF97316); // Light orange
      case 'E':
      case 'F':
        return const Color(0xFFEF4444); // Red / Needs improvement
      default:
        return const Color(0xFF64748B); // Slate
    }
  }

  @override
  Widget build(BuildContext context) {
    final color = _color;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3), width: 1),
      ),
      child: Text(
        grade.isEmpty ? 'N/A' : grade,
        style: GoogleFonts.outfit(
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
          color: color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}
