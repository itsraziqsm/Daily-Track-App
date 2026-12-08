import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// Saklar dua pilihan berbentuk pil: jempol kuning bergeser ke pilihan yang
/// aktif.
class SegmentedSwitch extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  const SegmentedSwitch({super.key, required this.labels, required this.index, required this.onChanged}) : assert(labels.length >= 2);

  static const _duration = Duration(milliseconds: 280);

  @override
  Widget build(BuildContext context) {
    final c = AppColors.of(context);
    final n = labels.length;
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.line, width: 1.5),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: _duration,
            curve: Curves.easeOutCubic,
            alignment: Alignment(n == 1 ? 0 : -1 + 2 * index / (n - 1), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / n,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(color: c.yellow, borderRadius: BorderRadius.circular(99)),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: i == index
                          ? null
                          : () {
                              HapticFeedback.selectionClick();
                              onChanged(i);
                            },
                      child: Center(
                        child: AnimatedDefaultTextStyle(
                          duration: _duration,
                          style: TextStyle(
                            fontFamily: AppFonts.title,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: i == index ? c.onYellow : c.inkMuted,
                          ),
                          child: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
