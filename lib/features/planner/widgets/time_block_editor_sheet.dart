import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 시간표 구간 추가 · 수정 · 삭제 바텀시트의 반환값.
class TimeBlockEditResult {
  const TimeBlockEditResult({
    this.deleted = false,
    required this.subjectId,
    required this.startSlot,
    required this.endSlotInclusive,
    this.previousSpan,
  });

  final bool deleted;
  final String subjectId;
  final int startSlot;
  final int endSlotInclusive;
  final TimetableBlockSpan? previousSpan;
}

/// 과목 선택 + 형광펜 색 즉시 변경 + 시작/종료 시각 · 빠른 길이 프리셋을
/// 한 화면에서 2~3탭으로 편집하는 통합 시간 블록 바텀시트.
Future<TimeBlockEditResult?> showTimeBlockEditorSheet(
  BuildContext context, {
  required List<StudySubject> subjects,
  required String initialSubjectId,
  TimetableBlockSpan? initialSpan,
  int? initialStartSlot,
  Future<StudySubject?> Function()? onQuickAddSubject,
  Future<void> Function(StudySubject updated)? onChangeSubjectColor,
}) {
  return showModalBottomSheet<TimeBlockEditResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _TimeBlockEditorSheet(
      subjects: subjects,
      initialSubjectId: initialSubjectId,
      initialSpan: initialSpan,
      initialStartSlot: initialStartSlot,
      onQuickAddSubject: onQuickAddSubject,
      onChangeSubjectColor: onChangeSubjectColor,
    ),
  );
}

/// 16색 파스텔 형광펜 스와치 중 하나를 1탭하는 즉시 색상을 적용하는 간편 색 선택 시트.
/// - `0..15`: 선택된 색상 인덱스
/// - `-1`: 전체 과목 수정 시트 열기 요청
/// - `null`: 취소
Future<int?> showQuickColorPickerSheet(
  BuildContext context, {
  required StudySubject subject,
  required List<StudySubject> allSubjects,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _QuickColorPickerSheet(
      subject: subject,
      allSubjects: allSubjects,
    ),
  );
}

class _TimeBlockEditorSheet extends StatefulWidget {
  const _TimeBlockEditorSheet({
    required this.subjects,
    required this.initialSubjectId,
    this.initialSpan,
    this.initialStartSlot,
    this.onQuickAddSubject,
    this.onChangeSubjectColor,
  });

  final List<StudySubject> subjects;
  final String initialSubjectId;
  final TimetableBlockSpan? initialSpan;
  final int? initialStartSlot;
  final Future<StudySubject?> Function()? onQuickAddSubject;
  final Future<void> Function(StudySubject updated)? onChangeSubjectColor;

  @override
  State<_TimeBlockEditorSheet> createState() => _TimeBlockEditorSheetState();
}

class _TimeBlockEditorSheetState extends State<_TimeBlockEditorSheet> {
  static const List<({String label, int slots})> _durationPresets =
      <({String label, int slots})>[
    (label: '30분', slots: 3),
    (label: '50분', slots: 5),
    (label: '1시간', slots: 6),
    (label: '1시간 30분', slots: 9),
    (label: '2시간', slots: 12),
  ];

  late List<StudySubject> _subjects;
  late String _selectedSubjectId;
  late int _startSlot;
  late int _endSlotInclusive;

  @override
  void initState() {
    super.initState();
    _subjects = List<StudySubject>.from(widget.subjects);

    final span = widget.initialSpan;
    if (span != null) {
      _selectedSubjectId = span.subjectId;
      _startSlot = span.startSlot.clamp(0, DailyPlannerPage.totalSlots - 1);
      _endSlotInclusive = span.endSlotInclusive
          .clamp(_startSlot, DailyPlannerPage.totalSlots - 1);
    } else {
      final candidate = widget.initialSubjectId.trim();
      final hasMatch = candidate == DailyPlannerPage.defaultSubjectId ||
          _subjects.any((s) => s.id == candidate);
      if (hasMatch && candidate.isNotEmpty) {
        _selectedSubjectId = candidate;
      } else if (_subjects.isNotEmpty) {
        _selectedSubjectId = _subjects.first.id;
      } else {
        _selectedSubjectId = DailyPlannerPage.defaultSubjectId;
      }

      // 기본 시작 시각: 지정 슬롯 또는 오전 09:00(slot 18), 기본 길이 1시간(6칸)
      _startSlot =
          (widget.initialStartSlot ?? 18).clamp(0, DailyPlannerPage.totalSlots - 1);
      _endSlotInclusive =
          (_startSlot + 5).clamp(_startSlot, DailyPlannerPage.totalSlots - 1);
    }
  }

  StudySubject? get _selectedRealSubject {
    for (final s in _subjects) {
      if (s.id == _selectedSubjectId) return s;
    }
    return null;
  }

  String get _selectedName {
    if (_selectedSubjectId == DailyPlannerPage.defaultSubjectId) {
      return '기본 학습';
    }
    return _selectedRealSubject?.name ?? '기본 학습';
  }

  Color get _selectedColor {
    final subject = _selectedRealSubject;
    if (subject != null) {
      return AppHighlighterPalette.colorAt(subject.colorIndex);
    }
    return AppHighlighterPalette.colorAt(0);
  }

  void _shiftStart(int deltaSlots) {
    HapticFeedback.selectionClick();
    final spanLength = _endSlotInclusive - _startSlot;
    final nextStart =
        (_startSlot + deltaSlots).clamp(0, DailyPlannerPage.totalSlots - 1);
    var nextEnd = _endSlotInclusive;
    if (nextStart > nextEnd) {
      nextEnd = (nextStart + spanLength)
          .clamp(nextStart, DailyPlannerPage.totalSlots - 1);
    }
    setState(() {
      _startSlot = nextStart;
      _endSlotInclusive = nextEnd;
    });
  }

  void _shiftEnd(int deltaSlots) {
    HapticFeedback.selectionClick();
    final nextEnd = (_endSlotInclusive + deltaSlots)
        .clamp(_startSlot, DailyPlannerPage.totalSlots - 1);
    setState(() => _endSlotInclusive = nextEnd);
  }

  void _applyDurationSlots(int slotCount) {
    HapticFeedback.selectionClick();
    final int clampedStart = _startSlot.clamp(0, DailyPlannerPage.totalSlots - 1);
    final int safeSlots = slotCount < 1 ? 1 : slotCount;
    final int nextEnd = (clampedStart + safeSlots - 1)
        .clamp(clampedStart, DailyPlannerPage.totalSlots - 1);
    setState(() {
      _startSlot = clampedStart;
      _endSlotInclusive = nextEnd;
    });
  }

  Future<void> _handleQuickAddSubject() async {
    final callback = widget.onQuickAddSubject;
    if (callback == null) return;
    HapticFeedback.lightImpact();
    final created = await callback();
    if (created == null || !mounted) return;
    setState(() {
      final exists = _subjects.any((s) => s.id == created.id);
      if (!exists) {
        _subjects = <StudySubject>[..._subjects, created];
      }
      _selectedSubjectId = created.id;
    });
  }

  Future<void> _handleChangeColor(int colorIndex) async {
    final current = _selectedRealSubject;
    if (current == null || current.colorIndex == colorIndex) return;
    HapticFeedback.selectionClick();
    final updated = current.copyWith(colorIndex: colorIndex);
    setState(() {
      _subjects = _subjects
          .map((s) => s.id == updated.id ? updated : s)
          .toList(growable: false);
    });
    await widget.onChangeSubjectColor?.call(updated);
  }

  void _save() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      TimeBlockEditResult(
        deleted: false,
        subjectId: _selectedSubjectId,
        startSlot: _startSlot,
        endSlotInclusive: _endSlotInclusive,
        previousSpan: widget.initialSpan,
      ),
    );
  }

  void _delete() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      TimeBlockEditResult(
        deleted: true,
        subjectId: _selectedSubjectId,
        startSlot: _startSlot,
        endSlotInclusive: _endSlotInclusive,
        previousSpan: widget.initialSpan,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isEditing = widget.initialSpan != null;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = (screenHeight - bottomInset) > 220
        ? (screenHeight - bottomInset) * 0.92
        : screenHeight * 0.9;
    final currentSlots = _endSlotInclusive - _startSlot + 1;
    final durationMinutes = currentSlots * DailyPlannerPage.minutesPerSlot;
    final startLabel = DailyPlannerPage.formatSlotStart(_startSlot);
    final endLabel = DailyPlannerPage.formatSlotEnd(_endSlotInclusive);
    final selectedReal = _selectedRealSubject;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.cardPadding,
                    AppSpacing.cardPadding,
                    AppSpacing.cardPadding,
                    12,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        isEditing ? '시간 · 과목 수정' : '공부 시간 기록',
                        style: AppTextStyles.title(context),
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      Container(
                        key: const Key('time_block_range_preview'),
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: palette.background,
                          borderRadius: BorderRadius.circular(AppRadius.control),
                          border: Border.all(color: palette.border, width: 1),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedColor,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                _selectedName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppHighlighterPalette.inkColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: FittedBox(
                                alignment: Alignment.centerRight,
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  '$startLabel ~ $endLabel · ${formatDurationMinutesKorean(durationMinutes)}',
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.bodySemiBold(context).copyWith(
                                      fontSize: 15,
                                      color: palette.textPrimary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      Text(
                        '과목 선택',
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          if (_subjects.isEmpty)
                            _SubjectPickChip(
                              key: const Key(
                                'tb_subject_${DailyPlannerPage.defaultSubjectId}',
                              ),
                              label: '기본 학습',
                              fillColor: AppHighlighterPalette.colorAt(0),
                              selected: _selectedSubjectId ==
                                  DailyPlannerPage.defaultSubjectId,
                              onTap: () => setState(
                                () => _selectedSubjectId =
                                    DailyPlannerPage.defaultSubjectId,
                              ),
                            ),
                          for (final subject in _subjects)
                            _SubjectPickChip(
                              key: Key('tb_subject_${subject.id}'),
                              label: subject.name,
                              fillColor: AppHighlighterPalette.colorAt(
                                subject.colorIndex,
                              ),
                              selected: _selectedSubjectId == subject.id,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(
                                  () => _selectedSubjectId = subject.id,
                                );
                              },
                            ),
                          if (widget.onQuickAddSubject != null)
                            Material(
                              color: palette.background,
                              borderRadius: BorderRadius.circular(6),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: const Key('tb_add_subject'),
                                onTap: _handleQuickAddSubject,
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: palette.primary,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    '+ 새 과목',
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: palette.primary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (selectedReal != null &&
                          widget.onChangeSubjectColor != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.sectionGap),
                        Text(
                          '형광펜 색 바로 변경 · ${AppHighlighterPalette.presetAt(selectedReal.colorIndex).name}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.bodySemiBold(context),
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: AppHighlighterPalette.presets.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 6),
                            itemBuilder: (_, index) {
                              final preset =
                                  AppHighlighterPalette.presets[index];
                              final selected =
                                  AppHighlighterPalette.normalizeIndex(
                                        selectedReal.colorIndex,
                                      ) ==
                                      index;
                              return Tooltip(
                                message: preset.name,
                                child: Material(
                                  color: Colors.transparent,
                                  borderRadius: BorderRadius.circular(8),
                                  clipBehavior: Clip.antiAlias,
                                  child: InkWell(
                                    key: Key('tb_color_$index'),
                                    onTap: () => _handleChangeColor(index),
                                    borderRadius: BorderRadius.circular(8),
                                    child: Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: preset.color,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(
                                          color: selected
                                              ? palette.primary
                                              : AppHighlighterPalette.inkColor
                                                  .withValues(alpha: 0.25),
                                          width: selected ? 2.2 : 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: selected
                                          ? const Icon(
                                              Icons.check,
                                              size: 16,
                                              color: AppHighlighterPalette
                                                  .inkColor,
                                            )
                                          : null,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      const SizedBox(height: AppSpacing.sectionGap),
                      Text(
                        '시간 조절 (10분 단위)',
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                      const SizedBox(height: 8),
                      _TimeStepperRow(
                        label: '시작',
                        valueKey: const Key('tb_start_label'),
                        valueText: startLabel,
                        canDecrement: _startSlot > 0,
                        canIncrement:
                            _startSlot < DailyPlannerPage.totalSlots - 1,
                        minus10Key: const Key('tb_start_minus_10'),
                        plus10Key: const Key('tb_start_plus_10'),
                        onMinusHour: () => _shiftStart(-6),
                        onMinusTen: () => _shiftStart(-1),
                        onPlusTen: () => _shiftStart(1),
                        onPlusHour: () => _shiftStart(6),
                      ),
                      const SizedBox(height: 8),
                      _TimeStepperRow(
                        label: '종료',
                        valueKey: const Key('tb_end_label'),
                        valueText: endLabel,
                        canDecrement: _endSlotInclusive > _startSlot,
                        canIncrement:
                            _endSlotInclusive < DailyPlannerPage.totalSlots - 1,
                        minus10Key: const Key('tb_end_minus_10'),
                        plus10Key: const Key('tb_end_plus_10'),
                        onMinusHour: () => _shiftEnd(-6),
                        onMinusTen: () => _shiftEnd(-1),
                        onPlusTen: () => _shiftEnd(1),
                        onPlusHour: () => _shiftEnd(6),
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      Text(
                        '시작 시각 기준 빠른 길이 설정',
                        style: AppTextStyles.caption(context).copyWith(
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          for (final preset in _durationPresets)
                            _DurationPresetChip(
                              key: Key('tb_dur_${preset.slots * 10}'),
                              label: preset.label,
                              selected: currentSlots == preset.slots,
                              onTap: () => _applyDurationSlots(preset.slots),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.cardPadding,
                  10,
                  AppSpacing.cardPadding,
                  AppSpacing.cardPadding,
                ),
                decoration: BoxDecoration(
                  color: palette.surface,
                  border: Border(
                    top: BorderSide(color: palette.border, width: 1),
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    if (isEditing) ...<Widget>[
                      OutlinedButton(
                        key: const Key('tb_delete_button'),
                        onPressed: _delete,
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                        ),
                        child: const Text('삭제'),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('취소'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        key: const Key('tb_save_button'),
                        onPressed: _save,
                        child: Text(isEditing ? '수정 적용' : '시간표에 적용'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickColorPickerSheet extends StatelessWidget {
  const _QuickColorPickerSheet({
    required this.subject,
    required this.allSubjects,
  });

  final StudySubject subject;
  final List<StudySubject> allSubjects;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final currentIndex = AppHighlighterPalette.normalizeIndex(subject.colorIndex);
    final usedByOthers = <int>{
      for (final item in allSubjects)
        if (item.id != subject.id)
          AppHighlighterPalette.normalizeIndex(item.colorIndex),
    };

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppHighlighterPalette.colorAt(currentIndex),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      subject.name,
                      style: AppTextStyles.bodySemiBold(context).copyWith(
                        fontSize: 13.5,
                        color: AppHighlighterPalette.inkColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '형광펜 색 1탭 변경',
                      style: AppTextStyles.title(context),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: palette.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                '원하는 색을 누르면 저장 버튼 없이 바로 적용돼요',
                style: AppTextStyles.caption(context),
              ),
              const SizedBox(height: AppSpacing.elementGap),
              Column(
                children: List<Widget>.generate(4, (row) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: row < 3 ? 8 : 0),
                    child: Row(
                      children: List<Widget>.generate(4, (col) {
                        final index = row * 4 + col;
                        final preset = AppHighlighterPalette.presets[index];
                        final selected = index == currentIndex;
                        final isUsed = usedByOthers.contains(index);
                        return Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: col < 3 ? 8 : 0),
                            child: Material(
                              color: Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                key: Key('quick_color_$index'),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  Navigator.of(context).pop(index);
                                },
                                borderRadius: BorderRadius.circular(10),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Container(
                                      height: 36,
                                      width: double.infinity,
                                      decoration: BoxDecoration(
                                        color: preset.color,
                                        borderRadius: BorderRadius.circular(9),
                                        border: Border.all(
                                          color: selected
                                              ? palette.primary
                                              : AppHighlighterPalette.inkColor
                                                  .withValues(alpha: 0.25),
                                          width: selected ? 2.2 : 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: selected
                                          ? const Icon(
                                              Icons.check,
                                              size: 18,
                                              color: AppHighlighterPalette
                                                  .inkColor,
                                            )
                                          : (isUsed
                                              ? Icon(
                                                  Icons.check,
                                                  size: 13,
                                                  color: AppHighlighterPalette
                                                      .inkColor
                                                      .withValues(alpha: 0.5),
                                                )
                                              : null),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      preset.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      textAlign: TextAlign.center,
                                      style:
                                          AppTextStyles.caption(context).copyWith(
                                        fontSize: 10,
                                        fontWeight: selected
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                        color: selected
                                            ? palette.textPrimary
                                            : palette.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              OutlinedButton.icon(
                key: const Key('quick_color_full_edit'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(context).pop(-1);
                },
                icon: const Icon(Icons.edit_outlined, size: 17),
                label: const Text('과목 이름 · 학점 상세 수정'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SubjectPickChip extends StatelessWidget {
  const _SubjectPickChip({
    super.key,
    required this.label,
    required this.fillColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final Color fillColor;
  final bool selected;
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: selected
                  ? palette.primary
                  : AppHighlighterPalette.inkColor.withValues(alpha: 0.25),
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (selected) ...<Widget>[
                const Icon(
                  Icons.check,
                  size: 13,
                  color: AppHighlighterPalette.inkColor,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 12.5,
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

class _TimeStepperRow extends StatelessWidget {
  const _TimeStepperRow({
    required this.label,
    required this.valueKey,
    required this.valueText,
    required this.canDecrement,
    required this.canIncrement,
    required this.minus10Key,
    required this.plus10Key,
    required this.onMinusHour,
    required this.onMinusTen,
    required this.onPlusTen,
    required this.onPlusHour,
  });

  final String label;
  final Key valueKey;
  final String valueText;
  final bool canDecrement;
  final bool canIncrement;
  final Key minus10Key;
  final Key plus10Key;
  final VoidCallback onMinusHour;
  final VoidCallback onMinusTen;
  final VoidCallback onPlusTen;
  final VoidCallback onPlusHour;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 34,
            child: Text(
              label,
              style: AppTextStyles.caption(context).copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textSecondary,
              ),
            ),
          ),
          _MiniStepButton(
            label: '-1시간',
            enabled: canDecrement,
            onTap: onMinusHour,
          ),
          const SizedBox(width: 4),
          _MiniStepButton(
            buttonKey: minus10Key,
            label: '-10분',
            enabled: canDecrement,
            onTap: onMinusTen,
          ),
          Expanded(
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  valueText,
                  key: valueKey,
                  style: AppTextStyles.tabular(
                    AppTextStyles.title(context).copyWith(fontSize: 16),
                  ),
                ),
              ),
            ),
          ),
          _MiniStepButton(
            buttonKey: plus10Key,
            label: '+10분',
            enabled: canIncrement,
            onTap: onPlusTen,
          ),
          const SizedBox(width: 4),
          _MiniStepButton(
            label: '+1시간',
            enabled: canIncrement,
            onTap: onPlusHour,
          ),
        ],
      ),
    );
  }
}

class _MiniStepButton extends StatelessWidget {
  const _MiniStepButton({
    this.buttonKey,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final Key? buttonKey;
  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          height: 32,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: enabled
                  ? palette.border
                  : palette.border.withValues(alpha: 0.4),
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: enabled ? palette.textPrimary : palette.textMuted,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationPresetChip extends StatelessWidget {
  const _DurationPresetChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primary : palette.surface,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 1,
            ),
          ),
          child: Text(
            label,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? palette.onPrimary : palette.textBody,
            ),
          ),
        ),
      ),
    );
  }
}
