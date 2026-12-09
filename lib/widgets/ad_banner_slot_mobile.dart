import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:material_ui/material_ui.dart';

import '../config/ad_config.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import 'ad_banner_placeholder.dart';

/// 모바일 환경에서는 실제 AdMob BannerAd를 로드하고,
/// 실패/오프라인/비모바일 환경에서는 50px 높이 영역을 깔끔하게 유지한다.
class AdBannerSlot extends StatefulWidget {
  const AdBannerSlot({
    super.key,
    this.enableMobileAds = true,
  });

  final bool enableMobileAds;

  @override
  State<AdBannerSlot> createState() => _AdBannerSlotState();
}

class _AdBannerSlotState extends State<AdBannerSlot> {
  BannerAd? _bannerAd;
  bool _isLoaded = false;

  @override
  void initState() {
    super.initState();
    _loadBannerIfNeeded();
  }

  void _loadBannerIfNeeded() {
    if (!widget.enableMobileAds || !AdConfig.isMobilePlatform) {
      return;
    }

    try {
      final banner = BannerAd(
        adUnitId: AdConfig.bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (ad) {
            if (!mounted) {
              ad.dispose();
              return;
            }
            setState(() {
              _isLoaded = true;
            });
          },
          onAdFailedToLoad: (ad, error) {
            ad.dispose();
            if (!mounted) return;
            setState(() {
              _bannerAd = null;
              _isLoaded = false;
            });
          },
        ),
      );
      _bannerAd = banner;
      banner.load().catchError((Object _) {
        banner.dispose();
        if (!mounted) return;
        setState(() {
          _bannerAd = null;
          _isLoaded = false;
        });
      });
    } catch (_) {
      _bannerAd?.dispose();
      _bannerAd = null;
      _isLoaded = false;
    }
  }

  @override
  void dispose() {
    _bannerAd?.dispose();
    _bannerAd = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enableMobileAds || !AdConfig.isMobilePlatform) {
      return const AdBannerPlaceholder();
    }

    final palette = AppPalette.of(context);
    final banner = _bannerAd;
    if (_isLoaded && banner != null) {
      return Container(
        key: const Key('ad_banner_loaded'),
        height: AppSpacing.adBannerHeight,
        width: double.infinity,
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(
            top: BorderSide(color: palette.border, width: 1),
          ),
        ),
        alignment: Alignment.center,
        child: SizedBox(
          width: banner.size.width.toDouble(),
          height: banner.size.height.toDouble(),
          child: AdWidget(ad: banner),
        ),
      );
    }

    // 광고 로딩 중이거나 오프라인/로딩 실패 시에도 에러 화면 없이 50px 영역을 중립적으로 유지한다.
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
    );
  }
}
