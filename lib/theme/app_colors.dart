import 'package:material_ui/material_ui.dart';

/// 다크/라이트 공용 시맨틱 컬러 팔레트.
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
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

  /// 에브리타임(에타) 감성 고대비 OLED 다크 팔레트 (기본 테마).
  static const AppPalette dark = AppPalette(
    background: Color(0xFF000000),
    surface: Color(0xFF141518),
    surfaceElevated: Color(0xFF1D1F24),
    border: Color(0xFF24262D),
    primary: Color(0xFF3B82F6),
    primaryTint: Color(0x223B82F6),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFFFFFFF),
    textBody: Color(0xFFDCDFE6),
    textSecondary: Color(0xFF8E929B),
    textMuted: Color(0xFF5E626B),
  );

  /// 기존 DESIGN.md 기준 밝은 화이트 · 코발트 블루 팔레트.
  static const AppPalette light = AppPalette(
    background: Color(0xFFF2F4F7),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF3F5F8),
    border: Color(0xFFE6EAF0),
    primary: Color(0xFF2563EB),
    primaryTint: Color(0x142563EB),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF111827),
    textBody: Color(0xFF374151),
    textSecondary: Color(0xFF6B7280),
    textMuted: Color(0xFF9CA3AF),
  );

  static AppPalette of(BuildContext context) {
    return Theme.of(context).extension<AppPalette>() ?? dark;
  }

  @override
  AppPalette copyWith({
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
