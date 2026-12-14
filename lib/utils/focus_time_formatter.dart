/// 순공 타이머 및 누적 시간 포맷 유틸리티.
String formatFocusHms(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final seconds = safe % 60;
  final hh = hours.toString().padLeft(2, '0');
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  return '$hh:$mm:$ss';
}

/// 완료 다이얼로그 및 로그 메모용 한국어 집중 시간 포맷 (예: 01분 25초).
String formatFocusKoreanDuration(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = safe ~/ 3600;
  final minutes = (safe % 3600) ~/ 60;
  final seconds = safe % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours > 0) {
    return '$hours시간 $mm분 $ss초';
  }
  return '$mm분 $ss초';
}

/// 일별 순공시간 저장용 날짜 키 (YYYY-MM-DD).
String focusDateKey([DateTime? now]) {
  final ref = now ?? DateTime.now();
  final y = ref.year.toString().padLeft(4, '0');
  final m = ref.month.toString().padLeft(2, '0');
  final d = ref.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// 화면 표시용 오늘 날짜 문자열 (YYYY.MM.DD).
String focusDisplayDate([DateTime? now]) {
  final ref = now ?? DateTime.now();
  final y = ref.year.toString().padLeft(4, '0');
  final m = ref.month.toString().padLeft(2, '0');
  final d = ref.day.toString().padLeft(2, '0');
  return '$y.$m.$d';
}

/// 요약 카드·목표 대비 표기를 위한 간결한 순공 시간 포맷 (예: 0분, 45초, 32분, 8시간 15분).
String formatFocusCompactDuration(int totalSeconds) {
  final safe = totalSeconds < 0 ? 0 : totalSeconds;
  if (safe == 0) return '0분';
  if (safe < 60) return '$safe초';
  if (safe < 3600) return '${safe ~/ 60}분';
  final hours = safe ~/ 3600;
  final mins = (safe % 3600) ~/ 60;
  return mins == 0 ? '$hours시간' : '$hours시간 $mins분';
}

/// 기준일(`anchorDate`) 포함 최근 `days`일간의 순공시간 합계(초)를 계산한다.
int computeRecentFocusSeconds(
  Map<String, int> dailyFocusSeconds, {
  required DateTime anchorDate,
  int days = 7,
}) {
  if (days <= 0) return 0;
  final anchor = DateTime(anchorDate.year, anchorDate.month, anchorDate.day);
  var sum = 0;
  for (var i = 0; i < days; i++) {
    final day = anchor.subtract(Duration(days: i));
    final sec = dailyFocusSeconds[focusDateKey(day)] ?? 0;
    if (sec > 0) sum += sec;
  }
  return sum;
}

/// 오늘(또는 오늘 미측정 시 어제)부터 거슬러 올라가며 연속 순공 일수를 계산한다.
int computeFocusStreakDays(
  Map<String, int> dailyFocusSeconds, {
  required DateTime today,
}) {
  final todayNorm = DateTime(today.year, today.month, today.day);
  final yesterdayNorm = todayNorm.subtract(const Duration(days: 1));
  DateTime cursor;
  if ((dailyFocusSeconds[focusDateKey(todayNorm)] ?? 0) > 0) {
    cursor = todayNorm;
  } else if ((dailyFocusSeconds[focusDateKey(yesterdayNorm)] ?? 0) > 0) {
    cursor = yesterdayNorm;
  } else {
    return 0;
  }

  var streak = 0;
  for (var i = 0; i < 3660; i++) {
    if ((dailyFocusSeconds[focusDateKey(cursor)] ?? 0) <= 0) {
      break;
    }
    streak += 1;
    cursor = cursor.subtract(const Duration(days: 1));
  }
  return streak;
}
