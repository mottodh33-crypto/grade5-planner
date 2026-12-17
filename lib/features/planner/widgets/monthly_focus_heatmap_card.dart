import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';

/// 월간 순공시간 잔디(히트맵) 통계 요약 모델.
class MonthlyFocusStats {
  const MonthlyFocusStats({
    required this.year,
    required this.month,
    required this.daysInMonth,
    required this.totalFocusSeconds,
    required this.activeStudyDays,
    required this.longestMonthlyStreak,
    required this.averageActiveDaySeconds,
  });

  final int year;
  final int month;
  final int daysInMonth;
  final int totalFocusSeconds;
  final int activeStudyDays;
  final int longestMonthlyStreak;
  final int averageActiveDaySeconds;

  /// 일일 순공시간(초)을 0~4 농도 단계로 매핑한다 (0분 · <1h · 1~3h · 3~6h · 6h+).
  static int intensityLevel(int focusSeconds) {
    if (focusSeconds <= 0) return 0;
    if (focusSeconds < 3600) return 1;
    if (focusSeconds < 10800) return 2;
    if (focusSeconds < 21600) return 3;
    return 4;
  }

  factory MonthlyFocusStats.compute({
    required int year,
    required int month,
    required Map<String, int> dailyFocusSeconds,
  }) {
    final daysInMonth = DateTime(year, month + 1, 0).day;
    var totalSeconds = 0;
    var activeDays = 0;
    var currentStreak = 0;
    var longestStreak = 0;

    for (var day = 1; day <= daysInMonth; day++) {
      final key = focusDateKey(DateTime(year, month, day));
      final sec = dailyFocusSeconds[key] ?? 0;
      if (sec > 0) {
        totalSeconds += sec;
        activeDays += 1;
        currentStreak += 1;
        if (currentStreak > longestStreak) {
          longestStreak = currentStreak;
        }
      } else {
        currentStreak = 0;
      }
    }

    return MonthlyFocusStats(
      year: year,
      month: month,
      daysInMonth: daysInMonth,
      totalFocusSeconds: totalSeconds,
      activeStudyDays: activeDays,
      longestMonthlyStreak: longestStreak,
      averageActiveDaySeconds: activeDays > 0 ? totalSeconds ~/ activeDays : 0,
    );
  }
}

/// 열품타·잔디 스타일 월간 공부 시간 색 농도 히트맵 카드.
class MonthlyFocusHeatmapCard extends StatefulWidget {
  const MonthlyFocusHeatmapCard({
    super.key,
    required this.selectedDate,
    required this.today,
    required this.dailyFocusSeconds,
    required this.dailyPages,
    this.startOnMonday = false,
    required this.onSelectDate,
  });

  final DateTime selectedDate;
  final DateTime today;
  final Map<String, int> dailyFocusSeconds;
  final Map<String, DailyPlannerPage> dailyPages;
  final bool startOnMonday;
  final ValueChanged<DateTime> onSelectDate;

  @override
  State<MonthlyFocusHeatmapCard> createState() =>
      _MonthlyFocusHeatmapCardState();
}

class _MonthlyFocusHeatmapCardState extends State<MonthlyFocusHeatmapCard> {
  late int _displayYear;
  late int _displayMonth;
  late DateTime _inspectedDate;

  @override
  void initState() {
    super.initState();
    final norm = normalizePlannerDate(widget.selectedDate);
    _displayYear = norm.year;
    _displayMonth = norm.month;
    _inspectedDate = norm;
  }

  @override
  void didUpdateWidget(covariant MonthlyFocusHeatmapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldNorm = normalizePlannerDate(oldWidget.selectedDate);
    final newNorm = normalizePlannerDate(widget.selectedDate);
    if (oldNorm != newNorm) {
      _displayYear = newNorm.year;
      _displayMonth = newNorm.month;
      _inspectedDate = newNorm;
    }
  }

  void _shiftMonth(int delta) {
    HapticFeedback.selectionClick();
    final shifted = DateTime(_displayYear, _displayMonth + delta, 1);
    final maxDay = DateTime(shifted.year, shifted.month + 1, 0).day;
    final clampedDay = _inspectedDate.day > maxDay ? maxDay : _inspectedDate.day;
    setState(() {
      _displayYear = shifted.year;
      _displayMonth = shifted.month;
      _inspectedDate = DateTime(shifted.year, shifted.month, clampedDay);
    });
  }

  Color _fillColorForLevel(AppPalette palette, int level) {
    switch (level) {
      case 1:
        return palette.primary.withValues(alpha: 0.18);
      case 2:
        return palette.primary.withValues(alpha: 0.40);
      case 3:
        return palette.primary.withValues(alpha: 0.68);
      case 4:
        return palette.primary;
      default:
        return palette.background;
    }
  }

  Color _textColorForLevel(AppPalette palette, int level) {
    if (level >= 3) return palette.onPrimary;
    if (level >= 1) return palette.textPrimary;
    return palette.textSecondary;
  }

  String _microDuration(int seconds) {
    if (seconds <= 0) return '';
    if (seconds < 60) return '<1m';
    if (seconds < 3600) return '${seconds ~/ 60}m';
    final hours = seconds / 3600.0;
    final rounded1 = (hours * 10).round() / 10.0;
    if (rounded1 == rounded1.roundToDouble()) {
      return '${rounded1.toInt()}h';
    }
    return '${rounded1.toStringAsFixed(1)}h';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final stats = MonthlyFocusStats.compute(
      year: _displayYear,
      month: _displayMonth,
      dailyFocusSeconds: widget.dailyFocusSeconds,
    );

    final firstDay = DateTime(_displayYear, _displayMonth, 1);
    final leadingEmpty =
        widget.startOnMonday ? (firstDay.weekday - 1) : (firstDay.weekday % 7);
    final totalGridSlots = leadingEmpty + stats.daysInMonth;
    final rowCount = (totalGridSlots / 7).ceil();
    final weekdayLabels = widget.startOnMonday
        ? const <String>['월', '화', '수', '목', '금', '토', '일']
        : const <String>['일', '월', '화', '수', '목', '금', '토'];

    final todayKey = focusDateKey(normalizePlannerDate(widget.today));
    final inspectedNorm = normalizePlannerDate(_inspectedDate);
    final inspectedKey = focusDateKey(inspectedNorm);
    final inspectedFocus = widget.dailyFocusSeconds[inspectedKey] ?? 0;
    final inspectedTargetMinutes =
        widget.dailyPages[inspectedKey]?.timetableMinutes ?? 0;

    return FlatCard(
      key: const Key('monthly_focus_heatmap_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('월간 공부 잔디', style: AppTextStyles.title(context)),
                    const SizedBox(height: 2),
                    Text(
                      '순공 시간이 많을수록 칸이 진하게 채워져요',
                      style: AppTextStyles.caption(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _MonthNavButton(
                buttonKey: const Key('monthly_heatmap_prev_month'),
                icon: Icons.chevron_left,
                onTap: () => _shiftMonth(-1),
              ),
              const SizedBox(width: 4),
              Text(
                '$_displayYear년 $_displayMonth월',
                key: const Key('monthly_heatmap_month_label'),
                style: AppTextStyles.tabular(
                  AppTextStyles.bodySemiBold(context).copyWith(fontSize: 13.5),
                ),
              ),
              const SizedBox(width: 4),
              _MonthNavButton(
                buttonKey: const Key('monthly_heatmap_next_month'),
                icon: Icons.chevron_right,
                onTap: () => _shiftMonth(1),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: <Widget>[
                  _MonthlyMetricCell(
                    label: '월간 총 순공',
                    valueKey: const Key('monthly_heatmap_total_focus'),
                    value: formatFocusCompactDuration(stats.totalFocusSeconds),
                    highlighted: stats.totalFocusSeconds > 0,
                  ),
                  const SizedBox(width: 8),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: 8),
                  _MonthlyMetricCell(
                    label: '공부한 날',
                    valueKey: const Key('monthly_heatmap_study_days'),
                    value: '${stats.activeStudyDays} / ${stats.daysInMonth}일',
                  ),
                  const SizedBox(width: 8),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: 8),
                  _MonthlyMetricCell(
                    label: '월간 최장 연속',
                    valueKey: const Key('monthly_heatmap_longest_streak'),
                    value: '${stats.longestMonthlyStreak}일',
                    highlighted: stats.longestMonthlyStreak >= 3,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              for (var i = 0; i < weekdayLabels.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 4),
                Expanded(
                  child: Center(
                    child: Text(
                      weekdayLabels[i],
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          for (var row = 0; row < rowCount; row++) ...<Widget>[
            if (row > 0) const SizedBox(height: 4),
            Row(
              children: <Widget>[
                for (var col = 0; col < 7; col++) ...<Widget>[
                  if (col > 0) const SizedBox(width: 4),
                  Expanded(
                    child: Builder(
                      builder: (context) {
                        final gridIndex = row * 7 + col;
                        final dayNum = gridIndex - leadingEmpty + 1;
                        if (dayNum < 1 || dayNum > stats.daysInMonth) {
                          return const SizedBox(height: 40);
                        }
                        final cellDate =
                            DateTime(_displayYear, _displayMonth, dayNum);
                        final cellKey = focusDateKey(cellDate);
                        final sec = widget.dailyFocusSeconds[cellKey] ?? 0;
                        final level = MonthlyFocusStats.intensityLevel(sec);
                        final isInspected = cellKey == inspectedKey;
                        final isToday = cellKey == todayKey;
                        final fill = _fillColorForLevel(palette, level);
                        final textColor = _textColorForLevel(palette, level);
                        final micro = _microDuration(sec);

                        return Material(
                          color: fill,
                          borderRadius: BorderRadius.circular(8),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: Key('monthly_heatmap_day_$cellKey'),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _inspectedDate = cellDate);
                            },
                            borderRadius: BorderRadius.circular(8),
                            child: Container(
                              height: 40,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 2,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isInspected
                                      ? palette.textPrimary
                                      : (isToday
                                          ? palette.primary
                                          : palette.border
                                              .withValues(alpha: 0.45)),
                                  width: isInspected ? 1.6 : (isToday ? 1.2 : 0.8),
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  Text(
                                    '$dayNum',
                                    style: AppTextStyles.tabular(
                                      AppTextStyles.caption(context).copyWith(
                                        fontSize: 11,
                                        height: 1.1,
                                        fontWeight: isInspected || isToday
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: textColor,
                                      ),
                                    ),
                                  ),
                                  if (micro.isNotEmpty)
                                    FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        micro,
                                        style: AppTextStyles.tabular(
                                          AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 9,
                                            height: 1.1,
                                            fontWeight: FontWeight.w700,
                                            color: textColor.withValues(
                                              alpha: level >= 3 ? 0.92 : 0.85,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              Text(
                '0분',
                style: AppTextStyles.caption(context).copyWith(fontSize: 10.5),
              ),
              const SizedBox(width: 6),
              for (var level = 0; level <= 4; level++) ...<Widget>[
                Container(
                  width: 12,
                  height: 12,
                  margin: const EdgeInsets.only(right: 3),
                  decoration: BoxDecoration(
                    color: _fillColorForLevel(palette, level),
                    borderRadius: BorderRadius.circular(3),
                    border: Border.all(
                      color: palette.border.withValues(alpha: 0.6),
                      width: 0.7,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 3),
              Text(
                '6h+',
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(fontSize: 10.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            key: const Key('monthly_heatmap_inspected_bar'),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${inspectedNorm.month}월 ${inspectedNorm.day}일 (${koreanWeekdayShort(inspectedNorm)}) · 순공 ${formatFocusHms(inspectedFocus)}${inspectedTargetMinutes > 0 ? ' · 목표 ${formatTimetableHm(inspectedTargetMinutes)}' : ''}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('monthly_heatmap_jump_button'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onSelectDate(inspectedNorm);
                    },
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(color: palette.border, width: 1),
                      ),
                      child: Text(
                        '플래너 보기',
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
        ],
      ),
    );
  }
}

class _MonthNavButton extends StatelessWidget {
  const _MonthNavButton({
    required this.buttonKey,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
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
          child: Icon(icon, size: 16, color: palette.textPrimary),
        ),
      ),
    );
  }
}

class _MonthlyMetricCell extends StatelessWidget {
  const _MonthlyMetricCell({
    required this.label,
    required this.valueKey,
    required this.value,
    this.highlighted = false,
  });

  final String label;
  final Key valueKey;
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
              key: valueKey,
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
