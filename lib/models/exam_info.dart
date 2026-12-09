/// 시험 이름 및 시험 날짜(D-Day) 데이터 모델.
class ExamInfo {
  ExamInfo({
    this.title = '',
    DateTime? examDate,
  }) : examDate = examDate == null
            ? null
            : DateTime(examDate.year, examDate.month, examDate.day);

  final String title;
  final DateTime? examDate;

  bool get isConfigured => title.trim().isNotEmpty || examDate != null;

  /// 오늘(로컬 자정 기준)부터 시험일까지 남은 일수를 반환한다.
  int? daysRemaining([DateTime? now]) {
    final target = examDate;
    if (target == null) return null;
    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    return target.difference(today).inDays;
  }

  /// D-Day 표기 문자열을 반환한다 (예: D-14, D-Day, D+1).
  String dDayLabel([DateTime? now]) {
    final diff = daysRemaining(now);
    if (diff == null || diff == 0) return 'D-Day';
    if (diff > 0) return 'D-$diff';
    return 'D+${diff.abs()}';
  }

  /// 시험일을 YYYY.MM.DD 형식으로 반환한다.
  String get formattedDate {
    final target = examDate;
    if (target == null) return '';
    final year = target.year.toString().padLeft(4, '0');
    final month = target.month.toString().padLeft(2, '0');
    final day = target.day.toString().padLeft(2, '0');
    return '$year.$month.$day';
  }

  ExamInfo copyWith({
    String? title,
    DateTime? examDate,
    bool clearDate = false,
  }) {
    return ExamInfo(
      title: title ?? this.title,
      examDate: clearDate ? null : (examDate ?? this.examDate),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'title': title,
      'examDate': examDate?.toIso8601String(),
    };
  }

  factory ExamInfo.fromJson(Map<String, dynamic> json) {
    final rawDate = json['examDate'];
    DateTime? parsedDate;
    if (rawDate is String && rawDate.isNotEmpty) {
      parsedDate = DateTime.tryParse(rawDate);
    }
    return ExamInfo(
      title: (json['title'] as String?) ?? '',
      examDate: parsedDate,
    );
  }
}
