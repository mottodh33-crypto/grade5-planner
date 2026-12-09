/// 시험 회독 플래너 및 5등급제 내신 계산기 공용 과목 모델.
class StudySubject {
  const StudySubject({
    required this.id,
    required this.name,
    required this.credits,
    required this.targetGrade,
    this.scopeMemo = '',
    this.round1Done = false,
    this.round2Done = false,
    this.round3Done = false,
    this.wrongNoteDone = false,
    this.rawScore,
    this.subjectAverage,
    this.totalStudents,
    this.myRank,
    this.focusSeconds = 0,
    this.colorIndex = 0,
  });

  static const int totalSteps = 4;

  final String id;
  final String name;
  final int credits;
  final int targetGrade;
  final String scopeMemo;
  final bool round1Done;
  final bool round2Done;
  final bool round3Done;
  final bool wrongNoteDone;

  // 2번 탭: 5등급제 내신 계산기 입력 필드
  final double? rawScore;
  final double? subjectAverage;
  final int? totalStudents;
  final int? myRank;

  // 과목별 누적 순공시간(초) 및 열품타 스타일 포인트 컬러 인덱스
  final int focusSeconds;
  final int colorIndex;

  int get completedCount {
    var count = 0;
    if (round1Done) count++;
    if (round2Done) count++;
    if (round3Done) count++;
    if (wrongNoteDone) count++;
    return count;
  }

  double get progress => completedCount / totalSteps;

  int get progressPercent => (progress * 100).round();

  /// 수강자 수 및 내 석차 입력 예외 메시지 (오류 없으면 null).
  String? get rankValidationError {
    if (totalStudents == null && myRank == null) return null;
    if (totalStudents != null && totalStudents! <= 0) {
      return '수강자 수는 1명 이상 입력해 주세요';
    }
    if (myRank != null && myRank! <= 0) {
      return '내 석차는 1등 이상 입력해 주세요';
    }
    if (totalStudents != null && myRank != null && myRank! > totalStudents!) {
      return '내 석차는 수강자 수($totalStudents명) 이하로 입력해 주세요';
    }
    return null;
  }

  /// 원점수 및 과목 평균 범위 예외 메시지 (오류 없으면 null).
  String? get scoreValidationError {
    if (rawScore != null && (rawScore! < 0 || rawScore! > 100)) {
      return '원점수는 0~100 사이로 입력해 주세요';
    }
    if (subjectAverage != null &&
        (subjectAverage! < 0 || subjectAverage! > 100)) {
      return '과목 평균은 0~100 사이로 입력해 주세요';
    }
    return null;
  }

  /// 등급 및 백분율 산출 가능 여부.
  bool get canCalculateGrade =>
      totalStudents != null &&
      totalStudents! >= 1 &&
      myRank != null &&
      myRank! >= 1 &&
      myRank! <= totalStudents!;

  /// 상위 백분율 (예: 10 / 200 -> 5.0%).
  double? get topPercentile =>
      canCalculateGrade ? (myRank! / totalStudents!) * 100.0 : null;

  /// 2022 개정 교육과정 5등급제 기준 예상 등급 (10 / 34 / 66 / 90 / 100% 이하).
  int? get estimatedGrade {
    if (!canCalculateGrade) return null;
    final total = totalStudents!;
    final rank = myRank!;
    if (rank * 100 <= total * 10) return 1;
    if (rank * 100 <= total * 34) return 2;
    if (rank * 100 <= total * 66) return 3;
    if (rank * 100 <= total * 90) return 4;
    return 5;
  }

  /// 산출된 예상 등급이 목표 등급 이상인지 여부.
  bool get isTargetAchieved =>
      estimatedGrade != null && estimatedGrade! <= targetGrade;

  /// 과목 평균 대비 원점수 차이.
  double? get scoreDiffFromAverage =>
      (rawScore != null &&
              subjectAverage != null &&
              scoreValidationError == null)
          ? rawScore! - subjectAverage!
          : null;

  /// 1번 탭 정보 변경 시 2번 탭 성적 입력값을 그대로 유지한다.
  StudySubject copyWith({
    String? id,
    String? name,
    int? credits,
    int? targetGrade,
    String? scopeMemo,
    bool? round1Done,
    bool? round2Done,
    bool? round3Done,
    bool? wrongNoteDone,
    double? rawScore,
    double? subjectAverage,
    int? totalStudents,
    int? myRank,
    int? focusSeconds,
    int? colorIndex,
  }) {
    final nextFocus = focusSeconds ?? this.focusSeconds;
    return StudySubject(
      id: id ?? this.id,
      name: name ?? this.name,
      credits: (credits ?? this.credits).clamp(1, 10),
      targetGrade: (targetGrade ?? this.targetGrade).clamp(1, 5),
      scopeMemo: scopeMemo ?? this.scopeMemo,
      round1Done: round1Done ?? this.round1Done,
      round2Done: round2Done ?? this.round2Done,
      round3Done: round3Done ?? this.round3Done,
      wrongNoteDone: wrongNoteDone ?? this.wrongNoteDone,
      rawScore: rawScore ?? this.rawScore,
      subjectAverage: subjectAverage ?? this.subjectAverage,
      totalStudents: totalStudents ?? this.totalStudents,
      myRank: myRank ?? this.myRank,
      focusSeconds: nextFocus < 0 ? 0 : nextFocus,
      colorIndex: colorIndex ?? this.colorIndex,
    );
  }

  /// 2번 탭에서 사용자가 필드를 비울 때 null 값까지 정확히 반영한다.
  StudySubject withScoreInputs({
    double? rawScore,
    double? subjectAverage,
    int? totalStudents,
    int? myRank,
  }) {
    return StudySubject(
      id: id,
      name: name,
      credits: credits,
      targetGrade: targetGrade,
      scopeMemo: scopeMemo,
      round1Done: round1Done,
      round2Done: round2Done,
      round3Done: round3Done,
      wrongNoteDone: wrongNoteDone,
      rawScore: rawScore,
      subjectAverage: subjectAverage,
      totalStudents: totalStudents,
      myRank: myRank,
      focusSeconds: focusSeconds,
      colorIndex: colorIndex,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'credits': credits,
      'targetGrade': targetGrade,
      'scopeMemo': scopeMemo,
      'round1Done': round1Done,
      'round2Done': round2Done,
      'round3Done': round3Done,
      'wrongNoteDone': wrongNoteDone,
      'rawScore': rawScore,
      'subjectAverage': subjectAverage,
      'totalStudents': totalStudents,
      'myRank': myRank,
      'focusSeconds': focusSeconds,
      'colorIndex': colorIndex,
    };
  }

  factory StudySubject.fromJson(Map<String, dynamic> json) {
    final rawCredits = (json['credits'] as num?)?.toInt() ?? 4;
    final rawGrade = (json['targetGrade'] as num?)?.toInt() ?? 1;
    final rawFocus = (json['focusSeconds'] as num?)?.toInt() ?? 0;
    final rawColorIndex = (json['colorIndex'] as num?)?.toInt() ?? 0;
    return StudySubject(
      id: (json['id'] as String?) ?? '',
      name: (json['name'] as String?) ?? '',
      credits: rawCredits.clamp(1, 10),
      targetGrade: rawGrade.clamp(1, 5),
      scopeMemo: (json['scopeMemo'] as String?) ?? '',
      round1Done: (json['round1Done'] as bool?) ?? false,
      round2Done: (json['round2Done'] as bool?) ?? false,
      round3Done: (json['round3Done'] as bool?) ?? false,
      wrongNoteDone: (json['wrongNoteDone'] as bool?) ?? false,
      rawScore: (json['rawScore'] as num?)?.toDouble(),
      subjectAverage: (json['subjectAverage'] as num?)?.toDouble(),
      totalStudents: (json['totalStudents'] as num?)?.toInt(),
      myRank: (json['myRank'] as num?)?.toInt(),
      focusSeconds: rawFocus < 0 ? 0 : rawFocus,
      colorIndex: rawColorIndex,
    );
  }
}
