import 'package:flutter/foundation.dart';

/// Google Mobile Ads(AdMob) 광고 ID 및 플랫폼 분기 설정.
///
/// 추후 실제 앱 출시 시 아래 운영용 ID 상수만 본인의 AdMob ID로 교체하고
/// [useTestAds]를 false로 전환하면 됩니다.
abstract final class AdConfig {
  /// true: 구글 공식 테스트 광고 사용 / false: 실제 운영 광고 사용
  static const bool useTestAds = true;

  /// Android 테스트 앱 ID (AndroidManifest.xml의 APPLICATION_ID와 동일)
  static const String androidTestAppId =
      'ca-app-pub-3940256099942544~3347511713';

  /// Android 공식 배너 테스트 광고 단위 ID
  static const String androidTestBannerUnitId =
      'ca-app-pub-3940256099942544/6300978111';

  /// iOS 공식 배너 테스트 광고 단위 ID
  static const String iosTestBannerUnitId =
      'ca-app-pub-3940256099942544/2934735716';

  // TODO(release): 출시 전 실제 AdMob 콘솔에서 발급받은 배너 광고 단위 ID로 교체하세요.
  static const String androidProdBannerUnitId = androidTestBannerUnitId;
  static const String iosProdBannerUnitId = iosTestBannerUnitId;

  /// 모바일(Android / iOS) 환경 여부 (Web에서는 항상 false).
  static bool get isMobilePlatform =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// 현재 플랫폼 및 모드에 맞는 배너 광고 단위 ID.
  static String get bannerAdUnitId {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return useTestAds ? iosTestBannerUnitId : iosProdBannerUnitId;
    }
    return useTestAds ? androidTestBannerUnitId : androidProdBannerUnitId;
  }
}
