import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/pressable_scale.dart';

/// `통계` 서브탭 상단 과목별 순공 분포 및 최근 7일 추이 요약 카드.
class StudyStatsCard extends StatefulWidget {
  const StudyStatsCard({
    super.key,
    required this.subjects,
    required this.dailyFocusSeconds,
    required this.selectedDate,
    required this.selectedDateFocusSeconds,
    required this.timetableMinutes,
  });

  final List<StudySubject> subjects;
  final Map<String, int> dailyFocusSeconds;
  final DateTime selectedDate;
  final int selectedDateFocusSeconds;
  final int timetableMinutes;

  @override
  State<StudyStatsCard> createState() => _StudyStatsCardState();
}

class _StudyStatsCardState extends State<StudyStatsCard> {
  int _selectedDayIndex = 6;

  @override
  void didUpdateWidget(covariant StudyStatsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (normalizePlannerDate(oldWidget.selectedDate) !=
        normalizePlannerDate(widget.selectedDate)) {
      _selectedDayIndex = 6;
    }
  }

  int get _totalAllTimeSeconds {
    var sumDaily = 0;
    for (final sec in widget.dailyFocusSeconds.values) {
      if (sec > 0) sumDaily += sec;
    }
    var sumSubjects = 0;
    for (final s in widget.subjects) {
      if (s.focusSeconds > 0) sumSubjects += s.focusSeconds;
    }
    return math.max(sumDaily, sumSubjects);
  }

  String _compactBarLabel(int seconds) {
    if (seconds <= 0) return '';
    if (seconds < 60) return '${seconds}s';
    final minutes = seconds ~/ 60;
    if (minutes < 60) return '${minutes}m';
    final hours = minutes / 60.0;
    return '${hours.toStringAsFixed(1)}h';
  }

  String _formatDayDelta(int diffSeconds) {
    if (diffSeconds == 0) return '— 전일과 동일';
    final sign = diffSeconds > 0 ? '▲ +' : '▼ -';
    final absSec = diffSeconds.abs();
    if (absSec < 60) return '$sign$absSec초 전일 대비';
    final mins = absSec ~/ 60;
    return '$sign${formatDurationMinutesKorean(mins)} 전일 대비';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final totalAllTime = _totalAllTimeSeconds;

    final sortedSubjects = List<StudySubject>.from(widget.subjects)
      ..sort((a, b) => b.focusSeconds.compareTo(a.focusSeconds));
    var totalSubjectFocus = 0;
    var maxSubjectFocus = 0;
    for (final subject in sortedSubjects) {
      totalSubjectFocus += subject.focusSeconds;
      if (subject.focusSeconds > maxSubjectFocus) {
        maxSubjectFocus = subject.focusSeconds;
      }
    }

    final normalizedSelected = normalizePlannerDate(widget.selectedDate);
    final last7Days = List<DateTime>.generate(
      7,
      (index) => normalizedSelected.subtract(Duration(days: 6 - index)),
    );
    var max7DaySeconds = 0;
    for (final day in last7Days) {
      final sec = widget.dailyFocusSeconds[focusDateKey(day)] ?? 0;
      if (sec > max7DaySeconds) {
        max7DaySeconds = sec;
      }
    }

    final safeDayIndex = _selectedDayIndex.clamp(0, last7Days.length - 1);
    final inspectedDay = last7Days[safeDayIndex];
    final inspectedSec =
        widget.dailyFocusSeconds[focusDateKey(inspectedDay)] ?? 0;
    final prevDay = inspectedDay.subtract(const Duration(days: 1));
    final prevSec = widget.dailyFocusSeconds[focusDateKey(prevDay)] ?? 0;
    final deltaSec = inspectedSec - prevSec;
    final tooltipAlignX =
        (-1.0 + 2.0 * (safeDayIndex / (last7Days.length - 1)))
            .clamp(-0.88, 0.88);

    return FlatCard(
      key: const Key('study_stats_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('순공 시간 통계', style: AppTextStyles.title(context)),
          const SizedBox(height: AppSpacing.cardPadding),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: <Widget>[
                  _SummaryMetricCell(
                    label: '선택일 순공',
                    value: formatFocusHms(widget.selectedDateFocusSeconds),
                    highlighted: widget.selectedDateFocusSeconds > 0,
                  ),
                  const SizedBox(width: AppSpacing.innerGap),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: AppSpacing.innerGap),
                  _SummaryMetricCell(
                    label: '누적 총 순공',
                    value: formatFocusHms(totalAllTime),
                  ),
                  const SizedBox(width: AppSpacing.innerGap),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: AppSpacing.innerGap),
                  _SummaryMetricCell(
                    label: '오늘 목표',
                    value: formatTimetableHm(widget.timetableMinutes),
                    highlighted: widget.timetableMinutes > 0,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Text('과목별 누적 순공 비율', style: AppTextStyles.bodySemiBold(context)),
          const SizedBox(height: AppSpacing.innerGap),
          if (sortedSubjects.isEmpty)
            Text(
              '과목을 추가하고 타이머로 공부하면 과목별 시간 분포가 표시됩니다.',
              style: AppTextStyles.caption(context),
            )
          else ...<Widget>[
            for (var i = 0; i < sortedSubjects.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(height: AppSpacing.innerGap),
              _SubjectBreakdownRow(
                subject: sortedSubjects[i],
                totalSubjectFocus: totalSubjectFocus,
                maxSubjectFocus: maxSubjectFocus,
              ),
            ],
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          Text('최근 7일 순공 추이', style: AppTextStyles.bodySemiBold(context)),
          const SizedBox(height: AppSpacing.innerGap),
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment(tooltipAlignX, 0.0),
            child: Container(
              key: const Key('stats_7day_tooltip'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: palette.primary, width: 1),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${inspectedDay.month}/${inspectedDay.day} (${koreanWeekdayShort(inspectedDay)}) · ${formatFocusCompactDuration(inspectedSec)}',
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    _formatDayDelta(deltaSec),
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: deltaSec > 0
                            ? palette.primary
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.innerGap),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List<Widget>.generate(last7Days.length, (index) {
                final day = last7Days[index];
                final sec = widget.dailyFocusSeconds[focusDateKey(day)] ?? 0;
                final isSelected = index == safeDayIndex;
                final ratio = max7DaySeconds == 0 ? 0.0 : sec / max7DaySeconds;
                final barHeight = sec == 0 ? 4.0 : math.max(8.0, ratio * 58.0);

                return Expanded(
                  child: PressableScale(
                    pressedScale: 0.94,
                    child: GestureDetector(
                      key: Key('stats_7day_bar_$index'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedDayIndex = index);
                      },
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          SizedBox(
                            height: 16,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                _compactBarLabel(sec),
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context).copyWith(
                                    fontSize: 10,
                                    color: isSelected
                                        ? palette.primary
                                        : palette.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 60,
                            alignment: Alignment.bottomCenter,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 240),
                              curve: Curves.easeOutCubic,
                              width: 14,
                              height: barHeight,
                              decoration: BoxDecoration(
                                color: sec == 0
                                    ? palette.border
                                    : (isSelected
                                        ? palette.primary
                                        : palette.primary
                                            .withValues(alpha: 0.45)),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            koreanWeekdayShort(day),
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? palette.primary
                                  : palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetricCell extends StatelessWidget {
  const _SummaryMetricCell({
    required this.label,
    required this.value,
    this.highlighted = false,
  });

  final String label;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context).copyWith(fontSize: 11),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 14,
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

class _SubjectBreakdownRow extends StatelessWidget {
  const _SubjectBreakdownRow({
    required this.subject,
    required this.totalSubjectFocus,
    required this.maxSubjectFocus,
  });

  final StudySubject subject;
  final int totalSubjectFocus;
  final int maxSubjectFocus;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = AppHighlighterPalette.colorAt(subject.colorIndex);
    final percent = totalSubjectFocus == 0
        ? 0
        : ((subject.focusSeconds / totalSubjectFocus) * 100).round();
    final barFactor =
        maxSubjectFocus == 0 ? 0.0 : (subject.focusSeconds / maxSubjectFocus);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                subject.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySemiBold(context),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$percent% · ${formatFocusHms(subject.focusSeconds)}',
              style: AppTextStyles.tabular(AppTextStyles.caption(context)),
            ),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          height: 6,
          width: double.infinity,
          decoration: BoxDecoration(
            color: palette.border,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          clipBehavior: Clip.antiAlias,
          child: Align(
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: barFactor.clamp(0.0, 1.0),
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
