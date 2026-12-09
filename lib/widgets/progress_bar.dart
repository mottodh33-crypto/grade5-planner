import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';

/// 8px 선형 진행률 바.
class StudyProgressBar extends StatelessWidget {
  const StudyProgressBar({
    super.key,
    required this.progress,
  });

  final double progress;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final clamped = progress.clamp(0.0, 1.0);
    return Container(
      height: 8,
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.border,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      clipBehavior: Clip.antiAlias,
      child: Align(
        alignment: Alignment.centerLeft,
        child: AnimatedFractionallySizedBox(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          widthFactor: clamped,
          heightFactor: 1,
          child: Container(
            decoration: BoxDecoration(
              color: palette.primary,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ),
      ),
    );
  }
}
