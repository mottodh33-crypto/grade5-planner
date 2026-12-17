import 'package:material_ui/material_ui.dart';

/// 앱 전체 테마 모드 (따뜻한 내츄럴 기본 · 화이트 · 블랙 · 민트).
enum AppThemeMode {
  natural,
  light,
  dark,
  mint,
}

extension AppThemeModeX on AppThemeMode {
  String get label {
    switch (this) {
      case AppThemeMode.natural:
        return '내츄럴';
      case AppThemeMode.light:
        return '화이트';
      case AppThemeMode.dark:
        return '블랙';
      case AppThemeMode.mint:
        return '민트';
    }
  }

  String get storageValue => name;

  AppThemeMode get next {
    switch (this) {
      case AppThemeMode.natural:
        return AppThemeMode.light;
      case AppThemeMode.light:
        return AppThemeMode.dark;
      case AppThemeMode.dark:
        return AppThemeMode.mint;
      case AppThemeMode.mint:
        return AppThemeMode.natural;
    }
  }

  String get switchTooltip => '${next.label} 모드로 전환';

  Color get previewSwatch {
    switch (this) {
      case AppThemeMode.natural:
        return const Color(0xFFE7C7AD);
      case AppThemeMode.light:
        return const Color(0xFFF5F5F2);
      case AppThemeMode.dark:
        return const Color(0xFF0E0F12);
      case AppThemeMode.mint:
        return const Color(0xFF81E6A5);
    }
  }

  static AppThemeMode fromStorage(String? value) {
    for (final mode in AppThemeMode.values) {
      if (mode.name == value) {
        return mode;
      }
    }
    return AppThemeMode.natural;
  }
}

/// 내츄럴(기본)/화이트/블랙 공용 시맨틱 컬러 팔레트.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    this.mode = AppThemeMode.natural,
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.border,
    required this.primary,
    required this.primaryTint,
    required this.onPrimary,
    required this.textPrimary,
    required this.textBody,
    required this.textSecondary,
    required this.textMuted,
  });

  final AppThemeMode mode;
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color border;
  final Color primary;
  final Color primaryTint;
  final Color onPrimary;
  final Color textPrimary;
  final Color textBody;
  final Color textSecondary;
  final Color textMuted;

  bool get isNatural => mode == AppThemeMode.natural;
  bool get isLight => mode == AppThemeMode.light;
  bool get isDark => mode == AppThemeMode.dark;
  bool get isMint => mode == AppThemeMode.mint;

  static AppPalette forMode(AppThemeMode mode) {
    switch (mode) {
      case AppThemeMode.natural:
        return natural;
      case AppThemeMode.light:
        return light;
      case AppThemeMode.dark:
        return dark;
      case AppThemeMode.mint:
        return mint;
    }
  }

  /// 따뜻한 피치·샌드 종이 & 에스프레소 잉크 감성의 내츄럴 팔레트 (기본 테마).
  static const AppPalette natural = AppPalette(
    mode: AppThemeMode.natural,
    background: Color(0xFFE7C7AD),
    surface: Color(0xFFF5E6D8),
    surfaceElevated: Color(0xFFEDD5C0),
    border: Color(0xFFC5A287),
    primary: Color(0xFF2B211B),
    primaryTint: Color(0x1A2B211B),
    onPrimary: Color(0xFFFAF3EB),
    textPrimary: Color(0xFF1F1814),
    textBody: Color(0xFF3E3028),
    textSecondary: Color(0xFF6B5648),
    textMuted: Color(0xFF937B6A),
  );

  /// 첨부 민트(#81E6A5) 기반 보태니컬 민트 종이 & 딥 포레스트 잉크 팔레트.
  static const AppPalette mint = AppPalette(
    mode: AppThemeMode.mint,
    background: Color(0xFF98EBB6),
    surface: Color(0xFFF0FCF4),
    surfaceElevated: Color(0xFFDDF7E6),
    border: Color(0xFF6DC98F),
    primary: Color(0xFF123724),
    primaryTint: Color(0x1A123724),
    onPrimary: Color(0xFFF2FDF6),
    textPrimary: Color(0xFF0E291B),
    textBody: Color(0xFF234734),
    textSecondary: Color(0xFF476D58),
    textMuted: Color(0xFF6F937F),
  );

  /// 벨벳 차콜 + 웜 아이보리 잉크 기반 옵시디언 모노크롬 다크 팔레트.
  static const AppPalette dark = AppPalette(
    mode: AppThemeMode.dark,
    background: Color(0xFF0E0F12),
    surface: Color(0xFF17181D),
    surfaceElevated: Color(0xFF21232A),
    border: Color(0xFF2A2D36),
    primary: Color(0xFFEBEAE4),
    primaryTint: Color(0x1CEBEAE4),
    onPrimary: Color(0xFF121316),
    textPrimary: Color(0xFFF3F3F0),
    textBody: Color(0xFFD0D2D9),
    textSecondary: Color(0xFF8C909C),
    textMuted: Color(0xFF5D616D),
  );

  /// 갤러리 오프화이트 종이 + 딥 차콜 잉크 기반 에디토리얼 모노크롬 화이트 팔레트.
  static const AppPalette light = AppPalette(
    mode: AppThemeMode.light,
    background: Color(0xFFF5F5F2),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFECECE8),
    border: Color(0xFFE2E2DC),
    primary: Color(0xFF18181B),
    primaryTint: Color(0x1218181B),
    onPrimary: Color(0xFFFAFAFA),
    textPrimary: Color(0xFF141416),
    textBody: Color(0xFF3A3A40),
    textSecondary: Color(0xFF6E6E77),
    textMuted: Color(0xFF9C9CA5),
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ?? natural;
  }

  @override
  AppPalette copyWith({
    AppThemeMode? mode,
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? border,
    Color? primary,
    Color? primaryTint,
    Color? onPrimary,
    Color? textPrimary,
    Color? textBody,
    Color? textSecondary,
    Color? textMuted,
  }) {
    return AppPalette(
      mode: mode ?? this.mode,
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      border: border ?? this.border,
      primary: primary ?? this.primary,
      primaryTint: primaryTint ?? this.primaryTint,
      onPrimary: onPrimary ?? this.onPrimary,
      textPrimary: textPrimary ?? this.textPrimary,
      textBody: textBody ?? this.textBody,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) {
      return this;
    }
    return AppPalette(
      mode: t < 0.5 ? mode : other.mode,
      background: Color.lerp(background, other.background, t) ?? background,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceElevated:
          Color.lerp(surfaceElevated, other.surfaceElevated, t) ??
              surfaceElevated,
      border: Color.lerp(border, other.border, t) ?? border,
      primary: Color.lerp(primary, other.primary, t) ?? primary,
      primaryTint: Color.lerp(primaryTint, other.primaryTint, t) ?? primaryTint,
      onPrimary: Color.lerp(onPrimary, other.onPrimary, t) ?? onPrimary,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t) ?? textPrimary,
      textBody: Color.lerp(textBody, other.textBody, t) ?? textBody,
      textSecondary:
          Color.lerp(textSecondary, other.textSecondary, t) ?? textSecondary,
      textMuted: Color.lerp(textMuted, other.textMuted, t) ?? textMuted,
    );
  }
}

/// 과목 타이머 아이콘·에타 스타일 시간표 블록 구분용 6종 매트 포인트 컬러.
abstract final class AppSubjectColors {
  static const List<Color> palette = <Color>[
    Color(0xFFC5A25D),
    Color(0xFF9EC16B),
    Color(0xFF6AB3A2),
    Color(0xFFC97065),
    Color(0xFF5B8FD9),
    Color(0xFF9378D6),
  ];

  static Color at(int index) {
    final normalized = ((index % palette.length) + palette.length) % palette.length;
    return palette[normalized];
  }
}

/// 16색 파스텔 형광펜 프리셋 항목.
class HighlighterColorPreset {
  const HighlighterColorPreset({
    required this.index,
    required this.name,
    required this.color,
    required this.family,
  });

  final int index;
  final String name;
  final Color color;
  final String family;
}

/// 종이 스터디 플래너 · 10분 타임테이블 공용 16색 파스텔 형광펜 팔레트.
abstract final class AppHighlighterPalette {
  /// 어떤 형광펜 배경 위에서도 고대비를 보장하는 고정 진한 먹색 글자 컬러.
  static const Color inkColor = Color(0xFF111827);

  static const List<HighlighterColorPreset> presets = <HighlighterColorPreset>[
    HighlighterColorPreset(
      index: 0,
      name: '스카이 블루',
      color: Color(0xFF93C5FD),
      family: 'blue',
    ),
    HighlighterColorPreset(
      index: 1,
      name: '살구 오렌지',
      color: Color(0xFFFDBA74),
      family: 'orange',
    ),
    HighlighterColorPreset(
      index: 2,
      name: '민트 그린',
      color: Color(0xFF86EFAC),
      family: 'green',
    ),
    HighlighterColorPreset(
      index: 3,
      name: '라벤더',
      color: Color(0xFFC4B5FD),
      family: 'purple',
    ),
    HighlighterColorPreset(
      index: 4,
      name: '버터 옐로우',
      color: Color(0xFFFDE68A),
      family: 'yellow',
    ),
    HighlighterColorPreset(
      index: 5,
      name: '로즈 핑크',
      color: Color(0xFFF9A8D4),
      family: 'pink',
    ),
    HighlighterColorPreset(
      index: 6,
      name: '아쿠아 틸',
      color: Color(0xFF99F6E4),
      family: 'teal',
    ),
    HighlighterColorPreset(
      index: 7,
      name: '소프트 코랄',
      color: Color(0xFFFCA5A5),
      family: 'coral',
    ),
    HighlighterColorPreset(
      index: 8,
      name: '라임 연두',
      color: Color(0xFFD9F99D),
      family: 'lime',
    ),
    HighlighterColorPreset(
      index: 9,
      name: '페리윙클',
      color: Color(0xFFA5B4FC),
      family: 'blue',
    ),
    HighlighterColorPreset(
      index: 10,
      name: '피치 크림',
      color: Color(0xFFFED7AA),
      family: 'orange',
    ),
    HighlighterColorPreset(
      index: 11,
      name: '세이지 민트',
      color: Color(0xFFA7F3D0),
      family: 'green',
    ),
    HighlighterColorPreset(
      index: 12,
      name: '베이비 라일락',
      color: Color(0xFFE9D5FF),
      family: 'purple',
    ),
    HighlighterColorPreset(
      index: 13,
      name: '체리 블라썸',
      color: Color(0xFFFBCFE8),
      family: 'pink',
    ),
    HighlighterColorPreset(
      index: 14,
      name: '샌드 베이지',
      color: Color(0xFFE7D5C0),
      family: 'beige',
    ),
    HighlighterColorPreset(
      index: 15,
      name: '쿨 그레이',
      color: Color(0xFFCBD5E1),
      family: 'gray',
    ),
  ];

  static int normalizeIndex(int index) {
    return ((index % presets.length) + presets.length) % presets.length;
  }

  static HighlighterColorPreset presetAt(int index) {
    return presets[normalizeIndex(index)];
  }

  static Color colorAt(int index) => presetAt(index).color;

  /// 기존 과목에서 미사용한 색 중 직전 과목과 다른 계열을 우선 자동 배정한다.
  static int nextAutoColorIndex(
    Iterable<int> existingColorIndices, {
    int? lastColorIndex,
  }) {
    final used = existingColorIndices.map(normalizeIndex).toSet();
    final lastFamily =
        lastColorIndex == null ? null : presetAt(lastColorIndex).family;

    for (final preset in presets) {
      if (!used.contains(preset.index) &&
          (lastFamily == null || preset.family != lastFamily)) {
        return preset.index;
      }
    }
    for (final preset in presets) {
      if (!used.contains(preset.index)) {
        return preset.index;
      }
    }
    for (final preset in presets) {
      if (lastFamily == null || preset.family != lastFamily) {
        return preset.index;
      }
    }
    return 0;
  }
}
