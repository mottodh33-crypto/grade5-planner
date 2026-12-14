import 'package:material_ui/material_ui.dart';

import '../models/daily_planner_page.dart';
import '../models/study_log_entry.dart';

/// 윤년 여부를 반환한다.
bool isLeapYear(int year) {
  if (year % 400 == 0) return true;
  if (year % 100 == 0) return false;
  return year % 4 == 0;
}

/// 해당 연도의 총 일수(평년 365일, 윤년 366일)를 반환한다.
int daysInYear(int year) => isLeapYear(year) ? 366 : 365;

/// 해당 날짜가 연중 몇 번째 날인지(1~366, DST 안전) 계산한다.
int dayOfYear(DateTime date) {
  final targetUtc = DateTime.utc(date.year, date.month, date.day);
  final startUtc = DateTime.utc(date.year, 1, 1);
  return targetUtc.difference(startUtc).inDays + 1;
}

/// 연도와 1-based 연중 일차(1~365/366)를 실제 날짜로 변환한다.
DateTime dateFromDayOfYear(int year, int dayOfYear1Based) {
  final maxDays = daysInYear(year);
  final clamped = dayOfYear1Based.clamp(1, maxDays);
  return DateTime(year, 1, clamped);
}

/// 1년(365/366일)의 모든 날짜에 절대 겹치지 않는 360° RGB 스펙트럼 색상을 배정한다.
///
/// RGB 둘레(6개 구간 * 204단계 = 1224단계)를 총 일수(365 또는 366)에 균등 정수 매핑하므로
/// 인접 날짜 간 최소 간격(1224 ~/ 366 = 3)이 보장되어 같은 해 안에서 중복 색상이 발생하지 않는다.
Color uniqueRgbColorForDayOfYear(
  int dayOfYear1Based, {
  required int totalDays,
}) {
  const low = 44;
  const high = 248;
  const span = high - low; // 204
  const perimeter = span * 6; // 1224

  final safeTotal = totalDays < 1 ? 365 : totalDays;
  final dayIndex = (dayOfYear1Based - 1).clamp(0, safeTotal - 1);
  final pos = (dayIndex * perimeter) ~/ safeTotal;
  final edge = pos ~/ span;
  final offset = pos % span;

  final int r;
  final int g;
  final int b;

  switch (edge) {
    case 0:
      r = high;
      g = low + offset;
      b = low;
    case 1:
      r = high - offset;
      g = high;
      b = low;
    case 2:
      r = low;
      g = high;
      b = low + offset;
    case 3:
      r = low;
      g = high - offset;
      b = high;
    case 4:
      r = low + offset;
      g = low;
      b = high;
    default:
      r = high;
      g = low;
      b = high - offset;
  }

  return Color.fromARGB(255, r, g, b);
}

String formatHexRgb(Color color) {
  final r = (color.r * 255).round().toRadixString(16).padLeft(2, '0');
  final g = (color.g * 255).round().toRadixString(16).padLeft(2, '0');
  final b = (color.b * 255).round().toRadixString(16).padLeft(2, '0');
  return '#$r$g$b'.toUpperCase();
}

String formatRgbChannels(Color color) {
  final r = (color.r * 255).round();
  final g = (color.g * 255).round();
  final b = (color.b * 255).round();
  return 'RGB($r, $g, $b)';
}

DateTime? _parseDateKey(String key) {
  final parts = key.split('-');
  if (parts.length != 3) return null;
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return null;
  if (month < 1 || month > 12 || day < 1 || day > 31) return null;
  final parsed = DateTime(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    return null;
  }
  return parsed;
}

/// 일간 플래너 기록 · 순공 타이머 · 공부 로그 중 하나라도 기록된 날을 연중 일차(1~366) 집합으로 모은다.
Set<int> collectRecordedDaysForYear({
  required int year,
  required Map<String, DailyPlannerPage> dailyPages,
  required Map<String, int> dailyFocusSeconds,
  required List<StudyLogEntry> studyLogs,
}) {
  final days = <int>{};

  dailyPages.forEach((key, page) {
    if (!page.isEmpty) {
      final parsed = _parseDateKey(key);
      if (parsed != null && parsed.year == year) {
        days.add(dayOfYear(parsed));
      }
    }
  });

  dailyFocusSeconds.forEach((key, seconds) {
    if (seconds > 0) {
      final parsed = _parseDateKey(key);
      if (parsed != null && parsed.year == year) {
        days.add(dayOfYear(parsed));
      }
    }
  });

  for (final entry in studyLogs) {
    if (entry.recordedAt.year == year) {
      days.add(dayOfYear(entry.recordedAt));
    }
  }

  return Set<int>.unmodifiable(days);
}

/// 해당 연도와 월(1~12)의 총 일수(28~31일)를 반환한다.
int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// 월별 공부 일수 집계 모델.
class MonthlyStudyCount {
  const MonthlyStudyCount({
    required this.month,
    required this.recordedDays,
    required this.totalDays,
  });

  final int month;
  final int recordedDays;
  final int totalDays;

  double get ratio => totalDays == 0 ? 0 : recordedDays / totalDays;

  int get percent => (ratio * 100).round();
}

/// 1월~12월 각각의 기록 일수 및 해당 월 총 일수를 계산한다.
List<MonthlyStudyCount> computeMonthlyStudyCounts({
  required int year,
  required Set<int> recordedDays,
}) {
  final maxDays = daysInYear(year);
  final countsByMonth = List<int>.filled(12, 0);
  for (final day in recordedDays) {
    if (day < 1 || day > maxDays) continue;
    final date = dateFromDayOfYear(year, day);
    countsByMonth[date.month - 1] += 1;
  }
  return List<MonthlyStudyCount>.generate(
    12,
    (index) {
      final month = index + 1;
      return MonthlyStudyCount(
        month: month,
        recordedDays: countsByMonth[index],
        totalDays: daysInMonth(year, month),
      );
    },
    growable: false,
  );
}

/// 한 해 중 공부를 가장 열심히 한 달(기록 일수 최다, 동률 시 달성 비율·최근 월 우선)을 찾는다.
MonthlyStudyCount? findMostDiligentMonth(List<MonthlyStudyCount> counts) {
  MonthlyStudyCount? best;
  for (final item in counts) {
    if (item.recordedDays <= 0) continue;
    if (best == null) {
      best = item;
      continue;
    }
    if (item.recordedDays > best.recordedDays) {
      best = item;
    } else if (item.recordedDays == best.recordedDays) {
      if (item.ratio > best.ratio) {
        best = item;
      } else if (item.ratio == best.ratio && item.month > best.month) {
        best = item;
      }
    }
  }
  return best;
}

/// 해당 연도에서 가장 긴 연속 공부일 수(스트릭)를 계산한다.
int computeLongestStreakForYear(
  Set<int> recordedDays, {
  required int totalDays,
}) {
  var longest = 0;
  var current = 0;
  for (var day = 1; day <= totalDays; day++) {
    if (recordedDays.contains(day)) {
      current += 1;
      if (current > longest) {
        longest = current;
      }
    } else {
      current = 0;
    }
  }
  return longest;
}

/// 해당 연도 전체 누적 순공 시간(초)을 계산한다.
int computeYearlyFocusSeconds({
  required int year,
  required Map<String, int> dailyFocusSeconds,
}) {
  var total = 0;
  dailyFocusSeconds.forEach((key, seconds) {
    if (seconds <= 0) return;
    final parsed = _parseDateKey(key);
    if (parsed != null && parsed.year == year) {
      total += seconds;
    }
  });
  return total;
}
