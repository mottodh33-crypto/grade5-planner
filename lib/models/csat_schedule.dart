/// 시험(수능 및 25종 주요 시험) 교시·과목별 타이머 정보.
class CsatPeriod {
  const CsatPeriod({
    required this.id,
    required this.periodLabel,
    required this.subjectName,
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.durationMinutes,
    required this.warningBeforeMinutes,
    required this.detailNote,
    this.isCustom = false,
  });

  final String id;
  final String periodLabel;
  final String subjectName;
  final int startHour;
  final int startMinute;
  final int endHour;
  final int endMinute;
  final int durationMinutes;
  final int warningBeforeMinutes;
  final String detailNote;
  final bool isCustom;

  static String _hhmm(int hour, int minute) {
    final h = hour.toString().padLeft(2, '0');
    final m = minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get startTimeLabel => _hhmm(startHour, startMinute);

  String get timeRangeLabel =>
      '${_hhmm(startHour, startMinute)} ~ ${_hhmm(endHour, endMinute)}';

  /// 선택된 시험 시간(또는 공식 시간)을 기준으로 실제 시험장 시계 시각(HH:MM:SS)을 반환한다.
  String virtualClockLabel(Duration elapsed, {int? effectiveMinutes}) {
    final limitMinutes =
        (effectiveMinutes != null && effectiveMinutes > 0)
            ? effectiveMinutes
            : durationMinutes;
    final limitSeconds = limitMinutes * 60;
    final rawSeconds = elapsed.isNegative ? 0 : elapsed.inSeconds;
    final clampedSeconds =
        rawSeconds > limitSeconds ? limitSeconds : rawSeconds;

    final startTotalSeconds = (startHour * 3600) + (startMinute * 60);
    final currentTotalSeconds = startTotalSeconds + clampedSeconds;
    final hh = ((currentTotalSeconds ~/ 3600) % 24).toString().padLeft(2, '0');
    final mm = ((currentTotalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final ss = (currentTotalSeconds % 60).toString().padLeft(2, '0');
    return '$hh:$mm:$ss';
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'periodLabel': periodLabel,
      'subjectName': subjectName,
      'startHour': startHour,
      'startMinute': startMinute,
      'endHour': endHour,
      'endMinute': endMinute,
      'durationMinutes': durationMinutes,
      'warningBeforeMinutes': warningBeforeMinutes,
      'detailNote': detailNote,
      'isCustom': isCustom,
    };
  }

  factory CsatPeriod.fromJson(Map<String, dynamic> json) {
    final rawDuration = (json['durationMinutes'] as num?)?.toInt() ?? 60;
    final rawWarn = (json['warningBeforeMinutes'] as num?)?.toInt() ?? 5;
    final rawStartHour = (json['startHour'] as num?)?.toInt() ?? 9;
    final rawStartMin = (json['startMinute'] as num?)?.toInt() ?? 0;
    final rawEndHour = (json['endHour'] as num?)?.toInt() ?? 10;
    final rawEndMin = (json['endMinute'] as num?)?.toInt() ?? 0;

    return CsatPeriod(
      id: (json['id'] as String?) ?? '',
      periodLabel: (json['periodLabel'] as String?) ?? '직접 추가',
      subjectName: (json['subjectName'] as String?) ?? '',
      startHour: rawStartHour.clamp(0, 23),
      startMinute: rawStartMin.clamp(0, 59),
      endHour: rawEndHour.clamp(0, 23),
      endMinute: rawEndMin.clamp(0, 59),
      durationMinutes: rawDuration.clamp(1, 300),
      warningBeforeMinutes: rawWarn.clamp(0, 30),
      detailNote: (json['detailNote'] as String?) ?? '',
      isCustom: (json['isCustom'] as bool?) ?? true,
    );
  }
}

/// 공식 수능 시간표 (1교시 국어 ~ 5교시 제2외국어/한문).
const List<CsatPeriod> officialCsatPeriods = <CsatPeriod>[
  CsatPeriod(
    id: 'korean',
    periodLabel: '1교시',
    subjectName: '국어',
    startHour: 8,
    startMinute: 40,
    endHour: 10,
    endMinute: 0,
    durationMinutes: 80,
    warningBeforeMinutes: 10,
    detailNote: '45문항 · 종료 10분 전 예비령',
  ),
  CsatPeriod(
    id: 'math',
    periodLabel: '2교시',
    subjectName: '수학',
    startHour: 10,
    startMinute: 30,
    endHour: 12,
    endMinute: 10,
    durationMinutes: 100,
    warningBeforeMinutes: 10,
    detailNote: '30문항 · 종료 10분 전 예비령',
  ),
  CsatPeriod(
    id: 'english',
    periodLabel: '3교시',
    subjectName: '영어',
    startHour: 13,
    startMinute: 10,
    endHour: 14,
    endMinute: 20,
    durationMinutes: 70,
    warningBeforeMinutes: 10,
    detailNote: '45문항 (듣기 약 25분) · 종료 10분 전 예비령',
  ),
  CsatPeriod(
    id: 'history',
    periodLabel: '4교시',
    subjectName: '한국사',
    startHour: 14,
    startMinute: 50,
    endHour: 15,
    endMinute: 20,
    durationMinutes: 30,
    warningBeforeMinutes: 5,
    detailNote: '20문항 · 종료 5분 전 예비령',
  ),
  CsatPeriod(
    id: 'inquiry_1',
    periodLabel: '4교시',
    subjectName: '탐구 1선택',
    startHour: 15,
    startMinute: 35,
    endHour: 16,
    endMinute: 5,
    durationMinutes: 30,
    warningBeforeMinutes: 5,
    detailNote: '20문항 · 종료 5분 전 예비령',
  ),
  CsatPeriod(
    id: 'inquiry_2',
    periodLabel: '4교시',
    subjectName: '탐구 2선택',
    startHour: 16,
    startMinute: 7,
    endHour: 16,
    endMinute: 37,
    durationMinutes: 30,
    warningBeforeMinutes: 5,
    detailNote: '20문항 · 종료 5분 전 예비령',
  ),
  CsatPeriod(
    id: 'second_lang',
    periodLabel: '5교시',
    subjectName: '제2외국어 / 한문',
    startHour: 17,
    startMinute: 5,
    endHour: 17,
    endMinute: 45,
    durationMinutes: 40,
    warningBeforeMinutes: 5,
    detailNote: '30문항 · 종료 5분 전 예비령',
  ),
];

/// 시험 카테고리 그룹.
enum ExamCategoryGroup {
  entrance('입시 · 대학(원)'),
  civilAndTeacher('공무원 · 임용'),
  professional('전문직'),
  stateAndCert('고시 · 어학 · 자격증');

  const ExamCategoryGroup(this.label);

  final String label;
}

/// 시험 유형별 공식 시간표 프리셋.
class ExamPreset {
  const ExamPreset({
    required this.id,
    required this.name,
    required this.fullTitle,
    required this.category,
    required this.periods,
    this.lunchBreakAfterPeriodId,
    this.lunchBreakLabel,
  });

  final String id;
  final String name;
  final String fullTitle;
  final ExamCategoryGroup category;
  final List<CsatPeriod> periods;
  final String? lunchBreakAfterPeriodId;
  final String? lunchBreakLabel;
}

/// 26종 주요 시험 공식 시간표 카탈로그.
const List<ExamPreset> allExamPresets = <ExamPreset>[
  // 1. 입시 · 대학(원)
  ExamPreset(
    id: 'csat',
    name: '수능',
    fullTitle: '대학수학능력시험',
    category: ExamCategoryGroup.entrance,
    periods: officialCsatPeriods,
    lunchBreakAfterPeriodId: 'math',
    lunchBreakLabel: '점심시간 · 12:10 ~ 13:00 (50분)',
  ),
  ExamPreset(
    id: 'nursing',
    name: '간호',
    fullTitle: '간호사 국가시험',
    category: ExamCategoryGroup.entrance,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'nursing_p1',
        periodLabel: '1교시',
        subjectName: '성인 · 모성간호학',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 25,
        durationMinutes: 85,
        warningBeforeMinutes: 10,
        detailNote: '105문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'nursing_p2',
        periodLabel: '2교시',
        subjectName: '아동 · 지역사회 · 정신간호학',
        startHour: 10,
        startMinute: 55,
        endHour: 12,
        endMinute: 20,
        durationMinutes: 85,
        warningBeforeMinutes: 10,
        detailNote: '105문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'nursing_p3',
        periodLabel: '3교시',
        subjectName: '간호관리 · 기본간호 · 법규',
        startHour: 13,
        startMinute: 30,
        endHour: 14,
        endMinute: 40,
        durationMinutes: 70,
        warningBeforeMinutes: 5,
        detailNote: '85문항 · 종료 5분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'nursing_p2',
    lunchBreakLabel: '점심시간 · 12:20 ~ 13:30 (70분)',
  ),
  ExamPreset(
    id: 'law_school',
    name: '로스쿨',
    fullTitle: '변호사시험 · 로스쿨 모의',
    category: ExamCategoryGroup.entrance,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'law_public_mc',
        periodLabel: '선택형',
        subjectName: '공법 선택형',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 10,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'law_crim_mc',
        periodLabel: '선택형',
        subjectName: '형사법 선택형',
        startHour: 10,
        startMinute: 40,
        endHour: 12,
        endMinute: 25,
        durationMinutes: 105,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'law_civil_case',
        periodLabel: '사례형',
        subjectName: '민사법 사례형 (1문)',
        startHour: 14,
        startMinute: 0,
        endHour: 16,
        endMinute: 0,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '사례형 논술 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'law_record',
        periodLabel: '기록형',
        subjectName: '공법 · 형사 · 민사 기록형',
        startHour: 16,
        startMinute: 30,
        endHour: 18,
        endMinute: 30,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '기록형 실전 · 종료 10분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'law_crim_mc',
    lunchBreakLabel: '점심시간 · 12:25 ~ 14:00',
  ),
  ExamPreset(
    id: 'leet',
    name: 'LEET',
    fullTitle: '법학적성시험 (LEET)',
    category: ExamCategoryGroup.entrance,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'leet_verbal',
        periodLabel: '1교시',
        subjectName: '언어이해',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 10,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '30문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'leet_reasoning',
        periodLabel: '2교시',
        subjectName: '추리논증',
        startHour: 10,
        startMinute: 45,
        endHour: 12,
        endMinute: 50,
        durationMinutes: 125,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'leet_essay',
        periodLabel: '3교시',
        subjectName: '논술',
        startHour: 14,
        startMinute: 0,
        endHour: 15,
        endMinute: 50,
        durationMinutes: 110,
        warningBeforeMinutes: 10,
        detailNote: '2문항 · 종료 10분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'leet_reasoning',
    lunchBreakLabel: '점심시간 · 12:50 ~ 14:00 (70분)',
  ),
  ExamPreset(
    id: 'transfer',
    name: '편입',
    fullTitle: '대학 편입학 시험',
    category: ExamCategoryGroup.entrance,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'transfer_eng_60',
        periodLabel: '1교시',
        subjectName: '편입영어 (인문)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '40~50문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'transfer_math_70',
        periodLabel: '자연계',
        subjectName: '편입수학 (단독)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 10,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '25~30문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'transfer_em_60',
        periodLabel: '통합형',
        subjectName: '영어 · 수학 통합 (파트별)',
        startHour: 14,
        startMinute: 0,
        endHour: 15,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 5,
        detailNote: '하프 · 대학별 집중 연습',
      ),
    ],
  ),

  // 2. 공무원 · 임용
  ExamPreset(
    id: 'police',
    name: '경찰',
    fullTitle: '경찰공무원 공채 필기',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'police_all',
        periodLabel: '통합 1교시',
        subjectName: '전체 3과목 (100분 실전)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 40,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '헌법(20) · 형사법(40) · 경찰학(40)',
      ),
      CsatPeriod(
        id: 'police_const',
        periodLabel: '과목별',
        subjectName: '헌법 (20문항)',
        startHour: 10,
        startMinute: 0,
        endHour: 10,
        endMinute: 20,
        durationMinutes: 20,
        warningBeforeMinutes: 5,
        detailNote: '20문항 기준 권장 시간',
      ),
      CsatPeriod(
        id: 'police_crim',
        periodLabel: '과목별',
        subjectName: '형사법 (40문항)',
        startHour: 10,
        startMinute: 20,
        endHour: 11,
        endMinute: 0,
        durationMinutes: 40,
        warningBeforeMinutes: 5,
        detailNote: '40문항 기준 권장 시간',
      ),
      CsatPeriod(
        id: 'police_sci',
        periodLabel: '과목별',
        subjectName: '경찰학 (40문항)',
        startHour: 11,
        startMinute: 0,
        endHour: 11,
        endMinute: 40,
        durationMinutes: 40,
        warningBeforeMinutes: 5,
        detailNote: '40문항 기준 권장 시간',
      ),
    ],
  ),
  ExamPreset(
    id: 'firefighter',
    name: '소방',
    fullTitle: '소방공무원 공채 필기',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'fire_all',
        periodLabel: '통합 1교시',
        subjectName: '소방학 · 관계법규 · 행정법',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 15,
        durationMinutes: 75,
        warningBeforeMinutes: 10,
        detailNote: '총 75문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'fire_sub',
        periodLabel: '과목별',
        subjectName: '단과목 모의 (25문항)',
        startHour: 10,
        startMinute: 0,
        endHour: 10,
        endMinute: 25,
        durationMinutes: 25,
        warningBeforeMinutes: 5,
        detailNote: '1과목 25문항 실전 연습',
      ),
    ],
  ),
  ExamPreset(
    id: 'civil_service',
    name: '공무원',
    fullTitle: '9급 · 7급 공무원 공채',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'civil_9',
        periodLabel: '9급 공채',
        subjectName: '전 과목 통합 (100문항)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 40,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '5과목 100분 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'civil_7_psat',
        periodLabel: '7급 1차',
        subjectName: 'PSAT 영역별 (60분)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '언어논리 · 자료해석 · 상황판단 각 25문항',
      ),
      CsatPeriod(
        id: 'civil_7_major',
        periodLabel: '7급 2차',
        subjectName: '전공 4과목 통합 (100분)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 40,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '4과목 100문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'civil_single',
        periodLabel: '과목별',
        subjectName: '단과목 20문항 (20분)',
        startHour: 10,
        startMinute: 0,
        endHour: 10,
        endMinute: 20,
        durationMinutes: 20,
        warningBeforeMinutes: 5,
        detailNote: '국어·영어·한국사·전공 1과목 속도 훈련',
      ),
    ],
  ),
  ExamPreset(
    id: 'teacher_early',
    name: '임용 유아',
    fullTitle: '유치원 교원임용시험',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'early_p1',
        periodLabel: '1교시',
        subjectName: '교직논술',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '논술 1문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'early_p2',
        periodLabel: '2교시',
        subjectName: '교육과정 A',
        startHour: 10,
        startMinute: 40,
        endHour: 11,
        endMinute: 50,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '기입형·서술형 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'early_p3',
        periodLabel: '3교시',
        subjectName: '교육과정 B',
        startHour: 12,
        startMinute: 30,
        endHour: 13,
        endMinute: 40,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '기입형·서술형 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'teacher_elem',
    name: '임용 초등',
    fullTitle: '초등 교원임용시험',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'elem_p1',
        periodLabel: '1교시',
        subjectName: '교직논술',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '논술 1문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'elem_p2',
        periodLabel: '2교시',
        subjectName: '교육과정 A',
        startHour: 10,
        startMinute: 40,
        endHour: 11,
        endMinute: 50,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '초등 기본이수과목 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'elem_p3',
        periodLabel: '3교시',
        subjectName: '교육과정 B',
        startHour: 12,
        startMinute: 30,
        endHour: 13,
        endMinute: 40,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '초등 기본이수과목 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'teacher_sec',
    name: '임용 중등',
    fullTitle: '중등 교원임용시험',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'sec_p1',
        periodLabel: '1교시',
        subjectName: '교육학 (논술)',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '논술형 1문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'sec_p2',
        periodLabel: '2교시',
        subjectName: '전공 A',
        startHour: 10,
        startMinute: 40,
        endHour: 12,
        endMinute: 10,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '기입형·서술형 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'sec_p3',
        periodLabel: '3교시',
        subjectName: '전공 B',
        startHour: 12,
        startMinute: 50,
        endHour: 14,
        endMinute: 20,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '기입형·서술형 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'teacher_special',
    name: '임용 특수',
    fullTitle: '특수 교원임용시험',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'spec_p1',
        periodLabel: '1교시',
        subjectName: '교직논술 / 교육학',
        startHour: 9,
        startMinute: 0,
        endHour: 10,
        endMinute: 0,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '유·초등 논술 / 중등 교육학',
      ),
      CsatPeriod(
        id: 'spec_p2',
        periodLabel: '2교시',
        subjectName: '특수교육학 A (교육과정 A)',
        startHour: 10,
        startMinute: 40,
        endHour: 12,
        endMinute: 10,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '유·초등 70분 시 시간 조정 활용',
      ),
      CsatPeriod(
        id: 'spec_p3',
        periodLabel: '3교시',
        subjectName: '특수교육학 B (교육과정 B)',
        startHour: 12,
        startMinute: 50,
        endHour: 14,
        endMinute: 20,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '기입형·서술형 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'military_civil',
    name: '군무원',
    fullTitle: '군무원 공채 필기',
    category: ExamCategoryGroup.civilAndTeacher,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'mil_9',
        periodLabel: '9급 공채',
        subjectName: '전 과목 통합 (3과목 75문항)',
        startHour: 14,
        startMinute: 0,
        endHour: 15,
        endMinute: 15,
        durationMinutes: 75,
        warningBeforeMinutes: 10,
        detailNote: '국어 + 전공 2과목 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'mil_7',
        periodLabel: '7급 공채',
        subjectName: '전 과목 통합 (4과목 100문항)',
        startHour: 14,
        startMinute: 0,
        endHour: 15,
        endMinute: 40,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '국어 + 전공 3과목 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'mil_single',
        periodLabel: '과목별',
        subjectName: '단과목 25문항 (25분)',
        startHour: 14,
        startMinute: 0,
        endHour: 14,
        endMinute: 25,
        durationMinutes: 25,
        warningBeforeMinutes: 5,
        detailNote: '1과목 25문항 실전 연습',
      ),
    ],
  ),

  // 3. 전문직
  ExamPreset(
    id: 'cpa',
    name: '회계사',
    fullTitle: '공인회계사 (CPA) 1차',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'cpa_p1',
        periodLabel: '1교시',
        subjectName: '경영학 · 경제원론',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 50,
        durationMinutes: 110,
        warningBeforeMinutes: 10,
        detailNote: '경영(32)·경제(32) · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'cpa_p2',
        periodLabel: '2교시',
        subjectName: '기업법 · 세법개론',
        startHour: 13,
        startMinute: 0,
        endHour: 15,
        endMinute: 0,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '기업법(40)·세법(40) · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'cpa_p3',
        periodLabel: '3교시',
        subjectName: '회계학',
        startHour: 15,
        startMinute: 40,
        endHour: 17,
        endMinute: 0,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '재무·원가관리·정부회계 50문항',
      ),
    ],
    lunchBreakAfterPeriodId: 'cpa_p1',
    lunchBreakLabel: '점심시간 · 11:50 ~ 13:00 (70분)',
  ),
  ExamPreset(
    id: 'realtor',
    name: '공인중개사',
    fullTitle: '공인중개사 1·2차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'realtor_1',
        periodLabel: '1차 시험',
        subjectName: '부동산학개론 · 민법',
        startHour: 9,
        startMinute: 30,
        endHour: 11,
        endMinute: 10,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'realtor_2a',
        periodLabel: '2차 1교시',
        subjectName: '중개사법령 · 부동산공법',
        startHour: 13,
        startMinute: 0,
        endHour: 14,
        endMinute: 40,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'realtor_2b',
        periodLabel: '2차 2교시',
        subjectName: '공시법령 · 부동산세법',
        startHour: 15,
        startMinute: 30,
        endHour: 16,
        endMinute: 20,
        durationMinutes: 50,
        warningBeforeMinutes: 5,
        detailNote: '40문항 · 종료 5분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'realtor_1',
    lunchBreakLabel: '점심시간 · 11:10 ~ 13:00',
  ),
  ExamPreset(
    id: 'cta',
    name: '세무사',
    fullTitle: '세무사 (CTA) 1차',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'cta_p1',
        periodLabel: '1교시',
        subjectName: '재정학 · 세법학개론',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 50,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'cta_p2',
        periodLabel: '2교시',
        subjectName: '회계학개론 · 선택과목',
        startHour: 11,
        startMinute: 20,
        endHour: 12,
        endMinute: 40,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 (상법·민법·행정소송법 중 1)',
      ),
    ],
  ),
  ExamPreset(
    id: 'customs',
    name: '관세사',
    fullTitle: '관세사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'cust_p1',
        periodLabel: '1교시',
        subjectName: '관세법개론 · 무역영어',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 50,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'cust_p2',
        periodLabel: '2교시',
        subjectName: '내국소비세법 · 회계학',
        startHour: 11,
        startMinute: 20,
        endHour: 12,
        endMinute: 40,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'judicial_scrivener',
    name: '법무사',
    fullTitle: '법무사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'jud_p1',
        periodLabel: '1교시',
        subjectName: '헌법 · 상법 · 민법 · 가사법',
        startHour: 10,
        startMinute: 0,
        endHour: 12,
        endMinute: 0,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '제1·2과목 100문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'jud_p2',
        periodLabel: '2교시',
        subjectName: '민사집행 · 공탁 · 등기 · 공탁법',
        startHour: 14,
        startMinute: 0,
        endHour: 16,
        endMinute: 0,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '제3·4과목 100문항 · 종료 10분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'jud_p1',
    lunchBreakLabel: '점심시간 · 12:00 ~ 14:00',
  ),
  ExamPreset(
    id: 'labor_attorney',
    name: '노무사',
    fullTitle: '공인노무사 1·2차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'labor_1',
        periodLabel: '1차 통합',
        subjectName: '노동법 · 민법 · 사회보험 · 선택',
        startHour: 9,
        startMinute: 30,
        endHour: 12,
        endMinute: 50,
        durationMinutes: 200,
        warningBeforeMinutes: 15,
        detailNote: '5과목 200문항 · 종료 15분 전 예비령',
      ),
      CsatPeriod(
        id: 'labor_1_sub',
        periodLabel: '1차 과목별',
        subjectName: '1과목 40문항 실전',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 10,
        durationMinutes: 40,
        warningBeforeMinutes: 5,
        detailNote: '과목별 40분 속도 훈련',
      ),
      CsatPeriod(
        id: 'labor_2',
        periodLabel: '2차 논술',
        subjectName: '2차 교시별 논술 (120분)',
        startHour: 9,
        startMinute: 30,
        endHour: 11,
        endMinute: 30,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '노동법 · 인사노무 · 행정쟁송 · 선택',
      ),
    ],
  ),
  ExamPreset(
    id: 'appraiser',
    name: '감정평가사',
    fullTitle: '감정평가사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'appr_p1',
        periodLabel: '1교시',
        subjectName: '민법 · 경제학원론 · 관계법규',
        startHour: 9,
        startMinute: 30,
        endHour: 11,
        endMinute: 30,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '120문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'appr_p2',
        periodLabel: '2교시',
        subjectName: '회계학 · 감정평가관계법규',
        startHour: 12,
        startMinute: 0,
        endHour: 13,
        endMinute: 20,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
    ],
  ),
  ExamPreset(
    id: 'patent_attorney',
    name: '변리사',
    fullTitle: '변리사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'pat_p1',
        periodLabel: '1교시',
        subjectName: '산업재산권법',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 40,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '40문항 (특허·상표·디자인) · 예비령 10분 전',
      ),
      CsatPeriod(
        id: 'pat_p2',
        periodLabel: '2교시',
        subjectName: '민법개론',
        startHour: 11,
        startMinute: 10,
        endHour: 12,
        endMinute: 20,
        durationMinutes: 70,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'pat_p3',
        periodLabel: '3교시',
        subjectName: '자연과학개론',
        startHour: 13,
        startMinute: 40,
        endHour: 14,
        endMinute: 40,
        durationMinutes: 60,
        warningBeforeMinutes: 10,
        detailNote: '물리·화학·생물·지구과학 40문항',
      ),
    ],
    lunchBreakAfterPeriodId: 'pat_p2',
    lunchBreakLabel: '점심시간 · 12:20 ~ 13:40 (80분)',
  ),
  ExamPreset(
    id: 'admin_scrivener',
    name: '행정사',
    fullTitle: '행정사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'adm_1',
        periodLabel: '1차 통합',
        subjectName: '민법 · 행정법 · 행정학 (75문항)',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 45,
        durationMinutes: 75,
        warningBeforeMinutes: 10,
        detailNote: '각 25문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'adm_2',
        periodLabel: '2차 논술',
        subjectName: '2차 논술 교시별 (100분)',
        startHour: 9,
        startMinute: 30,
        endHour: 11,
        endMinute: 10,
        durationMinutes: 100,
        warningBeforeMinutes: 10,
        detailNote: '민법(계약) · 행정절차 · 사무관리 등',
      ),
    ],
  ),
  ExamPreset(
    id: 'actuary',
    name: '보험계리사',
    fullTitle: '보험계리사 1차 시험',
    category: ExamCategoryGroup.professional,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'act_p1',
        periodLabel: '1교시',
        subjectName: '보험계약법 · 보험업법 · 경제학원론',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 50,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'act_p2',
        periodLabel: '2교시',
        subjectName: '보험수학 · 회계원리',
        startHour: 11,
        startMinute: 20,
        endHour: 12,
        endMinute: 40,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '80문항 · 종료 10분 전 예비령',
      ),
    ],
  ),

  // 4. 고시 · 어학 · 자격증
  ExamPreset(
    id: 'state_exam',
    name: '고시',
    fullTitle: '5급 공채 · 외교관 (PSAT)',
    category: ExamCategoryGroup.stateAndCert,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'psat_p1',
        periodLabel: '1교시',
        subjectName: '헌법(25) · 언어논리(90)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 55,
        durationMinutes: 115,
        warningBeforeMinutes: 10,
        detailNote: '총 65문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'psat_p2',
        periodLabel: '2교시',
        subjectName: '자료해석영역',
        startHour: 13,
        startMinute: 30,
        endHour: 15,
        endMinute: 0,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'psat_p3',
        periodLabel: '3교시',
        subjectName: '상황판단영역',
        startHour: 15,
        startMinute: 35,
        endHour: 17,
        endMinute: 5,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '40문항 · 종료 10분 전 예비령',
      ),
    ],
    lunchBreakAfterPeriodId: 'psat_p1',
    lunchBreakLabel: '점심시간 · 11:55 ~ 13:30 (95분)',
  ),
  ExamPreset(
    id: 'language',
    name: '어학',
    fullTitle: '어학 시험 (토익 · 텝스 · 토플)',
    category: ExamCategoryGroup.stateAndCert,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'lang_toeic',
        periodLabel: 'TOEIC',
        subjectName: '토익 전체 (LC 45 + RC 75)',
        startHour: 10,
        startMinute: 10,
        endHour: 12,
        endMinute: 10,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '200문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'lang_toeic_lc',
        periodLabel: 'TOEIC LC',
        subjectName: '토익 듣기평가 (LC)',
        startHour: 10,
        startMinute: 10,
        endHour: 10,
        endMinute: 55,
        durationMinutes: 45,
        warningBeforeMinutes: 5,
        detailNote: '100문항 · 파트 1~4',
      ),
      CsatPeriod(
        id: 'lang_toeic_rc',
        periodLabel: 'TOEIC RC',
        subjectName: '토익 읽기평가 (RC)',
        startHour: 10,
        startMinute: 55,
        endHour: 12,
        endMinute: 10,
        durationMinutes: 75,
        warningBeforeMinutes: 10,
        detailNote: '100문항 · 파트 5~7 시간 배분',
      ),
      CsatPeriod(
        id: 'lang_teps',
        periodLabel: 'TEPS',
        subjectName: '뉴텝스 전체 (105분)',
        startHour: 14,
        startMinute: 30,
        endHour: 16,
        endMinute: 15,
        durationMinutes: 105,
        warningBeforeMinutes: 10,
        detailNote: '청해(40분) · 어휘/문법(25분) · 독해(40분)',
      ),
    ],
  ),
  ExamPreset(
    id: 'certificate',
    name: '자격증',
    fullTitle: '기사 · 한국사 · 컴활 자격증',
    category: ExamCategoryGroup.stateAndCert,
    periods: <CsatPeriod>[
      CsatPeriod(
        id: 'cert_120',
        periodLabel: '표준 실전',
        subjectName: '기사 필기 · 120분 실전',
        startHour: 9,
        startMinute: 30,
        endHour: 11,
        endMinute: 30,
        durationMinutes: 120,
        warningBeforeMinutes: 10,
        detailNote: '5과목 100문항 · 종료 10분 전 예비령',
      ),
      CsatPeriod(
        id: 'cert_60',
        periodLabel: '60분',
        subjectName: '단과목 · 컴활 필기 (60분)',
        startHour: 9,
        startMinute: 30,
        endHour: 10,
        endMinute: 30,
        durationMinutes: 60,
        warningBeforeMinutes: 5,
        detailNote: '60분 집중 모의고사',
      ),
      CsatPeriod(
        id: 'cert_90',
        periodLabel: '90분',
        subjectName: '실기 · 컴활 2교시 (90분)',
        startHour: 10,
        startMinute: 0,
        endHour: 11,
        endMinute: 30,
        durationMinutes: 90,
        warningBeforeMinutes: 10,
        detailNote: '실기 작업형 연습',
      ),
      CsatPeriod(
        id: 'cert_khist',
        periodLabel: '한국사',
        subjectName: '한국사능력검정 심화 (80분)',
        startHour: 10,
        startMinute: 20,
        endHour: 11,
        endMinute: 40,
        durationMinutes: 80,
        warningBeforeMinutes: 10,
        detailNote: '50문항 · 종료 10분 전 예비령',
      ),
    ],
  ),
];

/// ID로 시험 프리셋을 찾으며, 없으면 기본값(수능)을 반환한다.
ExamPreset examPresetById(String id) {
  for (final preset in allExamPresets) {
    if (preset.id == id) {
      return preset;
    }
  }
  return allExamPresets.first;
}

DateTime _thirdThursdayOfNovember(int year) {
  final novFirst = DateTime(year, 11, 1);
  final offsetToThursday = (DateTime.thursday - novFirst.weekday + 7) % 7;
  return DateTime(year, 11, 1 + offsetToThursday + 14);
}

/// 기준 시각 이후 가장 가까운 11월 셋째 주 목요일(수능 예정일)을 계산한다.
DateTime nextCsatExamDate(DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final thisYearCsat = _thirdThursdayOfNovember(now.year);
  if (today.isAfter(thisYearCsat)) {
    return _thirdThursdayOfNovember(now.year + 1);
  }
  return thisYearCsat;
}

String formatCsatDDay(DateTime now, DateTime examDate) {
  final today = DateTime(now.year, now.month, now.day);
  final target = DateTime(examDate.year, examDate.month, examDate.day);
  final diff = target.difference(today).inDays;
  if (diff > 0) return 'D-$diff';
  if (diff == 0) return 'D-Day';
  return 'D+${diff.abs()}';
}

String formatCsatDateWithWeekday(DateTime date) {
  const weekdays = <String>['월', '화', '수', '목', '금', '토', '일'];
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y.$m.$d (${weekdays[date.weekday - 1]})';
}

/// 시험 대비모드 사용자 설정(선택된 시험 유형, 목표 시험일, 방해금지 자동 켜기, 맞춤 시간, 직접 추가 과목, 일자별 완료 교시).
class CsatSettings {
  const CsatSettings({
    this.selectedPresetId = 'csat',
    this.customExamDate,
    this.autoDndEnabled = true,
    this.customDurationsMinutes = const <String, int>{},
    this.completedPeriodsByDate = const <String, List<String>>{},
    this.customPeriodsByPreset = const <String, List<CsatPeriod>>{},
  });

  final String selectedPresetId;
  final DateTime? customExamDate;
  final bool autoDndEnabled;
  final Map<String, int> customDurationsMinutes;
  final Map<String, List<String>> completedPeriodsByDate;
  final Map<String, List<CsatPeriod>> customPeriodsByPreset;

  /// 수동 전용 시간표(26종 시험 프리셋 외) 저장 키.
  static const String manualPresetId = '__manual__';

  ExamPreset get activePreset => examPresetById(selectedPresetId);

  List<CsatPeriod> get manualPeriods =>
      customPeriodsByPreset[manualPresetId] ?? const <CsatPeriod>[];

  int totalDurationMinutesFor(List<CsatPeriod> periods) {
    var total = 0;
    for (final period in periods) {
      total += durationMinutesFor(period);
    }
    return total;
  }

  /// 두 교시 사이의 쉬는/점심 대기 시간(분)을 계산한다.
  int breakMinutesBetween(CsatPeriod current, CsatPeriod next) {
    if (!current.isCustom && !next.isCustom) {
      final nextStart = next.startHour * 60 + next.startMinute;
      final currentEnd = current.endHour * 60 + current.endMinute;
      final diff = nextStart - currentEnd;
      if (diff > 0 && diff <= 90) {
        return diff;
      }
    }
    return 10;
  }

  List<CsatPeriod> periodsForPreset(ExamPreset preset) {
    final customList =
        customPeriodsByPreset[preset.id] ?? const <CsatPeriod>[];
    if (customList.isEmpty) {
      return preset.periods;
    }
    return List<CsatPeriod>.unmodifiable(<CsatPeriod>[
      ...preset.periods,
      ...customList,
    ]);
  }

  DateTime? effectiveExamDateOrNull(DateTime now) {
    if (customExamDate != null) return customExamDate;
    if (activePreset.id == 'csat') {
      return nextCsatExamDate(now);
    }
    return null;
  }

  DateTime effectiveExamDate(DateTime now) =>
      customExamDate ?? nextCsatExamDate(now);

  int durationMinutesFor(CsatPeriod period) {
    final override = customDurationsMinutes[period.id];
    if (override != null && override > 0) {
      return override;
    }
    return period.durationMinutes;
  }

  bool isCompletedOn(String dateKey, String periodId) {
    final list = completedPeriodsByDate[dateKey];
    return list != null && list.contains(periodId);
  }

  int completedCountOn(String dateKey, {ExamPreset? preset}) {
    final list = completedPeriodsByDate[dateKey];
    if (list == null || list.isEmpty) return 0;
    final targetPreset = preset ?? activePreset;
    final validIds = periodsForPreset(targetPreset).map((p) => p.id).toSet();
    return list.where(validIds.contains).toSet().length;
  }

  CsatSettings markCompleted(String dateKey, String periodId) {
    final nextMap = <String, List<String>>{};
    completedPeriodsByDate.forEach((key, value) {
      nextMap[key] = List<String>.from(value);
    });
    final list = nextMap.putIfAbsent(dateKey, () => <String>[]);
    if (!list.contains(periodId)) {
      list.add(periodId);
    }
    final frozenMap = nextMap.map(
      (key, value) => MapEntry(key, List<String>.unmodifiable(value)),
    );
    return copyWith(completedPeriodsByDate: Map.unmodifiable(frozenMap));
  }

  CsatSettings setCustomDuration(CsatPeriod period, int? minutes) {
    final nextDurations = Map<String, int>.from(customDurationsMinutes);
    if (minutes == null ||
        minutes <= 0 ||
        minutes == period.durationMinutes) {
      nextDurations.remove(period.id);
    } else {
      nextDurations[period.id] = minutes.clamp(1, 300);
    }
    return copyWith(
      customDurationsMinutes: Map<String, int>.unmodifiable(nextDurations),
    );
  }

  CsatSettings addCustomPeriod(String presetId, CsatPeriod period) {
    final nextMap = <String, List<CsatPeriod>>{};
    customPeriodsByPreset.forEach((key, value) {
      nextMap[key] = List<CsatPeriod>.from(value);
    });
    final list = nextMap.putIfAbsent(presetId, () => <CsatPeriod>[]);
    list.add(period);
    final frozenMap = nextMap.map(
      (key, value) => MapEntry(key, List<CsatPeriod>.unmodifiable(value)),
    );
    return copyWith(customPeriodsByPreset: Map.unmodifiable(frozenMap));
  }

  CsatSettings deleteCustomPeriod(String presetId, String periodId) {
    final nextMap = <String, List<CsatPeriod>>{};
    customPeriodsByPreset.forEach((key, value) {
      final filtered =
          key == presetId
              ? value.where((item) => item.id != periodId).toList()
              : List<CsatPeriod>.from(value);
      if (filtered.isNotEmpty) {
        nextMap[key] = List<CsatPeriod>.unmodifiable(filtered);
      }
    });
    final nextDurations = Map<String, int>.from(customDurationsMinutes)
      ..remove(periodId);
    return copyWith(
      customPeriodsByPreset: Map.unmodifiable(nextMap),
      customDurationsMinutes: Map.unmodifiable(nextDurations),
    );
  }

  CsatSettings copyWith({
    String? selectedPresetId,
    DateTime? customExamDate,
    bool clearCustomExamDate = false,
    bool? autoDndEnabled,
    Map<String, int>? customDurationsMinutes,
    Map<String, List<String>>? completedPeriodsByDate,
    Map<String, List<CsatPeriod>>? customPeriodsByPreset,
  }) {
    return CsatSettings(
      selectedPresetId: selectedPresetId ?? this.selectedPresetId,
      customExamDate:
          clearCustomExamDate ? null : (customExamDate ?? this.customExamDate),
      autoDndEnabled: autoDndEnabled ?? this.autoDndEnabled,
      customDurationsMinutes:
          customDurationsMinutes ?? this.customDurationsMinutes,
      completedPeriodsByDate:
          completedPeriodsByDate ?? this.completedPeriodsByDate,
      customPeriodsByPreset:
          customPeriodsByPreset ?? this.customPeriodsByPreset,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'selectedPresetId': selectedPresetId,
      'customExamDate': customExamDate == null
          ? null
          : DateTime(
              customExamDate!.year,
              customExamDate!.month,
              customExamDate!.day,
            ).toIso8601String(),
      'autoDndEnabled': autoDndEnabled,
      'customDurationsMinutes': customDurationsMinutes,
      'completedPeriodsByDate': completedPeriodsByDate,
      'customPeriodsByPreset': customPeriodsByPreset.map(
        (key, list) =>
            MapEntry(key, list.map((item) => item.toJson()).toList()),
      ),
    };
  }

  factory CsatSettings.fromJson(Map<String, dynamic> json) {
    final rawPresetId = json['selectedPresetId'];
    final presetId =
        (rawPresetId is String && rawPresetId.isNotEmpty)
            ? examPresetById(rawPresetId).id
            : 'csat';

    DateTime? parsedDate;
    final rawDate = json['customExamDate'];
    if (rawDate is String && rawDate.isNotEmpty) {
      final candidate = DateTime.tryParse(rawDate);
      if (candidate != null) {
        parsedDate = DateTime(candidate.year, candidate.month, candidate.day);
      }
    }

    final parsedDurations = <String, int>{};
    final rawDurations = json['customDurationsMinutes'];
    if (rawDurations is Map) {
      rawDurations.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is num) {
          final mins = value.toInt();
          if (mins > 0 && mins <= 300) {
            parsedDurations[key] = mins;
          }
        }
      });
    }

    final parsedCompleted = <String, List<String>>{};
    final rawCompleted = json['completedPeriodsByDate'];
    if (rawCompleted is Map) {
      rawCompleted.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is List) {
          final ids = <String>[];
          for (final item in value) {
            if (item is String && item.isNotEmpty && !ids.contains(item)) {
              ids.add(item);
            }
          }
          if (ids.isNotEmpty) {
            parsedCompleted[key] = List<String>.unmodifiable(ids);
          }
        }
      });
    }

    final parsedCustomPeriods = <String, List<CsatPeriod>>{};
    final rawCustomPeriods = json['customPeriodsByPreset'];
    if (rawCustomPeriods is Map) {
      rawCustomPeriods.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is List) {
          final list = <CsatPeriod>[];
          for (final item in value) {
            if (item is Map<String, dynamic>) {
              list.add(CsatPeriod.fromJson(item));
            } else if (item is Map) {
              list.add(CsatPeriod.fromJson(Map<String, dynamic>.from(item)));
            }
          }
          if (list.isNotEmpty) {
            parsedCustomPeriods[key] = List<CsatPeriod>.unmodifiable(list);
          }
        }
      });
    }

    return CsatSettings(
      selectedPresetId: presetId,
      customExamDate: parsedDate,
      autoDndEnabled: (json['autoDndEnabled'] as bool?) ?? true,
      customDurationsMinutes: Map<String, int>.unmodifiable(parsedDurations),
      completedPeriodsByDate:
          Map<String, List<String>>.unmodifiable(parsedCompleted),
      customPeriodsByPreset:
          Map<String, List<CsatPeriod>>.unmodifiable(parsedCustomPeriods),
    );
  }
}
