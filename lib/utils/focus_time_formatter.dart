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
