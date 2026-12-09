import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_log_entry.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 날짜별 공부·회독 기록을 수동으로 추가하는 바텀시트.
Future<StudyLogEntry?> showStudyLogSheet(
  BuildContext context, {
  required List<StudySubject> subjects,
  required String sessionId,
  required String sessionTitle,
}) {
  return showModalBottomSheet<StudyLogEntry>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _StudyLogSheet(
      subjects: subjects,
      sessionId: sessionId,
      sessionTitle: sessionTitle,
    ),
  );
}

class _StudyLogSheet extends StatefulWidget {
  const _StudyLogSheet({
    required this.subjects,
    required this.sessionId,
    required this.sessionTitle,
  });

  final List<StudySubject> subjects;
  final String sessionId;
  final String sessionTitle;

  @override
  State<_StudyLogSheet> createState() => _StudyLogSheetState();
}

class _StudyLogSheetState extends State<_StudyLogSheet> {
  static int _logSeq = 0;
  static const List<int> _presetMinutes = <int>[30, 50, 60, 90];

  final _minutesController = TextEditingController();
  final _memoController = TextEditingController();

  String? _selectedSubjectId;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _selectedSubjectId =
        widget.subjects.isNotEmpty ? widget.subjects.first.id : null;
  }

  @override
  void dispose() {
    _minutesController.dispose();
    _memoController.dispose();
    super.dispose();
  }

  void _selectPresetMinutes(int minutes) {
    HapticFeedback.lightImpact();
    final current = int.tryParse(_minutesController.text.trim());
    setState(() {
      if (current == minutes) {
        _minutesController.clear();
      } else {
        _minutesController.text = minutes.toString();
      }
      _validationError = null;
    });
  }

  void _submit() {
    final parsedMinutes = int.tryParse(_minutesController.text.trim());
    final validMinutes =
        (parsedMinutes != null && parsedMinutes > 0) ? parsedMinutes : null;
    final memo = _memoController.text.trim();

    if (validMinutes == null && memo.isEmpty) {
      setState(() {
        _validationError = '공부 시간 또는 공부 내용을 입력해 주세요';
      });
      return;
    }

    StudySubject? selectedSubject;
    for (final subject in widget.subjects) {
      if (subject.id == _selectedSubjectId) {
        selectedSubject = subject;
        break;
      }
    }

    HapticFeedback.lightImpact();
    _logSeq++;
    Navigator.of(context).pop(
      StudyLogEntry(
        id: 'log_${DateTime.now().microsecondsSinceEpoch}_$_logSeq',
        sessionId: widget.sessionId,
        sessionTitle: widget.sessionTitle,
        subjectId: selectedSubject?.id,
        subjectName: selectedSubject?.name ?? '자유 공부',
        actionLabel: '공부 기록',
        memo: memo,
        studyMinutes: validMinutes,
        recordedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final currentMinutes = int.tryParse(_minutesController.text.trim());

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
                Text('오늘 공부 기록 추가', style: AppTextStyles.title(context)),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('과목 선택', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                Wrap(
                  spacing: AppSpacing.elementGap,
                  runSpacing: AppSpacing.elementGap,
                  children: <Widget>[
                    for (final subject in widget.subjects)
                      _ChoiceChipButton(
                        key: Key('log_subject_${subject.id}'),
                        label: subject.name,
                        selected: _selectedSubjectId == subject.id,
                        onTap: () =>
                            setState(() => _selectedSubjectId = subject.id),
                      ),
                    _ChoiceChipButton(
                      key: const Key('log_subject_free'),
                      label: '자유 공부',
                      selected: _selectedSubjectId == null,
                      onTap: () => setState(() => _selectedSubjectId = null),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text(
                  '공부 시간 (분 · 선택)',
                  style: AppTextStyles.bodySemiBold(context),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                Wrap(
                  spacing: AppSpacing.elementGap,
                  runSpacing: AppSpacing.elementGap,
                  children: <Widget>[
                    for (final minutes in _presetMinutes)
                      _ChoiceChipButton(
                        key: Key('log_minutes_$minutes'),
                        label: '$minutes분',
                        selected: currentMinutes == minutes,
                        onTap: () => _selectPresetMinutes(minutes),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('study_log_minutes_field'),
                  controller: _minutesController,
                  style: AppTextStyles.tabular(AppTextStyles.body(context)),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.next,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    hintText: '직접 입력 (예: 45)',
                    suffixText: '분',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('공부 내용 메모', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('study_log_memo_field'),
                  controller: _memoController,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  minLines: 2,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    hintText: '예: 2단원 기출 문제 20문항 풀이',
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
                        key: const Key('save_study_log_button'),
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
    );
  }
}

class _ChoiceChipButton extends StatelessWidget {
  const _ChoiceChipButton({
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
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? palette.primary : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(
            color: selected ? palette.primary : palette.border,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Text(
              label,
              style: AppTextStyles.tabular(
                AppTextStyles.body(context).copyWith(
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? palette.onPrimary : palette.textBody,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
