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
  int defaultColorIndex = 0,
}) {
  return showModalBottomSheet<StudySubject>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _SubjectFormSheet(
      initial: initial,
      defaultColorIndex: defaultColorIndex,
    ),
  );
}

class _SubjectFormSheet extends StatefulWidget {
  const _SubjectFormSheet({
    this.initial,
    this.defaultColorIndex = 0,
  });

  final StudySubject? initial;
  final int defaultColorIndex;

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

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _nameController = TextEditingController(text: initial?.name ?? '');
    _memoController = TextEditingController(text: initial?.scopeMemo ?? '');
    _credits = (initial?.credits ?? 4).clamp(1, 10);
    _targetGrade = (initial?.targetGrade ?? 1).clamp(1, 5);
    _colorIndex =
        (initial?.colorIndex ?? widget.defaultColorIndex) %
        AppSubjectColors.palette.length;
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
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    isEditing ? '과목 수정' : '과목 추가',
                    style: AppTextStyles.title(context),
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('과목명', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  TextFormField(
                    key: const Key('subject_name_field'),
                    controller: _nameController,
                    style: AppTextStyles.body(context),
                    scrollPadding: const EdgeInsets.only(bottom: 120),
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      hintText: '예: 수학 I',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return '과목명을 입력해 주세요';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('과목 포인트 컬러', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: List<Widget>.generate(
                      AppSubjectColors.palette.length,
                      (index) {
                        final selected = _colorIndex == index;
                        final swatch = AppSubjectColors.at(index);
                        return Material(
                          color: Colors.transparent,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: Key('subject_color_$index'),
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(() => _colorIndex = index);
                            },
                            child: Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: swatch,
                                shape: BoxShape.circle,
                                border: selected
                                    ? Border.all(
                                        color: palette.textPrimary,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              alignment: Alignment.center,
                              child: selected
                                  ? const Icon(
                                      Icons.check,
                                      size: 18,
                                      color: Color(0xFFFFFFFF),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('학점 (단위수)', style: AppTextStyles.bodySemiBold(context)),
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
                            border: Border.all(color: palette.border, width: 1),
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
                  Text('시험 범위 메모', style: AppTextStyles.bodySemiBold(context)),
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
                  const SizedBox(height: AppSpacing.cardPadding),
                  Row(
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
                ],
              ),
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
