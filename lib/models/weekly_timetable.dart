/// 주간 시간표 학교급 (고등학생 / 대학생).
enum TimetableSchoolLevel {
  highSchool,
  university;

  String get label => this == TimetableSchoolLevel.highSchool ? '고등학생' : '대학생';

  List<int> get years => this == TimetableSchoolLevel.highSchool
      ? const <int>[1, 2, 3]
      : const <int>[1, 2, 3, 4];
}

/// 주간 시간표 학기·방학 구분 (1학기 · 여름방학 · 2학기 · 겨울방학).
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

/// 하루 중 분 단위 시각(0~1440)을 HH:MM으로 포맷한다.
String formatMinuteOfDay(int minute) {
  final clamped = minute.clamp(0, 24 * 60);
  final h = clamped ~/ 60;
  final m = clamped % 60;
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}';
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
}

/// 사용자 지정 교시·수업·쉬는시간·점심시간·표시 시간대 설정.
class TimetableBellSettings {
  TimetableBellSettings({
    int startHour = 9,
    int endHour = 22,
    this.showWeekend = false,
    int firstPeriodStartMinute = 540,
    int classDurationMinutes = 50,
    int breakDurationMinutes = 10,
    this.hasLunchBreak = true,
    int lunchAfterPeriod = 4,
    int lunchDurationMinutes = 60,
  })  : startHour = startHour.clamp(0, 20),
        endHour = endHour.clamp(startHour.clamp(0, 20) + 2, 24),
        firstPeriodStartMinute = firstPeriodStartMinute.clamp(300, 900),
        classDurationMinutes = classDurationMinutes.clamp(10, 180),
        breakDurationMinutes = breakDurationMinutes.clamp(0, 60),
        lunchAfterPeriod = lunchAfterPeriod.clamp(1, 8),
        lunchDurationMinutes = lunchDurationMinutes.clamp(15, 120);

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
      'firstPeriodStartMinute': firstPeriodStartMinute,
      'classDurationMinutes': classDurationMinutes,
      'breakDurationMinutes': breakDurationMinutes,
      'hasLunchBreak': hasLunchBreak,
      'lunchAfterPeriod': lunchAfterPeriod,
      'lunchDurationMinutes': lunchDurationMinutes,
    };
  }

  factory TimetableBellSettings.fromJson(Map<String, dynamic> json) {
    return TimetableBellSettings(
      startHour: (json['startHour'] as num?)?.toInt() ?? 9,
      endHour: (json['endHour'] as num?)?.toInt() ?? 22,
      showWeekend: (json['showWeekend'] as bool?) ?? false,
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
        endMinute = endMinute.clamp(startMinute.clamp(0, 24 * 60 - 10) + 10, 24 * 60),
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

/// 특정 학교급·학년·학기(방학)에 속한 시간표 페이지.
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

/// 전체 주간 시간표 저장소 (고등 1~3학년 + 대학 1~4학년 × 학기·여름방학·2학기·겨울방학).
class WeeklyTimetableStore {
  const WeeklyTimetableStore({
    this.activeLevel = TimetableSchoolLevel.highSchool,
    int activeYear = 1,
    this.activeTerm = TimetableTerm.semester1,
    this.pages = const <String, WeeklyTimetablePage>{},
  }) : activeYear = activeLevel == TimetableSchoolLevel.highSchool
            ? (activeYear < 1 ? 1 : (activeYear > 3 ? 3 : activeYear))
            : (activeYear < 1 ? 1 : (activeYear > 4 ? 4 : activeYear));

  final TimetableSchoolLevel activeLevel;
  final int activeYear;
  final TimetableTerm activeTerm;
  final Map<String, WeeklyTimetablePage> pages;

  static String keyFor(
    TimetableSchoolLevel level,
    int year,
    TimetableTerm term,
  ) {
    final maxYear = level == TimetableSchoolLevel.highSchool ? 3 : 4;
    final safeYear = year.clamp(1, maxYear);
    return '${level.name}_y${safeYear}_${term.name}';
  }

  String get activeKey => keyFor(activeLevel, activeYear, activeTerm);

  WeeklyTimetablePage get activePage =>
      pages[activeKey] ?? WeeklyTimetablePage(pageKey: activeKey);

  WeeklyTimetableStore selectScope({
    TimetableSchoolLevel? level,
    int? year,
    TimetableTerm? term,
  }) {
    final nextLevel = level ?? activeLevel;
    final maxYear = nextLevel == TimetableSchoolLevel.highSchool ? 3 : 4;
    final nextYear = (year ?? activeYear).clamp(1, maxYear);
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
    final current = activePage;
    final exists = current.blocks.any((b) => b.id == block.id);
    final nextBlocks = exists
        ? current.blocks.map((b) => b.id == block.id ? block : b).toList()
        : <WeeklyTimetableBlock>[...current.blocks, block];
    nextBlocks.sort((a, b) {
      final dayCmp = a.dayOfWeek.compareTo(b.dayOfWeek);
      if (dayCmp != 0) return dayCmp;
      return a.startMinute.compareTo(b.startMinute);
    });
    return _replaceActivePage(
      current.copyWith(blocks: List<WeeklyTimetableBlock>.unmodifiable(nextBlocks)),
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
          (b) => b.id == blockId
              ? b.copyWith(customImageOverride: image)
              : b,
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
    final level = rawLevel == TimetableSchoolLevel.university.name
        ? TimetableSchoolLevel.university
        : TimetableSchoolLevel.highSchool;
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
