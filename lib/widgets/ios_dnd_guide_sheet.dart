import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'pressable_scale.dart';

/// 아이폰(iOS) 기본 '단축어' 자동화로 앱 열림·닫힘 시 방해금지 모드를
/// 10초 만에 자동 ON/OFF 설정하도록 안내하는 플랫 바텀시트.
Future<void> showIosAutoDndGuideSheet(BuildContext context) {
  HapticFeedback.lightImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _IosAutoDndGuideSheet(),
  );
}

class _IosAutoDndGuideSheet extends StatelessWidget {
  const _IosAutoDndGuideSheet();

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Container(
      key: const Key('ios_dnd_guide_sheet'),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.cardPadding),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '아이폰(iOS) 자동 방해금지 10초 설정',
                      style: AppTextStyles.title(context).copyWith(
                        fontSize: 17,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.innerGap),
                  IconButton(
                    key: const Key('ios_dnd_guide_close_button'),
                    onPressed: () => Navigator.of(context).pop(),
                    constraints: const BoxConstraints(
                      minWidth: AppSpacing.buttonMinHeight,
                      minHeight: AppSpacing.buttonMinHeight,
                    ),
                    icon: Icon(Icons.close, color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.innerGap),
              Container(
                padding: const EdgeInsets.all(AppSpacing.cardPadding),
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(
                    color: palette.primary.withValues(alpha: 0.35),
                    width: 1,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.info_outline_rounded,
                      size: 18,
                      color: palette.primary,
                    ),
                    const SizedBox(width: AppSpacing.innerGap),
                    Expanded(
                      child: Text(
                        '애플 iOS 정책상 외부 앱이 시스템 방해금지 모드를 직접 켤 수 없어요. 아래 단축어 자동화를 한 번만 해두면 앱을 열 때 자동으로 켜지고, 닫을 때 자동으로 꺼집니다.',
                        style: AppTextStyles.caption(context).copyWith(
                          color: palette.textPrimary,
                          height: 1.45,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.cardPadding),
              const _GuideStepCard(
                step: 1,
                title: "‘단축어’ 앱에서 자동화 열기",
                description: "아이폰 기본 '단축어' 앱 → 하단 '자동화' 탭 → 우측 상단 '+' → '앱' 선택",
              ),
              const SizedBox(height: AppSpacing.innerGap),
              const _GuideStepCard(
                step: 2,
                title: "‘모두의 시험’ 열림·닫힘 연결",
                description:
                    "앱에서 '모두의 시험' 선택 → '열려 있을 때'와 '닫혀 있을 때' 각각 생성 (반드시 '즉시 실행' 체크)",
              ),
              const SizedBox(height: AppSpacing.innerGap),
              const _GuideStepCard(
                step: 3,
                title: '방해금지 자동 켜기·끄기 지정',
                description:
                    "동작 추가에서 '집중 모드 설정' 검색 → 열릴 때는 '방해금지 모드 켜기', 닫힐 때는 '방해금지 모드 끄기' 저장",
              ),
              const SizedBox(height: AppSpacing.cardPadding),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Icon(
                      Icons.tips_and_updates_outlined,
                      size: 16,
                      color: palette.textSecondary,
                    ),
                    const SizedBox(width: AppSpacing.innerGap),
                    Expanded(
                      child: Text(
                        '웹 미리보기(Safari)에서는 우측 상단에서 제어 센터를 내려 집중 모드를 1탭으로 켜보세요.',
                        style: AppTextStyles.caption(context).copyWith(
                          color: palette.textSecondary,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.cardPadding),
              PressableScale(
                pressedScale: 0.97,
                child: SizedBox(
                  width: double.infinity,
                  height: AppSpacing.buttonMinHeight,
                  child: FilledButton(
                    key: const Key('ios_dnd_guide_confirm_button'),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).pop();
                    },
                    child: const Text('확인했어요'),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideStepCard extends StatelessWidget {
  const _GuideStepCard({
    required this.step,
    required this.title,
    required this.description,
  });

  final int step;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: palette.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              '$step',
              style: AppTextStyles.tabular(
                TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: palette.onPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: AppTextStyles.caption(context).copyWith(
                    height: 1.42,
                    color: palette.textBody,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
