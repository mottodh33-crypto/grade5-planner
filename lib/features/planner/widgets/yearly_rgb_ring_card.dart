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

Color _editorialInk(AppPalette palette) {
  if (palette.isDark) {
    return palette.textSecondary.withValues(alpha: 0.72);
  }
  return const Color(0xFF1F1814).withValues(
    alpha: palette.isNatural ? 0.78 : 0.35,
  );
}

Color _pastelMixColorFor(AppPalette palette) {
  if (palette.isDark) {
    return const Color(0xFFFFFFFF);
  }
  if (palette.isNatural) {
    return const Color(0xFFFAF1E6);
  }
  return const Color(0xFFFFFFFF);
}

double _pastelMixAmountFor(AppPalette palette) {
  if (palette.isDark) return 0.14;
  if (palette.isNatural) return 0.34;
  return 0.28;
}

Color _harmonizeDayColor(Color raw, AppPalette palette) {
  return Color.lerp(
        raw,
        _pastelMixColorFor(palette),
        _pastelMixAmountFor(palette),
      ) ??
      raw;
}

/// 365(또는 366)일 전체를 중복 없는 360° RGB 스펙트럼 비즈/세그먼트로 그리는 원형 차트 페인터.
class YearlyRgbWheelPainter extends CustomPainter {
  const YearlyRgbWheelPainter({
    required this.totalDays,
    required this.recordedDays,
    required this.trackColor,
    required this.tickColor,
    required this.selectedDotColor,
    this.inkBorderColor,
    this.pastelMixColor,
    this.pastelMixAmount = 0.0,
    this.year,
    this.inspectedDayOfYear,
    this.ringWidth = 11.5,
    this.showQuarterTicks = true,
    this.showMonthLabels = false,
  });

  final int totalDays;
  final Set<int> recordedDays;
  final Color trackColor;
  final Color tickColor;
  final Color selectedDotColor;
  final Color? inkBorderColor;
  final Color? pastelMixColor;
  final double pastelMixAmount;
  final int? year;
  final int? inspectedDayOfYear;
  final double ringWidth;
  final bool showQuarterTicks;
  final bool showMonthLabels;

  Color _resolveDayColor(int day, int safeTotal) {
    final raw = uniqueRgbColorForDayOfYear(day, totalDays: safeTotal);
    if (pastelMixColor == null || pastelMixAmount <= 0) {
      return raw;
    }
    return Color.lerp(raw, pastelMixColor, pastelMixAmount) ?? raw;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final safeTotal = totalDays < 1 ? 365 : totalDays;
    final center = Offset(size.width / 2, size.height / 2);
    final outerMargin = inspectedDayOfYear != null ? 6.0 : 2.5;
    final radius = math.max(
      1.0,
      math.min(size.width, size.height) / 2 - ringWidth / 2 - outerMargin,
    );
    final innerR = math.max(1.0, radius - ringWidth / 2);
    final outerR = radius + ringWidth / 2;
    final unitSweep = (2 * math.pi) / safeTotal;
    final rect = Rect.fromCircle(center: center, radius: radius);

    if (showMonthLabels) {
      final resolvedInk = inkBorderColor ?? tickColor.withValues(alpha: 0.6);

      // 1) 전체 미기록 트랙 원형 링
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawCircle(center, radius, trackPaint);

      // 2) 기록된 날짜 고유 파스텔 RGB 세그먼트
      final drawSweep = safeTotal <= 1 ? 2 * math.pi : unitSweep + 0.002;
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..strokeCap = StrokeCap.butt;
      for (final day in recordedDays) {
        if (day < 1 || day > safeTotal) continue;
        final startAngle = -math.pi / 2 + ((day - 1) * unitSweep);
        arcPaint.color = _resolveDayColor(day, safeTotal);
        canvas.drawArc(rect, startAngle, drawSweep, false, arcPaint);
      }

      // 3) 날짜별 미세 비즈 구분선 + 내·외곽 1px 잉크 원 테두리
      final beadDividerPaint = Paint()
        ..color = resolvedInk.withValues(alpha: 0.42)
        ..strokeWidth = 0.55;
      for (var day = 0; day < safeTotal; day++) {
        final angle = -math.pi / 2 + (day * unitSweep);
        final p1 = Offset(
          center.dx + math.cos(angle) * innerR,
          center.dy + math.sin(angle) * innerR,
        );
        final p2 = Offset(
          center.dx + math.cos(angle) * outerR,
          center.dy + math.sin(angle) * outerR,
        );
        canvas.drawLine(p1, p2, beadDividerPaint);
      }

      final borderCirclePaint = Paint()
        ..color = resolvedInk.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.95;
      canvas.drawCircle(center, innerR, borderCirclePaint);
      canvas.drawCircle(center, outerR, borderCirclePaint);

      // 4) 1월~12월 안쪽 월 레이블 & 얇은 월 구분 눈금
      final targetYear = year ?? DateTime.now().year;
      final monthTickPaint = Paint()
        ..color = resolvedInk.withValues(alpha: 0.7)
        ..strokeWidth = 0.9;
      final labelR = math.max(10.0, innerR - 15.0);

      for (var month = 1; month <= 12; month++) {
        final startDay0 = dayOfYear(DateTime(targetYear, month, 1)) - 1;
        final nextStartDay0 = month == 12
            ? safeTotal
            : dayOfYear(DateTime(targetYear, month + 1, 1)) - 1;

        final dividerAngle = -math.pi / 2 + (startDay0 * unitSweep);
        final d1 = Offset(
          center.dx + math.cos(dividerAngle) * (innerR - 3.0),
          center.dy + math.sin(dividerAngle) * (innerR - 3.0),
        );
        final d2 = Offset(
          center.dx + math.cos(dividerAngle) * outerR,
          center.dy + math.sin(dividerAngle) * outerR,
        );
        canvas.drawLine(d1, d2, monthTickPaint);

        final midDay0 = (startDay0 + nextStartDay0) / 2.0;
        final labelAngle = -math.pi / 2 + (midDay0 * unitSweep);
        final textPainter = TextPainter(
          text: TextSpan(
            text: '$month',
            style: TextStyle(
              fontSize: 10.5,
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
    } else {
      final trackPaint = Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawCircle(center, radius, trackPaint);

      final drawSweep = safeTotal <= 1 ? 2 * math.pi : unitSweep + 0.0025;
      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ringWidth
        ..strokeCap = StrokeCap.butt;

      for (final day in recordedDays) {
        if (day < 1 || day > safeTotal) continue;
        final startAngle = -math.pi / 2 + ((day - 1) * unitSweep);
        arcPaint.color = _resolveDayColor(day, safeTotal);
        canvas.drawArc(rect, startAngle, drawSweep, false, arcPaint);
      }

      if (inkBorderColor != null) {
        final miniOutline = Paint()
          ..color = inkBorderColor!.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.7;
        canvas.drawCircle(center, innerR, miniOutline);
        canvas.drawCircle(center, outerR, miniOutline);
      }

      if (showQuarterTicks) {
        final tickPaint = Paint()
          ..color = tickColor.withValues(alpha: 0.45)
          ..strokeWidth = 1.2;
        for (var q = 0; q < 4; q++) {
          final angle = -math.pi / 2 + (q * math.pi / 2);
          final p1 = Offset(
            center.dx + math.cos(angle) * (innerR - 2),
            center.dy + math.sin(angle) * (innerR - 2),
          );
          final p2 = Offset(
            center.dx + math.cos(angle) * (outerR + 2),
            center.dy + math.sin(angle) * (outerR + 2),
          );
          canvas.drawLine(p1, p2, tickPaint);
        }
      }
    }

    final inspected = inspectedDayOfYear;
    if (inspected != null && inspected >= 1 && inspected <= safeTotal) {
      final theta = -math.pi / 2 + ((inspected - 0.5) * unitSweep);
      final dotRadius = outerR + 3.5;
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
        inkBorderColor != oldDelegate.inkBorderColor ||
        pastelMixColor != oldDelegate.pastelMixColor ||
        pastelMixAmount != oldDelegate.pastelMixAmount ||
        year != oldDelegate.year ||
        inspectedDayOfYear != oldDelegate.inspectedDayOfYear ||
        ringWidth != oldDelegate.ringWidth ||
        showQuarterTicks != oldDelegate.showQuarterTicks ||
        showMonthLabels != oldDelegate.showMonthLabels;
  }
}

/// `플래너` 서브탭 상단에 표시되는 365일 RGB 원형 미니 배지.
class YearlyRgbMiniBadge extends StatelessWidget {
  const YearlyRgbMiniBadge({
    super.key,
    required this.selectedDate,
    required this.dailyPages,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    required this.onTap,
  });

  final DateTime selectedDate;
  final Map<String, DailyPlannerPage> dailyPages;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final ink = _editorialInk(palette);
    final year = selectedDate.year;
    final totalDays = daysInYear(year);
    final recordedDays = collectRecordedDaysForYear(
      year: year,
      dailyPages: dailyPages,
      dailyFocusSeconds: dailyFocusSeconds,
      studyLogs: studyLogs,
    );
    final currentDay = dayOfYear(selectedDate);
    final todayColor = _harmonizeDayColor(
      uniqueRgbColorForDayOfYear(currentDay, totalDays: totalDays),
      palette,
    );

    return FlatCard(
      padding: EdgeInsets.zero,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: InkWell(
          key: const Key('planner_rgb_mini_badge'),
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          borderRadius: BorderRadius.circular(AppRadius.card),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: 36,
                  height: 36,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: YearlyRgbWheelPainter(
                        totalDays: totalDays,
                        recordedDays: recordedDays,
                        trackColor: palette.surfaceElevated,
                        tickColor: palette.textMuted,
                        selectedDotColor: palette.textPrimary,
                        inkBorderColor: ink,
                        pastelMixColor: _pastelMixColorFor(palette),
                        pastelMixAmount: _pastelMixAmountFor(palette),
                        ringWidth: 5.5,
                        showQuarterTicks: false,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '$year년 RGB $totalDays 기록',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${recordedDays.length} / $totalDays일 기록',
                        key: const Key('planner_rgb_mini_count'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '오늘의 색',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Container(
                        width: 11,
                        height: 11,
                        decoration: BoxDecoration(
                          color: todayColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: ink, width: 0.8),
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
      ),
    );
  }
}

/// `통계` 서브탭 상단에 표시되는 에디토리얼 365일 RGB 비즈 원형 캘린더 + 월별 공부 일수 차트 카드.
class YearlyRgbRingCard extends StatefulWidget {
  const YearlyRgbRingCard({
    super.key,
    required this.selectedDate,
    required this.dailyPages,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    this.onGoToPlanner,
    this.onSelectDate,
  });

  final DateTime selectedDate;
  final Map<String, DailyPlannerPage> dailyPages;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final VoidCallback? onGoToPlanner;
  final ValueChanged<DateTime>? onSelectDate;

  @override
  State<YearlyRgbRingCard> createState() => _YearlyRgbRingCardState();
}

class _YearlyRgbRingCardState extends State<YearlyRgbRingCard> {
  static const double _wheelSize = 236;

  late int _displayYear;
  late int _inspectedDayOfYear;
  int? _selectedChartMonth;

  @override
  void initState() {
    super.initState();
    _displayYear = widget.selectedDate.year;
    _inspectedDayOfYear = dayOfYear(widget.selectedDate);
  }

  @override
  void didUpdateWidget(covariant YearlyRgbRingCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedDate.year != oldWidget.selectedDate.year ||
        dayOfYear(widget.selectedDate) != dayOfYear(oldWidget.selectedDate)) {
      _displayYear = widget.selectedDate.year;
      _inspectedDayOfYear = dayOfYear(widget.selectedDate);
      _selectedChartMonth = null;
    }
  }

  void _shiftYear(int delta) {
    HapticFeedback.lightImpact();
    setState(() {
      _displayYear += delta;
      _selectedChartMonth = null;
      final maxDays = daysInYear(_displayYear);
      if (_inspectedDayOfYear > maxDays) {
        _inspectedDayOfYear = maxDays;
      }
    });
  }

  void _handleWheelTap(TapUpDetails details, int totalDays) {
    const center = Offset(_wheelSize / 2, _wheelSize / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    if (dist < 42) {
      return;
    }
    HapticFeedback.lightImpact();
    final angle = (math.atan2(dy, dx) + math.pi / 2 + 2 * math.pi) % (2 * math.pi);
    final tappedDay =
        ((angle / (2 * math.pi)) * totalDays).floor().clamp(0, totalDays - 1) +
            1;
    final tappedDate = dateFromDayOfYear(_displayYear, tappedDay);
    setState(() {
      _inspectedDayOfYear = tappedDay;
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
    final inkLine = _editorialInk(palette);
    final totalDays = daysInYear(_displayYear);
    final recordedDays = collectRecordedDaysForYear(
      year: _displayYear,
      dailyPages: widget.dailyPages,
      dailyFocusSeconds: widget.dailyFocusSeconds,
      studyLogs: widget.studyLogs,
    );
    final recordedCount = recordedDays.length;
    final isYearCompleted = recordedCount >= totalDays;
    final String percentText;
    if (recordedCount == 0) {
      percentText = '0%';
    } else if (isYearCompleted) {
      percentText = '100%';
    } else {
      percentText = '${(recordedCount * 100 / totalDays).toStringAsFixed(1)}%';
    }

    final safeInspectedDay = _inspectedDayOfYear.clamp(1, totalDays);
    final inspectedDate = dateFromDayOfYear(_displayYear, safeInspectedDay);
    final inspectedColor = _harmonizeDayColor(
      uniqueRgbColorForDayOfYear(safeInspectedDay, totalDays: totalDays),
      palette,
    );

    final selectedYearSame = widget.selectedDate.year == _displayYear;
    final selectedDayRecorded =
        selectedYearSame && recordedDays.contains(dayOfYear(widget.selectedDate));
    final isInspectingSelectedDay =
        selectedYearSame && safeInspectedDay == dayOfYear(widget.selectedDate);

    final monthlyCounts = computeMonthlyStudyCounts(
      year: _displayYear,
      recordedDays: recordedDays,
    );
    final bestMonth = findMostDiligentMonth(monthlyCounts);
    final longestStreak = computeLongestStreakForYear(
      recordedDays,
      totalDays: totalDays,
    );
    final yearlyFocusSeconds = computeYearlyFocusSeconds(
      year: _displayYear,
      dailyFocusSeconds: widget.dailyFocusSeconds,
    );
    final activeMonthNumber = (_selectedChartMonth ??
            bestMonth?.month ??
            widget.selectedDate.month)
        .clamp(1, 12);

    return FlatCard(
      key: const Key('yearly_rgb_ring_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'YEAR RECAP',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.4,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$_displayYear',
                      style: AppTextStyles.tabular(
                        AppTextStyles.displayNumeric(context).copyWith(
                          fontSize: 32,
                          height: 1.0,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.8,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$_displayYear년 RGB 원형 기록',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11.5,
                        color: palette.textSecondary,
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
                        tooltip: '이전 연도',
                        onTap: () => _shiftYear(-1),
                      ),
                      const SizedBox(width: 4),
                      _YearNavButton(
                        key: const Key('rgb_ring_next_year'),
                        icon: Icons.chevron_right,
                        tooltip: '다음 연도',
                        onTap: () => _shiftYear(1),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '$_displayYear년 지금까지',
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(height: 1, color: inkLine),
          const SizedBox(height: AppSpacing.elementGap),
          SizedBox(
            width: double.infinity,
            child: Stack(
              alignment: Alignment.center,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: GestureDetector(
                    key: const Key('rgb_wheel_gesture_area'),
                    onTapUp: (details) => _handleWheelTap(details, totalDays),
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
                                  year: _displayYear,
                                  totalDays: totalDays,
                                  recordedDays: recordedDays,
                                  trackColor: palette.isNatural
                                      ? palette.surfaceElevated.withValues(
                                          alpha: 0.55,
                                        )
                                      : palette.surfaceElevated,
                                  tickColor: palette.textPrimary.withValues(
                                    alpha: 0.78,
                                  ),
                                  selectedDotColor: palette.textPrimary,
                                  inkBorderColor: inkLine,
                                  pastelMixColor: _pastelMixColorFor(palette),
                                  pastelMixAmount:
                                      _pastelMixAmountFor(palette),
                                  inspectedDayOfYear: safeInspectedDay,
                                  ringWidth: 11.5,
                                  showQuarterTicks: false,
                                  showMonthLabels: true,
                                ),
                              ),
                            ),
                          ),
                          IgnorePointer(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 46,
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
                                        fontSize: 34,
                                        height: 1.05,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '/ $totalDays일을 남겼어요',
                                    key: const Key('rgb_ring_count_text'),
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.tabular(
                                      AppTextStyles.caption(context).copyWith(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: palette.textBody,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  if (isYearCompleted) ...<Widget>[
                                    Text(
                                      percentText,
                                      style: AppTextStyles.tabular(
                                        AppTextStyles.caption(context).copyWith(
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
                                        style: AppTextStyles.caption(context)
                                            .copyWith(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: palette.primary,
                                        ),
                                      ),
                                    ),
                                  ] else
                                    Text(
                                      '$percentText · 중복 없는 $totalDays색',
                                      style: AppTextStyles.tabular(
                                        AppTextStyles.caption(context).copyWith(
                                          fontSize: 10,
                                          color: palette.textMuted,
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
                    color: palette.background,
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
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: palette.border, width: 1),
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
                                  color: inkLine,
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
          Container(height: 1, color: inkLine),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _YearlyKpiItem(
                    label: '최장 연속',
                    value: '연속 $longestStreak일',
                    valueKey: const Key('rgb_longest_streak_text'),
                  ),
                ),
                Expanded(
                  child: _YearlyKpiItem(
                    label: '올해 순공',
                    value: _formatYearlyFocus(yearlyFocusSeconds),
                  ),
                ),
                Expanded(
                  child: _YearlyKpiItem(
                    label: '가장 열심히 한 달',
                    value: bestMonth != null ? '${bestMonth.month}월' : '-',
                    valueKey: const Key('rgb_best_month_kpi'),
                    highlight: bestMonth != null,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: inkLine),
          if (widget.onGoToPlanner != null &&
              selectedYearSame &&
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
          const SizedBox(height: AppSpacing.sectionGap),
          _MonthlyAttendanceBarChart(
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
        ],
      ),
    );
  }
}

class _YearlyKpiItem extends StatelessWidget {
  const _YearlyKpiItem({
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: highlight ? palette.primary : palette.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 3),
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

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final selectedItem = counts[(selectedMonth - 1).clamp(0, 11)];
    final isSelectedBest =
        bestMonth != null && bestMonth!.month == selectedItem.month;

    return Column(
      key: const Key('yearly_monthly_bar_chart'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'MONTHS · 월별 공부 일수',
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.7,
                color: palette.textSecondary,
              ),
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
                        : palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: bestMonth != null
                          ? palette.primary
                          : palette.border,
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
        const SizedBox(height: AppSpacing.elementGap),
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
            color: palette.background,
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

  static const Color _pastelBestFill = Color(0xFFEFC677);
  static const Color _pastelSelectedFill = Color(0xFFC5DCF2);
  static const Color _pastelRecordedFill = Color(0xFFC6DEB4);
  static const Color _lightOutlineInk = Color(0xFF1F1814);
  static const Color _darkOutlineInk = Color(0xFFD1D5DB);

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
      fillColor = _pastelBestFill;
    } else if (isSelected) {
      fillColor = _pastelSelectedFill;
    } else {
      fillColor = _pastelRecordedFill;
    }
    final barOutline = palette.isDark
        ? _darkOutlineInk.withValues(alpha: 0.72)
        : _lightOutlineInk;

    return GestureDetector(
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
                    color: palette.surfaceElevated.withValues(alpha: 0.35),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(5),
                    ),
                    border: Border.all(
                      color: isSelected
                          ? barOutline
                          : palette.border.withValues(alpha: 0.45),
                      width: isSelected ? 1.1 : 0.7,
                    ),
                  ),
                ),
                if (filledHeight > 0)
                  Container(
                    height: filledHeight,
                    decoration: BoxDecoration(
                      color: fillColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(5),
                      ),
                      border: Border.all(
                        color: barOutline,
                        width: isSelected ? 1.4 : 1.0,
                      ),
                    ),
                  ),
              ],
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
            child: Icon(icon, size: 18, color: palette.textPrimary),
          ),
        ),
      ),
    );
  }
}
