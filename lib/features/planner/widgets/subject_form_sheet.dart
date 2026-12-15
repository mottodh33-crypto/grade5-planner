import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 과목 추가 및 수정을 위한 바텀시트.
Future<StudySubject?> showSubjectFormSheet(
  BuildContext context, {
  StudySubject? initial,
  int? defaultColorIndex,
  List<StudySubject> existingSubjects = const <StudySubject>[],
  bool plannerQuickMode = false,
}) {
  return showModalBottomSheet<StudySubject>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _SubjectFormSheet(
      initial: initial,
      defaultColorIndex: defaultColorIndex,
      existingSubjects: existingSubjects,
      plannerQuickMode: plannerQuickMode,
    ),
  );
}

class _SubjectFormSheet extends StatefulWidget {
  const _SubjectFormSheet({
    this.initial,
    this.defaultColorIndex,
    this.existingSubjects = const <StudySubject>[],
    this.plannerQuickMode = false,
  });

  final StudySubject? initial;
  final int? defaultColorIndex;
  final List<StudySubject> existingSubjects;
  final bool plannerQuickMode;

  @override
  State<_SubjectFormSheet> createState() => _SubjectFormSheetState();
}

class _SubjectFormSheetState extends State<_SubjectFormSheet> {
  static int _idSequence = 0;

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _memoController;
  late int _credits;
  late int _targetGrade;
  late int _colorIndex;
  late bool _showGradeFields;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _showGradeFields = !widget.plannerQuickMode;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _memoController = TextEditingController(text: initial?.scopeMemo ?? '');
    _credits = (initial?.credits ?? 4).clamp(1, 10);
    _targetGrade = (initial?.targetGrade ?? 1).clamp(1, 5);
    if (initial != null) {
      _colorIndex = AppHighlighterPalette.normalizeIndex(initial.colorIndex);
    } else if (widget.defaultColorIndex != null) {
      _colorIndex =
          AppHighlighterPalette.normalizeIndex(widget.defaultColorIndex!);
    } else {
      _colorIndex = AppHighlighterPalette.nextAutoColorIndex(
        widget.existingSubjects.map((item) => item.colorIndex),
        lastColorIndex: widget.existingSubjects.isEmpty
            ? null
            : widget.existingSubjects.last.colorIndex,
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  String _generateId() {
    _idSequence++;
    return '${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }

    HapticFeedback.lightImpact();
    final existing = widget.initial;
    final result = existing != null
        ? existing.copyWith(
            name: _nameController.text.trim(),
            credits: _credits,
            targetGrade: _targetGrade,
            scopeMemo: _memoController.text.trim(),
            colorIndex: _colorIndex,
          )
        : StudySubject(
            id: _generateId(),
            name: _nameController.text.trim(),
            credits: _credits,
            targetGrade: _targetGrade,
            scopeMemo: _memoController.text.trim(),
            colorIndex: _colorIndex,
          );

    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isEditing = widget.initial != null;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = (screenHeight - bottomInset) > 220
        ? (screenHeight - bottomInset) * 0.92
        : screenHeight * 0.9;
    final usedByOtherIndices = <int>{
      for (final item in widget.existingSubjects)
        if (item.id != widget.initial?.id)
          AppHighlighterPalette.normalizeIndex(item.colorIndex),
    };
    final selectedPreset = AppHighlighterPalette.presetAt(_colorIndex);
    final previewName = _nameController.text.trim().isEmpty
        ? '과목명'
        : _nameController.text.trim();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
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
                          isEditing ? '과목 수정' : '과목 추가',
                          style: AppTextStyles.title(context),
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                        Text('과목명', style: AppTextStyles.bodySemiBold(context)),
                        const SizedBox(height: 8),
                        TextFormField(
                          key: const Key('subject_name_field'),
                          controller: _nameController,
                          style: AppTextStyles.body(context),
                          scrollPadding: const EdgeInsets.only(bottom: 120),
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: '예: 수학Ⅱ',
                          ),
                          onChanged: (_) => setState(() {}),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return '과목명을 입력해 주세요';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '형광펜 색상 · ${selectedPreset.name}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySemiBold(context),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              key: const Key('subject_color_preview_tag'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: selectedPreset.color,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                previewName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.bodySemiBold(context)
                                    .copyWith(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppHighlighterPalette.inkColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '사용 중인 색도 자유롭게 선택할 수 있어요',
                          style: AppTextStyles.caption(context),
                        ),
                        const SizedBox(height: 8),
                        Column(
                          children: List<Widget>.generate(4, (row) {
                            return Padding(
                              padding: EdgeInsets.only(bottom: row < 3 ? 6 : 0),
                              child: Row(
                                children: List<Widget>.generate(4, (col) {
                                  final index = row * 4 + col;
                                  final preset =
                                      AppHighlighterPalette.presets[index];
                                  final selected = _colorIndex == index;
                                  final isUsed =
                                      usedByOtherIndices.contains(index);
                                  return Expanded(
                                    child: Padding(
                                      padding: EdgeInsets.only(
                                        right: col < 3 ? 6 : 0,
                                      ),
                                      child: Tooltip(
                                        message: isUsed
                                            ? '${preset.name} (사용 중)'
                                            : preset.name,
                                        child: Material(
                                          color: Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          clipBehavior: Clip.antiAlias,
                                          child: InkWell(
                                            key: Key('subject_color_$index'),
                                            onTap: () {
                                              HapticFeedback.lightImpact();
                                              setState(() => _colorIndex = index);
                                            },
                                            borderRadius:
                                                BorderRadius.circular(8),
                                            child: Column(
                                              mainAxisSize: MainAxisSize.min,
                                              children: <Widget>[
                                                Container(
                                                  height: 28,
                                                  width: double.infinity,
                                                  decoration: BoxDecoration(
                                                    color: preset.color,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                            7),
                                                    border: selected
                                                        ? Border.all(
                                                            color:
                                                                palette.primary,
                                                            width: 2.2,
                                                          )
                                                        : Border.all(
                                                            color: isUsed
                                                                ? AppHighlighterPalette
                                                                    .inkColor
                                                                    .withValues(
                                                                      alpha:
                                                                          0.45,
                                                                    )
                                                                : palette
                                                                    .border,
                                                            width:
                                                                isUsed ? 1.2 : 1,
                                                          ),
                                                  ),
                                                  alignment: Alignment.center,
                                                  child: selected
                                                      ? const Icon(
                                                          Icons.check,
                                                          size: 16,
                                                          color:
                                                              AppHighlighterPalette
                                                                  .inkColor,
                                                        )
                                                      : (isUsed
                                                          ? Icon(
                                                              Icons.check,
                                                              key: Key(
                                                                'subject_color_used_$index',
                                                              ),
                                                              size: 12,
                                                              color: AppHighlighterPalette
                                                                  .inkColor
                                                                  .withValues(
                                                                    alpha: 0.55,
                                                                  ),
                                                            )
                                                          : null),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  preset.name,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  textAlign: TextAlign.center,
                                                  style: AppTextStyles.caption(
                                                          context)
                                                      .copyWith(
                                                    fontSize: 9.5,
                                                    fontWeight: selected
                                                        ? FontWeight.w700
                                                        : FontWeight.w400,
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
                                    ),
                                  );
                                }),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        if (widget.plannerQuickMode) ...<Widget>[
                          InkWell(
                            key: const Key('subject_toggle_grade_fields'),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(
                                () => _showGradeFields = !_showGradeFields,
                              );
                            },
                            borderRadius:
                                BorderRadius.circular(AppRadius.control),
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: palette.background,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.control),
                                border: Border.all(
                                  color: palette.border,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Expanded(
                                    child: Text(
                                      '내신 학점 · 목표 등급 · 메모 설정 (선택)',
                                      style: AppTextStyles.caption(context)
                                          .copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: palette.textSecondary,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    _showGradeFields
                                        ? Icons.keyboard_arrow_up_rounded
                                        : Icons.keyboard_arrow_down_rounded,
                                    size: 18,
                                    color: palette.textSecondary,
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (_showGradeFields)
                            const SizedBox(height: AppSpacing.sectionGap),
                        ],
                        if (_showGradeFields) ...<Widget>[
                          Text(
                            '학점 (단위수)',
                            style: AppTextStyles.bodySemiBold(context),
                          ),
                        const SizedBox(height: AppSpacing.elementGap),
                        Row(
                          children: <Widget>[
                            _StepperButton(
                              key: const Key('credits_decrement'),
                              icon: Icons.remove,
                              tooltip: '학점 감소',
                              enabled: _credits > 1,
                              onTap: () => setState(() => _credits--),
                            ),
                            const SizedBox(width: AppSpacing.elementGap),
                            Expanded(
                              child: Container(
                                height: 48,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: palette.surface,
                                  borderRadius: BorderRadius.circular(
                                    AppRadius.control,
                                  ),
                                  border: Border.all(
                                    color: palette.border,
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '$_credits학점',
                                  key: const Key('credits_value'),
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.bodySemiBold(context),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.elementGap),
                            _StepperButton(
                              key: const Key('credits_increment'),
                              icon: Icons.add,
                              tooltip: '학점 증가',
                              enabled: _credits < 10,
                              onTap: () => setState(() => _credits++),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        Text(
                          '목표 등급 (1~5등급)',
                          style: AppTextStyles.bodySemiBold(context),
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                        Row(
                          children: List<Widget>.generate(5, (index) {
                            final grade = index + 1;
                            final isSelected = _targetGrade == grade;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: index < 4 ? AppSpacing.elementGap : 0,
                                ),
                                child: Semantics(
                                  label: '$grade등급',
                                  selected: isSelected,
                                  button: true,
                                  child: Material(
                                    color: isSelected
                                        ? palette.primary
                                        : palette.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.control,
                                      ),
                                      side: BorderSide(
                                        color: isSelected
                                            ? palette.primary
                                            : palette.border,
                                        width: 1,
                                      ),
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      key: Key('target_grade_$grade'),
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        setState(() => _targetGrade = grade);
                                      },
                                      child: Container(
                                        height: 48,
                                        alignment: Alignment.center,
                                        child: Text(
                                          '$grade',
                                          style: AppTextStyles.tabular(
                                            AppTextStyles.bodySemiBold(context)
                                                .copyWith(
                                              color: isSelected
                                                  ? palette.onPrimary
                                                  : palette.textBody,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        Text(
                          '시험 범위 메모',
                          style: AppTextStyles.bodySemiBold(context),
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                          TextFormField(
                            key: const Key('subject_memo_field'),
                            controller: _memoController,
                            style: AppTextStyles.body(context),
                            scrollPadding: const EdgeInsets.only(bottom: 120),
                            minLines: 2,
                            maxLines: 4,
                            decoration: const InputDecoration(
                              hintText: '예: 1단원 함수 ~ 3단원 경우의 수',
                            ),
                          ),
                        ],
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
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: const Text('취소'),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.elementGap),
                      Expanded(
                        child: FilledButton(
                          key: const Key('save_subject_button'),
                          onPressed: _submit,
                          child: const Text('저장'),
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
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.enabled,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(color: palette.border, width: 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  onTap();
                }
              : null,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 20,
              color: enabled ? palette.textPrimary : palette.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}
