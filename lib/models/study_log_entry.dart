/// 날짜별로 기기에 누적되는 회독·공부 기록 모델.
class StudyLogEntry {
  const StudyLogEntry({
    required this.id,
    required this.sessionId,
    required this.sessionTitle,
    this.subjectId,
    required this.subjectName,
    required this.actionLabel,
    this.memo = '',
    this.studyMinutes,
    required this.recordedAt,
  });

  final String id;
  final String sessionId;
  final String sessionTitle;
  final String? subjectId;
  final String subjectName;
  final String actionLabel;
  final String memo;
  final int? studyMinutes;
  final DateTime recordedAt;

  String get dateKey {
    final y = recordedAt.year.toString().padLeft(4, '0');
    final m = recordedAt.month.toString().padLeft(2, '0');
    final d = recordedAt.day.toString().padLeft(2, '0');
    return '$y.$m.$d';
  }

  String get timeLabel {
    final hh = recordedAt.hour.toString().padLeft(2, '0');
    final mm = recordedAt.minute.toString().padLeft(2, '0');
    return '$hh:$mm';
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'sessionId': sessionId,
      'sessionTitle': sessionTitle,
      'subjectId': subjectId,
      'subjectName': subjectName,
      'actionLabel': actionLabel,
      'memo': memo,
      'studyMinutes': studyMinutes,
      'recordedAt': recordedAt.toIso8601String(),
    };
  }

  factory StudyLogEntry.fromJson(Map<String, dynamic> json) {
    final rawRecordedAt = json['recordedAt'];
    final parsedTime = rawRecordedAt is String
        ? DateTime.tryParse(rawRecordedAt)
        : null;
    final rawMinutes = (json['studyMinutes'] as num?)?.toInt();

    return StudyLogEntry(
      id: (json['id'] as String?) ?? '',
      sessionId: (json['sessionId'] as String?) ?? '',
      sessionTitle: (json['sessionTitle'] as String?) ?? '기본 시험',
      subjectId: json['subjectId'] as String?,
      subjectName: (json['subjectName'] as String?) ?? '자유 공부',
      actionLabel: (json['actionLabel'] as String?) ?? '공부 기록',
      memo: (json['memo'] as String?) ?? '',
      studyMinutes: (rawMinutes != null && rawMinutes > 0) ? rawMinutes : null,
      recordedAt: parsedTime ?? DateTime.now(),
    );
  }
}

/// 날짜별로 묶은 공부 기록 그룹.
class StudyLogDateGroup {
  const StudyLogDateGroup({
    required this.dateKey,
    required this.entries,
  });

  final String dateKey;
  final List<StudyLogEntry> entries;
}

/// 최신순으로 정렬한 뒤 날짜(`YYYY.MM.DD`)별로 묶는다.
List<StudyLogDateGroup> groupStudyLogsByDate(List<StudyLogEntry> logs) {
  final sorted = List<StudyLogEntry>.from(logs)
    ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));

  final grouped = <String, List<StudyLogEntry>>{};
  for (final entry in sorted) {
    grouped.putIfAbsent(entry.dateKey, () => <StudyLogEntry>[]).add(entry);
  }

  return grouped.entries
      .map(
        (pair) => StudyLogDateGroup(
          dateKey: pair.key,
          entries: pair.value,
        ),
      )
      .toList(growable: false);
}

/// 누적 공부 기록 통계 (총 기록 건수, 공부한 날 수, 연속 공부일, 총 학습 시간).
class StudyLogStats {
  const StudyLogStats({
    required this.totalLogCount,
    required this.totalStudyDays,
    required this.currentStreakDays,
    required this.totalStudyMinutes,
  });

  final int totalLogCount;
  final int totalStudyDays;
  final int currentStreakDays;
  final int totalStudyMinutes;

  factory StudyLogStats.fromLogs(
    List<StudyLogEntry> logs, {
    DateTime? now,
  }) {
    final studyDates = <DateTime>{};
    var totalMinutes = 0;

    for (final entry in logs) {
      studyDates.add(
        DateTime(
          entry.recordedAt.year,
          entry.recordedAt.month,
          entry.recordedAt.day,
        ),
      );
      final minutes = entry.studyMinutes;
      if (minutes != null && minutes > 0) {
        totalMinutes += minutes;
      }
    }

    final reference = now ?? DateTime.now();
    final today = DateTime(reference.year, reference.month, reference.day);
    final yesterday = DateTime(today.year, today.month, today.day - 1);

    DateTime? cursor;
    if (studyDates.contains(today)) {
      cursor = today;
    } else if (studyDates.contains(yesterday)) {
      cursor = yesterday;
    }

    var streak = 0;
    while (cursor != null && studyDates.contains(cursor)) {
      streak++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    return StudyLogStats(
      totalLogCount: logs.length,
      totalStudyDays: studyDates.length,
      currentStreakDays: streak,
      totalStudyMinutes: totalMinutes,
    );
  }
}
