import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';

/// 다크/라이트 테마 대응 타이포그래피 및 고정폭 숫자(tabular-nums) 헬퍼.
abstract final class AppTextStyles {
  static const List<String> fontFallback = <String>[
    'Pretendard',
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    'Noto Sans KR',
    'sans-serif',
  ];

  static const List<FontFeature> tabularFeatures = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  static TextStyle displayNumericWith(Color color) {
    return TextStyle(
      fontSize: 28,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.2,
      fontFamilyFallback: fontFallback,
      fontFeatures: tabularFeatures,
    );
  }

  static TextStyle titleWith(Color color) {
    return TextStyle(
      fontSize: 18,
      fontWeight: FontWeight.w700,
      color: color,
      height: 1.35,
      fontFamilyFallback: fontFallback,
    );
  }

  static TextStyle bodyWith(Color color) {
    return TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w400,
      color: color,
      height: 1.5,
      fontFamilyFallback: fontFallback,
    );
  }

  static TextStyle bodySemiBoldWith(Color color) {
    return TextStyle(
      fontSize: 14,
      fontWeight: FontWeight.w600,
      color: color,
      height: 1.4,
      fontFamilyFallback: fontFallback,
    );
  }

  static TextStyle captionWith(Color color) {
    return TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w400,
      color: color,
      height: 1.4,
      fontFamilyFallback: fontFallback,
    );
  }

  /// 핵심 수치 강조 (D-Day, 평균 등급, 전체 진행률 등)
  static TextStyle displayNumeric(BuildContext context) {
    return displayNumericWith(AppPalette.of(context).textPrimary);
  }

  /// 제목 (18px Bold)
  static TextStyle title(BuildContext context) {
    return titleWith(AppPalette.of(context).textPrimary);
  }

  /// 본문 (14px Regular)
  static TextStyle body(BuildContext context) {
    return bodyWith(AppPalette.of(context).textBody);
  }

  /// 강조 본문 및 버튼 라벨 (14px SemiBold)
  static TextStyle bodySemiBold(BuildContext context) {
    return bodySemiBoldWith(AppPalette.of(context).textPrimary);
  }

  /// 보조 설명 (12px Regular)
  static TextStyle caption(BuildContext context) {
    return captionWith(AppPalette.of(context).textSecondary);
  }

  /// 등급, 점수, D-Day, 날짜, 진행률 등 숫자에 고정폭 자간을 적용한다.
  static TextStyle tabular(TextStyle style) {
    return style.copyWith(fontFeatures: tabularFeatures);
  }
}
