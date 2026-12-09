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

/// 365(또는 366)일 전체를 중복 없는 360° RGB 스펙트럼 조각으로 그리는 원형 차트 페인터.
class YearlyRgbWheelPainter extends CustomPainter {
  const YearlyRgbWheelPainter({
    required this.totalDays,
    required this.recordedDays,
    required this.trackColor,
    required this.tickColor,
    required this.selectedDotColor,
    this.inspectedDayOfYear,
    this.ringWidth = 22,
    this.showQuarterTicks = true,
  });

  final int totalDays;
  final Set<int> recordedDays;
  final Color trackColor;
  final Color tickColor;
  final Color selectedDotColor;
  final int? inspectedDayOfYear;
  final double ringWidth;
  final bool showQuarterTicks;

  @override
  void paint(Canvas canvas, Size size) {
    final safeTotal = totalDays < 1 ? 365 : totalDays;
    final center = Offset(size.width / 2, size.height / 2);
    final outerMargin = inspectedDayOfYear != null ? 5.0 : 2.0;
    final radius = math.max(
      1.0,
      math.min(size.width, size.height) / 2 - ringWidth / 2 - outerMargin,
    );
    final rect = Rect.fromCircle(center: center, radius: radius);

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = ringWidth
      ..strokeCap = StrokeCap.butt;
    canvas.drawCircle(center, radius, trackPaint);

    final unitSweep = (2 * math.pi) / safeTotal;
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

    if (showQuarterTicks) {
      final tickPaint = Paint()
        ..color = tickColor.withValues(alpha: 0.45)
        ..strokeWidth = 1.2;
      final innerR = radius - ringWidth / 2;
      final outerR = radius + ringWidth / 2;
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

    final inspected = inspectedDayOfYear;
    if (inspected != null && inspected >= 1 && inspected <= safeTotal) {
      final theta = -math.pi / 2 + ((inspected - 0.5) * unitSweep);
      final dotRadius = radius + ringWidth / 2 + 2.5;
      final dotCenter = Offset(
        center.dx + math.cos(theta) * dotRadius,
        center.dy + math.sin(theta) * dotRadius,
      );
      canvas.drawCircle(
        dotCenter,
        3.5,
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
        inspectedDayOfYear != oldDelegate.inspectedDayOfYear ||
        ringWidth != oldDelegate.ringWidth ||
        showQuarterTicks != oldDelegate.showQuarterTicks;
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
    final year = selectedDate.year;
    final totalDays = daysInYear(year);
    final recordedDays = collectRecordedDaysForYear(
      year: year,
      dailyPages: dailyPages,
      dailyFocusSeconds: dailyFocusSeconds,
      studyLogs: studyLogs,
    );
    final currentDay = dayOfYear(selectedDate);
    final todayColor = uniqueRgbColorForDayOfYear(
      currentDay,
      totalDays: totalDays,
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
                  child: CustomPaint(
                    painter: YearlyRgbWheelPainter(
                      totalDays: totalDays,
                      recordedDays: recordedDays,
                      trackColor: palette.border,
                      tickColor: palette.textMuted,
                      selectedDotColor: palette.textPrimary,
                      ringWidth: 6,
                      showQuarterTicks: false,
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
                        '${recordedDays.length} / $totalDays일 · 오늘 색 ${formatHexRgb(todayColor)}',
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
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: todayColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.border, width: 1),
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

/// `통계` 서브탭 상단에 표시되는 365일 무중복 RGB 원형 진행 차트 카드.
class YearlyRgbRingCard extends StatefulWidget {
  const YearlyRgbRingCard({
    super.key,
    required this.selectedDate,
    required this.dailyPages,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    this.onGoToPlanner,
  });

  final DateTime selectedDate;
  final Map<String, DailyPlannerPage> dailyPages;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final VoidCallback? onGoToPlanner;

  @override
  State<YearlyRgbRingCard> createState() => _YearlyRgbRingCardState();
}

class _YearlyRgbRingCardState extends State<YearlyRgbRingCard> {
  static const double _wheelSize = 204;

  late int _displayYear;
  late int _inspectedDayOfYear;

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
    }
  }

  void _shiftYear(int delta) {
    HapticFeedback.lightImpact();
    setState(() {
      _displayYear += delta;
      final maxDays = daysInYear(_displayYear);
      if (_inspectedDayOfYear > maxDays) {
        _inspectedDayOfYear = maxDays;
      }
    });
  }

  void _handleWheelTap(TapUpDetails details, int totalDays) {
    final center = const Offset(_wheelSize / 2, _wheelSize / 2);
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
    setState(() {
      _inspectedDayOfYear = tappedDay;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
    final inspectedColor = uniqueRgbColorForDayOfYear(
      safeInspectedDay,
      totalDays: totalDays,
    );
    final isInspectedRecorded = recordedDays.contains(safeInspectedDay);

    final selectedYearSame = widget.selectedDate.year == _displayYear;
    final selectedDayRecorded =
        selectedYearSame && recordedDays.contains(dayOfYear(widget.selectedDate));

    return FlatCard(
      key: const Key('yearly_rgb_ring_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '$_displayYear년 RGB 원형 기록',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '하루 기록마다 겹치지 않는 색이 1칸씩 채워져요',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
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
          const SizedBox(height: AppSpacing.sectionGap),
          Center(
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
                      child: CustomPaint(
                        painter: YearlyRgbWheelPainter(
                          totalDays: totalDays,
                          recordedDays: recordedDays,
                          trackColor: palette.surfaceElevated,
                          tickColor: palette.textMuted,
                          selectedDotColor: palette.textPrimary,
                          inspectedDayOfYear: safeInspectedDay,
                          ringWidth: 22,
                          showQuarterTicks: true,
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 34),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '$recordedCount / $totalDays일',
                                key: const Key('rgb_ring_count_text'),
                                style: AppTextStyles.displayNumeric(context)
                                    .copyWith(fontSize: 22),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              percentText,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isYearCompleted
                                      ? palette.primary
                                      : palette.textSecondary,
                                ),
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (isYearCompleted)
                              Container(
                                key: const Key('rgb_ring_completed_badge'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.primaryTint,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  border: Border.all(
                                    color: palette.primary,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '$totalDays일 RGB 완성!',
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: palette.primary,
                                  ),
                                ),
                              )
                            else
                              Text(
                                '중복 없는 $totalDays색',
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 10,
                                  color: palette.textMuted,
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
          const SizedBox(height: AppSpacing.sectionGap),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: inspectedColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: palette.border, width: 1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${inspectedDate.month}월 ${inspectedDate.day}일 ($safeInspectedDay번째 고유 색)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.bodySemiBold(context)
                              .copyWith(fontSize: 13),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatHexRgb(inspectedColor)} · ${formatRgbChannels(inspectedColor)}',
                        key: const Key('rgb_selected_day_color_code'),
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: isInspectedRecorded
                        ? palette.primaryTint
                        : palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: isInspectedRecorded
                          ? palette.primary
                          : palette.border,
                      width: 1,
                    ),
                  ),
                  child: Text(
                    isInspectedRecorded ? '채워짐' : '미기록',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isInspectedRecorded
                          ? palette.primary
                          : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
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
        ],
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
