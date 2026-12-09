import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_info.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 시험 정보 설정/삭제 결과.
class ExamInfoSheetResult {
  const ExamInfoSheetResult({
    this.updated,
    this.deleted = false,
  });

  final ExamInfo? updated;
  final bool deleted;
}

/// 시험 이름, 시험 날짜 설정 및 시험 삭제 바텀시트.
Future<ExamInfoSheetResult?> showExamInfoSheet(
  BuildContext context, {
  required ExamInfo initial,
  bool canDelete = false,
}) {
  return showModalBottomSheet<ExamInfoSheetResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _ExamInfoSheet(
      initial: initial,
      canDelete: canDelete,
    ),
  );
}

class _ExamInfoSheet extends StatefulWidget {
  const _ExamInfoSheet({
    required this.initial,
    required this.canDelete,
  });

  final ExamInfo initial;
  final bool canDelete;

  @override
  State<_ExamInfoSheet> createState() => _ExamInfoSheetState();
}

class _ExamInfoSheetState extends State<_ExamInfoSheet> {
  late final TextEditingController _titleController;
  DateTime? _selectedDate;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initial.title);
    _selectedDate = widget.initial.examDate;
  }

  @override
  void dispose() {
    _titleController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y.$m.$d';
  }

  Future<void> _pickDate() async {
    HapticFeedback.lightImpact();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final first = DateTime(2020, 1, 1);
    final last = DateTime(2035, 12, 31);
    var initial = _selectedDate ?? today;
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      locale: const Locale('ko', 'KR'),
      helpText: '시험 날짜 선택',
      cancelText: '취소',
      confirmText: '선택',
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  void _submit() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      ExamInfoSheetResult(
        updated: ExamInfo(
          title: _titleController.text.trim(),
          examDate: _selectedDate,
        ),
      ),
    );
  }

  Future<void> _confirmDelete() async {
    HapticFeedback.lightImpact();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final palette = AppPalette.of(context);
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text('이 시험 기록을 삭제할까요?', style: AppTextStyles.title(context)),
          content: Text(
            '이 시험에 등록된 과목과 내신 입력값이 삭제됩니다. (날짜별 공부 기록은 그대로 유지됩니다.)',
            style: AppTextStyles.body(context),
          ),
          actions: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text('취소'),
                  ),
                ),
                const SizedBox(width: AppSpacing.elementGap),
                Expanded(
                  child: FilledButton(
                    key: const Key('confirm_delete_session_button'),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(context).pop(true);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.textPrimary,
                      foregroundColor: palette.surface,
                    ),
                    child: const Text('삭제'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
    if (confirmed == true && mounted) {
      Navigator.of(context).pop(const ExamInfoSheetResult(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('시험 정보 설정', style: AppTextStyles.title(context)),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('시험 이름', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('exam_title_field'),
                  controller: _titleController,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textInputAction: TextInputAction.done,
                  decoration: const InputDecoration(
                    hintText: '예: 1학기 중간고사',
                  ),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text('시험 날짜', style: AppTextStyles.bodySemiBold(context)),
                    if (_selectedDate != null)
                      TextButton(
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          setState(() => _selectedDate = null);
                        },
                        child: const Text('날짜 지우기'),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                Material(
                  color: palette.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    side: BorderSide(color: palette.border, width: 1),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    key: const Key('exam_date_picker_button'),
                    onTap: _pickDate,
                    child: Container(
                      width: double.infinity,
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 14,
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 18,
                            color: _selectedDate != null
                                ? palette.primary
                                : palette.textSecondary,
                          ),
                          const SizedBox(width: AppSpacing.elementGap),
                          Expanded(
                            child: Text(
                              _selectedDate != null
                                  ? _formatDate(_selectedDate!)
                                  : '날짜를 선택해 주세요',
                              style: AppTextStyles.tabular(
                                AppTextStyles.body(context).copyWith(
                                  color: _selectedDate != null
                                      ? palette.textPrimary
                                      : palette.textMuted,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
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
                        key: const Key('save_exam_button'),
                        onPressed: _submit,
                        child: const Text('저장'),
                      ),
                    ),
                  ],
                ),
                if (widget.canDelete) ...<Widget>[
                  const SizedBox(height: AppSpacing.elementGap),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      key: const Key('delete_session_button'),
                      onPressed: _confirmDelete,
                      child: const Text('이 시험 기록 삭제'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
