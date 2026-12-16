import 'package:flutter/material.dart';

/// Consistent circular "Go to Public Landing Page" icon button shared across
/// Admin, Teacher, and Student dashboard headers.
class PublicHomeIconButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;
  final double size;
  final double iconSize;

  const PublicHomeIconButton({
    super.key,
    required this.onTap,
    this.tooltip = 'Go to Public Landing Page',
    this.size = 38,
    this.iconSize = 21,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: const Color(0xFFF2F6F1),
              shape: BoxShape.circle,
              border: Border.all(
                color: const Color(0xFF1D4314).withValues(alpha: 0.16),
                width: 1,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 6,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
            child: Center(
              child: Icon(
                Icons.home_outlined,
                size: iconSize,
                color: const Color(0xFF1D4314),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
