import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 모트모트 감성의 일간 스터디 플래너 시트 카드 (`플래너` 서브탭).
/// - YEAR / MONTH / DAY 분리 헤더 및 날짜 전환
/// - TOTAL TIME (30분 타임테이블 누적)
/// - 오늘의 다짐
/// - 좌측 TASKS(할 일) / 우측 TIMETABLE(06:00~01:00 30분 단위 토글) 2단 시트
class DailyStudySheetCard extends StatelessWidget {
  const DailyStudySheetCard({
    super.key,
    required this.selectedDate,
    required this.isToday,
    required this.page,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onPickDate,
    required this.onJumpToday,
    required this.onEditQuote,
    required this.onAddTask,
    required this.onToggleTask,
    required this.onDeleteTask,
    required this.onToggleTimeSlot,
  });

  final DateTime selectedDate;
  final bool isToday;
  final DailyPlannerPage page;

  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final VoidCallback onPickDate;
  final VoidCallback onJumpToday;
  final VoidCallback onEditQuote;
  final VoidCallback onAddTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;
  final ValueChanged<int> onToggleTimeSlot;

  @override
  Widget build(BuildContext context) {
    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _DateHeaderSection(
            selectedDate: selectedDate,
            isToday: isToday,
            onPrevDate: onPrevDate,
            onNextDate: onNextDate,
            onPickDate: onPickDate,
            onJumpToday: onJumpToday,
          ),
          const SizedBox(height: AppSpacing.elementGap),
          _TimetableTotalBar(timetableMinutes: page.timetableMinutes),
          const SizedBox(height: AppSpacing.elementGap),
          _DailyQuoteStrip(
            quote: page.quote,
            onTap: onEditQuote,
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          _NotebookSpreadGrid(
            page: page,
            onAddTask: onAddTask,
            onToggleTask: onToggleTask,
            onDeleteTask: onDeleteTask,
            onToggleTimeSlot: onToggleTimeSlot,
          ),
        ],
      ),
    );
  }
}

class _DateHeaderSection extends StatelessWidget {
  const _DateHeaderSection({
    required this.selectedDate,
    required this.isToday,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onPickDate,
    required this.onJumpToday,
  });

  final DateTime selectedDate;
  final bool isToday;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final VoidCallback onPickDate;
  final VoidCallback onJumpToday;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final yearText = '${selectedDate.year}년';
    final monthText = '${selectedDate.month.toString().padLeft(2, '0')}월';
    final dayText = '${selectedDate.day.toString().padLeft(2, '0')}일';
    final weekdayText =
        '${englishWeekdayShort(selectedDate)} · ${koreanWeekdayShort(selectedDate)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Row(
                children: <Widget>[
                  Flexible(
                    child: Text(
                      'YEAR / MONTH / DAY',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                  if (!isToday) ...<Widget>[
                    const SizedBox(width: 6),
                    Material(
                      color: palette.primaryTint,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: InkWell(
                        key: const Key('today_jump_button'),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          onJumpToday();
                        },
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          child: Text(
                            '오늘',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            _SmallNavButton(
              key: const Key('prev_day_button'),
              icon: Icons.chevron_left,
              tooltip: '이전 날짜',
              onTap: () {
                HapticFeedback.lightImpact();
                onPrevDate();
              },
            ),
            const SizedBox(width: 4),
            _SmallNavButton(
              key: const Key('pick_date_button'),
              icon: Icons.calendar_today_outlined,
              iconSize: 15,
              tooltip: '날짜 선택',
              onTap: () {
                HapticFeedback.lightImpact();
                onPickDate();
              },
            ),
            const SizedBox(width: 4),
            _SmallNavButton(
              key: const Key('next_day_button'),
              icon: Icons.chevron_right,
              tooltip: '다음 날짜',
              onTap: () {
                HapticFeedback.lightImpact();
                onNextDate();
              },
            ),
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: palette.surface,
          borderRadius: BorderRadius.circular(AppRadius.control),
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              onPickDate();
            },
            borderRadius: BorderRadius.circular(AppRadius.control),
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: palette.border, width: 1),
              ),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      flex: 3,
                      child: _DateSegmentCell(
                        label: 'YEAR',
                        value: yearText,
                        valueKey: const Key('planner_year_text'),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: palette.border,
                    ),
                    Expanded(
                      flex: 2,
                      child: _DateSegmentCell(
                        label: 'MONTH',
                        value: monthText,
                        valueKey: const Key('planner_month_text'),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: palette.border,
                    ),
                    Expanded(
                      flex: 2,
                      child: _DateSegmentCell(
                        label: 'DAY',
                        value: dayText,
                        valueKey: const Key('planner_day_text'),
                      ),
                    ),
                    VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: palette.border,
                    ),
                    Expanded(
                      flex: 2,
                      child: _DateSegmentCell(
                        label: isToday ? 'TODAY' : 'WEEK',
                        value: weekdayText,
                        valueKey: const Key('planner_weekday_text'),
                        highlighted: true,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _DateSegmentCell extends StatelessWidget {
  const _DateSegmentCell({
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
    return Container(
      color: highlighted ? palette.primaryTint : palette.surface,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 9,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: highlighted ? palette.primary : palette.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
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

class _SmallNavButton extends StatelessWidget {
  const _SmallNavButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.iconSize = 18,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border, width: 1),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: iconSize, color: palette.textPrimary),
          ),
        ),
      ),
    );
  }
}

class _TimetableTotalBar extends StatelessWidget {
  const _TimetableTotalBar({required this.timetableMinutes});

  final int timetableMinutes;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final hasTimetable = timetableMinutes > 0;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'TOTAL TIME',
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                    color: palette.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '오른쪽 30분 타임테이블 합계',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.elementGap),
          Text(
            formatTimetableHm(timetableMinutes),
            key: const Key('timetable_total_time'),
            style: AppTextStyles.displayNumeric(context).copyWith(
              fontSize: 22,
              color: hasTimetable ? palette.primary : palette.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DailyQuoteStrip extends StatelessWidget {
  const _DailyQuoteStrip({
    required this.quote,
    required this.onTap,
  });

  final String quote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final trimmed = quote.trim();
    final hasQuote = trimmed.isNotEmpty;

    return Material(
      color: palette.background,
      borderRadius: BorderRadius.circular(AppRadius.control),
      child: InkWell(
        key: const Key('edit_quote_button'),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: palette.border, width: 1),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.edit_note_outlined,
                size: 18,
                color: palette.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '오늘의 다짐',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: palette.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      hasQuote ? trimmed : '탭하여 오늘의 다짐을 적어보세요',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 13,
                        fontWeight: hasQuote ? FontWeight.w600 : FontWeight.w400,
                        color: hasQuote
                            ? palette.textPrimary
                            : palette.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right,
                size: 18,
                color: palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotebookSpreadGrid extends StatelessWidget {
  const _NotebookSpreadGrid({
    required this.page,
    required this.onAddTask,
    required this.onToggleTask,
    required this.onDeleteTask,
    required this.onToggleTimeSlot,
  });

  final DailyPlannerPage page;
  final VoidCallback onAddTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;
  final ValueChanged<int> onToggleTimeSlot;

  static const double _timetableWidth = 112;
  static const double _sheetHeaderHeight = 34;
  static const double _slotRowHeight = 22;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: palette.border, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              child: _TasksNotebookColumn(
                tasks: page.tasks,
                headerHeight: _sheetHeaderHeight,
                onAddTask: onAddTask,
                onToggleTask: onToggleTask,
                onDeleteTask: onDeleteTask,
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: palette.border,
            ),
            SizedBox(
              width: _timetableWidth,
              child: _TimetableNotebookColumn(
                page: page,
                headerHeight: _sheetHeaderHeight,
                rowHeight: _slotRowHeight,
                onToggleTimeSlot: onToggleTimeSlot,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TasksNotebookColumn extends StatelessWidget {
  const _TasksNotebookColumn({
    required this.tasks,
    required this.headerHeight,
    required this.onAddTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  final List<DailyTaskItem> tasks;
  final double headerHeight;
  final VoidCallback onAddTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final trailingBlankLines =
        tasks.isEmpty ? 6 : (tasks.length < 6 ? 6 - tasks.length : 1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: headerHeight,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: palette.background,
            border: Border(
              bottom: BorderSide(color: palette.border, width: 1),
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'TASKS',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.8,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              Material(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: InkWell(
                  key: const Key('add_daily_task_button'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onAddTask();
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    child: Text(
                      '+ 추가',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        if (tasks.isEmpty)
          Material(
            color: palette.surface,
            child: InkWell(
              onTap: () {
                HapticFeedback.lightImpact();
                onAddTask();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 18,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: palette.border.withValues(alpha: 0.7),
                      width: 1,
                    ),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '오늘 끝낼 공부 목록을 추가해 보세요',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '예: 수학 기출 오답, 영단어 Day 3',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        color: palette.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          )
        else
          for (final task in tasks)
            _DailyTaskRow(
              task: task,
              onToggle: () {
                HapticFeedback.lightImpact();
                onToggleTask(task.id);
              },
              onDelete: () {
                HapticFeedback.lightImpact();
                onDeleteTask(task.id);
              },
            ),
        for (int i = 0; i < trailingBlankLines; i++)
          Container(
            height: 28,
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: palette.border.withValues(alpha: 0.55),
                  width: 1,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _DailyTaskRow extends StatelessWidget {
  const _DailyTaskRow({
    required this.task,
    required this.onToggle,
    required this.onDelete,
  });

  final DailyTaskItem task;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final hasTag = task.subjectTag.trim().isNotEmpty;

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          bottom: BorderSide(
            color: palette.border.withValues(alpha: 0.7),
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('toggle_daily_task_${task.id}'),
                onTap: onToggle,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Container(
                          width: 16,
                          height: 16,
                          decoration: BoxDecoration(
                            color: task.isDone
                                ? palette.primary
                                : palette.surface,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: task.isDone
                                  ? palette.primary
                                  : palette.textMuted,
                              width: 1.4,
                            ),
                          ),
                          child: task.isDone
                              ? Icon(
                                  Icons.check,
                                  size: 12,
                                  color: palette.onPrimary,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            if (hasTag) ...<Widget>[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 5,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: task.isDone
                                      ? palette.background
                                      : palette.primaryTint,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  task.subjectTag.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: task.isDone
                                        ? palette.textMuted
                                        : palette.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 3),
                            ],
                            Text(
                              task.title,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: task.isDone
                                    ? palette.textMuted
                                    : palette.textPrimary,
                                decoration: task.isDone
                                    ? TextDecoration.lineThrough
                                    : TextDecoration.none,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          InkWell(
            key: Key('delete_daily_task_${task.id}'),
            onTap: onDelete,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                Icons.close,
                size: 14,
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimetableNotebookColumn extends StatelessWidget {
  const _TimetableNotebookColumn({
    required this.page,
    required this.headerHeight,
    required this.rowHeight,
    required this.onToggleTimeSlot,
  });

  final DailyPlannerPage page;
  final double headerHeight;
  final double rowHeight;
  final ValueChanged<int> onToggleTimeSlot;

  static const double _hourCellWidth = 24;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: headerHeight,
          decoration: BoxDecoration(
            color: palette.background,
            border: Border(
              bottom: BorderSide(color: palette.border, width: 1),
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'TIMETABLE',
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 1),
              Row(
                children: <Widget>[
                  const SizedBox(width: _hourCellWidth),
                  Expanded(
                    child: Center(
                      child: Text(
                        ':00',
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(
                            fontSize: 9,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        ':30',
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(
                            fontSize: 9,
                            color: palette.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        for (int hourIndex = 0;
            hourIndex < DailyPlannerPage.hourCount;
            hourIndex++)
          _TimetableHourRow(
            hourIndex: hourIndex,
            rowHeight: rowHeight,
            hourCellWidth: _hourCellWidth,
            firstHalfDone: page.hasSlot(hourIndex * 2),
            secondHalfDone: page.hasSlot(hourIndex * 2 + 1),
            isLastRow: hourIndex == DailyPlannerPage.hourCount - 1,
            onToggleSlot: onToggleTimeSlot,
          ),
      ],
    );
  }
}

class _TimetableHourRow extends StatelessWidget {
  const _TimetableHourRow({
    required this.hourIndex,
    required this.rowHeight,
    required this.hourCellWidth,
    required this.firstHalfDone,
    required this.secondHalfDone,
    required this.isLastRow,
    required this.onToggleSlot,
  });

  final int hourIndex;
  final double rowHeight;
  final double hourCellWidth;
  final bool firstHalfDone;
  final bool secondHalfDone;
  final bool isLastRow;
  final ValueChanged<int> onToggleSlot;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final firstSlot = hourIndex * 2;
    final secondSlot = firstSlot + 1;
    final displayHour = DailyPlannerPage.displayHourForRow(hourIndex);
    final isSixHourBoundary =
        hourIndex == 6 || hourIndex == 12 || hourIndex == 18;

    return Container(
      height: rowHeight,
      decoration: BoxDecoration(
        border: isLastRow
            ? null
            : Border(
                bottom: BorderSide(
                  color: isSixHourBoundary
                      ? palette.border
                      : palette.border.withValues(alpha: 0.65),
                  width: 1,
                ),
              ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            width: hourCellWidth,
            decoration: BoxDecoration(
              color: palette.background,
              border: Border(
                right: BorderSide(color: palette.border, width: 1),
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              displayHour.toString(),
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
          Expanded(
            child: _TimetableHalfHourCell(
              slotIndex: firstSlot,
              isActive: firstHalfDone,
              isFirstHalf: true,
              mergeAdjacent: firstHalfDone && secondHalfDone,
              onTap: () {
                HapticFeedback.lightImpact();
                onToggleSlot(firstSlot);
              },
            ),
          ),
          Expanded(
            child: _TimetableHalfHourCell(
              slotIndex: secondSlot,
              isActive: secondHalfDone,
              isFirstHalf: false,
              mergeAdjacent: firstHalfDone && secondHalfDone,
              onTap: () {
                HapticFeedback.lightImpact();
                onToggleSlot(secondSlot);
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _TimetableHalfHourCell extends StatelessWidget {
  const _TimetableHalfHourCell({
    required this.slotIndex,
    required this.isActive,
    required this.isFirstHalf,
    required this.mergeAdjacent,
    required this.onTap,
  });

  final int slotIndex;
  final bool isActive;
  final bool isFirstHalf;
  final bool mergeAdjacent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final BorderRadius barRadius;
    final EdgeInsets barMargin;
    if (mergeAdjacent) {
      barRadius = isFirstHalf
          ? const BorderRadius.horizontal(left: Radius.circular(4))
          : const BorderRadius.horizontal(right: Radius.circular(4));
      barMargin = EdgeInsets.only(
        left: isFirstHalf ? 3 : 0,
        right: isFirstHalf ? 0 : 3,
        top: 4,
        bottom: 4,
      );
    } else {
      barRadius = BorderRadius.circular(4);
      barMargin = const EdgeInsets.symmetric(horizontal: 2.5, vertical: 4);
    }

    return Tooltip(
      message: DailyPlannerPage.slotTooltip(slotIndex),
      child: Material(
        color: isActive ? palette.primaryTint : palette.surface,
        child: InkWell(
          key: Key('timetable_slot_$slotIndex'),
          onTap: onTap,
          child: Container(
            decoration: isFirstHalf
                ? BoxDecoration(
                    border: Border(
                      right: BorderSide(
                        color: mergeAdjacent
                            ? palette.primary.withValues(alpha: 0.2)
                            : palette.border.withValues(alpha: 0.55),
                        width: 1,
                      ),
                    ),
                  )
                : null,
            child: isActive
                ? Container(
                    margin: barMargin,
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: 0.85),
                      borderRadius: barRadius,
                    ),
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
