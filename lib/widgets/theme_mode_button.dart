import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'pressable_scale.dart';

/// 4종 테마 모드(내츄럴 · 화이트 · 블랙 · 민트)를 직관적으로 표시하고 1탭 순환 전환하는 공용 버튼.
class ThemeModeButton extends StatelessWidget {
  const ThemeModeButton({
    super.key,
    this.buttonKey,
    required this.themeMode,
    required this.onPressed,
    this.compact = false,
  });

  final Key? buttonKey;
  final AppThemeMode themeMode;
  final VoidCallback onPressed;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: themeMode.switchTooltip,
      child: PressableScale(
        pressedScale: 0.95,
        child: Material(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: () {
            HapticFeedback.lightImpact();
            onPressed();
          },
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            height: compact ? 30 : 32,
            padding: EdgeInsets.symmetric(horizontal: compact ? 7 : 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: themeMode.previewSwatch,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: palette.textPrimary.withValues(alpha: 0.45),
                      width: 1,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  themeMode.label,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }
}
