import 'dart:collection';
import 'dart:math' as math;

class DailyTaskItem {
  const DailyTaskItem({
    required this.id,
    this.subjectId = '',
    this.subjectTag = '',
    required this.title,
    this.isDone = false,
  });

  final String id;
  final String subjectId;
  final String subjectTag;
  final String title;
  final bool isDone;

  DailyTaskItem copyWith({
    String? id,
    String? subjectId,
    String? subjectTag,
    String? title,
    bool? isDone,
  }) {
    return DailyTaskItem(
      id: id ?? this.id,
      subjectId: subjectId ?? this.subjectId,
      subjectTag: subjectTag ?? this.subjectTag,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'subjectId': subjectId,
      'subjectTag': subjectTag,
      'title': title,
      'isDone': isDone,
    };
  }

  factory DailyTaskItem.fromJson(Map<String, dynamic> json) {
    return DailyTaskItem(
      id: (json['id'] as String?) ?? '',
      subjectId: (json['subjectId'] as String?) ?? '',
      subjectTag: (json['subjectTag'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      isDone: (json['isDone'] as bool?) ?? false,
    );
  }
}

/// 타임테이블 상에서 같은 과목으로 연속 칠해진 시간 구간.
class TimetableBlockSpan {
  const TimetableBlockSpan({
    required this.startSlot,
    required this.endSlotInclusive,
    required this.subjectId,
  });

  final int startSlot;
  final int endSlotInclusive;
  final String subjectId;

  int get slotCount => endSlotInclusive - startSlot + 1;

  int get durationMinutes => slotCount * DailyPlannerPage.minutesPerSlot;

  String get timeRangeLabel =>
      '${DailyPlannerPage.formatSlotStart(startSlot)}~${DailyPlannerPage.formatSlotEnd(endSlotInclusive)}';

  String formatBadgeLabel(String subjectName) {
    final safeName = subjectName.trim().isEmpty ? '기본 학습' : subjectName.trim();
    return '$timeRangeLabel · $safeName (${formatDurationMinutesKorean(durationMinutes)})';
  }

  @override
  bool operator ==(Object other) {
    return other is TimetableBlockSpan &&
        other.startSlot == startSlot &&
        other.endSlotInclusive == endSlotInclusive &&
        other.subjectId == subjectId;
  }

  @override
  int get hashCode => Object.hash(startSlot, endSlotInclusive, subjectId);
}

class DailyPlannerPage {
  const DailyPlannerPage({
    required this.dateKey,
    this.quote = '',
    this.tasks = const <DailyTaskItem>[],
    this.slotSubjects = const <int, String>{},
    this.focusSlots = const <int, String>{},
  });

  static const int startHour = 6;
  static const int defaultVisibleHourCount = 19; // 06시 ~ 24시
  static const int hourCount = 24; // 06~24, 01~05
  static const int slotsPerHour = 6; // 1칸 = 10분
  static const int minutesPerSlot = 10;
  static const int totalSlots = hourCount * slotsPerHour; // 144
  static const int defaultVisibleSlots =
      defaultVisibleHourCount * slotsPerHour; // 114
  static const String defaultSubjectId = '__default__';

  final String dateKey;
  final String quote;
  final List<DailyTaskItem> tasks;

  /// 목표(계획) 타임테이블: Key 0~143 (06:00부터 10분 단위 선형 인덱스), Value: subjectId
  final Map<int, String> slotSubjects;

  /// 타이머로만 자동 기록되는 실제 순공 타임테이블: Key 0~143, Value: subjectId
  final Map<int, String> focusSlots;

  int get timetableMinutes => slotSubjects.length * minutesPerSlot;

  int get plannedMinutes => timetableMinutes;

  int get focusSlotMinutes => focusSlots.length * minutesPerSlot;

  int get completedTaskCount => tasks.where((task) => task.isDone).length;

  bool get isEmpty =>
      quote.trim().isEmpty &&
      tasks.isEmpty &&
      slotSubjects.isEmpty &&
      focusSlots.isEmpty;

  bool get hasDawnSlots =>
      slotSubjects.keys.any((slot) => slot >= defaultVisibleSlots);

  int get dawnMinutes =>
      slotSubjects.keys.where((slot) => slot >= defaultVisibleSlots).length *
      minutesPerSlot;

  bool get hasFocusDawnSlots =>
      focusSlots.keys.any((slot) => slot >= defaultVisibleSlots);

  int get focusDawnMinutes =>
      focusSlots.keys.where((slot) => slot >= defaultVisibleSlots).length *
      minutesPerSlot;

  bool get hasAnyDawnSlots => hasDawnSlots || hasFocusDawnSlots;

  int get matchedSlotsCount {
    var count = 0;
    for (final slot in slotSubjects.keys) {
      if (focusSlots.containsKey(slot)) {
        count++;
      }
    }
    return count;
  }

  int get plannedOnlySlotsCount => slotSubjects.length - matchedSlotsCount;

  int get extraFocusSlotsCount => focusSlots.length - matchedSlotsCount;

  int get matchedMinutes => matchedSlotsCount * minutesPerSlot;

  int get plannedOnlyMinutes => plannedOnlySlotsCount * minutesPerSlot;

  int get extraFocusMinutes => extraFocusSlotsCount * minutesPerSlot;

  int get planAdherencePercent => slotSubjects.isEmpty
      ? 0
      : ((matchedSlotsCount * 100) / slotSubjects.length).round().clamp(0, 100);

  String? subjectIdAtSlot(int slotIndex) => slotSubjects[slotIndex];

  bool hasSlot(int slotIndex) => slotSubjects.containsKey(slotIndex);

  TimetableBlockSpan? spanAtSlot(int slotIndex) =>
      _contiguousSpanAt(slotSubjects, slotIndex);

  TimetableBlockSpan? focusSpanAtSlot(int slotIndex) =>
      _contiguousSpanAt(focusSlots, slotIndex);

  TimetableBlockSpan? _contiguousSpanAt(
    Map<int, String> source,
    int slotIndex,
  ) {
    final id = source[slotIndex];
    if (id == null) return null;

    var start = slotIndex;
    while (start > 0 && source[start - 1] == id) {
      start--;
    }
    var end = slotIndex;
    while (end < totalSlots - 1 && source[end + 1] == id) {
      end++;
    }
    return TimetableBlockSpan(
      startSlot: start,
      endSlotInclusive: end,
      subjectId: id,
    );
  }

  DailyPlannerPage withFocusSlots(Map<int, String> next) {
    final sorted = SplayTreeMap<int, String>();
    next.forEach((key, value) {
      final trimmed = value.trim();
      if (key >= 0 && key < totalSlots && trimmed.isNotEmpty) {
        sorted[key] = trimmed;
      }
    });
    return copyWith(focusSlots: Map<int, String>.unmodifiable(sorted));
  }

  DailyPlannerPage addFocusSlots(
    Iterable<int> slotIndices,
    String subjectId,
  ) {
    final trimmed = subjectId.trim();
    if (trimmed.isEmpty) return this;
    final next = Map<int, String>.from(focusSlots);
    for (final slot in slotIndices) {
      if (slot >= 0 && slot < totalSlots) {
        next[slot] = trimmed;
      }
    }
    return withFocusSlots(next);
  }

  /// 시험 실전(`csat_*`) 슬롯을 순공 비교 뷰에 포함하거나 제외한다(저장 원본은 유지).
  DailyPlannerPage filterExamFocusSlots({required bool includeExam}) {
    if (includeExam || focusSlots.isEmpty) return this;
    final filtered = <int, String>{};
    focusSlots.forEach((slot, subjectId) {
      if (!subjectId.startsWith('csat_')) {
        filtered[slot] = subjectId;
      }
    });
    return withFocusSlots(filtered);
  }

  DailyPlannerPage withSlotSubjects(Map<int, String> next) {
    final sorted = SplayTreeMap<int, String>();
    next.forEach((key, value) {
      final trimmed = value.trim();
      if (key >= 0 && key < totalSlots && trimmed.isNotEmpty) {
        sorted[key] = trimmed;
      }
    });
    return copyWith(slotSubjects: Map<int, String>.unmodifiable(sorted));
  }

  DailyPlannerPage paintSlots(Iterable<int> slotIndices, String subjectId) {
    final trimmed = subjectId.trim();
    if (trimmed.isEmpty) return this;
    final next = Map<int, String>.from(slotSubjects);
    for (final slot in slotIndices) {
      if (slot >= 0 && slot < totalSlots) {
        next[slot] = trimmed;
      }
    }
    return withSlotSubjects(next);
  }

  DailyPlannerPage eraseSlots(Iterable<int> slotIndices) {
    final next = Map<int, String>.from(slotSubjects);
    for (final slot in slotIndices) {
      next.remove(slot);
    }
    return withSlotSubjects(next);
  }

  DailyPlannerPage paintLinearRange(
    int startSlot,
    int endSlot,
    String? subjectId,
  ) {
    final from = math.min(startSlot, endSlot).clamp(0, totalSlots - 1);
    final to = math.max(startSlot, endSlot).clamp(0, totalSlots - 1);
    final next = Map<int, String>.from(slotSubjects);
    final trimmed = subjectId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      for (var i = from; i <= to; i++) {
        next.remove(i);
      }
    } else {
      for (var i = from; i <= to; i++) {
        next[i] = trimmed;
      }
    }
    return withSlotSubjects(next);
  }

  /// 행 인덱스(0~23)를 '06'~'24', '01'~'05' 라벨로 변환한다.
  static String hourLabelForRow(int hourRowIndex) {
    final raw = startHour + hourRowIndex;
    if (raw == 24) return '24';
    return (raw % 24).toString().padLeft(2, '0');
  }

  static String formatSlotStart(int slotIndex) {
    final totalMinFrom06 = slotIndex.clamp(0, totalSlots) * minutesPerSlot;
    final hour24 = (startHour + (totalMinFrom06 ~/ 60)) % 24;
    final min = totalMinFrom06 % 60;
    return '${hour24.toString().padLeft(2, '0')}:${min.toString().padLeft(2, '0')}';
  }

  static String formatSlotEnd(int slotIndex) {
    return formatSlotStart(slotIndex + 1);
  }

  static int slotIndexForDateTime(DateTime dt) {
    final shiftedHour = (dt.hour - startHour + 24) % 24;
    final tenMin = dt.minute ~/ minutesPerSlot;
    return shiftedHour * slotsPerHour + tenMin;
  }

  static String _dateKey(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// 순공 타이머 실행 구간 목록을 날짜별 10분 타임테이블 슬롯 인덱스 집합으로 매핑한다.
  static Map<String, Set<int>> computeSlotsByDateForIntervals(
    List<({DateTime start, DateTime end})> intervals,
  ) {
    final result = <String, Set<int>>{};
    for (final interval in intervals) {
      final start = interval.start;
      final end = interval.end;
      if (end.isBefore(start)) continue;

      final effectiveEnd =
          end.isAfter(start) ? end.subtract(const Duration(microseconds: 1)) : start;
      var activeDateKey = _dateKey(start);
      final startedInDaytime = start.hour >= startHour;
      var cursor = DateTime(
        start.year,
        start.month,
        start.day,
        start.hour,
        (start.minute ~/ minutesPerSlot) * minutesPerSlot,
      );

      var guard = 0;
      while (!cursor.isAfter(effectiveEnd) && guard < 1440) {
        guard++;
        if (cursor.hour == startHour &&
            cursor.minute == 0 &&
            (cursor.day != start.day ||
                cursor.month != start.month ||
                cursor.year != start.year)) {
          activeDateKey = _dateKey(cursor);
        } else if (!startedInDaytime &&
            cursor.hour >= startHour &&
            cursor.day == start.day) {
          activeDateKey = _dateKey(cursor);
        }

        result
            .putIfAbsent(activeDateKey, () => <int>{})
            .add(slotIndexForDateTime(cursor));
        cursor = cursor.add(const Duration(minutes: minutesPerSlot));
      }
    }
    return result;
  }

  DailyPlannerPage copyWith({
    String? dateKey,
    String? quote,
    List<DailyTaskItem>? tasks,
    Map<int, String>? slotSubjects,
    Map<int, String>? focusSlots,
  }) {
    return DailyPlannerPage(
      dateKey: dateKey ?? this.dateKey,
      quote: quote ?? this.quote,
      tasks: tasks ?? this.tasks,
      slotSubjects: slotSubjects ?? this.slotSubjects,
      focusSlots: focusSlots ?? this.focusSlots,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'dateKey': dateKey,
      'quote': quote,
      'tasks': tasks.map((item) => item.toJson()).toList(),
      'slotSubjects': <String, String>{
        for (final entry in slotSubjects.entries) '${entry.key}': entry.value,
      },
      'focusSlots': <String, String>{
        for (final entry in focusSlots.entries) '${entry.key}': entry.value,
      },
    };
  }

  factory DailyPlannerPage.fromJson(
    Map<String, dynamic> json, {
    String? fallbackDateKey,
  }) {
    final rawTasks = json['tasks'];
    final tasks = <DailyTaskItem>[];
    if (rawTasks is List) {
      for (final item in rawTasks) {
        if (item is Map<String, dynamic>) {
          tasks.add(DailyTaskItem.fromJson(item));
        } else if (item is Map) {
          tasks.add(
            DailyTaskItem.fromJson(Map<String, dynamic>.from(item)),
          );
        }
      }
    }

    final parsedSlots = SplayTreeMap<int, String>();
    final rawSlotSubjects = json['slotSubjects'];
    if (rawSlotSubjects is Map) {
      rawSlotSubjects.forEach((key, value) {
        final index = int.tryParse(key.toString());
        final subjectId = value is String ? value.trim() : '';
        if (index != null &&
            index >= 0 &&
            index < totalSlots &&
            subjectId.isNotEmpty) {
          parsedSlots[index] = subjectId;
        }
      });
    } else {
      // 기존 v1 30분 단위(0~39) completedSlots 데이터를 10분 단위(3칸)로 무손실 마이그레이션
      final rawSlots = json['completedSlots'];
      if (rawSlots is List) {
        for (final value in rawSlots) {
          if (value is num) {
            final slot30 = value.toInt();
            if (slot30 >= 0 && slot30 < 40) {
              for (var offset = 0; offset < 3; offset++) {
                final tenSlot = slot30 * 3 + offset;
                if (tenSlot < totalSlots) {
                  parsedSlots[tenSlot] = defaultSubjectId;
                }
              }
            }
          }
        }
      }
    }

    final parsedFocusSlots = SplayTreeMap<int, String>();
    final rawFocusSlots = json['focusSlots'];
    if (rawFocusSlots is Map) {
      rawFocusSlots.forEach((key, value) {
        final index = int.tryParse(key.toString());
        final subjectId = value is String ? value.trim() : '';
        if (index != null &&
            index >= 0 &&
            index < totalSlots &&
            subjectId.isNotEmpty) {
          parsedFocusSlots[index] = subjectId;
        }
      });
    }

    return DailyPlannerPage(
      dateKey: (json['dateKey'] as String?) ?? fallbackDateKey ?? '',
      quote: (json['quote'] as String?) ?? '',
      tasks: List<DailyTaskItem>.unmodifiable(tasks),
      slotSubjects: Map<int, String>.unmodifiable(parsedSlots),
      focusSlots: Map<int, String>.unmodifiable(parsedFocusSlots),
    );
  }
}

String formatTimetableHm(int totalMinutes) {
  final safe = totalMinutes < 0 ? 0 : totalMinutes;
  final hours = safe ~/ 60;
  final minutes = safe % 60;
  final h = hours.toString().padLeft(2, '0');
  final m = minutes.toString().padLeft(2, '0');
  return '${h}H ${m}M';
}

String formatTimetableKoreanHm(int totalMinutes) {
  final safe = totalMinutes < 0 ? 0 : totalMinutes;
  final hours = safe ~/ 60;
  final minutes = safe % 60;
  final h = hours.toString().padLeft(2, '0');
  final m = minutes.toString().padLeft(2, '0');
  return '$h시간 $m분';
}

String formatDurationMinutesKorean(int minutes) {
  final safe = minutes < 0 ? 0 : minutes;
  if (safe < 60) return '$safe분';
  final h = safe ~/ 60;
  final m = safe % 60;
  if (m == 0) return '$h시간';
  return '$h시간 $m분';
}

String formatPlannerFullDate(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year}년 $month월 $day일 (${koreanWeekdayShort(date)})';
}

String koreanWeekdayShort(DateTime date) {
  const labels = <String>['월', '화', '수', '목', '금', '토', '일'];
  return labels[date.weekday - 1];
}

String englishWeekdayShort(DateTime date) {
  const labels = <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
  return labels[date.weekday - 1];
}

DateTime normalizePlannerDate(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

/// 해당 날짜가 속한 주의 시작일(일~토 기준 일요일, 월~일 옵션 시 월요일)을 반환한다.
DateTime weekStartDate(DateTime date, {bool startOnMonday = false}) {
  final d = normalizePlannerDate(date);
  final offset = startOnMonday ? (d.weekday - 1) : (d.weekday % 7);
  return DateTime(d.year, d.month, d.day - offset);
}

/// 해당 날짜가 속한 한 주 7일의 날짜 목록을 반환한다.
List<DateTime> weekDatesFor(DateTime date, {bool startOnMonday = false}) {
  final start = weekStartDate(date, startOnMonday: startOnMonday);
  return List<DateTime>.generate(
    7,
    (index) => DateTime(start.year, start.month, start.day + index),
    growable: false,
  );
}

/// 연중 몇 번째 주차인지(1~53, 1월 1일이 속한 주 = 1)를 계산한다.
int weekNumberOfYear(DateTime date, {bool startOnMonday = false}) {
  final firstWeekStart =
      weekStartDate(DateTime(date.year, 1, 1), startOnMonday: startOnMonday);
  final thisWeekStart = weekStartDate(date, startOnMonday: startOnMonday);
  final firstUtc =
      DateTime.utc(firstWeekStart.year, firstWeekStart.month, firstWeekStart.day);
  final thisUtc =
      DateTime.utc(thisWeekStart.year, thisWeekStart.month, thisWeekStart.day);
  final daysDiff = thisUtc.difference(firstUtc).inDays;
  return daysDiff < 0 ? 1 : (daysDiff ~/ 7) + 1;
}

/// 'W01' ~ 'W53' 형식의 주차 코드를 반환한다.
String formatWeekCode(DateTime date, {bool startOnMonday = false}) {
  final week = weekNumberOfYear(date, startOnMonday: startOnMonday);
  return 'W${week.toString().padLeft(2, '0')}';
}
