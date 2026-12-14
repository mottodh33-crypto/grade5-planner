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

  /// 열품타(YPT) 감성 고대비 다크 팔레트 (기본 테마).
  static const AppPalette dark = AppPalette(
    background: Color(0xFF090A0D),
    surface: Color(0xFF14161B),
    surfaceElevated: Color(0xFF1D2028),
    border: Color(0xFF232732),
    primary: Color(0xFF3B82F6),
    primaryTint: Color(0x243B82F6),
    onPrimary: Color(0xFFFFFFFF),
    textPrimary: Color(0xFFF8FAFC),
    textBody: Color(0xFFD6DBE4),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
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

/// 과목 타이머 아이콘·통계 막대 구분용 6종 포인트 컬러.
abstract final class AppSubjectColors {
  static const List<Color> palette = <Color>[
    Color(0xFF3B82F6),
    Color(0xFFE06C75),
    Color(0xFF9B7EDE),
    Color(0xFF34B3A0),
    Color(0xFFE5A145),
    Color(0xFF47B5E8),
  ];

  static Color at(int index) {
    final normalized = ((index % palette.length) + palette.length) % palette.length;
    return palette[normalized];
  }
}
