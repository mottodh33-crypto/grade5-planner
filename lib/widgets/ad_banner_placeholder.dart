import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// 하단 내비게이션 바 바로 위에 고정 확보하는 높이 50px 배너 광고 슬롯.
class AdBannerPlaceholder extends StatelessWidget {
  const AdBannerPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      key: const Key('ad_banner_placeholder'),
      height: AppSpacing.adBannerHeight,
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
        ),
      ),
      alignment: Alignment.center,
      child: Text(
        'AD Banner Placeholder · 50px',
        style: AppTextStyles.tabular(AppTextStyles.caption(context)),
      ),
    );
  }
}
