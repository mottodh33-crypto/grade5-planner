import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_info.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 새 시험 생성 시트 결과.
class CreateSessionResult {
  const CreateSessionResult({
    required this.examInfo,
    required this.copySubjects,
    this.schoolYear = 1,
  });

  final ExamInfo examInfo;
  final bool copySubjects;
  final int schoolYear;
}

/// 새 시험(중간고사·기말고사 등) 추가 바텀시트.
Future<CreateSessionResult?> showCreateSessionSheet(
  BuildContext context, {
  required bool hasExistingSubjects,
  int initialSchoolYear = 1,
}) {
  return showModalBottomSheet<CreateSessionResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _CreateSessionSheet(
      hasExistingSubjects: hasExistingSubjects,
      initialSchoolYear: initialSchoolYear,
    ),
  );
}

class _CreateSessionSheet extends StatefulWidget {
  const _CreateSessionSheet({
    required this.hasExistingSubjects,
    this.initialSchoolYear = 1,
  });

  final bool hasExistingSubjects;
  final int initialSchoolYear;

  @override
  State<_CreateSessionSheet> createState() => _CreateSessionSheetState();
}

class _CreateSessionSheetState extends State<_CreateSessionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  DateTime? _selectedDate;
  late bool _copySubjects;
  late int _schoolYear;

  @override
  void initState() {
    super.initState();
    _copySubjects = widget.hasExistingSubjects;
    _schoolYear = widget.initialSchoolYear.clamp(1, 3);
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
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      CreateSessionResult(
        examInfo: ExamInfo(
          title: _titleController.text.trim(),
          examDate: _selectedDate,
        ),
        copySubjects: widget.hasExistingSubjects && _copySubjects,
        schoolYear: _schoolYear,
      ),
    );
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
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text('새 시험 추가', style: AppTextStyles.title(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Text(
                    '이전 시험 기록을 유지한 채 새 시험을 계속 누적 관리할 수 있어요.',
                    style: AppTextStyles.caption(context),
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('시험 이름', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  TextFormField(
                    key: const Key('new_session_title_field'),
                    controller: _titleController,
                    style: AppTextStyles.body(context),
                    scrollPadding: const EdgeInsets.only(bottom: 120),
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: '예: 1학기 기말고사',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return '시험 이름을 입력해 주세요';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('학년 선택 (고등 내신)',
                      style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Row(
                    children: <Widget>[
                      for (var year = 1; year <= 3; year++) ...<Widget>[
                        if (year > 1) const SizedBox(width: 8),
                        Expanded(
                          child: Material(
                            color: _schoolYear == year
                                ? palette.primaryTint
                                : palette.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                              side: BorderSide(
                                color: _schoolYear == year
                                    ? palette.primary
                                    : palette.border,
                                width: 1,
                              ),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: Key('create_session_year_$year'),
                              onTap: () {
                                HapticFeedback.lightImpact();
                                setState(() => _schoolYear = year);
                              },
                              child: SizedBox(
                                height: 42,
                                child: Center(
                                  child: Text(
                                    '$year학년',
                                    style: AppTextStyles.bodySemiBold(context)
                                        .copyWith(
                                      fontSize: 13,
                                      color: _schoolYear == year
                                          ? palette.primary
                                          : palette.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        '시험 날짜 (선택)',
                        style: AppTextStyles.bodySemiBold(context),
                      ),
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
                      key: const Key('new_session_date_button'),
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
                  if (widget.hasExistingSubjects) ...<Widget>[
                    const SizedBox(height: AppSpacing.sectionGap),
                    Material(
                      color: palette.background,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        key: const Key('copy_subjects_checkbox'),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() => _copySubjects = !_copySubjects);
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                _copySubjects
                                    ? Icons.check_box
                                    : Icons.check_box_outline_blank,
                                size: 22,
                                color: _copySubjects
                                    ? palette.primary
                                    : palette.textSecondary,
                              ),
                              const SizedBox(width: AppSpacing.elementGap),
                              Expanded(
                                child: Text(
                                  '현재 시험의 과목 목록 가져오기 (회독·점수는 초기화)',
                                  style: AppTextStyles.body(context),
                                ),
                              ),
                            ],
                          ),
                        ),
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
                          key: const Key('create_session_submit_button'),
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
      ),
    );
  }
}
