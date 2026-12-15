import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';
import 'time_block_editor_sheet.dart';

enum _TimetableToolMode {
  paint,
  erase,
  scroll,
}

/// 종이 스터디 플래너 감성의 [데일리 스터디 플래너 & 10분 타임테이블] 카드.
/// - 상단: YYYY년 MM월 DD일 (요일), 총 기록 시간(HH시간 MM분), 한눈에 보기(압축 뷰) 토글
/// - 팔레트 바: 과목 형광펜 선택 칩 + 지우개 + 칠하기 잠금 해제(스크롤 모드)
/// - 2단 분할 시트: 왼쪽 56% 과목별 TO DO / 오른쪽 44% 10분 단위 24시간 TIME TABLE
class DailyStudySheetCard extends StatefulWidget {
  const DailyStudySheetCard({
    super.key,
    required this.selectedDate,
    required this.isToday,
    required this.page,
    required this.subjects,
    this.allSubjects = const <StudySubject>[],
    this.isCompactView = false,
    required this.onToggleCompactView,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onPickDate,
    required this.onJumpToday,
    required this.onEditQuote,
    required this.onAddSubject,
    this.onAddSubjectAndReturn,
    required this.onEditSubject,
    this.onQuickUpdateSubject,
    this.onPromoteLegacyTag,
    required this.onAddTask,
    required this.onEditTask,
    required this.onToggleTask,
    required this.onDeleteTask,
    required this.onUpdateTimeSlots,
  });

  final DateTime selectedDate;
  final bool isToday;
  final DailyPlannerPage page;
  final List<StudySubject> subjects;
  final List<StudySubject> allSubjects;
  final bool isCompactView;
  final VoidCallback onToggleCompactView;

  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final VoidCallback onPickDate;
  final VoidCallback onJumpToday;
  final VoidCallback onEditQuote;
  final VoidCallback onAddSubject;
  final Future<StudySubject?> Function()? onAddSubjectAndReturn;
  final ValueChanged<StudySubject> onEditSubject;
  final Future<void> Function(StudySubject subject)? onQuickUpdateSubject;
  final ValueChanged<String>? onPromoteLegacyTag;
  final ValueChanged<String?> onAddTask;
  final ValueChanged<DailyTaskItem> onEditTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;
  final Future<void> Function(Map<int, String> nextSlotSubjects)
      onUpdateTimeSlots;

  @override
  State<DailyStudySheetCard> createState() => _DailyStudySheetCardState();
}

class _DailyStudySheetCardState extends State<DailyStudySheetCard> {
  _TimetableToolMode _toolMode = _TimetableToolMode.paint;
  late String _activeSubjectId;
  bool _showDawnHours = false;
  TimetableBlockSpan? _inspectedSpan;

  @override
  void initState() {
    super.initState();
    _activeSubjectId = widget.subjects.isNotEmpty
        ? widget.subjects.first.id
        : DailyPlannerPage.defaultSubjectId;
  }

  @override
  void didUpdateWidget(covariant DailyStudySheetCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    final availableIds = widget.subjects.map((s) => s.id).toSet();
    if (availableIds.isEmpty) {
      if (_activeSubjectId != DailyPlannerPage.defaultSubjectId) {
        _activeSubjectId = DailyPlannerPage.defaultSubjectId;
      }
    } else if (_activeSubjectId == DailyPlannerPage.defaultSubjectId ||
        !availableIds.contains(_activeSubjectId)) {
      _activeSubjectId = widget.subjects.first.id;
    }

    if (oldWidget.page.dateKey != widget.page.dateKey) {
      _inspectedSpan = null;
    } else if (_inspectedSpan != null) {
      final refreshed = widget.page.spanAtSlot(_inspectedSpan!.startSlot);
      if (refreshed == null ||
          refreshed.subjectId != _inspectedSpan!.subjectId) {
        _inspectedSpan = null;
      } else {
        _inspectedSpan = refreshed;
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

  Map<String, Color> _buildSubjectColorMap(
    Map<String, StudySubject> lookup,
    AppPalette palette,
  ) {
    final map = <String, Color>{
      DailyPlannerPage.defaultSubjectId: AppHighlighterPalette.colorAt(0),
    };
    lookup.forEach((id, subject) {
      map[id] = AppHighlighterPalette.colorAt(subject.colorIndex);
    });
    for (final id in widget.page.slotSubjects.values) {
      map.putIfAbsent(id, () => palette.primaryTint);
    }
    return map;
  }

  String _resolveSubjectName(
    String subjectId,
    Map<String, StudySubject> lookup,
  ) {
    if (subjectId == DailyPlannerPage.defaultSubjectId) {
      return '기본 학습';
    }
    return lookup[subjectId]?.name ?? '기록된 과목';
  }

  void _selectHighlighterSubject(String subjectId) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeSubjectId = subjectId;
      _toolMode = _TimetableToolMode.paint;
    });
  }

  void _selectEraser() {
    HapticFeedback.selectionClick();
    setState(() {
      _toolMode = _toolMode == _TimetableToolMode.erase
          ? _TimetableToolMode.paint
          : _TimetableToolMode.erase;
    });
  }

  void _toggleScrollMode() {
    HapticFeedback.selectionClick();
    setState(() {
      _toolMode = _toolMode == _TimetableToolMode.scroll
          ? _TimetableToolMode.paint
          : _TimetableToolMode.scroll;
    });
  }

  void _toggleDawnHours() {
    HapticFeedback.lightImpact();
    setState(() {
      _showDawnHours = !_showDawnHours;
    });
  }

  StudySubject? get _activeRealSubject {
    for (final s in widget.subjects) {
      if (s.id == _activeSubjectId) return s;
    }
    return null;
  }

  Future<void> _openTimeBlockEditor({
    TimetableBlockSpan? initialSpan,
    int? initialStartSlot,
    String? subjectId,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final result = await showTimeBlockEditorSheet(
      context,
      subjects: widget.subjects,
      initialSubjectId: subjectId ?? _activeSubjectId,
      initialSpan: initialSpan,
      initialStartSlot: initialStartSlot,
      onQuickAddSubject: widget.onAddSubjectAndReturn,
      onChangeSubjectColor: widget.onQuickUpdateSubject,
    );
    if (result == null || !mounted) return;
    await _applyTimeBlockResult(result);
  }

  Future<void> _applyTimeBlockResult(TimeBlockEditResult result) async {
    var workingPage = widget.page;
    final prev = result.previousSpan;
    if (prev != null) {
      workingPage = workingPage.paintLinearRange(
        prev.startSlot,
        prev.endSlotInclusive,
        null,
      );
    }

    if (result.deleted) {
      setState(() => _inspectedSpan = null);
      await widget.onUpdateTimeSlots(workingPage.slotSubjects);
      return;
    }

    workingPage = workingPage.paintLinearRange(
      result.startSlot,
      result.endSlotInclusive,
      result.subjectId,
    );
    final nextInspect = workingPage.spanAtSlot(result.startSlot);
    setState(() {
      _activeSubjectId = result.subjectId;
      _toolMode = _TimetableToolMode.paint;
      _inspectedSpan = nextInspect;
    });
    await widget.onUpdateTimeSlots(workingPage.slotSubjects);
  }

  Future<void> _openQuickColorPicker() async {
    final target = _activeRealSubject;
    if (target == null) {
      widget.onAddSubject();
      return;
    }
    HapticFeedback.lightImpact();
    final picked = await showQuickColorPickerSheet(
      context,
      subject: target,
      allSubjects: widget.subjects,
    );
    if (picked == null || !mounted) return;
    if (picked == -1) {
      widget.onEditSubject(target);
      return;
    }
    if (picked != target.colorIndex) {
      if (widget.onQuickUpdateSubject != null) {
        await widget.onQuickUpdateSubject!(target.copyWith(colorIndex: picked));
      } else {
        widget.onEditSubject(target.copyWith(colorIndex: picked));
      }
    }
  }

  Future<void> _deleteInspectedSpan() async {
    final span = _inspectedSpan;
    if (span == null) return;
    HapticFeedback.lightImpact();
    final nextPage = widget.page.paintLinearRange(
      span.startSlot,
      span.endSlotInclusive,
      null,
    );
    setState(() => _inspectedSpan = null);
    await widget.onUpdateTimeSlots(nextPage.slotSubjects);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final compact = widget.isCompactView;
    final lookup = _subjectLookup;
    final subjectColorMap = _buildSubjectColorMap(lookup, palette);

    return FlatCard(
      key: const Key('daily_study_sheet_card'),
      padding: EdgeInsets.all(compact ? 12 : AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _PlannerTopHeader(
            selectedDate: widget.selectedDate,
            isToday: widget.isToday,
            isCompactView: compact,
            onPrevDate: widget.onPrevDate,
            onNextDate: widget.onNextDate,
            onPickDate: widget.onPickDate,
            onJumpToday: widget.onJumpToday,
            onToggleCompactView: widget.onToggleCompactView,
          ),
          SizedBox(height: compact ? 8 : AppSpacing.elementGap),
          _TotalRecordedSummaryBar(
            page: widget.page,
            isCompactView: compact,
          ),
          if (!compact || widget.page.quote.trim().isNotEmpty) ...<Widget>[
            SizedBox(height: compact ? 6 : 10),
            _DailyQuoteStrip(
              quote: widget.page.quote,
              isCompactView: compact,
              onTap: widget.onEditQuote,
            ),
          ],
          if (!compact) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            _TimetablePaletteBar(
              subjects: widget.subjects,
              activeSubjectId: _activeSubjectId,
              activeRealSubject: _activeRealSubject,
              toolMode: _toolMode,
              onSelectSubject: _selectHighlighterSubject,
              onAddSubject: widget.onAddSubject,
              onQuickAddTimeBlock: () => _openTimeBlockEditor(),
              onQuickColorChange: _openQuickColorPicker,
              onToggleEraser: _selectEraser,
              onToggleScrollLock: _toggleScrollMode,
            ),
          ],
          if (_inspectedSpan != null) ...<Widget>[
            SizedBox(height: compact ? 6 : 8),
            _SlotSpanInfoBadge(
              span: _inspectedSpan!,
              subjectName:
                  _resolveSubjectName(_inspectedSpan!.subjectId, lookup),
              color: subjectColorMap[_inspectedSpan!.subjectId] ??
                  AppHighlighterPalette.colorAt(0),
              onEdit: () => _openTimeBlockEditor(initialSpan: _inspectedSpan),
              onDelete: _deleteInspectedSpan,
              onClose: () => setState(() => _inspectedSpan = null),
            ),
          ] else if (!compact) ...<Widget>[
            const SizedBox(height: 6),
            _ToolModeHintLine(toolMode: _toolMode),
          ],
          SizedBox(height: compact ? 8 : AppSpacing.elementGap),
          _PaperPlannerSpread(
            page: widget.page,
            subjects: widget.subjects,
            subjectLookup: lookup,
            subjectColors: subjectColorMap,
            activeSubjectId: _activeSubjectId,
            toolMode: _toolMode,
            showDawnHours: _showDawnHours,
            isCompactView: compact,
            inspectedSpan: _inspectedSpan,
            onSelectHighlighterSubject: _selectHighlighterSubject,
            onAddSubject: widget.onAddSubject,
            onEditSubject: widget.onEditSubject,
            onAddTimeForSubject: (subjectId) =>
                _openTimeBlockEditor(subjectId: subjectId),
            onPromoteLegacyTag: widget.onPromoteLegacyTag,
            onAddTask: widget.onAddTask,
            onEditTask: widget.onEditTask,
            onToggleTask: widget.onToggleTask,
            onDeleteTask: widget.onDeleteTask,
            onToggleDawnHours: _toggleDawnHours,
            onInspectSpan: (span) => setState(() => _inspectedSpan = span),
            onTapEmptySlotInScrollMode: (slot) =>
                _openTimeBlockEditor(initialStartSlot: slot),
            onCommitSlotSubjects: (nextSlots, nextInspect) async {
              if (mounted) {
                setState(() => _inspectedSpan = nextInspect);
              }
              await widget.onUpdateTimeSlots(nextSlots);
            },
          ),
        ],
      ),
    );
  }
}

class _PlannerTopHeader extends StatelessWidget {
  const _PlannerTopHeader({
    required this.selectedDate,
    required this.isToday,
    required this.isCompactView,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onPickDate,
    required this.onJumpToday,
    required this.onToggleCompactView,
  });

  final DateTime selectedDate;
  final bool isToday;
  final bool isCompactView;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final VoidCallback onPickDate;
  final VoidCallback onJumpToday;
  final VoidCallback onToggleCompactView;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fullDateLabel = formatPlannerFullDate(selectedDate);

    return Row(
      children: <Widget>[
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
        Expanded(
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              key: const Key('pick_date_button'),
              onTap: () {
                HapticFeedback.lightImpact();
                onPickDate();
              },
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          fullDateLabel,
                          key: const Key('planner_full_date_text'),
                          maxLines: 1,
                          style: AppTextStyles.tabular(
                            AppTextStyles.title(context).copyWith(
                              fontSize: isCompactView ? 14 : 15.5,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 13,
                      color: palette.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
          ),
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
        if (!isToday) ...<Widget>[
          const SizedBox(width: 4),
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
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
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
        const SizedBox(width: 6),
        Material(
          color: isCompactView ? palette.primary : palette.background,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: const Key('planner_compact_view_toggle'),
            onTap: () {
              HapticFeedback.lightImpact();
              onToggleCompactView();
            },
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 9),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: isCompactView ? palette.primary : palette.border,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    isCompactView
                        ? Icons.unfold_more_rounded
                        : Icons.crop_free_rounded,
                    size: 14,
                    color: isCompactView
                        ? palette.onPrimary
                        : palette.textPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isCompactView ? '일반 뷰' : '한눈에 보기',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isCompactView
                          ? palette.onPrimary
                          : palette.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SmallNavButton extends StatelessWidget {
  const _SmallNavButton({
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

class _TotalRecordedSummaryBar extends StatelessWidget {
  const _TotalRecordedSummaryBar({
    required this.page,
    required this.isCompactView,
  });

  final DailyPlannerPage page;
  final bool isCompactView;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final totalMinutes = page.timetableMinutes;
    final hasRecord = totalMinutes > 0;

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isCompactView ? 10 : 12,
        vertical: isCompactView ? 7 : 10,
      ),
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
                  '오늘 총 기록 시간',
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: isCompactView ? 10 : 11,
                    fontWeight: FontWeight.w700,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  '10분 칸 ${page.slotSubjects.length}개 · 할 일 ${page.completedTaskCount}/${page.tasks.length}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: isCompactView ? 10.5 : 11.5,
                      color: palette.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatTimetableKoreanHm(totalMinutes),
            key: const Key('timetable_total_time'),
            style: AppTextStyles.displayNumeric(context).copyWith(
              fontSize: isCompactView ? 18 : 22,
              color: hasRecord ? palette.primary : palette.textPrimary,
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
    required this.isCompactView,
    required this.onTap,
  });

  final String quote;
  final bool isCompactView;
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
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: isCompactView ? 6 : 8,
          ),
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
                  maxLines: isCompactView ? 1 : 2,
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
              if (!isCompactView) ...<Widget>[
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right,
                  size: 16,
                  color: palette.textMuted,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TimetablePaletteBar extends StatelessWidget {
  const _TimetablePaletteBar({
    required this.subjects,
    required this.activeSubjectId,
    required this.activeRealSubject,
    required this.toolMode,
    required this.onSelectSubject,
    required this.onAddSubject,
    required this.onQuickAddTimeBlock,
    required this.onQuickColorChange,
    required this.onToggleEraser,
    required this.onToggleScrollLock,
  });

  final List<StudySubject> subjects;
  final String activeSubjectId;
  final StudySubject? activeRealSubject;
  final _TimetableToolMode toolMode;
  final ValueChanged<String> onSelectSubject;
  final VoidCallback onAddSubject;
  final VoidCallback onQuickAddTimeBlock;
  final VoidCallback onQuickColorChange;
  final VoidCallback onToggleEraser;
  final VoidCallback onToggleScrollLock;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isEraser = toolMode == _TimetableToolMode.erase;
    final isScrollMode = toolMode == _TimetableToolMode.scroll;
    final activeColor = activeRealSubject != null
        ? AppHighlighterPalette.colorAt(activeRealSubject!.colorIndex)
        : AppHighlighterPalette.colorAt(0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: <Widget>[
              if (subjects.isEmpty)
                _PaletteHighlighterChip(
                  key: const Key(
                    'tt_palette_subject_${DailyPlannerPage.defaultSubjectId}',
                  ),
                  label: '기본 형광펜',
                  fillColor: AppHighlighterPalette.colorAt(0),
                  isSelected: toolMode == _TimetableToolMode.paint &&
                      activeSubjectId == DailyPlannerPage.defaultSubjectId,
                  onTap: () =>
                      onSelectSubject(DailyPlannerPage.defaultSubjectId),
                )
              else
                for (var i = 0; i < subjects.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(width: 6),
                  _PaletteHighlighterChip(
                    key: Key('tt_palette_subject_${subjects[i].id}'),
                    label: subjects[i].name,
                    fillColor: AppHighlighterPalette.colorAt(
                      subjects[i].colorIndex,
                    ),
                    isSelected: toolMode == _TimetableToolMode.paint &&
                        activeSubjectId == subjects[i].id,
                    onTap: () => onSelectSubject(subjects[i].id),
                  ),
                ],
              const SizedBox(width: 6),
              Material(
                color: palette.background,
                borderRadius: BorderRadius.circular(6),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('tt_palette_add_subject'),
                  onTap: onAddSubject,
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: palette.border, width: 1),
                    ),
                    child: Text(
                      '+ 과목',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11.5,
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
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickToolButton(
                buttonKey: const Key('tt_add_time_block_button'),
                tooltip: '과목·시간을 선택해 10분 칸 한 번에 입력',
                icon: Icons.schedule_rounded,
                label: '+ 시간',
                active: false,
                onTap: onQuickAddTimeBlock,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Tooltip(
                message: activeRealSubject == null
                    ? '과목을 먼저 추가해 주세요'
                    : '${activeRealSubject!.name} 형광펜 색 1탭 변경',
                child: Material(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(8),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('tt_quick_color_button'),
                    onTap: onQuickColorChange,
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 30,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: palette.border, width: 1),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Container(
                            width: 11,
                            height: 11,
                            decoration: BoxDecoration(
                              color: activeColor,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppHighlighterPalette.inkColor
                                    .withValues(alpha: 0.35),
                                width: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              '색 변경',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: palette.textBody,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _QuickToolButton(
                buttonKey: const Key('tt_tool_eraser'),
                tooltip: '지우개 (드래그로 연속 삭제)',
                icon: Icons.auto_fix_off_outlined,
                label: '지우개',
                active: isEraser,
                onTap: onToggleEraser,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _QuickToolButton(
                buttonKey: const Key('tt_tool_scroll_lock'),
                tooltip: isScrollMode
                    ? '스크롤 모드 (탭하면 빈 칸 시간 추가 · 칠한 칸 수정)'
                    : '세로 스크롤 모드로 전환',
                icon: isScrollMode
                    ? Icons.swap_vert_rounded
                    : Icons.pan_tool_alt_outlined,
                label: isScrollMode ? '스크롤 중' : '스크롤',
                active: isScrollMode,
                onTap: onToggleScrollLock,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickToolButton extends StatelessWidget {
  const _QuickToolButton({
    this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final Key? buttonKey;
  final String tooltip;
  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? palette.primary : palette.surface,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 5),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: active ? palette.primary : palette.border,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 13.5,
                  color: active ? palette.onPrimary : palette.textBody,
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: active ? palette.onPrimary : palette.textBody,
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

class _PaletteHighlighterChip extends StatelessWidget {
  const _PaletteHighlighterChip({
    super.key,
    required this.label,
    required this.fillColor,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final Color fillColor;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: isSelected
                  ? palette.primary
                  : AppHighlighterPalette.inkColor.withValues(alpha: 0.2),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (isSelected) ...<Widget>[
                const Icon(
                  Icons.edit_rounded,
                  size: 11,
                  color: AppHighlighterPalette.inkColor,
                ),
                const SizedBox(width: 3),
              ],
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppHighlighterPalette.inkColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotSpanInfoBadge extends StatelessWidget {
  const _SlotSpanInfoBadge({
    required this.span,
    required this.subjectName,
    required this.color,
    required this.onEdit,
    required this.onDelete,
    required this.onClose,
  });

  final TimetableBlockSpan span;
  final String subjectName;
  final Color color;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      key: const Key('tt_slot_info_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: palette.primary, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: <Widget>[
                    Container(
                      width: 11,
                      height: 11,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(3),
                        border: Border.all(
                          color: AppHighlighterPalette.inkColor
                              .withValues(alpha: 0.3),
                          width: 0.8,
                        ),
                      ),
                    ),
                    const SizedBox(width: 7),
                    Expanded(
                      child: Text(
                        span.formatBadgeLabel(subjectName),
                        key: const Key('tt_slot_info_text'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: palette.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Material(
            color: palette.primaryTint,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('tt_slot_info_edit'),
              onTap: onEdit,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Text(
                  '수정',
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.primary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Tooltip(
            message: '이 구간 삭제',
            child: InkWell(
              key: const Key('tt_slot_info_delete'),
              onTap: onDelete,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: palette.textSecondary,
                ),
              ),
            ),
          ),
          InkWell(
            key: const Key('tt_slot_info_close'),
            onTap: onClose,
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
    );
  }
}

class _ToolModeHintLine extends StatelessWidget {
  const _ToolModeHintLine({required this.toolMode});

  final _TimetableToolMode toolMode;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final String message;
    switch (toolMode) {
      case _TimetableToolMode.paint:
        message = '드래그 칠하기 또는 "+ 시간" 버튼으로 바로 입력 · 칠한 칸 탭 시 수정/삭제';
      case _TimetableToolMode.erase:
        message = '지우개 모드 · 오른쪽 칸을 드래그해 연속 지우기';
      case _TimetableToolMode.scroll:
        message = '스크롤 모드 · 자유롭게 이동 · 빈 칸 탭으로 시간 입력 / 칠한 칸 탭으로 수정';
    }
    return Text(
      message,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppTextStyles.caption(context).copyWith(
        fontSize: 11,
        color: palette.textSecondary,
      ),
    );
  }
}

class _PaperPlannerSpread extends StatelessWidget {
  const _PaperPlannerSpread({
    required this.page,
    required this.subjects,
    required this.subjectLookup,
    required this.subjectColors,
    required this.activeSubjectId,
    required this.toolMode,
    required this.showDawnHours,
    required this.isCompactView,
    required this.inspectedSpan,
    required this.onSelectHighlighterSubject,
    required this.onAddSubject,
    required this.onEditSubject,
    required this.onAddTimeForSubject,
    this.onPromoteLegacyTag,
    required this.onAddTask,
    required this.onEditTask,
    required this.onToggleTask,
    required this.onDeleteTask,
    required this.onToggleDawnHours,
    required this.onInspectSpan,
    required this.onTapEmptySlotInScrollMode,
    required this.onCommitSlotSubjects,
  });

  final DailyPlannerPage page;
  final List<StudySubject> subjects;
  final Map<String, StudySubject> subjectLookup;
  final Map<String, Color> subjectColors;
  final String activeSubjectId;
  final _TimetableToolMode toolMode;
  final bool showDawnHours;
  final bool isCompactView;
  final TimetableBlockSpan? inspectedSpan;

  final ValueChanged<String> onSelectHighlighterSubject;
  final VoidCallback onAddSubject;
  final ValueChanged<StudySubject> onEditSubject;
  final ValueChanged<String> onAddTimeForSubject;
  final ValueChanged<String>? onPromoteLegacyTag;
  final ValueChanged<String?> onAddTask;
  final ValueChanged<DailyTaskItem> onEditTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;
  final VoidCallback onToggleDawnHours;
  final ValueChanged<TimetableBlockSpan?> onInspectSpan;
  final ValueChanged<int> onTapEmptySlotInScrollMode;
  final Future<void> Function(
    Map<int, String> nextSlots,
    TimetableBlockSpan? nextInspect,
  ) onCommitSlotSubjects;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final headerHeight = isCompactView ? 24.0 : 32.0;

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
              flex: 56,
              child: _SubjectTodoColumn(
                tasks: page.tasks,
                subjects: subjects,
                activeSubjectId: activeSubjectId,
                toolMode: toolMode,
                headerHeight: headerHeight,
                isCompactView: isCompactView,
                onSelectSubject: onSelectHighlighterSubject,
                onAddSubject: onAddSubject,
                onEditSubject: onEditSubject,
                onAddTimeForSubject: onAddTimeForSubject,
                onPromoteLegacyTag: onPromoteLegacyTag,
                onAddTask: onAddTask,
                onEditTask: onEditTask,
                onToggleTask: onToggleTask,
                onDeleteTask: onDeleteTask,
              ),
            ),
            VerticalDivider(
              width: 1,
              thickness: 1,
              color: palette.border,
            ),
            Expanded(
              flex: 44,
              child: _TenMinuteTimetableColumn(
                page: page,
                subjectColors: subjectColors,
                activeSubjectId: activeSubjectId,
                toolMode: toolMode,
                showDawnHours: showDawnHours,
                isCompactView: isCompactView,
                headerHeight: headerHeight,
                inspectedSpan: inspectedSpan,
                onToggleDawnHours: onToggleDawnHours,
                onInspectSpan: onInspectSpan,
                onTapEmptySlotInScrollMode: onTapEmptySlotInScrollMode,
                onCommitSlotSubjects: onCommitSlotSubjects,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectTodoColumn extends StatelessWidget {
  const _SubjectTodoColumn({
    required this.tasks,
    required this.subjects,
    required this.activeSubjectId,
    required this.toolMode,
    required this.headerHeight,
    required this.isCompactView,
    required this.onSelectSubject,
    required this.onAddSubject,
    required this.onEditSubject,
    required this.onAddTimeForSubject,
    this.onPromoteLegacyTag,
    required this.onAddTask,
    required this.onEditTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  final List<DailyTaskItem> tasks;
  final List<StudySubject> subjects;
  final String activeSubjectId;
  final _TimetableToolMode toolMode;
  final double headerHeight;
  final bool isCompactView;
  final ValueChanged<String> onSelectSubject;
  final VoidCallback onAddSubject;
  final ValueChanged<StudySubject> onEditSubject;
  final ValueChanged<String> onAddTimeForSubject;
  final ValueChanged<String>? onPromoteLegacyTag;
  final ValueChanged<String?> onAddTask;
  final ValueChanged<DailyTaskItem> onEditTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subjectById = <String, StudySubject>{
      for (final s in subjects) s.id: s,
    };
    final subjectIdByName = <String, String>{};
    for (final s in subjects) {
      final trimmed = s.name.trim();
      if (trimmed.isNotEmpty) {
        subjectIdByName.putIfAbsent(trimmed, () => s.id);
      }
    }

    final tasksBySubjectId = <String, List<DailyTaskItem>>{
      for (final s in subjects) s.id: <DailyTaskItem>[],
    };
    final extraGroups = <String, List<DailyTaskItem>>{};

    for (final task in tasks) {
      String? targetId;
      if (task.subjectId.isNotEmpty && subjectById.containsKey(task.subjectId)) {
        targetId = task.subjectId;
      } else {
        final tag = task.subjectTag.trim();
        if (tag.isNotEmpty && subjectIdByName.containsKey(tag)) {
          targetId = subjectIdByName[tag];
        }
      }

      if (targetId != null) {
        tasksBySubjectId[targetId]!.add(task);
      } else {
        final label = task.subjectTag.trim().isEmpty ? '기타 할 일' : task.subjectTag.trim();
        extraGroups.putIfAbsent(label, () => <DailyTaskItem>[]).add(task);
      }
    }

    final hasNothing = subjects.isEmpty && tasks.isEmpty;

    return CustomPaint(
      painter: _RuledPaperBackgroundPainter(
        topOffset: headerHeight,
        lineSpacing: isCompactView ? 20.0 : 28.0,
        lineColor: palette.border.withValues(alpha: 0.35),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: headerHeight,
            padding: EdgeInsets.symmetric(horizontal: isCompactView ? 6 : 8),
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
                    'SUBJECT · TO DO',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: isCompactView ? 9.5 : 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: palette.textPrimary,
                    ),
                  ),
                ),
                if (!isCompactView) ...<Widget>[
                  InkWell(
                    key: const Key('planner_header_add_subject_button'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onAddSubject();
                    },
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Padding(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                      child: Text(
                        '+과목',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Material(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: InkWell(
                      key: const Key('add_daily_task_button'),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onAddTask(subjects.isEmpty ? null : activeSubjectId);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        child: Text(
                          '+ 할 일',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 10.5,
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
          if (hasNothing)
            Container(
              color: palette.surface,
              padding: const EdgeInsets.fromLTRB(10, 14, 10, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '과목과 할 일을 추가하면 종이 플래너처럼 형광펜으로 정리할 수 있어요.',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 12.5,
                      color: palette.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      Material(
                        color: palette.primary,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          key: const Key('planner_add_subject_button'),
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onAddSubject();
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Text(
                              '+ 과목 추가',
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: palette.onPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Material(
                        color: palette.background,
                        borderRadius: BorderRadius.circular(8),
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            onAddTask(null);
                          },
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: palette.border, width: 1),
                            ),
                            child: Text(
                              '+ 할 일만 추가',
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.textBody,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            )
          else ...<Widget>[
            for (final subject in subjects)
              _SubjectTodoGroup(
                subject: subject,
                tasks: tasksBySubjectId[subject.id] ?? const <DailyTaskItem>[],
                isSelectedHighlighter:
                    toolMode == _TimetableToolMode.paint &&
                    activeSubjectId == subject.id,
                isCompactView: isCompactView,
                onSelectHighlighter: () => onSelectSubject(subject.id),
                onEditSubject: () => onEditSubject(subject),
                onAddTime: () => onAddTimeForSubject(subject.id),
                onAddTask: () => onAddTask(subject.id),
                onEditTask: onEditTask,
                onToggleTask: onToggleTask,
                onDeleteTask: onDeleteTask,
              ),
            for (final entry in extraGroups.entries)
              _LegacyTagTodoGroup(
                tagLabel: entry.key,
                tasks: entry.value,
                isCompactView: isCompactView,
                onPromoteTag: onPromoteLegacyTag == null
                    ? null
                    : () => onPromoteLegacyTag!(entry.key),
                onEditTask: onEditTask,
                onToggleTask: onToggleTask,
                onDeleteTask: onDeleteTask,
              ),
          ],
        ],
      ),
    );
  }
}

class _SubjectTodoGroup extends StatelessWidget {
  const _SubjectTodoGroup({
    required this.subject,
    required this.tasks,
    required this.isSelectedHighlighter,
    required this.isCompactView,
    required this.onSelectHighlighter,
    required this.onEditSubject,
    required this.onAddTime,
    required this.onAddTask,
    required this.onEditTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  final StudySubject subject;
  final List<DailyTaskItem> tasks;
  final bool isSelectedHighlighter;
  final bool isCompactView;
  final VoidCallback onSelectHighlighter;
  final VoidCallback onEditSubject;
  final VoidCallback onAddTime;
  final VoidCallback onAddTask;
  final ValueChanged<DailyTaskItem> onEditTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final highlighterColor = AppHighlighterPalette.colorAt(subject.colorIndex);
    final emptyLineCount = tasks.isEmpty ? 3 : (tasks.length == 1 ? 2 : 1);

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
      padding: EdgeInsets.fromLTRB(
        isCompactView ? 6 : 8,
        isCompactView ? 5 : 8,
        isCompactView ? 4 : 6,
        isCompactView ? 5 : 6,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: Material(
                  color: highlighterColor,
                  borderRadius: BorderRadius.circular(6),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: Key('planner_subject_tag_${subject.id}'),
                    onTap: onSelectHighlighter,
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompactView ? 7 : 10,
                        vertical: isCompactView ? 2 : 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(6),
                        border: isSelectedHighlighter
                            ? Border.all(
                                color: AppHighlighterPalette.inkColor,
                                width: 1.5,
                              )
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          if (isSelectedHighlighter) ...<Widget>[
                            Icon(
                              Icons.edit_rounded,
                              size: isCompactView ? 10 : 11,
                              color: AppHighlighterPalette.inkColor,
                            ),
                            const SizedBox(width: 3),
                          ],
                          Flexible(
                            child: Text(
                              subject.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySemiBold(context)
                                  .copyWith(
                                fontSize: isCompactView ? 11 : 13,
                                fontWeight: FontWeight.w600,
                                color: AppHighlighterPalette.inkColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (!isCompactView) ...<Widget>[
                const SizedBox(width: 2),
                Tooltip(
                  message: '과목·형광펜 색상 변경',
                  child: InkWell(
                    key: Key('planner_edit_subject_${subject.id}'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onEditSubject();
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(3.5),
                      child: Icon(
                        Icons.palette_outlined,
                        size: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: '공부 시간 추가',
                  child: InkWell(
                    key: Key('planner_add_time_for_${subject.id}'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onAddTime();
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(3.5),
                      child: Icon(
                        Icons.schedule_outlined,
                        size: 14,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ),
                Tooltip(
                  message: '할 일 추가',
                  child: InkWell(
                    key: Key('planner_add_task_for_${subject.id}'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onAddTask();
                    },
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.all(3.5),
                      child: Icon(
                        Icons.add,
                        size: 15,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (!isCompactView) const SizedBox(height: 3),
          for (final task in tasks)
            _DailyTaskLine(
              task: task,
              isCompactView: isCompactView,
              onToggle: () {
                HapticFeedback.lightImpact();
                onToggleTask(task.id);
              },
              onEdit: () => onEditTask(task),
              onDelete: () {
                HapticFeedback.lightImpact();
                onDeleteTask(task.id);
              },
            ),
          if (!isCompactView)
            for (var lineIndex = 0; lineIndex < emptyLineCount; lineIndex++)
              _EmptyRuledTodoLine(
                lineKey: lineIndex == 0
                    ? Key('planner_empty_todo_line_${subject.id}')
                    : null,
                hintText: lineIndex == 0
                    ? (tasks.isEmpty
                        ? '+ ${subject.name} 할 일 추가 (여러 줄)'
                        : '+ 줄 추가 (여러 줄 가능)')
                    : null,
                showBottomBorder: lineIndex < emptyLineCount - 1,
                onTap: () {
                  HapticFeedback.lightImpact();
                  onAddTask();
                },
              ),
        ],
      ),
    );
  }
}

class _EmptyRuledTodoLine extends StatelessWidget {
  const _EmptyRuledTodoLine({
    this.lineKey,
    this.hintText,
    this.showBottomBorder = true,
    required this.onTap,
  });

  final Key? lineKey;
  final String? hintText;
  final bool showBottomBorder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      key: lineKey,
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Container(
        constraints: const BoxConstraints(minHeight: 27),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
        decoration: showBottomBorder
            ? BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: palette.border.withValues(alpha: 0.48),
                    width: 1,
                  ),
                ),
              )
            : null,
        child: Row(
          children: <Widget>[
            Container(
              width: 15,
              height: 15,
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.85),
                  width: 1.1,
                ),
              ),
            ),
            const SizedBox(width: 6),
            if (hintText != null)
              Expanded(
                child: Text(
                  hintText!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11.5,
                    color: palette.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _RuledPaperBackgroundPainter extends CustomPainter {
  const _RuledPaperBackgroundPainter({
    required this.topOffset,
    required this.lineSpacing,
    required this.lineColor,
  });

  final double topOffset;
  final double lineSpacing;
  final Color lineColor;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.height <= topOffset + lineSpacing) return;
    final paint = Paint()
      ..color = lineColor
      ..strokeWidth = 1;
    var y = topOffset + lineSpacing;
    while (y < size.height - 2) {
      canvas.drawLine(Offset(6, y), Offset(size.width - 6, y), paint);
      y += lineSpacing;
    }
  }

  @override
  bool shouldRepaint(covariant _RuledPaperBackgroundPainter oldDelegate) {
    return topOffset != oldDelegate.topOffset ||
        lineSpacing != oldDelegate.lineSpacing ||
        lineColor != oldDelegate.lineColor;
  }
}

class _LegacyTagTodoGroup extends StatelessWidget {
  const _LegacyTagTodoGroup({
    required this.tagLabel,
    required this.tasks,
    required this.isCompactView,
    this.onPromoteTag,
    required this.onEditTask,
    required this.onToggleTask,
    required this.onDeleteTask,
  });

  final String tagLabel;
  final List<DailyTaskItem> tasks;
  final bool isCompactView;
  final VoidCallback? onPromoteTag;
  final ValueChanged<DailyTaskItem> onEditTask;
  final ValueChanged<String> onToggleTask;
  final ValueChanged<String> onDeleteTask;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final tagColor = AppHighlighterPalette.colorAt(15);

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
      padding: EdgeInsets.fromLTRB(
        isCompactView ? 6 : 8,
        isCompactView ? 5 : 8,
        isCompactView ? 4 : 6,
        isCompactView ? 5 : 7,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Flexible(
                child: Material(
                  color: tagColor,
                  borderRadius: BorderRadius.circular(6),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onPromoteTag,
                    borderRadius: BorderRadius.circular(6),
                    child: Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: isCompactView ? 7 : 10,
                        vertical: isCompactView ? 2 : 4,
                      ),
                      child: Text(
                        tagLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemiBold(context).copyWith(
                          fontSize: isCompactView ? 11 : 13,
                          fontWeight: FontWeight.w600,
                          color: AppHighlighterPalette.inkColor,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (!isCompactView && onPromoteTag != null) ...<Widget>[
                const SizedBox(width: 4),
                InkWell(
                  key: Key('planner_promote_tag_$tagLabel'),
                  onTap: onPromoteTag,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    child: Text(
                      '색 설정',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          for (final task in tasks)
            _DailyTaskLine(
              task: task,
              isCompactView: isCompactView,
              onToggle: () {
                HapticFeedback.lightImpact();
                onToggleTask(task.id);
              },
              onEdit: () => onEditTask(task),
              onDelete: () {
                HapticFeedback.lightImpact();
                onDeleteTask(task.id);
              },
            ),
        ],
      ),
    );
  }
}

class _DailyTaskLine extends StatelessWidget {
  const _DailyTaskLine({
    required this.task,
    required this.isCompactView,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final DailyTaskItem task;
  final bool isCompactView;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final checkboxSize = isCompactView ? 13.0 : 16.0;

    return Container(
      constraints: BoxConstraints(minHeight: isCompactView ? 22 : 28),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: palette.border.withValues(alpha: 0.48),
            width: 1,
          ),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: <Widget>[
          Expanded(
            child: InkWell(
              key: Key('toggle_daily_task_${task.id}'),
              onTap: onToggle,
              borderRadius: BorderRadius.circular(6),
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: 2,
                  vertical: isCompactView ? 3 : 5,
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Padding(
                      padding: EdgeInsets.only(top: isCompactView ? 1 : 2),
                      child: Container(
                        width: checkboxSize,
                        height: checkboxSize,
                        decoration: BoxDecoration(
                          color: task.isDone ? palette.primary : palette.surface,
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
                                size: isCompactView ? 9 : 12,
                                color: palette.onPrimary,
                              )
                            : null,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        task.title,
                        maxLines: isCompactView ? 1 : 3,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.body(context).copyWith(
                          fontSize: isCompactView ? 11.5 : 13.5,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: task.isDone
                              ? palette.textMuted
                              : palette.textPrimary,
                          decoration: task.isDone
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (!isCompactView)
            PopupMenuButton<String>(
              key: Key('daily_task_menu_${task.id}'),
              tooltip: '할 일 메뉴',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 26, minHeight: 28),
              icon: Icon(
                Icons.more_horiz,
                size: 16,
                color: palette.textMuted,
              ),
              onSelected: (value) {
                HapticFeedback.lightImpact();
                if (value == 'edit') {
                  onEdit();
                } else if (value == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (_) => <PopupMenuEntry<String>>[
                PopupMenuItem<String>(
                  key: Key('edit_daily_task_${task.id}'),
                  value: 'edit',
                  child: const Text('할 일 수정'),
                ),
                PopupMenuItem<String>(
                  key: Key('delete_daily_task_${task.id}'),
                  value: 'delete',
                  child: const Text('할 일 삭제'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TenMinuteTimetableColumn extends StatefulWidget {
  const _TenMinuteTimetableColumn({
    required this.page,
    required this.subjectColors,
    required this.activeSubjectId,
    required this.toolMode,
    required this.showDawnHours,
    required this.isCompactView,
    required this.headerHeight,
    required this.inspectedSpan,
    required this.onToggleDawnHours,
    required this.onInspectSpan,
    required this.onTapEmptySlotInScrollMode,
    required this.onCommitSlotSubjects,
  });

  final DailyPlannerPage page;
  final Map<String, Color> subjectColors;
  final String activeSubjectId;
  final _TimetableToolMode toolMode;
  final bool showDawnHours;
  final bool isCompactView;
  final double headerHeight;
  final TimetableBlockSpan? inspectedSpan;
  final VoidCallback onToggleDawnHours;
  final ValueChanged<TimetableBlockSpan?> onInspectSpan;
  final ValueChanged<int> onTapEmptySlotInScrollMode;
  final Future<void> Function(
    Map<int, String> nextSlots,
    TimetableBlockSpan? nextInspect,
  ) onCommitSlotSubjects;

  @override
  State<_TenMinuteTimetableColumn> createState() =>
      _TenMinuteTimetableColumnState();
}

class _TenMinuteTimetableColumnState extends State<_TenMinuteTimetableColumn> {
  static const double _hourColWidth = 22.0;

  int? _dragAnchorSlot;
  int? _dragCurrentSlot;
  bool _didDragAcrossSlots = false;

  int get _visibleHourCount => widget.showDawnHours
      ? DailyPlannerPage.hourCount
      : DailyPlannerPage.defaultVisibleHourCount;

  double get _rowHeight => widget.isCompactView
      ? (widget.showDawnHours ? 13.5 : 15.0)
      : 28.0;

  int? _slotFromGlobalPosition(
    BuildContext gridContext,
    Offset globalPosition, {
    required bool requireInsideSlotArea,
  }) {
    final renderObject = gridContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final size = renderObject.size;
    final local = renderObject.globalToLocal(globalPosition);

    if (requireInsideSlotArea && local.dx < _hourColWidth - 2) {
      return null;
    }
    final slotAreaWidth = size.width - _hourColWidth;
    if (slotAreaWidth <= 0) return null;

    final clampedX =
        local.dx.clamp(_hourColWidth, size.width - 0.01) - _hourColWidth;
    final totalHeight = _visibleHourCount * _rowHeight;
    final clampedY = local.dy.clamp(0.0, totalHeight - 0.01);

    final col = ((clampedX / slotAreaWidth) * DailyPlannerPage.slotsPerHour)
        .floor()
        .clamp(0, DailyPlannerPage.slotsPerHour - 1);
    final row = (clampedY / _rowHeight)
        .floor()
        .clamp(0, _visibleHourCount - 1);
    return row * DailyPlannerPage.slotsPerHour + col;
  }

  void _handlePaintPointerDown(BuildContext gridContext, Offset globalPos) {
    final slot = _slotFromGlobalPosition(
      gridContext,
      globalPos,
      requireInsideSlotArea: true,
    );
    if (slot == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dragAnchorSlot = slot;
      _dragCurrentSlot = slot;
      _didDragAcrossSlots = false;
    });
  }

  void _handlePaintPointerMove(BuildContext gridContext, Offset globalPos) {
    if (_dragAnchorSlot == null) return;
    final slot = _slotFromGlobalPosition(
      gridContext,
      globalPos,
      requireInsideSlotArea: false,
    );
    if (slot == null || slot == _dragCurrentSlot) return;
    HapticFeedback.selectionClick();
    setState(() {
      _dragCurrentSlot = slot;
      _didDragAcrossSlots = true;
    });
  }

  Future<void> _handlePaintPointerUp() async {
    final anchor = _dragAnchorSlot;
    if (anchor == null) return;
    final current = _dragCurrentSlot ?? anchor;
    final dragged = _didDragAcrossSlots;

    setState(() {
      _dragAnchorSlot = null;
      _dragCurrentSlot = null;
      _didDragAcrossSlots = false;
    });

    final isErase = widget.toolMode == _TimetableToolMode.erase;
    if (dragged) {
      final nextPage = widget.page.paintLinearRange(
        anchor,
        current,
        isErase ? null : widget.activeSubjectId,
      );
      final nextInspect = isErase ? null : nextPage.spanAtSlot(current);
      await widget.onCommitSlotSubjects(nextPage.slotSubjects, nextInspect);
      return;
    }

    if (isErase) {
      if (widget.page.hasSlot(anchor)) {
        final nextPage = widget.page.eraseSlots(<int>[anchor]);
        await widget.onCommitSlotSubjects(nextPage.slotSubjects, null);
      } else {
        widget.onInspectSpan(null);
      }
      return;
    }

    if (widget.page.hasSlot(anchor)) {
      widget.onInspectSpan(widget.page.spanAtSlot(anchor));
    } else {
      final nextPage = widget.page.paintSlots(
        <int>[anchor],
        widget.activeSubjectId,
      );
      await widget.onCommitSlotSubjects(
        nextPage.slotSubjects,
        nextPage.spanAtSlot(anchor),
      );
    }
  }

  void _handlePaintPointerCancel() {
    if (_dragAnchorSlot == null) return;
    setState(() {
      _dragAnchorSlot = null;
      _dragCurrentSlot = null;
      _didDragAcrossSlots = false;
    });
  }

  void _handleScrollModeTapUp(BuildContext gridContext, TapUpDetails details) {
    final slot = _slotFromGlobalPosition(
      gridContext,
      details.globalPosition,
      requireInsideSlotArea: true,
    );
    if (slot == null) return;
    if (widget.page.hasSlot(slot)) {
      HapticFeedback.selectionClick();
      widget.onInspectSpan(widget.page.spanAtSlot(slot));
    } else {
      HapticFeedback.lightImpact();
      widget.onInspectSpan(null);
      widget.onTapEmptySlotInScrollMode(slot);
    }
  }

  Map<int, String> _effectiveSlotSubjects() {
    final anchor = _dragAnchorSlot;
    if (anchor == null) return widget.page.slotSubjects;
    final current = _dragCurrentSlot ?? anchor;
    final isErase = widget.toolMode == _TimetableToolMode.erase;
    if (!isErase && !_didDragAcrossSlots && widget.page.hasSlot(anchor)) {
      return widget.page.slotSubjects;
    }
    return widget.page
        .paintLinearRange(
          anchor,
          current,
          isErase ? null : widget.activeSubjectId,
        )
        .slotSubjects;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final visibleHours = _visibleHourCount;
    final rowHeight = _rowHeight;
    final gridHeight = visibleHours * rowHeight;
    final effectiveSlots = _effectiveSlotSubjects();
    final isScrollMode = widget.toolMode == _TimetableToolMode.scroll;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          height: widget.headerHeight,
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
                      fontSize: widget.isCompactView ? 8 : 9,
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
                          fontSize: widget.isCompactView ? 7.5 : 8.5,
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
          builder: (gridContext) {
            final paintWidget = RepaintBoundary(
              child: CustomPaint(
                key: const Key('daily_timetable_custom_paint'),
                size: Size(double.infinity, gridHeight),
                painter: TenMinuteTimetablePainter(
                  visibleHourCount: visibleHours,
                  rowHeight: rowHeight,
                  hourColWidth: _hourColWidth,
                  slotSubjects: effectiveSlots,
                  subjectColors: widget.subjectColors,
                  inspectedSpan: widget.inspectedSpan,
                  palette: palette,
                ),
              ),
            );

            if (isScrollMode) {
              return GestureDetector(
                key: const Key('daily_timetable_grid_surface'),
                behavior: HitTestBehavior.opaque,
                onTapUp: (details) =>
                    _handleScrollModeTapUp(gridContext, details),
                child: paintWidget,
              );
            }

            return RawGestureDetector(
              key: const Key('daily_timetable_grid_surface'),
              behavior: HitTestBehavior.opaque,
              gestures: <Type, GestureRecognizerFactory>{
                _TimetablePaintGestureRecognizer:
                    GestureRecognizerFactoryWithHandlers<
                        _TimetablePaintGestureRecognizer>(
                  () => _TimetablePaintGestureRecognizer(),
                  (_TimetablePaintGestureRecognizer instance) {
                    instance.onPointerDown = (pos) =>
                        _handlePaintPointerDown(gridContext, pos);
                    instance.onPointerMove = (pos) =>
                        _handlePaintPointerMove(gridContext, pos);
                    instance.onPointerUp = () {
                      _handlePaintPointerUp();
                    };
                    instance.onPointerCancel = _handlePaintPointerCancel;
                  },
                ),
              },
              child: paintWidget,
            );
          },
        ),
        Material(
          color: palette.background,
          child: InkWell(
            key: const Key('tt_toggle_dawn_button'),
            onTap: widget.onToggleDawnHours,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: 6,
                vertical: widget.isCompactView ? 4 : 7,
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
                      widget.showDawnHours
                          ? '새벽 접기'
                          : (widget.page.hasDawnSlots
                              ? '새벽 01~05 (${formatDurationMinutesKorean(widget.page.dawnMinutes)})'
                              : '새벽 01~05시'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: widget.isCompactView ? 9.5 : 10.5,
                          fontWeight: FontWeight.w700,
                          color: widget.page.hasDawnSlots
                              ? palette.primary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    widget.showDawnHours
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
    );
  }
}

/// 타임테이블 터치 다운 즉시 제스처 아레나를 선점해 세로 스크롤 충돌을 방지하는 인식기.
class _TimetablePaintGestureRecognizer extends OneSequenceGestureRecognizer {
  void Function(Offset globalPosition)? onPointerDown;
  void Function(Offset globalPosition)? onPointerMove;
  VoidCallback? onPointerUp;
  VoidCallback? onPointerCancel;

  int? _activePointer;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (_activePointer != null) return;
    _activePointer = event.pointer;
    startTrackingPointer(event.pointer, event.transform);
    resolve(GestureDisposition.accepted);
    onPointerDown?.call(event.position);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event.pointer != _activePointer) return;
    if (event is PointerMoveEvent) {
      onPointerMove?.call(event.position);
    } else if (event is PointerUpEvent) {
      stopTrackingPointer(event.pointer);
      _activePointer = null;
      onPointerUp?.call();
    } else if (event is PointerCancelEvent) {
      stopTrackingPointer(event.pointer);
      _activePointer = null;
      onPointerCancel?.call();
    }
  }

  @override
  String get debugDescription => 'timetablePaintGesture';

  @override
  void didStopTrackingLastPointer(int pointer) {
    _activePointer = null;
  }
}

/// 10분 단위 타임테이블(24행 × 6열) 전용 커스텀 페인터.
class TenMinuteTimetablePainter extends CustomPainter {
  TenMinuteTimetablePainter({
    required this.visibleHourCount,
    required this.rowHeight,
    required this.hourColWidth,
    required this.slotSubjects,
    required this.subjectColors,
    required this.inspectedSpan,
    required this.palette,
  });

  final int visibleHourCount;
  final double rowHeight;
  final double hourColWidth;
  final Map<int, String> slotSubjects;
  final Map<String, Color> subjectColors;
  final TimetableBlockSpan? inspectedSpan;
  final AppPalette palette;

  Color? colorForSlot(int slotIndex) {
    final subjectId = slotSubjects[slotIndex];
    if (subjectId == null) return null;
    return subjectColors[subjectId] ?? palette.primaryTint;
  }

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

    // 2. 칠해진 10분 칸 (같은 과목끼리는 좌우 이음새 없이 부드럽게 연결)
    final fillPaint = Paint()..style = PaintingStyle.fill;
    final seamPaint = Paint()
      ..color = AppHighlighterPalette.inkColor.withValues(alpha: 0.14)
      ..strokeWidth = 0.8;

    for (var row = 0; row < visibleHourCount; row++) {
      final top = row * rowHeight;
      for (var col = 0; col < DailyPlannerPage.slotsPerHour; col++) {
        final slot = row * DailyPlannerPage.slotsPerHour + col;
        final subjectId = slotSubjects[slot];
        if (subjectId == null) continue;

        final prevSame =
            col > 0 && slotSubjects[slot - 1] == subjectId;
        final nextSame = col < DailyPlannerPage.slotsPerHour - 1 &&
            slotSubjects[slot + 1] == subjectId;

        final left = hourColWidth + col * colWidth + (prevSame ? 0 : 1.0);
        final right =
            hourColWidth + (col + 1) * colWidth - (nextSame ? 0 : 1.0);
        final rect = Rect.fromLTRB(left, top + 1.5, right, top + rowHeight - 1.5);
        final rrect = RRect.fromRectAndCorners(
          rect,
          topLeft: Radius.circular(prevSame ? 0 : 3),
          bottomLeft: Radius.circular(prevSame ? 0 : 3),
          topRight: Radius.circular(nextSame ? 0 : 3),
          bottomRight: Radius.circular(nextSame ? 0 : 3),
        );

        fillPaint.color = subjectColors[subjectId] ?? palette.primaryTint;
        canvas.drawRRect(rrect, fillPaint);

        // 다른 과목과 바로 인접할 때 얇은 경계선으로 구분
        if (col > 0 &&
            slotSubjects[slot - 1] != null &&
            slotSubjects[slot - 1] != subjectId) {
          final seamX = hourColWidth + col * colWidth;
          canvas.drawLine(
            Offset(seamX, top + 1.5),
            Offset(seamX, top + rowHeight - 1.5),
            seamPaint,
          );
        }
      }
    }

    // 3. 격자선 (10분 세로선, 30분 중앙선, 시간 가로선)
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
      final isMajor = row % 6 == 0 || row == DailyPlannerPage.defaultVisibleHourCount;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        isMajor ? boundaryPaint : horizontalPaint,
      );
    }

    // 4. 시간 숫자 라벨 (06~24, 01~05)
    final fontSize = rowHeight < 18 ? 8.5 : 10.0;
    for (var row = 0; row < visibleHourCount; row++) {
      final label = DailyPlannerPage.hourLabelForRow(row);
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontSize: fontSize,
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

    // 5. 선택/검사 중인 구간 테두리 강조
    final span = inspectedSpan;
    if (span != null) {
      final highlightPaint = Paint()
        ..color = AppHighlighterPalette.inkColor.withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4;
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
          final top = row * rowHeight + 1.5;
          final bottom = top + rowHeight - 3.0;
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

  @override
  bool shouldRepaint(covariant TenMinuteTimetablePainter oldDelegate) {
    return oldDelegate.visibleHourCount != visibleHourCount ||
        oldDelegate.rowHeight != rowHeight ||
        !mapEquals(oldDelegate.slotSubjects, slotSubjects) ||
        !mapEquals(oldDelegate.subjectColors, subjectColors) ||
        oldDelegate.inspectedSpan != inspectedSpan ||
        oldDelegate.palette != palette;
  }
}
