import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 일간 스터디 플래너 좌측 TASKS 목록에 새 할 일을 추가하는 바텀시트.
Future<DailyTaskItem?> showDailyTaskSheet(
  BuildContext context, {
  required List<StudySubject> subjects,
}) {
  return showModalBottomSheet<DailyTaskItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _DailyTaskSheet(subjects: subjects),
  );
}

class _DailyTaskSheet extends StatefulWidget {
  const _DailyTaskSheet({required this.subjects});

  final List<StudySubject> subjects;

  @override
  State<_DailyTaskSheet> createState() => _DailyTaskSheetState();
}

class _DailyTaskSheetState extends State<_DailyTaskSheet> {
  static int _taskSeq = 0;
  static const List<String> _fallbackTags = <String>[
    '국어',
    '수학',
    '영어',
    '탐구',
    '복습',
  ];

  late final TextEditingController _tagController;
  final TextEditingController _titleController = TextEditingController();
  String? _validationError;

  List<String> get _tagSuggestions {
    final seen = <String>{};
    final result = <String>[];
    for (final subject in widget.subjects) {
      final trimmed = subject.name.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    for (final tag in _fallbackTags) {
      if (seen.add(tag)) {
        result.add(tag);
      }
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    final initialTag =
        widget.subjects.isNotEmpty ? widget.subjects.first.name.trim() : '';
    _tagController = TextEditingController(text: initialTag);
  }

  @override
  void dispose() {
    _tagController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _selectTag(String tag) {
    HapticFeedback.lightImpact();
    setState(() {
      _tagController.text = tag;
      _validationError = null;
    });
  }

  void _submit() {
    final title = _titleController.text.trim();
    if (title.isEmpty) {
      setState(() {
        _validationError = '할 일 내용을 입력해 주세요';
      });
      return;
    }

    _taskSeq += 1;
    final tag = _tagController.text.trim();
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      DailyTaskItem(
        id: 'task_${DateTime.now().microsecondsSinceEpoch}_$_taskSeq',
        subjectTag: tag,
        title: title,
        isDone: false,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final currentTag = _tagController.text.trim();
    final suggestions = _tagSuggestions;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('오늘의 할 일 추가', style: AppTextStyles.title(context)),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('과목 태그 (선택)', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                Wrap(
                  spacing: AppSpacing.elementGap,
                  runSpacing: AppSpacing.elementGap,
                  children: <Widget>[
                    for (final tag in suggestions)
                      _TagChoiceChip(
                        key: Key('task_tag_$tag'),
                        label: tag,
                        selected: currentTag == tag,
                        onTap: () => _selectTag(currentTag == tag ? '' : tag),
                      ),
                    _TagChoiceChip(
                      key: const Key('task_tag_none'),
                      label: '태그 없음',
                      selected: currentTag.isEmpty,
                      onTap: () => _selectTag(''),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('daily_task_tag_field'),
                  controller: _tagController,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textInputAction: TextInputAction.next,
                  maxLength: 8,
                  decoration: const InputDecoration(
                    hintText: '직접 입력 (예: 수학, 온클)',
                    counterText: '',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('할 일 내용', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('daily_task_title_field'),
                  controller: _titleController,
                  autofocus: true,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: const InputDecoration(
                    hintText: '예: 개념원리 III-4.01 & 오답 정리',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                if (_validationError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.elementGap),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      border: Border.all(
                        color: palette.textPrimary,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.info_outline,
                          size: 18,
                          color: palette.textPrimary,
                        ),
                        const SizedBox(width: AppSpacing.elementGap),
                        Expanded(
                          child: Text(
                            _validationError!,
                            style: AppTextStyles.caption(context).copyWith(
                              color: palette.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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
                        key: const Key('save_daily_task_button'),
                        onPressed: _submit,
                        child: const Text('추가'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagChoiceChip extends StatelessWidget {
  const _TagChoiceChip({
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
      color: selected ? palette.primaryTint : palette.background,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
              color: selected ? palette.primary : palette.textBody,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
