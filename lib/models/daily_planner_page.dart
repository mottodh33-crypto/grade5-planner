class DailyTaskItem {
  const DailyTaskItem({
    required this.id,
    this.subjectTag = '',
    required this.title,
    this.isDone = false,
  });

  final String id;
  final String subjectTag;
  final String title;
  final bool isDone;

  DailyTaskItem copyWith({
    String? id,
    String? subjectTag,
    String? title,
    bool? isDone,
  }) {
    return DailyTaskItem(
      id: id ?? this.id,
      subjectTag: subjectTag ?? this.subjectTag,
      title: title ?? this.title,
      isDone: isDone ?? this.isDone,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'subjectTag': subjectTag,
      'title': title,
      'isDone': isDone,
    };
  }

  factory DailyTaskItem.fromJson(Map<String, dynamic> json) {
    return DailyTaskItem(
      id: (json['id'] as String?) ?? '',
      subjectTag: (json['subjectTag'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      isDone: (json['isDone'] as bool?) ?? false,
    );
  }
}

class DailyPlannerPage {
  const DailyPlannerPage({
    required this.dateKey,
    this.quote = '',
    this.tasks = const <DailyTaskItem>[],
    this.completedSlots = const <int>[],
  });

  static const int startHour = 6;
  static const int hourCount = 20;
  static const int slotsPerHour = 2;
  static const int totalSlots = hourCount * slotsPerHour;

  final String dateKey;
  final String quote;
  final List<DailyTaskItem> tasks;
  final List<int> completedSlots;

  int get timetableMinutes => completedSlots.length * 30;

  int get completedTaskCount => tasks.where((task) => task.isDone).length;

  bool get isEmpty =>
      quote.trim().isEmpty && tasks.isEmpty && completedSlots.isEmpty;

  bool hasSlot(int slotIndex) => completedSlots.contains(slotIndex);

  DailyPlannerPage toggleTimeSlot(int slotIndex) {
    if (slotIndex < 0 || slotIndex >= totalSlots) {
      return this;
    }
    final next = completedSlots.toSet();
    if (next.contains(slotIndex)) {
      next.remove(slotIndex);
    } else {
      next.add(slotIndex);
    }
    final sorted = next.toList()..sort();
    return copyWith(completedSlots: List<int>.unmodifiable(sorted));
  }

  static int displayHourForRow(int hourRowIndex) {
    final hour24 = startHour + hourRowIndex;
    final mod = hour24 % 12;
    return mod == 0 ? 12 : mod;
  }

  static String slotTooltip(int slotIndex) {
    final hour24 = (startHour + (slotIndex ~/ slotsPerHour)) % 24;
    final isFirstHalf = slotIndex.isEven;
    final startMin = isFirstHalf ? '00' : '30';
    final endHour24 = isFirstHalf ? hour24 : (hour24 + 1) % 24;
    final endMin = isFirstHalf ? '30' : '00';
    final startH = hour24.toString().padLeft(2, '0');
    final endH = endHour24.toString().padLeft(2, '0');
    return '$startH:$startMin ~ $endH:$endMin (30분)';
  }

  DailyPlannerPage copyWith({
    String? dateKey,
    String? quote,
    List<DailyTaskItem>? tasks,
    List<int>? completedSlots,
  }) {
    return DailyPlannerPage(
      dateKey: dateKey ?? this.dateKey,
      quote: quote ?? this.quote,
      tasks: tasks ?? this.tasks,
      completedSlots: completedSlots ?? this.completedSlots,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'dateKey': dateKey,
      'quote': quote,
      'tasks': tasks.map((item) => item.toJson()).toList(),
      'completedSlots': completedSlots,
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

    final rawSlots = json['completedSlots'];
    final slotSet = <int>{};
    if (rawSlots is List) {
      for (final value in rawSlots) {
        if (value is num) {
          final slot = value.toInt();
          if (slot >= 0 && slot < totalSlots) {
            slotSet.add(slot);
          }
        }
      }
    }
    final sortedSlots = slotSet.toList()..sort();

    return DailyPlannerPage(
      dateKey: (json['dateKey'] as String?) ?? fallbackDateKey ?? '',
      quote: (json['quote'] as String?) ?? '',
      tasks: List<DailyTaskItem>.unmodifiable(tasks),
      completedSlots: List<int>.unmodifiable(sortedSlots),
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
