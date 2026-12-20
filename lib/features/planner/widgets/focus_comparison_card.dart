import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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

enum FocusCompareSlotKind {
  matched,
  plannedOnly,
  extraFocus,
}

class ComparedTimeSpan {
  const ComparedTimeSpan({
    required this.startSlot,
    required this.endSlotInclusive,
    required this.kind,
    this.plannedSubjectId,
    this.focusSubjectId,
  });

  final int startSlot;
  final int endSlotInclusive;
  final FocusCompareSlotKind kind;
  final String? plannedSubjectId;
  final String? focusSubjectId;

  int get durationMinutes =>
      (endSlotInclusive - startSlot + 1) * DailyPlannerPage.minutesPerSlot;

  String get timeRangeLabel =>
      '${DailyPlannerPage.formatSlotStart(startSlot)}~${DailyPlannerPage.formatSlotEnd(endSlotInclusive)}';
}

/// `Focus` 서브탭 전용:
/// - 오늘의 다짐/목표 + 목표 vs 타이머 자동 측정 순공시간 비교 KPI
/// - 고대비 쿨 블루(목표) vs 딥 코랄 사선 Stipple(실제 순공) 읽기 전용 10분 타임테이블
class FocusComparisonCard extends StatefulWidget {
  const FocusComparisonCard({
    super.key,
    required this.page,
    required this.selectedDateFocusSeconds,
    this.selectedDateSelfStudySeconds = 0,
    this.selectedDateExamSeconds = 0,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
    required this.subjects,
    this.allSubjects = const <StudySubject>[],
    required this.onEditQuote,
  });

  final DailyPlannerPage page;
  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final bool includeExamInFocus;
  final ValueChanged<bool>? onToggleIncludeExamInFocus;
  final List<StudySubject> subjects;
  final List<StudySubject> allSubjects;
  final VoidCallback onEditQuote;

  @override
  State<FocusComparisonCard> createState() => _FocusComparisonCardState();
}

class _FocusComparisonCardState extends State<FocusComparisonCard> {
  static const double _hourColWidth = 22.0;
  static const double _rowHeight = 26.0;

  bool _showDawnHours = false;
  int? _inspectedSlot;

  @override
  void didUpdateWidget(covariant FocusComparisonCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page.dateKey != widget.page.dateKey) {
      _inspectedSlot = null;
    } else if (_inspectedSlot != null) {
      final slot = _inspectedSlot!;
      final hasData = widget.page.slotSubjects.containsKey(slot) ||
          widget.page.focusSlots.containsKey(slot);
      if (!hasData) {
        _inspectedSlot = null;
      }
    }
  }

  Map<String, StudySubject> get _subjectLookup {
    final map = <String, StudySubject>{};
    for (final s in widget.allSubjects) {
      map[s.id] = s;
    }
    for (final s in widget.subjects) {
      map[s.id] = s;
    }
    return map;
  }

  String _resolveSubjectName(String? id, Map<String, StudySubject> lookup) {
    if (id == null || id.isEmpty) return '기록 없음';
    if (id == DailyPlannerPage.defaultSubjectId) return '자유 학습';
    if (id.startsWith('csat_')) return '시험 실전';
    return lookup[id]?.name ?? '기록된 과목';
  }

  FocusCompareSlotKind? _kindAtSlot(int slot) {
    final planned = widget.page.slotSubjects.containsKey(slot);
    final focus = widget.page.focusSlots.containsKey(slot);
    if (planned && focus) return FocusCompareSlotKind.matched;
    if (planned) return FocusCompareSlotKind.plannedOnly;
    if (focus) return FocusCompareSlotKind.extraFocus;
    return null;
  }

  ComparedTimeSpan? _comparedSpanAtSlot(int slot) {
    final kind = _kindAtSlot(slot);
    if (kind == null) return null;
    final pId = widget.page.slotSubjects[slot];
    final fId = widget.page.focusSlots[slot];

    bool matchesNeighbor(int candidate) {
      return _kindAtSlot(candidate) == kind &&
          widget.page.slotSubjects[candidate] == pId &&
          widget.page.focusSlots[candidate] == fId;
    }

    var start = slot;
    while (start > 0 && matchesNeighbor(start - 1)) {
      start--;
    }
    var end = slot;
    while (end < DailyPlannerPage.totalSlots - 1 &&
        matchesNeighbor(end + 1)) {
      end++;
    }
    return ComparedTimeSpan(
      startSlot: start,
      endSlotInclusive: end,
      kind: kind,
      plannedSubjectId: pId,
      focusSubjectId: fId,
    );
  }

  void _handleGridTap(
    BuildContext gridContext,
    TapUpDetails details,
    int visibleHours,
  ) {
    final renderBox = gridContext.findRenderObject() as RenderBox?;
    if (renderBox == null || !renderBox.hasSize) return;
    final local = renderBox.globalToLocal(details.globalPosition);
    if (local.dx < _hourColWidth ||
        local.dx > renderBox.size.width ||
        local.dy < 0 ||
        local.dy >= visibleHours * _rowHeight) {
      return;
    }
    final slotWidth = (renderBox.size.width - _hourColWidth) /
        DailyPlannerPage.slotsPerHour;
    if (slotWidth <= 0) return;

    final row = (local.dy ~/ _rowHeight).clamp(0, visibleHours - 1);
    final col = ((local.dx - _hourColWidth) ~/ slotWidth)
        .clamp(0, DailyPlannerPage.slotsPerHour - 1);
    final slot = row * DailyPlannerPage.slotsPerHour + col;
    final kind = _kindAtSlot(slot);
    HapticFeedback.selectionClick();
    setState(() {
      _inspectedSlot = kind == null ? null : slot;
    });
  }

  String _formatInspectedLabel(
    ComparedTimeSpan span,
    Map<String, StudySubject> lookup,
  ) {
    final dur = formatDurationMinutesKorean(span.durationMinutes);
    switch (span.kind) {
      case FocusCompareSlotKind.matched:
        final pName = _resolveSubjectName(span.plannedSubjectId, lookup);
        final fName = _resolveSubjectName(span.focusSubjectId, lookup);
        if (pName == fName) {
          return '${span.timeRangeLabel} · 계획 달성 · $pName ($dur)';
        }
        return '${span.timeRangeLabel} · 계획 달성 · 목표 $pName / 순공 $fName ($dur)';
      case FocusCompareSlotKind.plannedOnly:
        final pName = _resolveSubjectName(span.plannedSubjectId, lookup);
        return '${span.timeRangeLabel} · 미달성 목표 · $pName ($dur)';
      case FocusCompareSlotKind.extraFocus:
        final fName = _resolveSubjectName(span.focusSubjectId, lookup);
        return '${span.timeRangeLabel} · 계획 외 순공 · $fName ($dur)';
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final colors = FocusCompareColors.forPalette(palette);
    final page = widget.page;
    final lookup = _subjectLookup;
    final plannedMinutes = page.plannedMinutes;
    final actualFocusMinutes = widget.selectedDateFocusSeconds ~/ 60;
    final visibleHours = _showDawnHours
        ? DailyPlannerPage.hourCount
        : DailyPlannerPage.defaultVisibleHourCount;
    final gridHeight = visibleHours * _rowHeight;
    final inspectedSpan =
        _inspectedSlot != null ? _comparedSpanAtSlot(_inspectedSlot!) : null;
    final hasAnyFocus =
        widget.selectedDateFocusSeconds > 0 || page.focusSlots.isNotEmpty;

    return FlatCard(
      key: const Key('focus_comparison_card'),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        '목표 vs 실제 순공',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title(context)
                            .copyWith(fontSize: 15.5),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Tooltip(
                      key: const Key('focus_help_tooltip_button'),
                      triggerMode: TooltipTriggerMode.tap,
                      message:
                          '목표(파랑)는 Daily에서 칠한 계획이고, 실제 순공(사선)은 순공·시험 타이머 기록만 자동 반영됩니다.',
                      child: Padding(
                        padding: const EdgeInsets.all(2),
                        child: Icon(
                          Icons.help_outline_rounded,
                          size: 16,
                          color: palette.textMuted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (widget.onToggleIncludeExamInFocus != null) ...<Widget>[
                PressableScale(
                  pressedScale: 0.95,
                  child: Material(
                  color: widget.includeExamInFocus
                      ? palette.primaryTint
                      : palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('focus_toggle_exam_in_focus'),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      widget.onToggleIncludeExamInFocus!(
                        !widget.includeExamInFocus,
                      );
                    },
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: widget.includeExamInFocus
                              ? palette.primary
                              : palette.border,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            widget.includeExamInFocus
                                ? Icons.merge_type_rounded
                                : Icons.call_split_rounded,
                            size: 11.5,
                            color: widget.includeExamInFocus
                                ? palette.primary
                                : palette.textSecondary,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            widget.includeExamInFocus ? '시험 포함' : '시험 분리',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: widget.includeExamInFocus
                                  ? palette.primary
                                  : palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ),
                const SizedBox(width: 6),
              ],
              Container(
                key: const Key('focus_timer_only_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.lock_outline,
                      size: 11.5,
                      color: colors.actualStroke,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '타이머 자동',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.textBody,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            SizedBox(
                              width: 11,
                              height: 11,
                              child: CustomPaint(
                                painter: _LegendSwatchPainter(
                                  kind: _LegendSwatchKind.planned,
                                  colors: colors,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '오늘 목표 시간',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatTimetableKoreanHm(plannedMinutes),
                            key: const Key('focus_tab_planned_time'),
                            style: AppTextStyles.displayNumeric(context)
                                .copyWith(
                              fontSize: 18,
                              color: plannedMinutes > 0
                                  ? colors.plannedBorder
                                  : palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '10분 칸 ${page.slotSubjects.length}개 · 수동 계획',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                  const SizedBox(width: 8),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            SizedBox(
                              width: 11,
                              height: 11,
                              child: CustomPaint(
                                painter: _LegendSwatchPainter(
                                  kind: _LegendSwatchKind.extraFocus,
                                  colors: colors,
                                ),
                              ),
                            ),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                '오늘 실제 순공',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            formatTimetableKoreanHm(actualFocusMinutes),
                            key: const Key('focus_tab_actual_focus_time'),
                            style: AppTextStyles.displayNumeric(context)
                                .copyWith(
                              fontSize: 18,
                              color: hasAnyFocus
                                  ? colors.actualStroke
                                  : palette.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          (widget.includeExamInFocus &&
                                  widget.selectedDateExamSeconds > 0)
                              ? '자습 ${formatFocusCompactDuration(widget.selectedDateSelfStudySeconds)} + 시험 ${formatFocusCompactDuration(widget.selectedDateExamSeconds)}'
                              : '정밀 ${formatFocusHms(widget.selectedDateFocusSeconds)}',
                          key: const Key('focus_tab_actual_hms'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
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
                ],
              ),
            ),
          ),
          if (!widget.includeExamInFocus) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              key: const Key('focus_separate_exam_row'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: palette.border, width: 1),
              ),
              child: Row(
                children: <Widget>[
                  Icon(
                    Icons.schedule_outlined,
                    size: 13.5,
                    color: palette.textSecondary,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '시험 공부 시간(분리)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: palette.textBody,
                      ),
                    ),
                  ),
                  Text(
                    '${formatTimetableKoreanHm(widget.selectedDateExamSeconds ~/ 60)} (${formatFocusHms(widget.selectedDateExamSeconds)})',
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
          ],
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: _DiffMetricBox(
                  label: plannedMinutes > 0
                      ? '계획 달성 (${page.planAdherencePercent}%)'
                      : '계획 달성',
                  value: formatDurationMinutesKorean(page.matchedMinutes),
                  valueKey: const Key('focus_diff_matched_text'),
                  accentColor: colors.actualStroke,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _DiffMetricBox(
                  label: '미달성 목표',
                  value: formatDurationMinutesKorean(page.plannedOnlyMinutes),
                  valueKey: const Key('focus_diff_missed_text'),
                  accentColor: colors.plannedBorder,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _DiffMetricBox(
                  label: '계획 외 순공',
                  value: formatDurationMinutesKorean(page.extraFocusMinutes),
                  valueKey: const Key('focus_diff_extra_text'),
                  accentColor: colors.actualStroke,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: <Widget>[
              _LegendChip(
                kind: _LegendSwatchKind.planned,
                label: '목표(계획)',
                colors: colors,
              ),
              _LegendChip(
                kind: _LegendSwatchKind.matched,
                label: '계획 달성 (목표+순공)',
                colors: colors,
              ),
              _LegendChip(
                kind: _LegendSwatchKind.extraFocus,
                label: '계획 외 순공',
                colors: colors,
              ),
            ],
          ),
          if (inspectedSpan != null) ...<Widget>[
            const SizedBox(height: 8),
            Container(
              key: const Key('focus_compare_info_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: inspectedSpan.kind == FocusCompareSlotKind.plannedOnly
                      ? colors.plannedBorder
                      : colors.actualStroke,
                  width: 1,
                ),
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: 12,
                    height: 12,
                    child: CustomPaint(
                      painter: _LegendSwatchPainter(
                        kind: _swatchForKind(inspectedSpan.kind),
                        colors: colors,
                      ),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      _formatInspectedLabel(inspectedSpan, lookup),
                      key: const Key('focus_compare_info_text'),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    onTap: () => setState(() => _inspectedSlot = null),
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        Icons.close,
                        size: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(color: palette.border, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Container(
                  height: 28,
                  decoration: BoxDecoration(
                    color: palette.background,
                    border: Border(
                      bottom: BorderSide(color: palette.border, width: 1),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      SizedBox(
                        width: _hourColWidth,
                        child: Center(
                          child: Text(
                            '시',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              color: palette.textMuted,
                            ),
                          ),
                        ),
                      ),
                      for (final minuteLabel in const <String>[
                        '10',
                        '20',
                        '30',
                        '40',
                        '50',
                        '60',
                      ])
                        Expanded(
                          child: Center(
                            child: Text(
                              minuteLabel,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Builder(
                  builder: (gridContext) => GestureDetector(
                    key: const Key('focus_comparison_grid_surface'),
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (details) =>
                        _handleGridTap(gridContext, details, visibleHours),
                    child: RepaintBoundary(
                      child: CustomPaint(
                        key: const Key('focus_comparison_custom_paint'),
                        size: Size(double.infinity, gridHeight),
                        painter: FocusComparisonTimetablePainter(
                          visibleHourCount: visibleHours,
                          rowHeight: _rowHeight,
                          hourColWidth: _hourColWidth,
                          plannedSlots: page.slotSubjects,
                          focusSlots: page.focusSlots,
                          inspectedSpan: inspectedSpan,
                          palette: palette,
                          colors: colors,
                        ),
                      ),
                    ),
                  ),
                ),
                Material(
                  color: palette.background,
                  child: InkWell(
                    key: const Key('focus_toggle_dawn_button'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() => _showDawnHours = !_showDawnHours);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: palette.border, width: 1),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              _showDawnHours
                                  ? '새벽 접기'
                                  : (page.hasAnyDawnSlots
                                      ? '새벽 01~05 (목표 ${page.dawnMinutes}분 · 순공 ${page.focusDawnMinutes}분)'
                                      : '새벽 01~05시 펼치기'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: page.hasAnyDawnSlots
                                      ? colors.actualStroke
                                      : palette.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 3),
                          Icon(
                            _showDawnHours
                                ? Icons.keyboard_arrow_up
                                : Icons.keyboard_arrow_down,
                            size: 14,
                            color: palette.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          _FocusQuoteStrip(
            quote: page.quote,
            onTap: widget.onEditQuote,
          ),
          if (!hasAnyFocus) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              '※ 순공 시간은 하단 순공·시험 탭 타이머로만 사선(\\\\) 자동 기록됩니다.',
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 10.5,
                color: palette.textMuted,
              ),
            ),
          ],
        ],
      ),
    );
  }

  _LegendSwatchKind _swatchForKind(FocusCompareSlotKind kind) {
    switch (kind) {
      case FocusCompareSlotKind.matched:
        return _LegendSwatchKind.matched;
      case FocusCompareSlotKind.plannedOnly:
        return _LegendSwatchKind.planned;
      case FocusCompareSlotKind.extraFocus:
        return _LegendSwatchKind.extraFocus;
    }
  }
}

class FocusCompareColors {
  const FocusCompareColors({
    required this.plannedFill,
    required this.plannedBorder,
    required this.actualWash,
    required this.actualStroke,
    required this.actualBorder,
  });

  final Color plannedFill;
  final Color plannedBorder;
  final Color actualWash;
  final Color actualStroke;
  final Color actualBorder;

  factory FocusCompareColors.forPalette(AppPalette palette) {
    if (palette.isDark) {
      return const FocusCompareColors(
        plannedFill: Color(0x704B89DC),
        plannedBorder: Color(0xFF7CB4F5),
        actualWash: Color(0x2EFF6B5B),
        actualStroke: Color(0xFFFF6B5B),
        actualBorder: Color(0xFFFF7B6D),
      );
    }
    return const FocusCompareColors(
      plannedFill: Color(0x7A5B9BD5),
      plannedBorder: Color(0xFF2B6CB0),
      actualWash: Color(0x24D9483B),
      actualStroke: Color(0xFFC93529),
      actualBorder: Color(0xFFC93529),
    );
  }

  @override
  bool operator ==(Object other) {
    return other is FocusCompareColors &&
        other.plannedFill == plannedFill &&
        other.plannedBorder == plannedBorder &&
        other.actualWash == actualWash &&
        other.actualStroke == actualStroke &&
        other.actualBorder == actualBorder;
  }

  @override
  int get hashCode => Object.hash(
        plannedFill,
        plannedBorder,
        actualWash,
        actualStroke,
        actualBorder,
      );
}

enum _LegendSwatchKind {
  planned,
  matched,
  extraFocus,
}

class _LegendChip extends StatelessWidget {
  const _LegendChip({
    required this.kind,
    required this.label,
    required this.colors,
  });

  final _LegendSwatchKind kind;
  final String label;
  final FocusCompareColors colors;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        SizedBox(
          width: 13,
          height: 13,
          child: CustomPaint(
            painter: _LegendSwatchPainter(kind: kind, colors: colors),
          ),
        ),
        const SizedBox(width: 5),
        Text(
          label,
          style: AppTextStyles.caption(context).copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: palette.textBody,
          ),
        ),
      ],
    );
  }
}

class _LegendSwatchPainter extends CustomPainter {
  const _LegendSwatchPainter({
    required this.kind,
    required this.colors,
  });

  final _LegendSwatchKind kind;
  final FocusCompareColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));

    if (kind == _LegendSwatchKind.planned ||
        kind == _LegendSwatchKind.matched) {
      canvas.drawRRect(rrect, Paint()..color = colors.plannedFill);
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colors.plannedBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }

    if (kind == _LegendSwatchKind.matched ||
        kind == _LegendSwatchKind.extraFocus) {
      canvas.save();
      canvas.clipRRect(rrect);
      canvas.drawRect(rect, Paint()..color = colors.actualWash);
      final hatchPaint = Paint()
        ..color = colors.actualStroke
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      const step = 4.2;
      for (var x = -size.height; x <= size.width; x += step) {
        canvas.drawLine(
          Offset(x, 0),
          Offset(x + size.height, size.height),
          hatchPaint,
        );
      }
      canvas.restore();
      canvas.drawRRect(
        rrect,
        Paint()
          ..color = colors.actualBorder
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _LegendSwatchPainter oldDelegate) {
    return oldDelegate.kind != kind || oldDelegate.colors != colors;
  }
}

class _DiffMetricBox extends StatelessWidget {
  const _DiffMetricBox({
    required this.label,
    required this.value,
    required this.valueKey,
    required this.accentColor,
  });

  final String label;
  final String value;
  final Key valueKey;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 10,
              color: palette.textSecondary,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: value == '0분' ? palette.textMuted : accentColor,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusQuoteStrip extends StatelessWidget {
  const _FocusQuoteStrip({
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('edit_quote_button'),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(AppRadius.control),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.control),
            border: Border.all(color: palette.border, width: 1),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.edit_note_outlined,
                size: 16,
                color: palette.primary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  hasQuote ? trimmed : '오늘의 다짐이나 목표를 적어보세요',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 12.5,
                    fontWeight: hasQuote ? FontWeight.w600 : FontWeight.w400,
                    color: hasQuote
                        ? palette.textPrimary
                        : palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 16,
                color: palette.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 목표(단색 쿨 블루) vs 실제 순공(고대비 코랄 45° 사선 Stipple 빗금) 비교 페인터.
class FocusComparisonTimetablePainter extends CustomPainter {
  FocusComparisonTimetablePainter({
    required this.visibleHourCount,
    required this.rowHeight,
    required this.hourColWidth,
    required this.plannedSlots,
    required this.focusSlots,
    required this.inspectedSpan,
    required this.palette,
    required this.colors,
  });

  final int visibleHourCount;
  final double rowHeight;
  final double hourColWidth;
  final Map<int, String> plannedSlots;
  final Map<int, String> focusSlots;
  final ComparedTimeSpan? inspectedSpan;
  final AppPalette palette;
  final FocusCompareColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final totalHeight = visibleHourCount * rowHeight;
    final slotAreaWidth = math.max(0.0, size.width - hourColWidth);
    final colWidth = slotAreaWidth / DailyPlannerPage.slotsPerHour;

    // 1. 왼쪽 시간 칼럼 바탕
    canvas.drawRect(
      Rect.fromLTWH(0, 0, hourColWidth, totalHeight),
      Paint()..color = palette.background,
    );

    // 2. 바닥 레이어: 목표(계획) 시간 — 쿨 블루 단색 블록
    final blueFillPaint = Paint()..color = colors.plannedFill;
    final blueBorderPaint = Paint()
      ..color = colors.plannedBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    _drawContiguousLayer(
      canvas: canvas,
      colWidth: colWidth,
      slots: plannedSlots,
      onDrawRRect: (rect, rrect) {
        canvas.drawRRect(rrect, blueFillPaint);
        canvas.drawRRect(rrect, blueBorderPaint);
      },
    );

    // 3. 상단 레이어: 타이머 측정 실제 순공 — 코랄 45° 사선(\) Stipple 빗금 오버레이
    final coralWashPaint = Paint()..color = colors.actualWash;
    final coralHatchPaint = Paint()
      ..color = colors.actualStroke
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    final coralBorderPaint = Paint()
      ..color = colors.actualBorder
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    _drawContiguousLayer(
      canvas: canvas,
      colWidth: colWidth,
      slots: focusSlots,
      onDrawRRect: (rect, rrect) {
        canvas.save();
        canvas.clipRRect(rrect);
        canvas.drawRect(rect, coralWashPaint);
        final h = rect.height;
        const step = 5.0;
        for (var x = -h; x <= rect.width; x += step) {
          canvas.drawLine(
            Offset(rect.left + x, rect.top),
            Offset(rect.left + x + h, rect.bottom),
            coralHatchPaint,
          );
        }
        canvas.restore();
        canvas.drawRRect(rrect, coralBorderPaint);
      },
    );

    // 4. 격자선 (10분 세로선, 30분 중앙선, 시간 가로선)
    final horizontalPaint = Paint()
      ..color = palette.border.withValues(alpha: 0.7)
      ..strokeWidth = 0.8;
    final boundaryPaint = Paint()
      ..color = palette.border
      ..strokeWidth = 1.0;
    final subColPaint = Paint()
      ..color = palette.border.withValues(alpha: 0.45)
      ..strokeWidth = 0.6;
    final midHourPaint = Paint()
      ..color = palette.border.withValues(alpha: 0.9)
      ..strokeWidth = 0.9;

    canvas.drawLine(
      Offset(hourColWidth, 0),
      Offset(hourColWidth, totalHeight),
      boundaryPaint,
    );
    for (var col = 1; col < DailyPlannerPage.slotsPerHour; col++) {
      final x = hourColWidth + col * colWidth;
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, totalHeight),
        col == 3 ? midHourPaint : subColPaint,
      );
    }
    for (var row = 1; row < visibleHourCount; row++) {
      final y = row * rowHeight;
      final isMajor =
          row % 6 == 0 || row == DailyPlannerPage.defaultVisibleHourCount;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isMajor ? boundaryPaint : horizontalPaint,
      );
    }

    // 5. 시간 숫자 라벨 (06~24, 01~05)
    for (var row = 0; row < visibleHourCount; row++) {
      final label = DailyPlannerPage.hourLabelForRow(row);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: row >= DailyPlannerPage.defaultVisibleHourCount
                ? palette.textMuted
                : palette.textSecondary,
            fontFamilyFallback: AppTextStyles.fontFallback,
            fontFeatures: AppTextStyles.tabularFeatures,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout(maxWidth: hourColWidth);
      final dy = row * rowHeight + (rowHeight - tp.height) / 2;
      final dx = (hourColWidth - tp.width) / 2;
      tp.paint(canvas, Offset(dx, dy));
    }

    // 6. 탭으로 선택한 비교 구간 하이라이트
    final span = inspectedSpan;
    if (span != null) {
      final highlightPaint = Paint()
        ..color = palette.textPrimary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      final maxVisibleSlot =
          visibleHourCount * DailyPlannerPage.slotsPerHour - 1;
      final clampedStart = span.startSlot.clamp(0, maxVisibleSlot);
      final clampedEnd = span.endSlotInclusive.clamp(0, maxVisibleSlot);
      if (span.startSlot <= maxVisibleSlot) {
        var cursor = clampedStart;
        while (cursor <= clampedEnd) {
          final row = cursor ~/ DailyPlannerPage.slotsPerHour;
          final rowStartCol = cursor % DailyPlannerPage.slotsPerHour;
          final rowLastSlot = (row + 1) * DailyPlannerPage.slotsPerHour - 1;
          final rowEnd = math.min(clampedEnd, rowLastSlot);
          final rowEndCol = rowEnd % DailyPlannerPage.slotsPerHour;

          final left = hourColWidth + rowStartCol * colWidth + 1.0;
          final right = hourColWidth + (rowEndCol + 1) * colWidth - 1.0;
          final top = row * rowHeight + 2.0;
          final bottom = top + rowHeight - 4.0;
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              Rect.fromLTRB(left, top, right, bottom),
              const Radius.circular(3),
            ),
            highlightPaint,
          );
          cursor = rowEnd + 1;
        }
      }
    }
  }

  void _drawContiguousLayer({
    required Canvas canvas,
    required double colWidth,
    required Map<int, String> slots,
    required void Function(Rect rect, RRect rrect) onDrawRRect,
  }) {
    for (var row = 0; row < visibleHourCount; row++) {
      final top = row * rowHeight + 2.0;
      final bottom = (row + 1) * rowHeight - 2.0;
      var col = 0;
      while (col < DailyPlannerPage.slotsPerHour) {
        final slot = row * DailyPlannerPage.slotsPerHour + col;
        final id = slots[slot];
        if (id == null) {
          col++;
          continue;
        }
        final startCol = col;
        while (col + 1 < DailyPlannerPage.slotsPerHour &&
            slots[row * DailyPlannerPage.slotsPerHour + col + 1] == id) {
          col++;
        }
        final endCol = col;
        final left = hourColWidth + startCol * colWidth + 1.0;
        final right = hourColWidth + (endCol + 1) * colWidth - 1.0;
        final rect = Rect.fromLTRB(left, top, right, bottom);
        final rrect = RRect.fromRectAndRadius(rect, const Radius.circular(3));
        onDrawRRect(rect, rrect);
        col++;
      }
    }
  }

  @override
  bool shouldRepaint(covariant FocusComparisonTimetablePainter oldDelegate) {
    return oldDelegate.visibleHourCount != visibleHourCount ||
        oldDelegate.rowHeight != rowHeight ||
        !mapEquals(oldDelegate.plannedSlots, plannedSlots) ||
        !mapEquals(oldDelegate.focusSlots, focusSlots) ||
        oldDelegate.inspectedSpan != inspectedSpan ||
        oldDelegate.palette != palette ||
        oldDelegate.colors != colors;
  }
}
