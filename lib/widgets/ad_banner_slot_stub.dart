import 'package:material_ui/material_ui.dart';

import 'ad_banner_placeholder.dart';

/// 웹 미리보기 환경에서는 에러 없이 기존 50px 배너 Placeholder를 표시한다.
class AdBannerSlot extends StatelessWidget {
  const AdBannerSlot({
    super.key,
    this.enableMobileAds = true,
  });

  final bool enableMobileAds;

  @override
  Widget build(BuildContext context) {
    return const AdBannerPlaceholder();
  }
}
