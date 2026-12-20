/// 주간 시간표 학교급 (고등학생 / 대학생 / 수험·공시생).
enum TimetableSchoolLevel {
  highSchool,
  university,
  examinee;

  String get label {
    switch (this) {
      case TimetableSchoolLevel.highSchool:
        return '고등학생';
      case TimetableSchoolLevel.university:
        return '대학생';
      case TimetableSchoolLevel.examinee:
        return '수험·공시생';
    }
  }

  List<int> get years {
    switch (this) {
      case TimetableSchoolLevel.highSchool:
        return const <int>[1, 2, 3];
      case TimetableSchoolLevel.university:
        return const <int>[1, 2, 3, 4];
      case TimetableSchoolLevel.examinee:
        return const <int>[1];
    }
  }

  bool get hasMultipleYears => this != TimetableSchoolLevel.examinee;
}

/// 주간 시간표 학기·방학·학습 단계 구분.
enum TimetableTerm {
  semester1,
  summerBreak,
  semester2,
  winterBreak;

  String get label {
    switch (this) {
      case TimetableTerm.semester1:
        return '1학기';
      case TimetableTerm.summerBreak:
        return '여름방학';
      case TimetableTerm.semester2:
        return '2학기';
      case TimetableTerm.winterBreak:
        return '겨울방학';
    }
  }
}

/// 학교급에 맞는 시즌(학기/방학 또는 수험 단계) 이름을 반환한다.
String termLabelFor(TimetableSchoolLevel level, TimetableTerm term) {
  if (level == TimetableSchoolLevel.examinee) {
    switch (term) {
      case TimetableTerm.semester1:
        return '기본 루틴';
      case TimetableTerm.summerBreak:
        return '기출·심화';
      case TimetableTerm.semester2:
        return '파이널·실모';
      case TimetableTerm.winterBreak:
        return '직장인·주말';
    }
  }
  return term.label;
}

/// 저장된 시간표 페이지 키(`level_yN_term`)를 사람이 읽을 수 있는 한국어 라벨로 변환한다.
String describeScopeKey(String pageKey) {
  final parts = pageKey.split('_');
  if (parts.length != 3) return pageKey;
  final level = TimetableSchoolLevel.values.firstWhere(
    (l) => l.name == parts[0],
    orElse: () => TimetableSchoolLevel.highSchool,
  );
  final year = int.tryParse(parts[1].replaceFirst('y', '')) ?? 1;
  final term = TimetableTerm.values.firstWhere(
    (t) => t.name == parts[2],
    orElse: () => TimetableTerm.semester1,
  );
  final termName = termLabelFor(level, term);
  if (!level.hasMultipleYears) {
    return '${level.label} · $termName';
  }
  return '${level.label} $year학년 · $termName';
}

/// 하루 중 분 단위 시각(0~1440)을 HH:MM으로 포맷한다.
String formatMinuteOfDay(int minute) {
  final clamped = minute.clamp(0, 24 * 60);
  final h = clamped ~/ 60;
  final m = clamped % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
}

/// 24시간제 시(hour)를 AM/PM과 12시간제 숫자로 분리한다.
({String period, int hour12}) splitHourAmPm(int hour) {
  final normalized = hour % 24;
  final period = normalized < 12 ? 'AM' : 'PM';
  final hour12 = normalized % 12 == 0 ? 12 : normalized % 12;
  return (period: period, hour12: hour12);
}

/// 시(hour)를 `AM 9`, `PM 12`, `PM 1` 형식으로 포맷한다.
String formatHourAmPm(int hour) {
  final parts = splitHourAmPm(hour);
  return '${parts.period} ${parts.hour12}';
}

/// 하루 중 분 단위 시각(0~1440)을 `AM 9:00`, `PM 12:50` 형식으로 포맷한다.
String formatMinuteOfDayAmPm(int minute) {
  final clamped = minute.clamp(0, 24 * 60);
  final h = clamped ~/ 60;
  final m = clamped % 60;
  final parts = splitHourAmPm(h);
  return '${parts.period} ${parts.hour12}:${m.toString().padLeft(2, '0')}';
}

/// 교시 번호 및 시작/종료 시각.
class TimetablePeriodSlot {
  const TimetablePeriodSlot({
    required this.periodNumber,
    required this.startMinute,
    required this.endMinute,
  });

  final int periodNumber;
  final int startMinute;
  final int endMinute;

  String get rangeText =>
      '${formatMinuteOfDay(startMinute)}~${formatMinuteOfDay(endMinute)}';

  String get amPmRangeText =>
      '${formatMinuteOfDayAmPm(startMinute)}~${formatMinuteOfDayAmPm(endMinute)}';
}

/// 원클릭 교시·시간 프리셋 모델.
class TimetableBellPreset {
  const TimetableBellPreset({
    required this.id,
    required this.label,
    required this.settings,
  });

  final String id;
  final String label;
  final TimetableBellSettings settings;
}

/// 고등 · 대학 · 수능/N수 · 공시 3블록 · 전문직 딥워크 · 직장인 주말 6종 프리셋.
final List<TimetableBellPreset> allTimetableBellPresets =
    List<TimetableBellPreset>.unmodifiable(<TimetableBellPreset>[
  TimetableBellPreset(
    id: 'highSchoolStandard',
    label: '일반고 (50분/10분)',
    settings: TimetableBellSettings(),
  ),
  TimetableBellPreset(
    id: 'university75',
    label: '대학 (75분 강의)',
    settings: TimetableBellSettings(
      startHour: 9,
      endHour: 22,
      firstPeriodStartMinute: 540,
      classDurationMinutes: 75,
      breakDurationMinutes: 15,
      hasLunchBreak: true,
      lunchAfterPeriod: 2,
      lunchDurationMinutes: 60,
    ),
  ),
  TimetableBellPreset(
    id: 'csatRoutine',
    label: '수능·N수 (08:40)',
    settings: TimetableBellSettings(
      startHour: 8,
      endHour: 23,
      showWeekend: true,
      firstPeriodStartMinute: 520,
      classDurationMinutes: 80,
      breakDurationMinutes: 20,
      hasLunchBreak: true,
      lunchAfterPeriod: 2,
      lunchDurationMinutes: 60,
    ),
  ),
  TimetableBellPreset(
    id: 'civilThreeBlock',
    label: '공시 3블록 (90분)',
    settings: TimetableBellSettings(
      startHour: 8,
      endHour: 23,
      showWeekend: true,
      firstPeriodStartMinute: 540,
      classDurationMinutes: 90,
      breakDurationMinutes: 15,
      hasLunchBreak: true,
      lunchAfterPeriod: 2,
      lunchDurationMinutes: 60,
    ),
  ),
  TimetableBellPreset(
    id: 'deepWork',
    label: '전문직 딥워크 (100분)',
    settings: TimetableBellSettings(
      startHour: 8,
      endHour: 24,
      showWeekend: true,
      firstPeriodStartMinute: 540,
      classDurationMinutes: 100,
      breakDurationMinutes: 20,
      hasLunchBreak: true,
      lunchAfterPeriod: 2,
      lunchDurationMinutes: 60,
    ),
  ),
  TimetableBellPreset(
    id: 'workerWeekend',
    label: '직장인 (06~23 · 주말)',
    settings: TimetableBellSettings(
      startHour: 6,
      endHour: 23,
      showWeekend: true,
      firstPeriodStartMinute: 360,
      classDurationMinutes: 60,
      breakDurationMinutes: 10,
      hasLunchBreak: true,
      lunchAfterPeriod: 6,
      lunchDurationMinutes: 60,
    ),
  ),
]);

/// 사용자 지정 교시·수업·쉬는시간·점심시간·표시 시간대 설정.
class TimetableBellSettings {
  TimetableBellSettings({
    int startHour = 9,
    int endHour = 22,
    this.showWeekend = true,
    int firstPeriodStartMinute = 540,
    int classDurationMinutes = 50,
    int breakDurationMinutes = 10,
    this.hasLunchBreak = true,
    int lunchAfterPeriod = 4,
    int lunchDurationMinutes = 60,
  }) : startHour = startHour.clamp(0, 20),
        endHour = endHour.clamp(startHour.clamp(0, 20) + 2, 24),
        firstPeriodStartMinute = firstPeriodStartMinute.clamp(300, 900),
        classDurationMinutes = classDurationMinutes.clamp(10, 180),
        breakDurationMinutes = breakDurationMinutes.clamp(0, 60),
        lunchAfterPeriod = lunchAfterPeriod.clamp(1, 8),
        lunchDurationMinutes = lunchDurationMinutes.clamp(15, 120);

  factory TimetableBellSettings.defaultFor(
    TimetableSchoolLevel level,
    TimetableTerm term,
  ) {
    if (level == TimetableSchoolLevel.examinee &&
        term == TimetableTerm.winterBreak) {
      return TimetableBellSettings(
        startHour: 6,
        endHour: 23,
        showWeekend: true,
        firstPeriodStartMinute: 360,
        classDurationMinutes: 60,
        breakDurationMinutes: 10,
        hasLunchBreak: true,
        lunchAfterPeriod: 6,
        lunchDurationMinutes: 60,
      );
    }
    return TimetableBellSettings();
  }

  final int startHour;
  final int endHour;
  final bool showWeekend;
  final int firstPeriodStartMinute;
  final int classDurationMinutes;
  final int breakDurationMinutes;
  final bool hasLunchBreak;
  final int lunchAfterPeriod;
  final int lunchDurationMinutes;

  int get visibleStartMinute => startHour * 60;

  int get visibleEndMinute => endHour * 60;

  /// 교시 설정에 따라 1~maxPeriods 교시 시간표를 계산한다.
  List<TimetablePeriodSlot> generatePeriods({int maxPeriods = 12}) {
    final result = <TimetablePeriodSlot>[];
    var cursor = firstPeriodStartMinute;
    for (var p = 1; p <= maxPeriods; p++) {
      final end = cursor + classDurationMinutes;
      if (end > 24 * 60) break;
      result.add(
        TimetablePeriodSlot(
          periodNumber: p,
          startMinute: cursor,
          endMinute: end,
        ),
      );
      if (hasLunchBreak && p == lunchAfterPeriod) {
        cursor = end + lunchDurationMinutes;
      } else {
        cursor = end + breakDurationMinutes;
      }
      if (cursor >= 24 * 60) break;
    }
    return List<TimetablePeriodSlot>.unmodifiable(result);
  }

  /// 점심시간 범위(시작 분, 종료 분)를 반환한다.
  ({int startMinute, int endMinute})? get lunchRange {
    if (!hasLunchBreak) return null;
    final periods = generatePeriods(maxPeriods: lunchAfterPeriod);
    if (periods.length < lunchAfterPeriod) return null;
    final start = periods[lunchAfterPeriod - 1].endMinute;
    final end = start + lunchDurationMinutes;
    if (end > 24 * 60) return null;
    return (startMinute: start, endMinute: end);
  }

  TimetableBellSettings copyWith({
    int? startHour,
    int? endHour,
    bool? showWeekend,
    int? firstPeriodStartMinute,
    int? classDurationMinutes,
    int? breakDurationMinutes,
    bool? hasLunchBreak,
    int? lunchAfterPeriod,
    int? lunchDurationMinutes,
  }) {
    return TimetableBellSettings(
      startHour: startHour ?? this.startHour,
      endHour: endHour ?? this.endHour,
      showWeekend: showWeekend ?? this.showWeekend,
      firstPeriodStartMinute:
          firstPeriodStartMinute ?? this.firstPeriodStartMinute,
      classDurationMinutes: classDurationMinutes ?? this.classDurationMinutes,
      breakDurationMinutes: breakDurationMinutes ?? this.breakDurationMinutes,
      hasLunchBreak: hasLunchBreak ?? this.hasLunchBreak,
      lunchAfterPeriod: lunchAfterPeriod ?? this.lunchAfterPeriod,
      lunchDurationMinutes: lunchDurationMinutes ?? this.lunchDurationMinutes,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'startHour': startHour,
      'endHour': endHour,
      'showWeekend': showWeekend,
      'weekendDefaultVersion': 2,
      'firstPeriodStartMinute': firstPeriodStartMinute,
      'classDurationMinutes': classDurationMinutes,
      'breakDurationMinutes': breakDurationMinutes,
      'hasLunchBreak': hasLunchBreak,
      'lunchAfterPeriod': lunchAfterPeriod,
      'lunchDurationMinutes': lunchDurationMinutes,
    };
  }

  factory TimetableBellSettings.fromJson(Map<String, dynamic> json) {
    final weekendVersion = (json['weekendDefaultVersion'] as num?)?.toInt() ?? 1;
    final showWeekend = weekendVersion >= 2
        ? ((json['showWeekend'] as bool?) ?? true)
        : true;
    return TimetableBellSettings(
      startHour: (json['startHour'] as num?)?.toInt() ?? 9,
      endHour: (json['endHour'] as num?)?.toInt() ?? 22,
      showWeekend: showWeekend,
      firstPeriodStartMinute:
          (json['firstPeriodStartMinute'] as num?)?.toInt() ?? 540,
      classDurationMinutes:
          (json['classDurationMinutes'] as num?)?.toInt() ?? 50,
      breakDurationMinutes:
          (json['breakDurationMinutes'] as num?)?.toInt() ?? 10,
      hasLunchBreak: (json['hasLunchBreak'] as bool?) ?? true,
      lunchAfterPeriod: (json['lunchAfterPeriod'] as num?)?.toInt() ?? 4,
      lunchDurationMinutes:
          (json['lunchDurationMinutes'] as num?)?.toInt() ?? 60,
    );
  }
}

/// 시간표 블록에 연결하는 캐릭터/사진 커버 이미지 (업로드 Base64 또는 기본 일러스트 프리셋).
class TimetableCoverImage {
  const TimetableCoverImage({
    this.base64Data,
    this.presetId,
  });

  final String? base64Data;
  final String? presetId;

  static const List<String> builtInPresetIds = <String>[
    'study_desk',
    'library',
    'cat_rest',
    'night_focus',
    'coffee_break',
    'exam_sprint',
  ];

  bool get hasImage =>
      (base64Data != null && base64Data!.isNotEmpty) ||
      (presetId != null && presetId!.isNotEmpty);

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'base64Data': base64Data,
      'presetId': presetId,
    };
  }

  factory TimetableCoverImage.fromJson(Map<String, dynamic> json) {
    return TimetableCoverImage(
      base64Data: json['base64Data'] as String?,
      presetId: json['presetId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is TimetableCoverImage &&
            runtimeType == other.runtimeType &&
            base64Data == other.base64Data &&
            presetId == other.presetId;
  }

  @override
  int get hashCode => Object.hash(base64Data, presetId);
}

/// 시간표 그리드의 단일 수업/일정 블록.
class WeeklyTimetableBlock {
  WeeklyTimetableBlock({
    required this.id,
    int dayOfWeek = 1,
    int startMinute = 540,
    int endMinute = 590,
    this.periodNumber,
    required this.subjectName,
    this.location = '',
    int colorIndex = 0,
    this.customImageOverride,
  })  : dayOfWeek = dayOfWeek.clamp(1, 7),
        startMinute = startMinute.clamp(0, 24 * 60 - 10),
        endMinute =
            endMinute.clamp(startMinute.clamp(0, 24 * 60 - 10) + 10, 24 * 60),
        colorIndex = colorIndex.clamp(0, 7);

  final String id;
  final int dayOfWeek; // 1(월) ~ 7(일)
  final int startMinute;
  final int endMinute;
  final int? periodNumber;
  final String subjectName;
  final String location;
  final int colorIndex;
  final TimetableCoverImage? customImageOverride;

  WeeklyTimetableBlock copyWith({
    String? id,
    int? dayOfWeek,
    int? startMinute,
    int? endMinute,
    int? periodNumber,
    bool clearPeriodNumber = false,
    String? subjectName,
    String? location,
    int? colorIndex,
    TimetableCoverImage? customImageOverride,
    bool clearCustomImageOverride = false,
  }) {
    return WeeklyTimetableBlock(
      id: id ?? this.id,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startMinute: startMinute ?? this.startMinute,
      endMinute: endMinute ?? this.endMinute,
      periodNumber:
          clearPeriodNumber ? null : (periodNumber ?? this.periodNumber),
      subjectName: subjectName ?? this.subjectName,
      location: location ?? this.location,
      colorIndex: colorIndex ?? this.colorIndex,
      customImageOverride: clearCustomImageOverride
          ? null
          : (customImageOverride ?? this.customImageOverride),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'dayOfWeek': dayOfWeek,
      'startMinute': startMinute,
      'endMinute': endMinute,
      'periodNumber': periodNumber,
      'subjectName': subjectName,
      'location': location,
      'colorIndex': colorIndex,
      'customImageOverride': customImageOverride?.toJson(),
    };
  }

  factory WeeklyTimetableBlock.fromJson(Map<String, dynamic> json) {
    final rawOverride = json['customImageOverride'];
    TimetableCoverImage? parsedOverride;
    if (rawOverride is Map) {
      final candidate = TimetableCoverImage.fromJson(
        Map<String, dynamic>.from(rawOverride),
      );
      if (candidate.hasImage) {
        parsedOverride = candidate;
      }
    }

    return WeeklyTimetableBlock(
      id: (json['id'] as String?) ?? '',
      dayOfWeek: (json['dayOfWeek'] as num?)?.toInt() ?? 1,
      startMinute: (json['startMinute'] as num?)?.toInt() ?? 540,
      endMinute: (json['endMinute'] as num?)?.toInt() ?? 590,
      periodNumber: (json['periodNumber'] as num?)?.toInt(),
      subjectName: (json['subjectName'] as String?) ?? '',
      location: (json['location'] as String?) ?? '',
      colorIndex: (json['colorIndex'] as num?)?.toInt() ?? 0,
      customImageOverride: parsedOverride,
    );
  }
}

/// 특정 학교급·학년·학기(방학/수험단계)에 속한 시간표 페이지.
class WeeklyTimetablePage {
  WeeklyTimetablePage({
    required this.pageKey,
    this.title = '',
    TimetableBellSettings? settings,
    this.subjectImages = const <String, TimetableCoverImage>{},
    this.blocks = const <WeeklyTimetableBlock>[],
  }) : settings = settings ?? TimetableBellSettings();

  final String pageKey;
  final String title;
  final TimetableBellSettings settings;
  final Map<String, TimetableCoverImage> subjectImages;
  final List<WeeklyTimetableBlock> blocks;

  static String normalizeSubjectKey(String name) => name.trim().toLowerCase();

  /// 현재 페이지에 등장하는 고유 과목명 목록(대소문자/공백 정규화 중복 제거).
  List<String> get distinctSubjectNames {
    final seen = <String>{};
    final result = <String>[];
    for (final block in blocks) {
      final trimmed = block.subjectName.trim();
      final key = normalizeSubjectKey(trimmed);
      if (key.isEmpty || !seen.add(key)) continue;
      result.add(trimmed);
    }
    return List<String>.unmodifiable(result);
  }

  /// 개별 교시 이미지가 있으면 개별 이미지를 우선 반환하고, 없으면 과목 공통 이미지를 반환한다.
  TimetableCoverImage? resolveImageForBlock(WeeklyTimetableBlock block) {
    final custom = block.customImageOverride;
    if (custom != null && custom.hasImage) {
      return custom;
    }
    final shared = subjectImages[normalizeSubjectKey(block.subjectName)];
    if (shared != null && shared.hasImage) {
      return shared;
    }
    return null;
  }

  bool hasCustomOverride(WeeklyTimetableBlock block) {
    final custom = block.customImageOverride;
    return custom != null && custom.hasImage;
  }

  WeeklyTimetablePage copyWith({
    String? pageKey,
    String? title,
    TimetableBellSettings? settings,
    Map<String, TimetableCoverImage>? subjectImages,
    List<WeeklyTimetableBlock>? blocks,
  }) {
    return WeeklyTimetablePage(
      pageKey: pageKey ?? this.pageKey,
      title: title ?? this.title,
      settings: settings ?? this.settings,
      subjectImages: subjectImages ?? this.subjectImages,
      blocks: blocks ?? this.blocks,
    );
  }

  Map<String, dynamic> toJson() {
    final encodedImages = <String, dynamic>{};
    subjectImages.forEach((key, img) {
      if (img.hasImage) {
        encodedImages[key] = img.toJson();
      }
    });
    return <String, dynamic>{
      'pageKey': pageKey,
      'title': title,
      'settings': settings.toJson(),
      'subjectImages': encodedImages,
      'blocks': blocks.map((b) => b.toJson()).toList(growable: false),
    };
  }

  factory WeeklyTimetablePage.fromJson(
    Map<String, dynamic> json, {
    String? fallbackKey,
  }) {
    final rawSettings = json['settings'];
    final settings = rawSettings is Map
        ? TimetableBellSettings.fromJson(Map<String, dynamic>.from(rawSettings))
        : TimetableBellSettings();

    final parsedImages = <String, TimetableCoverImage>{};
    final rawImages = json['subjectImages'];
    if (rawImages is Map) {
      rawImages.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is Map) {
          final img = TimetableCoverImage.fromJson(
            Map<String, dynamic>.from(value),
          );
          if (img.hasImage) {
            parsedImages[key] = img;
          }
        }
      });
    }

    final rawBlocks = json['blocks'];
    final blocks = rawBlocks is List
        ? rawBlocks
            .whereType<Map>()
            .map(
              (item) => WeeklyTimetableBlock.fromJson(
                Map<String, dynamic>.from(item),
              ),
            )
            .where((b) => b.id.isNotEmpty && b.subjectName.isNotEmpty)
            .toList(growable: false)
        : const <WeeklyTimetableBlock>[];

    return WeeklyTimetablePage(
      pageKey: (json['pageKey'] as String?) ?? fallbackKey ?? '',
      title: (json['title'] as String?) ?? '',
      settings: settings,
      subjectImages: Map<String, TimetableCoverImage>.unmodifiable(parsedImages),
      blocks: List<WeeklyTimetableBlock>.unmodifiable(blocks),
    );
  }
}

/// 전체 주간 시간표 저장소 (고등 1~3 / 대학 1~4 / 수험·공시생 × 4시즌).
class WeeklyTimetableStore {
  const WeeklyTimetableStore({
    this.activeLevel = TimetableSchoolLevel.highSchool,
    int activeYear = 1,
    this.activeTerm = TimetableTerm.semester1,
    this.pages = const <String, WeeklyTimetablePage>{},
  }) : activeYear = activeLevel == TimetableSchoolLevel.highSchool
            ? (activeYear < 1 ? 1 : (activeYear > 3 ? 3 : activeYear))
            : activeLevel == TimetableSchoolLevel.university
                ? (activeYear < 1 ? 1 : (activeYear > 4 ? 4 : activeYear))
                : 1;

  final TimetableSchoolLevel activeLevel;
  final int activeYear;
  final TimetableTerm activeTerm;
  final Map<String, WeeklyTimetablePage> pages;

  static int _maxYearFor(TimetableSchoolLevel level) {
    switch (level) {
      case TimetableSchoolLevel.highSchool:
        return 3;
      case TimetableSchoolLevel.university:
        return 4;
      case TimetableSchoolLevel.examinee:
        return 1;
    }
  }

  static String keyFor(
    TimetableSchoolLevel level,
    int year,
    TimetableTerm term,
  ) {
    final safeYear = year.clamp(1, _maxYearFor(level));
    return '${level.name}_y${safeYear}_${term.name}';
  }

  String get activeKey => keyFor(activeLevel, activeYear, activeTerm);

  WeeklyTimetablePage get activePage =>
      pages[activeKey] ??
      WeeklyTimetablePage(
        pageKey: activeKey,
        settings: TimetableBellSettings.defaultFor(activeLevel, activeTerm),
      );

  WeeklyTimetableStore selectScope({
    TimetableSchoolLevel? level,
    int? year,
    TimetableTerm? term,
  }) {
    final nextLevel = level ?? activeLevel;
    final nextYear = (year ?? activeYear).clamp(1, _maxYearFor(nextLevel));
    final nextTerm = term ?? activeTerm;
    return WeeklyTimetableStore(
      activeLevel: nextLevel,
      activeYear: nextYear,
      activeTerm: nextTerm,
      pages: pages,
    );
  }

  WeeklyTimetableStore _replaceActivePage(WeeklyTimetablePage updated) {
    final nextPages = Map<String, WeeklyTimetablePage>.from(pages);
    nextPages[activeKey] = updated;
    return WeeklyTimetableStore(
      activeLevel: activeLevel,
      activeYear: activeYear,
      activeTerm: activeTerm,
      pages: Map<String, WeeklyTimetablePage>.unmodifiable(nextPages),
    );
  }

  WeeklyTimetableStore updateActiveSettings(TimetableBellSettings settings) {
    return _replaceActivePage(activePage.copyWith(settings: settings));
  }

  WeeklyTimetableStore updateActiveTitle(String title) {
    return _replaceActivePage(activePage.copyWith(title: title));
  }

  WeeklyTimetableStore upsertBlock(WeeklyTimetableBlock block) {
    return upsertBlocks(<WeeklyTimetableBlock>[block]);
  }

  WeeklyTimetableStore upsertBlocks(List<WeeklyTimetableBlock> newBlocks) {
    if (newBlocks.isEmpty) return this;
    final current = activePage;
    final byId = <String, WeeklyTimetableBlock>{
      for (final b in current.blocks) b.id: b,
    };
    for (final block in newBlocks) {
      byId[block.id] = block;
    }
    final nextBlocks = byId.values.toList()
      ..sort((a, b) {
        final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
        if (dayCmp != 0) return dayCmp;
        return a.startMinute.compareTo(b.startMinute);
      });
    return _replaceActivePage(
      current.copyWith(
        blocks: List<WeeklyTimetableBlock>.unmodifiable(nextBlocks),
      ),
    );
  }

  WeeklyTimetableStore deleteBlock(String blockId) {
    final current = activePage;
    return _replaceActivePage(
      current.copyWith(
        blocks: current.blocks
            .where((b) => b.id != blockId)
            .toList(growable: false),
      ),
    );
  }

  WeeklyTimetableStore setSubjectSharedImage(
    String subjectName,
    TimetableCoverImage image,
  ) {
    final key = WeeklyTimetablePage.normalizeSubjectKey(subjectName);
    if (key.isEmpty || !image.hasImage) return this;
    final nextMap =
        Map<String, TimetableCoverImage>.from(activePage.subjectImages);
    nextMap[key] = image;
    return _replaceActivePage(
      activePage.copyWith(
        subjectImages: Map<String, TimetableCoverImage>.unmodifiable(nextMap),
      ),
    );
  }

  WeeklyTimetableStore clearSubjectSharedImage(String subjectName) {
    final key = WeeklyTimetablePage.normalizeSubjectKey(subjectName);
    if (key.isEmpty) return this;
    final nextMap =
        Map<String, TimetableCoverImage>.from(activePage.subjectImages);
    nextMap.remove(key);
    return _replaceActivePage(
      activePage.copyWith(
        subjectImages: Map<String, TimetableCoverImage>.unmodifiable(nextMap),
      ),
    );
  }

  WeeklyTimetableStore setBlockOverrideImage(
    String blockId,
    TimetableCoverImage image,
  ) {
    if (!image.hasImage) return this;
    final current = activePage;
    final nextBlocks = current.blocks
        .map(
          (b) => b.id == blockId ? b.copyWith(customImageOverride: image) : b,
        )
        .toList(growable: false);
    return _replaceActivePage(current.copyWith(blocks: nextBlocks));
  }

  WeeklyTimetableStore clearBlockOverrideImage(String blockId) {
    final current = activePage;
    final nextBlocks = current.blocks
        .map(
          (b) => b.id == blockId
              ? b.copyWith(clearCustomImageOverride: true)
              : b,
        )
        .toList(growable: false);
    return _replaceActivePage(current.copyWith(blocks: nextBlocks));
  }

  /// 다른 학기/방학/수험 단계의 시간표(수업·설정·제목·과목 공통 사진)를 현재 페이지로 복사한다.
  WeeklyTimetableStore copyPageFrom(
    String sourceKey, {
    required String Function() idGenerator,
  }) {
    final source = pages[sourceKey];
    if (source == null || sourceKey == activeKey) return this;

    final clonedBlocks = source.blocks
        .map((b) => b.copyWith(id: idGenerator()))
        .toList(growable: false);
    final clonedPage = WeeklyTimetablePage(
      pageKey: activeKey,
      title: source.title,
      settings: source.settings.copyWith(),
      subjectImages: Map<String, TimetableCoverImage>.unmodifiable(
        Map<String, TimetableCoverImage>.from(source.subjectImages),
      ),
      blocks: List<WeeklyTimetableBlock>.unmodifiable(clonedBlocks),
    );
    return _replaceActivePage(clonedPage);
  }

  Map<String, dynamic> toJson() {
    final encodedPages = <String, dynamic>{};
    pages.forEach((key, page) {
      encodedPages[key] = page.toJson();
    });
    return <String, dynamic>{
      'activeLevel': activeLevel.name,
      'activeYear': activeYear,
      'activeTerm': activeTerm.name,
      'pages': encodedPages,
    };
  }

  factory WeeklyTimetableStore.fromJson(Map<String, dynamic> json) {
    final rawLevel = json['activeLevel'] as String?;
    final level = TimetableSchoolLevel.values.firstWhere(
      (l) => l.name == rawLevel,
      orElse: () => TimetableSchoolLevel.highSchool,
    );
    final rawYear = (json['activeYear'] as num?)?.toInt() ?? 1;
    final rawTerm = json['activeTerm'] as String?;
    final term = TimetableTerm.values.firstWhere(
      (t) => t.name == rawTerm,
      orElse: () => TimetableTerm.semester1,
    );

    final parsedPages = <String, WeeklyTimetablePage>{};
    final rawPages = json['pages'];
    if (rawPages is Map) {
      rawPages.forEach((key, value) {
        if (key is String && key.isNotEmpty && value is Map) {
          parsedPages[key] = WeeklyTimetablePage.fromJson(
            Map<String, dynamic>.from(value),
            fallbackKey: key,
          );
        }
      });
    }

    return WeeklyTimetableStore(
      activeLevel: level,
      activeYear: rawYear,
      activeTerm: term,
      pages: Map<String, WeeklyTimetablePage>.unmodifiable(parsedPages),
    );
  }
}
