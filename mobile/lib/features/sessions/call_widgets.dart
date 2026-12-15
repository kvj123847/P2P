import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

/// Round control button used in the call toolbar.
class CallControl extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool active;
  final Color? color;

  const CallControl({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.active = true,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final bg = color ?? (active ? Colors.white.withAlpha(30) : Colors.white);
    final fg = color != null ? Colors.white : (active ? Colors.white : AppColors.callBackground);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: bg,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Icon(icon, color: fg, size: 24),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11)),
      ],
    );
  }
}
