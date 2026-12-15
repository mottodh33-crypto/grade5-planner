import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/daily_planner_page.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 일간 스터디 플래너 좌측 과목별 TO DO 목록의 할 일을 수정하는 바텀시트.
Future<DailyTaskItem?> showDailyTaskSheet(
  BuildContext context, {
  required List<StudySubject> subjects,
  DailyTaskItem? initialTask,
  String? initialSubjectId,
}) {
  return showModalBottomSheet<DailyTaskItem>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _DailyTaskSheet(
      subjects: subjects,
      initialTask: initialTask,
      initialSubjectId: initialSubjectId,
      isBatchCreate: false,
    ),
  );
}

/// 줄바꿈으로 한 과목에 여러 줄의 할 일을 한 번에 추가하는 바텀시트.
Future<List<DailyTaskItem>?> showDailyTasksAddSheet(
  BuildContext context, {
  required List<StudySubject> subjects,
  String? initialSubjectId,
}) {
  return showModalBottomSheet<List<DailyTaskItem>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _DailyTaskSheet(
      subjects: subjects,
      initialSubjectId: initialSubjectId,
      isBatchCreate: true,
    ),
  );
}

class _DailyTaskSheet extends StatefulWidget {
  const _DailyTaskSheet({
    required this.subjects,
    this.initialTask,
    this.initialSubjectId,
    this.isBatchCreate = false,
  });

  final List<StudySubject> subjects;
  final DailyTaskItem? initialTask;
  final String? initialSubjectId;
  final bool isBatchCreate;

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
  late final TextEditingController _titleController;
  late String _selectedSubjectId;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialTask;
    _titleController = TextEditingController(text: initial?.title ?? '');

    if (initial != null) {
      var matchedId = initial.subjectId;
      if (matchedId.isEmpty && initial.subjectTag.trim().isNotEmpty) {
        final byName = widget.subjects.where(
          (s) => s.name.trim() == initial.subjectTag.trim(),
        );
        if (byName.isNotEmpty) {
          matchedId = byName.first.id;
        }
      }
      _selectedSubjectId = matchedId;
      _tagController = TextEditingController(text: initial.subjectTag);
    } else if (widget.initialSubjectId != null &&
        widget.subjects.any((s) => s.id == widget.initialSubjectId)) {
      final matched =
          widget.subjects.firstWhere((s) => s.id == widget.initialSubjectId);
      _selectedSubjectId = matched.id;
      _tagController = TextEditingController(text: matched.name.trim());
    } else if (widget.subjects.isNotEmpty) {
      _selectedSubjectId = widget.subjects.first.id;
      _tagController =
          TextEditingController(text: widget.subjects.first.name.trim());
    } else {
      _selectedSubjectId = '';
      _tagController = TextEditingController();
    }
  }

  @override
  void dispose() {
    _tagController.dispose();
    _titleController.dispose();
    super.dispose();
  }

  void _selectSubject(StudySubject subject) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_selectedSubjectId == subject.id) {
        _selectedSubjectId = '';
        _tagController.text = '';
      } else {
        _selectedSubjectId = subject.id;
        _tagController.text = subject.name.trim();
      }
      _validationError = null;
    });
  }

  void _selectFallbackTag(String tag) {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedSubjectId = '';
      _tagController.text = _tagController.text.trim() == tag ? '' : tag;
      _validationError = null;
    });
  }

  void _clearTag() {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedSubjectId = '';
      _tagController.text = '';
      _validationError = null;
    });
  }

  List<String> _parsedLines() {
    return _titleController.text
        .split(RegExp(r'\r?\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);
  }

  void _submit() {
    final lines = _parsedLines();
    final title = _titleController.text.trim();
    if (lines.isEmpty || title.isEmpty) {
      setState(() {
        _validationError = '할 일 내용을 입력해 주세요';
      });
      return;
    }

    HapticFeedback.lightImpact();
    final typedTag = _tagController.text.trim();
    var resolvedSubjectId = _selectedSubjectId;
    var resolvedTag = typedTag;
    if (resolvedSubjectId.isNotEmpty) {
      final matches = widget.subjects.where((s) => s.id == resolvedSubjectId);
      if (matches.isNotEmpty) {
        final subjectName = matches.first.name.trim();
        if (resolvedTag.isEmpty) {
          resolvedTag = subjectName;
        } else if (resolvedTag != subjectName) {
          resolvedSubjectId = '';
        }
      } else {
        resolvedSubjectId = '';
      }
    } else if (resolvedTag.isNotEmpty) {
      final matches =
          widget.subjects.where((s) => s.name.trim() == resolvedTag);
      if (matches.isNotEmpty) {
        resolvedSubjectId = matches.first.id;
      }
    }

    final existing = widget.initialTask;
    if (existing != null) {
      Navigator.of(context).pop(
        existing.copyWith(
          subjectId: resolvedSubjectId,
          subjectTag: resolvedTag,
          title: lines.join(' '),
        ),
      );
      return;
    }

    final baseMicros = DateTime.now().microsecondsSinceEpoch;
    final items = <DailyTaskItem>[
      for (final line in lines)
        () {
          _taskSeq += 1;
          return DailyTaskItem(
            id: 'task_${baseMicros}_$_taskSeq',
            subjectId: resolvedSubjectId,
            subjectTag: resolvedTag,
            title: line,
            isDone: false,
          );
        }(),
    ];

    if (widget.isBatchCreate) {
      Navigator.of(context).pop(items);
    } else {
      Navigator.of(context).pop(items.first);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final currentTag = _tagController.text.trim();
    final isEditing = widget.initialTask != null;
    final hasSubjects = widget.subjects.isNotEmpty;
    final lineCount = _parsedLines().length;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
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
                        isEditing ? '할 일 수정' : '오늘의 할 일 추가',
                        style: AppTextStyles.title(context),
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      Text(
                        '과목 형광펜 (선택)',
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: <Widget>[
                          for (final subject in widget.subjects)
                            _SubjectHighlighterChip(
                              key: Key('task_subject_${subject.id}'),
                              subject: subject,
                              selected: _selectedSubjectId == subject.id,
                              onTap: () => _selectSubject(subject),
                            ),
                          if (!hasSubjects)
                            for (final tag in _fallbackTags)
                              _TagChoiceChip(
                                key: Key('task_tag_$tag'),
                                label: tag,
                                selected: currentTag == tag,
                                onTap: () => _selectFallbackTag(tag),
                              ),
                          _TagChoiceChip(
                            key: const Key('task_tag_none'),
                            label: '태그 없음',
                            selected:
                                _selectedSubjectId.isEmpty && currentTag.isEmpty,
                            onTap: _clearTag,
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
                        maxLength: 14,
                        decoration: const InputDecoration(
                          hintText: '직접 입력 (예: 수학Ⅱ, 온클)',
                          counterText: '',
                        ),
                        onChanged: (value) {
                          setState(() {
                            _validationError = null;
                            final trimmed = value.trim();
                            final matches = widget.subjects
                                .where((s) => s.name.trim() == trimmed);
                            _selectedSubjectId =
                                matches.isNotEmpty ? matches.first.id : '';
                          });
                        },
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              isEditing
                                  ? '할 일 내용'
                                  : '할 일 내용 (줄바꿈으로 여러 줄 추가 가능)',
                              style: AppTextStyles.bodySemiBold(context),
                            ),
                          ),
                          if (!isEditing && lineCount >= 2)
                            Container(
                              key: const Key('daily_task_multiline_badge'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: palette.primaryTint,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              child: Text(
                                '$lineCount줄 등록',
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context).copyWith(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: palette.primary,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      TextField(
                        key: const Key('daily_task_title_field'),
                        controller: _titleController,
                        autofocus: true,
                        style: AppTextStyles.body(context),
                        scrollPadding: const EdgeInsets.only(bottom: 120),
                        keyboardType: isEditing
                            ? TextInputType.text
                            : TextInputType.multiline,
                        minLines: isEditing ? 1 : 3,
                        maxLines: isEditing ? 3 : 6,
                        textInputAction: isEditing
                            ? TextInputAction.done
                            : TextInputAction.newline,
                        onSubmitted: isEditing ? (_) => _submit() : null,
                        decoration: InputDecoration(
                          hintText: isEditing
                              ? '예: 개념원리 III-4.01 & 오답 정리'
                              : '한 줄에 하나씩 적어 여러 줄을 한 번에 추가하세요\n예) 개념원리 3단원 풀이\n오답 노트 정리',
                        ),
                        onChanged: (_) =>
                            setState(() => _validationError = null),
                      ),
                      if (_validationError != null) ...<Widget>[
                        const SizedBox(height: AppSpacing.elementGap),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius:
                                BorderRadius.circular(AppRadius.control),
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
                                  style: AppTextStyles.caption(context)
                                      .copyWith(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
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
                  8,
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
                        key: const Key('save_daily_task_button'),
                        onPressed: _submit,
                        child: Text(
                          isEditing
                              ? '저장'
                              : (lineCount >= 2 ? '$lineCount줄 추가' : '추가'),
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
    );
  }
}

class _SubjectHighlighterChip extends StatelessWidget {
  const _SubjectHighlighterChip({
    super.key,
    required this.subject,
    required this.selected,
    required this.onTap,
  });

  final StudySubject subject;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final fillColor = AppHighlighterPalette.colorAt(subject.colorIndex);
    return Material(
      color: fillColor,
      borderRadius: BorderRadius.circular(6),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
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
                subject.name,
                style: AppTextStyles.bodySemiBold(context).copyWith(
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
