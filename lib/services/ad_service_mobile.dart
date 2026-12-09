import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../config/ad_config.dart';

/// Android / iOS 모바일 환경에서만 AdMob SDK를 초기화한다.
///
/// 오프라인이거나 SDK 초기화에 실패해도 앱 시작이 중단되지 않도록 예외를 흡수한다.
Future<void> initializeMobileAds() async {
  if (!AdConfig.isMobilePlatform) {
    return;
  }
  try {
    await MobileAds.instance.initialize();
  } catch (_) {
    // 초기화 실패 시에도 오프라인 플래너 및 계산기 기능은 정상 동작해야 한다.
  }
}
