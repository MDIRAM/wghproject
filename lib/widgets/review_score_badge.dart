import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class ReviewScoreBadge extends StatelessWidget {
  const ReviewScoreBadge({super.key, required this.score, this.size = 48});

  final double score;
  final double size;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = isDark ? AppTheme.darkBlue : AppTheme.blue;
    final background = isDark ? AppTheme.darkRaised : const Color(0xFFEAF0FF);
    final displayScore = score.toStringAsFixed(score % 1 == 0 ? 0 : 1);

    return Container(
      height: size * 0.76,
      padding: EdgeInsets.symmetric(horizontal: size * 0.2),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: accent.withValues(alpha: 0.24)),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.star_rounded, color: accent, size: size * 0.28),
          SizedBox(width: size * 0.06),
          Text(
            displayScore,
            style: TextStyle(
              color: accent,
              fontSize: size * 0.34,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
