import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'flat_card.dart';

/// 로딩 중 레이아웃 흔들림을 줄이는 플랫 스켈레톤 피드(그림자·무한 애니메이션 없음).
class StudySkeletonFeed extends StatelessWidget {
  const StudySkeletonFeed({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screenHorizontal,
        AppSpacing.innerGap,
        AppSpacing.screenHorizontal,
        AppSpacing.sectionGap,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 540),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              FlatCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SkeletonBar(width: 120, height: 14, color: palette.surfaceElevated),
                    const SizedBox(height: AppSpacing.innerGap),
                    _SkeletonBar(width: 200, height: 32, color: palette.surfaceElevated),
                    const SizedBox(height: AppSpacing.cardPadding),
                    _SkeletonBar(width: double.infinity, height: 8, color: palette.surfaceElevated),
                    const SizedBox(height: AppSpacing.cardPadding),
                    _SkeletonBar(width: double.infinity, height: 48, color: palette.surfaceElevated),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              FlatCard(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _SkeletonBar(width: 140, height: 16, color: palette.surfaceElevated),
                    const SizedBox(height: AppSpacing.innerGap),
                    _SkeletonBar(width: double.infinity, height: 44, color: palette.surfaceElevated),
                    const SizedBox(height: AppSpacing.innerGap),
                    _SkeletonBar(width: double.infinity, height: 44, color: palette.surfaceElevated),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonBar extends StatelessWidget {
  const _SkeletonBar({
    required this.width,
    required this.height,
    required this.color,
  });

  final double width;
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(AppRadius.control),
      ),
    );
  }
}
