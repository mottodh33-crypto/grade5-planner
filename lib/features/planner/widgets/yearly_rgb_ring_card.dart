import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_log_entry.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/yearly_rgb_palette.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/pressable_scale.dart';

/// 365(또는 366)일 여정을 중복 없는 360° RGB 스펙트럼 호로 그리는 오리지널 원형 차트 페인터.
class YearlyRgbWheelPainter extends CustomPainter {
  const YearlyRgbWheelPainter({
    required this.totalDays,
    required this.recordedDays,
    required this.trackColor,
    required this.tickColor,
    required this.selectedDotColor,
    this.range,
    this.inspectedDayOfRange,
    this.ringWidth = 16,
    this.showMonthLabels = true,
  });

  final int totalDays;
  final Set<int> recordedDays;
  final Color trackColor;
  final Color tickColor;
  final Color selectedDotColor;
  final StudyJourneyRange? range;
  final int? inspectedDayOfRange;
  final double ringWidth;
  final bool showMonthLabels;

  @override
  void paint(Canvas canvas, Size size) {
    final safeTotal = totalDays < 1 ? 365 : totalDays;
    final center = Offset(size.width / 2, size.height / 2);
    final outerMargin = showMonthLabels ? 22.0 : 4.0;
    final radius = math.max(
      1.0,
      math.min(size.width, size.height) / 2 - ringWidth / 2 - outerMargin,
    );
    final innerR = math.max(1.0, radius - ringWidth / 2);
    final outerR = radius + ringWidth / 2;
    final unitSweep = (2 * math.pi) / safeTotal;
    final rect = Rect.fromCircle(center: center, radius: radius);

    // 1) 부드러운 기본 트랙 링
    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth
      ..strokeCap = StrokeCap.butt;
    canvas.drawCircle(center, radius, trackPaint);

    // 2) 기록된 날마다 고유 RGB 색상 아크 채움 (이중 검은 테두리 없음)
    final drawSweep = safeTotal <= 1 ? 2 * math.pi : unitSweep + 0.0025;
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth
      ..strokeCap = StrokeCap.butt;

    for (final day in recordedDays) {
      if (day < 1 || day > safeTotal) continue;
      final startAngle = -math.pi / 2 + ((day - 1) * unitSweep);
      arcPaint.color = uniqueRgbColorForDayOfYear(day, totalDays: safeTotal);
      canvas.drawArc(rect, startAngle, drawSweep, false, arcPaint);
    }

    // 3) 여정 시작일 기준 12개월 경계 눈금 & 링 바깥쪽 월 숫자 표시
    final activeRange = range;
    if (showMonthLabels && activeRange != null) {
      final tickPaint = Paint()
        ..color = tickColor.withValues(alpha: 0.42)
        ..strokeWidth = 1.0;
      final labelR = outerR + 13.0;

      final buckets = <(int month, int startIdx0, int endIdx0)>[];
      var currentMonth = activeRange.dateForDayIndex(1).month;
      var bucketStart = 0;
      for (var i = 0; i < safeTotal; i++) {
        final month = activeRange.dateForDayIndex(i + 1).month;
        if (month != currentMonth) {
          buckets.add((currentMonth, bucketStart, i));
          currentMonth = month;
          bucketStart = i;
        }
      }
      if (bucketStart < safeTotal) {
        buckets.add((currentMonth, bucketStart, safeTotal));
      }

      // 동일 월이 여정 시작·끝에 나뉘면(예: 12월 16일~31일 & 다음해 12월 1일~15일)
      // 경계 눈금은 모두 그리되, 숫자는 앞쪽(시계방향) 시작 구간 등 큰 쪽에만 1번 표시해 겹침 방지
      final drawnMonths = <int>{};
      for (var bIdx = 0; bIdx < buckets.length; bIdx++) {
        final bucket = buckets[bIdx];
        final tickAngle = -math.pi / 2 + (bucket.$2 * unitSweep);
        final p1 = Offset(
          center.dx + math.cos(tickAngle) * innerR,
          center.dy + math.sin(tickAngle) * innerR,
        );
        final p2 = Offset(
          center.dx + math.cos(tickAngle) * (outerR + 3.0),
          center.dy + math.sin(tickAngle) * (outerR + 3.0),
        );
        canvas.drawLine(p1, p2, tickPaint);

        if (bIdx == buckets.length - 1 && drawnMonths.contains(bucket.$1)) {
          continue;
        }
        drawnMonths.add(bucket.$1);

        final mid0 = (bucket.$2 + bucket.$3) / 2.0;
        final labelAngle = -math.pi / 2 + (mid0 * unitSweep);
        final textPainter = TextPainter(
          text: TextSpan(
            text: '${bucket.$1}',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: tickColor,
              height: 1.0,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        final labelOffset = Offset(
          center.dx + math.cos(labelAngle) * labelR - textPainter.width / 2,
          center.dy + math.sin(labelAngle) * labelR - textPainter.height / 2,
        );
        textPainter.paint(canvas, labelOffset);
      }
    }

    // 4) 검사/선택 중인 날짜 도트 인디케이터 (링 안쪽 가장자리)
    final inspected = inspectedDayOfRange;
    if (inspected != null && inspected >= 1 && inspected <= safeTotal) {
      final theta = -math.pi / 2 + ((inspected - 0.5) * unitSweep);
      final dotRadius = innerR - 6.0;
      final dotCenter = Offset(
        center.dx + math.cos(theta) * dotRadius,
        center.dy + math.sin(theta) * dotRadius,
      );
      canvas.drawCircle(
        dotCenter,
        3.2,
        Paint()..color = selectedDotColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant YearlyRgbWheelPainter oldDelegate) {
    return totalDays != oldDelegate.totalDays ||
        !setEquals(recordedDays, oldDelegate.recordedDays) ||
        trackColor != oldDelegate.trackColor ||
        tickColor != oldDelegate.tickColor ||
        selectedDotColor != oldDelegate.selectedDotColor ||
        range?.startDate != oldDelegate.range?.startDate ||
        range?.cycleIndex != oldDelegate.range?.cycleIndex ||
        inspectedDayOfRange != oldDelegate.inspectedDayOfRange ||
        ringWidth != oldDelegate.ringWidth ||
        showMonthLabels != oldDelegate.showMonthLabels;
  }
}

/// `통계` 서브탭 상단에 표시되는 [365일 공부 컬러 여정 카드] + 분리된 [월별 학습 일수 카드].
class YearlyRgbRingCard extends StatefulWidget {
  const YearlyRgbRingCard({
    super.key,
    required this.selectedDate,
    required this.dailyPages,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    this.journeyStartDate,
    this.onUpdateJourneyStartDate,
    this.onGoToPlanner,
    this.onSelectDate,
  });

  final DateTime selectedDate;
  final Map<String, DailyPlannerPage> dailyPages;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final DateTime? journeyStartDate;
  final Future<void> Function(DateTime? startDate)? onUpdateJourneyStartDate;
  final VoidCallback? onGoToPlanner;
  final ValueChanged<DateTime>? onSelectDate;

  @override
  State<YearlyRgbRingCard> createState() => _YearlyRgbRingCardState();
}

class _YearlyRgbRingCardState extends State<YearlyRgbRingCard> {
  static const double _wheelSize = 252;

  late int _cycleOffset;
  late DateTime _inspectedDate;
  int? _selectedChartMonth;

  @override
  void initState() {
    super.initState();
    _inspectedDate = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
    );
    _cycleOffset = journeyCycleIndexForDate(
      _effectiveAnchorStartDate(),
      _inspectedDate,
    );
  }

  @override
  void didUpdateWidget(covariant YearlyRgbRingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final selectedChanged =
        widget.selectedDate.year != oldWidget.selectedDate.year ||
            widget.selectedDate.month != oldWidget.selectedDate.month ||
            widget.selectedDate.day != oldWidget.selectedDate.day;
    final anchorChanged = widget.journeyStartDate != oldWidget.journeyStartDate;
    if (selectedChanged || anchorChanged) {
      _inspectedDate = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
      );
      _cycleOffset = journeyCycleIndexForDate(
        _effectiveAnchorStartDate(),
        _inspectedDate,
      );
      _selectedChartMonth = null;
    }
  }

  DateTime _effectiveAnchorStartDate() {
    return resolveJourneyStartDate(
      customStartDate: widget.journeyStartDate,
      fallbackDate: widget.selectedDate,
      dailyPages: widget.dailyPages,
      dailyFocusSeconds: widget.dailyFocusSeconds,
      studyLogs: widget.studyLogs,
    );
  }

  void _shiftCycle(int delta) {
    HapticFeedback.lightImpact();
    final anchor = _effectiveAnchorStartDate();
    final nextCycle = _cycleOffset + delta;
    final nextRange = studyJourneyRangeFor(anchor, cycleIndex: nextCycle);
    setState(() {
      _cycleOffset = nextCycle;
      _selectedChartMonth = null;
      _inspectedDate = nextRange.containsDate(widget.selectedDate)
          ? DateTime(
              widget.selectedDate.year,
              widget.selectedDate.month,
              widget.selectedDate.day,
            )
          : nextRange.startDate;
    });
  }

  Future<void> _pickJourneyStartDate() async {
    HapticFeedback.lightImpact();
    final currentAnchor = _effectiveAnchorStartDate();
    final first = DateTime(2020, 1, 1);
    final last = DateTime(2035, 12, 31);
    var initial = currentAnchor;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      locale: const Locale('ko', 'KR'),
      helpText: '365일 공부 여정 시작일 선택',
      cancelText: '취소',
      confirmText: '시작일 적용',
    );
    if (picked == null || !mounted) return;
    await widget.onUpdateJourneyStartDate?.call(picked);
    if (!mounted) return;
    setState(() {
      _cycleOffset = journeyCycleIndexForDate(picked, widget.selectedDate);
      _selectedChartMonth = null;
      _inspectedDate = DateTime(
        widget.selectedDate.year,
        widget.selectedDate.month,
        widget.selectedDate.day,
      );
    });
  }

  void _handleWheelTap(TapUpDetails details, StudyJourneyRange range) {
    const center = Offset(_wheelSize / 2, _wheelSize / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 42) {
      return;
    }
    HapticFeedback.lightImpact();
    final angle =
        (math.atan2(dy, dx) + math.pi / 2 + 2 * math.pi) % (2 * math.pi);
    final tappedDay =
        ((angle / (2 * math.pi)) * range.totalDays)
                .floor()
                .clamp(0, range.totalDays - 1) +
            1;
    final tappedDate = range.dateForDayIndex(tappedDay);
    setState(() {
      _inspectedDate = tappedDate;
      _selectedChartMonth = tappedDate.month;
    });
  }

  String _formatYearlyFocus(int totalSeconds) {
    final totalMinutes = totalSeconds ~/ 60;
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0) {
      return '$hours시간 $minutes분';
    }
    return '$minutes분';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final anchorStart = _effectiveAnchorStartDate();
    final range = studyJourneyRangeFor(anchorStart, cycleIndex: _cycleOffset);
    final totalDays = range.totalDays;

    final recordedDays = collectRecordedDaysForRange(
      range: range,
      dailyPages: widget.dailyPages,
      dailyFocusSeconds: widget.dailyFocusSeconds,
      studyLogs: widget.studyLogs,
    );
    final recordedCount = recordedDays.length;
    final isJourneyCompleted = recordedCount >= totalDays;
    final String percentText;
    if (recordedCount == 0) {
      percentText = '0%';
    } else if (isJourneyCompleted) {
      percentText = '100%';
    } else {
      percentText = '${(recordedCount * 100 / totalDays).toStringAsFixed(1)}%';
    }

    final inspectedDayIndex =
        range.dayIndexForDate(_inspectedDate) ??
            range.dayIndexForDate(widget.selectedDate) ??
            1;
    final inspectedDate = range.dateForDayIndex(inspectedDayIndex);
    final inspectedColor = uniqueRgbColorForDayOfYear(
      inspectedDayIndex,
      totalDays: totalDays,
    );

    final selectedInRange = range.containsDate(widget.selectedDate);
    final selectedDayIndex = range.dayIndexForDate(widget.selectedDate);
    final selectedDayRecorded =
        selectedDayIndex != null && recordedDays.contains(selectedDayIndex);
    final isInspectingSelectedDay =
        selectedDayIndex != null && inspectedDayIndex == selectedDayIndex;

    final monthlyCounts = computeMonthlyStudyCountsForRange(
      range: range,
      recordedDays: recordedDays,
    );
    final bestMonth = findMostDiligentMonth(monthlyCounts);
    final longestStreak = computeLongestStreakForYear(
      recordedDays,
      totalDays: totalDays,
    );
    final journeyFocusSeconds = computeJourneyFocusSeconds(
      range: range,
      dailyFocusSeconds: widget.dailyFocusSeconds,
    );
    final activeMonthNumber = (_selectedChartMonth ??
            bestMonth?.month ??
            widget.selectedDate.month)
        .clamp(1, 12);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FlatCard(
          key: const Key('yearly_rgb_ring_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primaryTint,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            '$totalDays일 공부 컬러 여정',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          range.yearSpanTitle,
                          key: const Key('rgb_journey_year_title'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.tabular(
                            AppTextStyles.title(context).copyWith(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          range.periodLabel,
                          key: const Key('rgb_journey_period_text'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.tabular(
                            AppTextStyles.caption(context).copyWith(
                              fontSize: 11.5,
                              color: palette.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          _YearNavButton(
                            key: const Key('rgb_ring_prev_year'),
                            icon: Icons.chevron_left,
                            tooltip: '이전 365일 여정',
                            onTap: () => _shiftCycle(-1),
                          ),
                          const SizedBox(width: 4),
                          _YearNavButton(
                            key: const Key('rgb_ring_next_year'),
                            icon: Icons.chevron_right,
                            tooltip: '다음 365일 여정',
                            onTap: () => _shiftCycle(1),
                          ),
                        ],
                      ),
                      if (widget.onUpdateJourneyStartDate != null) ...<Widget>[
                        const SizedBox(height: 6),
                        Material(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: const Key('rgb_pick_start_date_button'),
                            onTap: _pickJourneyStartDate,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                                border: Border.all(
                                  color: palette.border,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    Icons.event_outlined,
                                    size: 12,
                                    color: palette.textSecondary,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '시작일 변경',
                                    style: AppTextStyles.caption(context)
                                        .copyWith(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textBody,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.elementGap),
              SizedBox(
                width: double.infinity,
                child: Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.only(top: 30),
                      child: GestureDetector(
                        key: const Key('rgb_wheel_gesture_area'),
                        onTapUp: (details) => _handleWheelTap(details, range),
                        child: SizedBox(
                          width: _wheelSize,
                          height: _wheelSize,
                          child: Stack(
                            alignment: Alignment.center,
                            children: <Widget>[
                              Positioned.fill(
                                child: RepaintBoundary(
                                  child: CustomPaint(
                                    painter: YearlyRgbWheelPainter(
                                      range: range,
                                      totalDays: totalDays,
                                      recordedDays: recordedDays,
                                      trackColor: palette.surfaceElevated,
                                      tickColor: palette.textSecondary,
                                      selectedDotColor: palette.textPrimary,
                                      inspectedDayOfRange: inspectedDayIndex,
                                      ringWidth: 16,
                                      showMonthLabels: true,
                                    ),
                                  ),
                                ),
                              ),
                              IgnorePointer(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 52,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '$recordedCount',
                                          key: const Key('rgb_ring_big_count'),
                                          style: AppTextStyles.displayNumeric(
                                            context,
                                          ).copyWith(
                                            fontSize: 32,
                                            height: 1.05,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        '$totalDays일 중 $recordedCount일 기록',
                                        key: const Key('rgb_ring_count_text'),
                                        textAlign: TextAlign.center,
                                        style: AppTextStyles.tabular(
                                          AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: palette.textBody,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      if (isJourneyCompleted) ...<Widget>[
                                        Text(
                                          percentText,
                                          style: AppTextStyles.tabular(
                                            AppTextStyles.caption(context)
                                                .copyWith(
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.primary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Container(
                                          key: const Key(
                                            'rgb_ring_completed_badge',
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: palette.primaryTint,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                            border: Border.all(
                                              color: palette.primary,
                                              width: 1,
                                            ),
                                          ),
                                          child: Text(
                                            '$totalDays일 RGB 완성!',
                                            style:
                                                AppTextStyles.caption(context)
                                                    .copyWith(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: palette.primary,
                                            ),
                                          ),
                                        ),
                                      ] else
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: palette.surfaceElevated,
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                          ),
                                          child: Text(
                                            '$percentText · 무중복 $totalDays색',
                                            style: AppTextStyles.tabular(
                                              AppTextStyles.caption(context)
                                                  .copyWith(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 0,
                      right: 0,
                      child: Material(
                        color: palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: const Key('rgb_today_color_pill'),
                          onTap: widget.onSelectDate != null
                              ? () {
                                  HapticFeedback.lightImpact();
                                  widget.onSelectDate?.call(inspectedDate);
                                }
                              : null,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              border:
                                  Border.all(color: palette.border, width: 1),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Container(
                                  key: const Key('rgb_today_color_dot'),
                                  width: 11,
                                  height: 11,
                                  decoration: BoxDecoration(
                                    color: inspectedColor,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: palette.border,
                                      width: 0.8,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 5),
                                Text(
                                  isInspectingSelectedDay
                                      ? '오늘의 색'
                                      : '${inspectedDate.month}/${inspectedDate.day}',
                                  key: const Key('rgb_today_color_label'),
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _JourneyMetricTile(
                      label: '최장 연속',
                      value: '연속 $longestStreak일',
                      valueKey: const Key('rgb_longest_streak_text'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _JourneyMetricTile(
                      label: '여정 순공',
                      value: _formatYearlyFocus(journeyFocusSeconds),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _JourneyMetricTile(
                      label: '최다 학습월',
                      value: bestMonth != null ? '${bestMonth.month}월' : '-',
                      valueKey: const Key('rgb_best_month_kpi'),
                      highlight: bestMonth != null,
                    ),
                  ),
                ],
              ),
              if (widget.onGoToPlanner != null &&
                  selectedInRange &&
                  !selectedDayRecorded) ...<Widget>[
                const SizedBox(height: AppSpacing.elementGap),
                OutlinedButton(
                  key: const Key('rgb_go_to_planner_button'),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onGoToPlanner?.call();
                  },
                  child: const Text('오늘 플래너 기록하고 색 채우기'),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        FlatCard(
          key: const Key('yearly_monthly_bar_card'),
          child: _MonthlyAttendanceBarChart(
            counts: monthlyCounts,
            bestMonth: bestMonth,
            selectedMonth: activeMonthNumber,
            onSelectMonth: (month) {
              HapticFeedback.lightImpact();
              setState(() {
                _selectedChartMonth = month;
              });
            },
          ),
        ),
      ],
    );
  }
}

class _JourneyMetricTile extends StatelessWidget {
  const _JourneyMetricTile({
    required this.label,
    required this.value,
    this.valueKey,
    this.highlight = false,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 10.5,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: highlight ? palette.primary : palette.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyAttendanceBarChart extends StatelessWidget {
  const _MonthlyAttendanceBarChart({
    required this.counts,
    required this.bestMonth,
    required this.selectedMonth,
    required this.onSelectMonth,
  });

  static const double _plotHeight = 132;
  static const double _maxScaleDays = 31;
  static const List<int> _yTicks = <int>[30, 25, 20, 15, 10, 5, 0];

  final List<MonthlyStudyCount> counts;
  final MonthlyStudyCount? bestMonth;
  final int selectedMonth;
  final ValueChanged<int> onSelectMonth;

  MonthlyStudyCount _findSelectedItem() {
    for (final item in counts) {
      if (item.month == selectedMonth) return item;
    }
    return counts.first;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final selectedItem = _findSelectedItem();
    final selectedIndex = counts.indexOf(selectedItem).clamp(0, counts.length - 1);
    final prevItem = selectedIndex > 0 ? counts[selectedIndex - 1] : null;
    final deltaDays = prevItem != null
        ? selectedItem.recordedDays - prevItem.recordedDays
        : null;
    final String deltaLabel;
    if (deltaDays == null) {
      deltaLabel = '여정 첫 달';
    } else if (deltaDays > 0) {
      deltaLabel = '▲ +$deltaDays일 전월 대비';
    } else if (deltaDays < 0) {
      deltaLabel = '▼ $deltaDays일 전월 대비';
    } else {
      deltaLabel = '— 전월과 동일';
    }
    final isSelectedBest =
        bestMonth != null && bestMonth!.month == selectedItem.month;
    final tooltipAlignX = counts.length <= 1
        ? 0.0
        : (-1.0 + 2.0 * (selectedIndex / (counts.length - 1)))
            .clamp(-0.88, 0.88);

    return Column(
      key: const Key('yearly_monthly_bar_chart'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '월별 학습 일수',
              style: AppTextStyles.title(context).copyWith(fontSize: 16),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Align(
                alignment: Alignment.centerRight,
                child: Container(
                  key: const Key('monthly_best_month_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: bestMonth != null
                        ? palette.primaryTint
                        : palette.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color:
                          bestMonth != null ? palette.primary : palette.border,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    bestMonth != null
                        ? '가장 열심히 한 달 · ${bestMonth!.month}월 (${bestMonth!.recordedDays}/${bestMonth!.totalDays}일)'
                        : '기록 시작 전',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: bestMonth != null
                            ? palette.primary
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.innerGap),
        AnimatedAlign(
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
          alignment: Alignment(tooltipAlignX, 0.0),
          child: Container(
            key: const Key('monthly_bar_tooltip'),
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
                  '${selectedItem.month}월 · ${selectedItem.recordedDays}일',
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                Text(
                  deltaLabel,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: (deltaDays != null && deltaDays > 0)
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
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SizedBox(
              width: 24,
              height: _plotHeight + 14,
              child: Stack(
                children: <Widget>[
                  for (final tick in _yTicks)
                    Positioned(
                      left: 0,
                      right: 4,
                      top: 7 +
                          _plotHeight * (1 - tick / _maxScaleDays) -
                          6,
                      height: 12,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Text(
                          '$tick',
                          style: AppTextStyles.tabular(
                            AppTextStyles.caption(context).copyWith(
                              fontSize: 10,
                              color: palette.textMuted,
                              height: 1.0,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Column(
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    child: SizedBox(
                      height: _plotHeight,
                      child: Stack(
                        children: <Widget>[
                          Positioned.fill(
                            child: CustomPaint(
                              painter: _MonthlyGridPainter(
                                gridColor: palette.border,
                                ticks: _yTicks,
                                maxDays: _maxScaleDays,
                              ),
                            ),
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              for (final item in counts)
                                Expanded(
                                  child: _MonthlyBarColumn(
                                    item: item,
                                    plotHeight: _plotHeight,
                                    maxScaleDays: _maxScaleDays,
                                    isBest: bestMonth != null &&
                                        bestMonth!.month == item.month,
                                    isSelected: item.month == selectedMonth,
                                    onTap: () => onSelectMonth(item.month),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 18,
                    child: Row(
                      children: <Widget>[
                        for (final item in counts)
                          Expanded(
                            child: Center(
                              child: Text(
                                '${item.month}',
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context).copyWith(
                                    fontSize: 10,
                                    fontWeight: (item.month == selectedMonth ||
                                            (bestMonth != null &&
                                                bestMonth!.month == item.month))
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: (bestMonth != null &&
                                            bestMonth!.month == item.month)
                                        ? palette.primary
                                        : item.month == selectedMonth
                                            ? palette.textPrimary
                                            : palette.textMuted,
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
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.elementGap),
        Container(
          key: const Key('monthly_selected_detail'),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            color: palette.surfaceElevated,
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: palette.border, width: 1),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${selectedItem.month}월 · ${selectedItem.recordedDays} / ${selectedItem.totalDays}일 공부 (${selectedItem.percent}%)',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.bodySemiBold(context).copyWith(fontSize: 12),
                  ),
                ),
              ),
              if (isSelectedBest) ...<Widget>[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: palette.primary, width: 1),
                  ),
                  child: Text(
                    '최다 기록',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthlyGridPainter extends CustomPainter {
  const _MonthlyGridPainter({
    required this.gridColor,
    required this.ticks,
    required this.maxDays,
  });

  final Color gridColor;
  final List<int> ticks;
  final double maxDays;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = gridColor.withValues(alpha: 0.45)
      ..strokeWidth = 0.8;
    for (final tick in ticks) {
      final y = size.height * (1 - tick / maxDays);
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _MonthlyGridPainter oldDelegate) {
    return gridColor != oldDelegate.gridColor ||
        maxDays != oldDelegate.maxDays ||
        !listEquals(ticks, oldDelegate.ticks);
  }
}

class _MonthlyBarColumn extends StatelessWidget {
  const _MonthlyBarColumn({
    required this.item,
    required this.plotHeight,
    required this.maxScaleDays,
    required this.isBest,
    required this.isSelected,
    required this.onTap,
  });

  final MonthlyStudyCount item;
  final double plotHeight;
  final double maxScaleDays;
  final bool isBest;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final capacityHeight = (plotHeight * (item.totalDays / maxScaleDays))
        .clamp(0.0, plotHeight);
    final filledHeight = (plotHeight * (item.recordedDays / maxScaleDays))
        .clamp(0.0, capacityHeight);

    final Color fillColor;
    if (isBest) {
      fillColor = palette.primary;
    } else if (isSelected) {
      fillColor = palette.primary.withValues(alpha: 0.72);
    } else {
      fillColor = palette.primary.withValues(alpha: 0.38);
    }

    return PressableScale(
      pressedScale: 0.94,
      child: GestureDetector(
        key: Key('monthly_bar_${item.month}'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: plotHeight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2.5),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: <Widget>[
                  Container(
                    height: capacityHeight,
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated.withValues(alpha: 0.7),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(6),
                      ),
                    ),
                  ),
                  if (filledHeight > 0)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      height: filledHeight,
                      decoration: BoxDecoration(
                        color: fillColor,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(6),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearNavButton extends StatelessWidget {
  const _YearNavButton({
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
        color: palette.surfaceElevated,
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
            child: Icon(icon, size: 18, color: palette.textPrimary),
          ),
        ),
      ),
    );
  }
}
