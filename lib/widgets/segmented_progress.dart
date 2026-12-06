import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// One short bar per step, filled up to and including [currentIndex].
class SegmentedProgress extends StatelessWidget {
  const SegmentedProgress({
    super.key,
    required this.total,
    required this.currentIndex,
    this.semanticNoun = 'Step',
  });

  final int total;
  final int currentIndex;
  final String semanticNoun;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$semanticNoun ${currentIndex + 1} of $total',
      child: Container(
        color: Colors.white,
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
        child: Row(
          children: [
            for (var i = 0; i < total; i++) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    color: i <= currentIndex
                        ? AppColors.turquoise
                        : AppColors.espresso.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
