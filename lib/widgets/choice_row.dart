import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme/app_theme.dart';

/// Baris pilihan: radio/centang ([selected]), sakelar ([toggle]), atau
/// panah tautan bila keduanya null. [onTap] null berarti nonaktif.
class ChoiceRow extends StatelessWidget {
  final String label;
  final String? sub;
  final IconData? icon;
  final bool? selected;
  final bool radio;
  final bool dense;
  final bool? toggle;
  final VoidCallback? onTap;

  const ChoiceRow({
    super.key,
    required this.label,
    this.sub,
    this.icon,
    this.selected,
    this.radio = true,
    this.dense = false,
    this.toggle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final disabled = onTap == null;
    final on = selected ?? false;
    return Opacity(
      opacity: disabled ? 0.55 : 1,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: dense ? const EdgeInsets.only(top: 6) : EdgeInsets.zero,
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: dense ? 11 : 14),
          decoration: BoxDecoration(
            color: on && !dense ? c.cardWarm : c.card,
            border: Border.all(color: on && !dense ? c.yellowBorder2 : c.line, width: 1.5),
            borderRadius: BorderRadius.circular(dense ? 14 : 18),
          ),
          child: Row(
            children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: c.inkMuted3),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: dense ? 13.5 : 14, fontWeight: FontWeight.w700, letterSpacing: -0.2, color: c.ink)),
                    if (sub != null) ...[
                      const SizedBox(height: 3),
                      Text(sub!, style: TextStyle(fontFamily: AppFonts.subtitle, fontSize: 11.5, fontWeight: FontWeight.w600, color: c.inkMuted, height: 1.35)),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 10),
              if (toggle != null)
                _Switch(on: toggle!)
              else if (selected != null)
                Container(
                  width: 20,
                  height: 20,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: radio ? BoxShape.circle : BoxShape.rectangle,
                    borderRadius: radio ? null : BorderRadius.circular(6),
                    color: !radio && on ? c.orange : null,
                    border: Border.all(color: on ? (radio ? c.ink : c.orange) : c.lineSoft, width: 2),
                  ),
                  child: !on
                      ? null
                      : radio
                          ? Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: c.ink))
                          : const Icon(LucideIcons.check, size: 13, color: Colors.white),
                )
              else
                Icon(LucideIcons.chevronRight, size: 18, color: c.inkMuted2),
            ],
          ),
        ),
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  final bool on;
  const _Switch({required this.on});

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: 42,
      height: 25,
      padding: const EdgeInsets.all(3),
      alignment: on ? Alignment.centerRight : Alignment.centerLeft,
      decoration: BoxDecoration(color: on ? c.orange : c.cancelledDot, borderRadius: BorderRadius.circular(99)),
      child: Container(
        width: 19,
        height: 19,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white,
          boxShadow: [BoxShadow(color: c.shadow.withValues(alpha: 0.22), blurRadius: 3, offset: const Offset(0, 1))],
        ),
      ),
    );
  }
}
