import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_log_entry.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';

/// `W01` 주차 배지와 `일·월·화·수·목·금·토` 7일 스트립, 요일별 기록 점,
/// 그리고 펼쳐지는 주간 요약(주간 공부시간 · 기록 일수 · 할 일 완료 · 막대 그래프)을 제공하는 카드.
class WeeklyStripNavigator extends StatefulWidget {
  const WeeklyStripNavigator({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.dailyPages,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    required this.subjects,
    this.startOnMonday = false,
    required this.onSelectDate,
    required this.onToggleStartOnMonday,
  });

  final DateTime selectedDate;
  final DateTime today;
  final Map<String, DailyPlannerPage> dailyPages;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final List<StudySubject> subjects;
  final bool startOnMonday;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<bool> onToggleStartOnMonday;

  @override
  State<WeeklyStripNavigator> createState() => _WeeklyStripNavigatorState();
}

class _WeeklyStripNavigatorState extends State<WeeklyStripNavigator> {
  bool _showWeeklySummary = false;

  void _toggleWeeklySummary() {
    HapticFeedback.selectionClick();
    setState(() {
      _showWeeklySummary = !_showWeeklySummary;
    });
  }

  String _compactDuration(int minutes) {
    if (minutes <= 0) return '';
    if (minutes < 60) return '${minutes}m';
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1)}h';
  }

  Color? _dominantDotColor({
    required DailyPlannerPage? page,
    required int focusSeconds,
    required bool hasLog,
    required Map<String, StudySubject> subjectLookup,
    required AppPalette palette,
  }) {
    final hasAny =
        (page != null && !page.isEmpty) || focusSeconds > 0 || hasLog;
    if (!hasAny) return null;

    if (page != null && page.slotSubjects.isNotEmpty) {
      final counts = <String, int>{};
      for (final subjectId in page.slotSubjects.values) {
        counts[subjectId] = (counts[subjectId] ?? 0) + 1;
      }
      String? topId;
      var topCount = -1;
      counts.forEach((id, count) {
        if (count > topCount) {
          topCount = count;
          topId = id;
        }
      });
      if (topId != null) {
        if (topId == DailyPlannerPage.defaultSubjectId) {
          return AppHighlighterPalette.colorAt(0);
        }
        final matched = subjectLookup[topId];
        if (matched != null) {
          return AppHighlighterPalette.colorAt(matched.colorIndex);
        }
      }
    }
    return palette.primary;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final selectedNorm = normalizePlannerDate(widget.selectedDate);
    final selectedKey = focusDateKey(selectedNorm);
    final todayKey = focusDateKey(normalizePlannerDate(widget.today));
    final dates = weekDatesFor(
      selectedNorm,
      startOnMonday: widget.startOnMonday,
    );
    final weekCode = formatWeekCode(
      selectedNorm,
      startOnMonday: widget.startOnMonday,
    );

    final subjectLookup = <String, StudySubject>{
      for (final s in widget.subjects) s.id: s,
    };
    final loggedDateKeys = <String>{
      for (final entry in widget.studyLogs) focusDateKey(entry.recordedAt),
    };

    var totalWeekFocusMinutes = 0;
    var totalWeekPlannedMinutes = 0;
    var recordedDayCount = 0;
    var doneTasks = 0;
    var totalTasks = 0;
    var maxDayFocusMinutes = 0;
    final daySummaries = <({
      DateTime date,
      String dateKey,
      int focusMinutes,
      int plannedMinutes,
      Color? dotColor,
    })>[];

    for (final day in dates) {
      final key = focusDateKey(day);
      final page = widget.dailyPages[key];
      final focusSec = widget.dailyFocusSeconds[key] ?? 0;
      final hasLog = loggedDateKeys.contains(key);
      final dotColor = _dominantDotColor(
        page: page,
        focusSeconds: focusSec,
        hasLog: hasLog,
        subjectLookup: subjectLookup,
        palette: palette,
      );
      if (dotColor != null) {
        recordedDayCount += 1;
      }
      final plannedMinutes = page?.timetableMinutes ?? 0;
      final focusMinutes = focusSec ~/ 60;
      totalWeekFocusMinutes += focusMinutes;
      totalWeekPlannedMinutes += plannedMinutes;
      if (focusMinutes > maxDayFocusMinutes) {
        maxDayFocusMinutes = focusMinutes;
      }
      if (page != null) {
        totalTasks += page.tasks.length;
        doneTasks += page.completedTaskCount;
      }
      daySummaries.add((
        date: day,
        dateKey: key,
        focusMinutes: focusMinutes,
        plannedMinutes: plannedMinutes,
        dotColor: dotColor,
      ));
    }

    return FlatCard(
      key: const Key('weekly_strip_navigator'),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Material(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('week_code_badge'),
                  onTap: _toggleWeeklySummary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: palette.primary, width: 1),
                    ),
                    child: Text(
                      weekCode,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: palette.primary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${selectedNorm.year}년 ${selectedNorm.month}월',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.bodySemiBold(context).copyWith(fontSize: 13.5),
                  ),
                ),
              ),
              const SizedBox(width: 4),
              _WeekNavIconButton(
                key: const Key('week_prev_button'),
                icon: Icons.chevron_left,
                tooltip: '이전 주',
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onSelectDate(
                    DateTime(
                      selectedNorm.year,
                      selectedNorm.month,
                      selectedNorm.day - 7,
                    ),
                  );
                },
              ),
              const SizedBox(width: 4),
              _WeekNavIconButton(
                key: const Key('week_next_button'),
                icon: Icons.chevron_right,
                tooltip: '다음 주',
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onSelectDate(
                    DateTime(
                      selectedNorm.year,
                      selectedNorm.month,
                      selectedNorm.day + 7,
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
              Material(
                color: _showWeeklySummary
                    ? palette.primary
                    : palette.background,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('week_summary_toggle'),
                  onTap: _toggleWeeklySummary,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: _showWeeklySummary
                            ? palette.primary
                            : palette.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '주간 요약',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: _showWeeklySummary
                                ? palette.onPrimary
                                : palette.textPrimary,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _showWeeklySummary
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 14,
                          color: _showWeeklySummary
                              ? palette.onPrimary
                              : palette.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              for (var i = 0; i < daySummaries.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 2),
                Expanded(
                  child: _WeekDayCell(
                    key: Key('week_day_cell_${daySummaries[i].dateKey}'),
                    date: daySummaries[i].date,
                    dateKey: daySummaries[i].dateKey,
                    isSelected: daySummaries[i].dateKey == selectedKey,
                    isToday: daySummaries[i].dateKey == todayKey,
                    dotColor: daySummaries[i].dotColor,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onSelectDate(daySummaries[i].date);
                    },
                  ),
                ),
              ],
            ],
          ),
          if (_showWeeklySummary) ...<Widget>[
            const SizedBox(height: 10),
            Divider(height: 1, thickness: 1, color: palette.border),
            const SizedBox(height: 10),
            Column(
              key: const Key('week_summary_panel'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '$weekCode 주간 요약 (${dates.first.month}.${dates.first.day}~${dates.last.month}.${dates.last.day})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.tabular(
                              AppTextStyles.caption(context).copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            '할 일 완료 $doneTasks / $totalTasks개 · 순공은 타이머 측정 기준',
                            key: const Key('week_tasks_done_text'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.tabular(
                              AppTextStyles.caption(context).copyWith(
                                fontSize: 10.5,
                                color: palette.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('week_start_day_toggle'),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          widget.onToggleStartOnMonday(!widget.startOnMonday);
                        },
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(color: palette.border, width: 1),
                          ),
                          child: Text(
                            widget.startOnMonday ? '월~일' : '일~토',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: IntrinsicHeight(
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          flex: 4,
                          child: _WeekSummaryMetric(
                            label: '주간 순공',
                            value: formatTimetableKoreanHm(
                              totalWeekFocusMinutes,
                            ),
                            valueKey: const Key('week_total_time_text'),
                            highlighted: totalWeekFocusMinutes > 0,
                          ),
                        ),
                        Container(width: 1, color: palette.border),
                        Expanded(
                          flex: 4,
                          child: _WeekSummaryMetric(
                            label: '주간 목표',
                            value: formatTimetableKoreanHm(
                              totalWeekPlannedMinutes,
                            ),
                            valueKey: const Key('week_planned_time_text'),
                            highlighted: totalWeekPlannedMinutes > 0,
                          ),
                        ),
                        Container(width: 1, color: palette.border),
                        Expanded(
                          flex: 3,
                          child: _WeekSummaryMetric(
                            label: '기록한 날',
                            value: '$recordedDayCount / 7일',
                            valueKey: const Key('week_recorded_days_text'),
                            highlighted: recordedDayCount > 0,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      for (final item in daySummaries)
                        Expanded(
                          child: InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              widget.onSelectDate(item.date);
                            },
                            borderRadius: BorderRadius.circular(6),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  SizedBox(
                                    height: 14,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        _compactDuration(item.focusMinutes),
                                        style: AppTextStyles.tabular(
                                          AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 9.5,
                                            color: item.dateKey == selectedKey
                                                ? palette.primary
                                                : palette.textMuted,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Container(
                                    height: 40,
                                    alignment: Alignment.bottomCenter,
                                    child: Container(
                                      width: 12,
                                      height: item.focusMinutes == 0 ||
                                              maxDayFocusMinutes == 0
                                          ? 3.0
                                          : math.max(
                                              6.0,
                                              (item.focusMinutes /
                                                      maxDayFocusMinutes) *
                                                  36.0,
                                            ),
                                      decoration: BoxDecoration(
                                        color: item.focusMinutes == 0
                                            ? palette.border
                                            : (item.dateKey == selectedKey
                                                ? palette.primary
                                                : palette.primary
                                                    .withValues(alpha: 0.45)),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    koreanWeekdayShort(item.date),
                                    style: AppTextStyles.caption(context)
                                        .copyWith(
                                      fontSize: 10.5,
                                      fontWeight: item.dateKey == selectedKey
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: item.dateKey == selectedKey
                                          ? palette.primary
                                          : palette.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _WeekNavIconButton extends StatelessWidget {
  const _WeekNavIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border, width: 1),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 17, color: palette.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _WeekDayCell extends StatelessWidget {
  const _WeekDayCell({
    super.key,
    required this.date,
    required this.dateKey,
    required this.isSelected,
    required this.isToday,
    required this.dotColor,
    required this.onTap,
  });

  final DateTime date;
  final String dateKey;
  final bool isSelected;
  final bool isToday;
  final Color? dotColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final Color background;
    final Border? border;
    if (isSelected) {
      background = palette.primary;
      border = null;
    } else if (isToday) {
      background = palette.background;
      border = Border.all(color: palette.primary, width: 1);
    } else {
      background = Colors.transparent;
      border = null;
    }

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: border,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                koreanWeekdayShort(date),
                maxLines: 1,
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 10.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? palette.onPrimary.withValues(alpha: 0.9)
                      : palette.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${date.day}',
                maxLines: 1,
                style: AppTextStyles.tabular(
                  AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? palette.onPrimary
                        : (isToday ? palette.primary : palette.textPrimary),
                  ),
                ),
              ),
              const SizedBox(height: 3),
              if (dotColor != null)
                Container(
                  key: Key('week_day_dot_$dateKey'),
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: isSelected ? palette.onPrimary : dotColor,
                    shape: BoxShape.circle,
                  ),
                )
              else
                const SizedBox(height: 5),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekSummaryMetric extends StatelessWidget {
  const _WeekSummaryMetric({
    required this.label,
    required this.value,
    required this.valueKey,
    this.highlighted = false,
  });

  final String label;
  final String value;
  final Key valueKey;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context).copyWith(fontSize: 10.5),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 13,
                  color: highlighted ? palette.primary : palette.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
