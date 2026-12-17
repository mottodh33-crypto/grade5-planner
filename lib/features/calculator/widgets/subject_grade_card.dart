import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 2번 탭의 개별 과목 성적 입력 및 5등급 계산 결과 카드.
class SubjectGradeCard extends StatefulWidget {
  const SubjectGradeCard({
    super.key,
    required this.subject,
    required this.onScoreChanged,
  });

  final StudySubject subject;
  final ValueChanged<StudySubject> onScoreChanged;

  @override
  State<SubjectGradeCard> createState() => _SubjectGradeCardState();
}

class _SubjectGradeCardState extends State<SubjectGradeCard> {
  late final TextEditingController _rawScoreController;
  late final TextEditingController _avgController;
  late final TextEditingController _totalStudentsController;
  late final TextEditingController _myRankController;
  late final TextEditingController _tiedCountController;

  final FocusNode _rawScoreFocus = FocusNode();
  final FocusNode _avgFocus = FocusNode();
  final FocusNode _totalStudentsFocus = FocusNode();
  final FocusNode _myRankFocus = FocusNode();
  final FocusNode _tiedCountFocus = FocusNode();

  @override
  void initState() {
    super.initState();
    _rawScoreController = TextEditingController(
      text: _formatDouble(widget.subject.rawScore),
    );
    _avgController = TextEditingController(
      text: _formatDouble(widget.subject.subjectAverage),
    );
    _totalStudentsController = TextEditingController(
      text: widget.subject.totalStudents?.toString() ?? '',
    );
    _myRankController = TextEditingController(
      text: widget.subject.myRank?.toString() ?? '',
    );
    _tiedCountController = TextEditingController(
      text: widget.subject.tiedCount?.toString() ?? '',
    );
  }

  @override
  void didUpdateWidget(covariant SubjectGradeCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_rawScoreFocus.hasFocus &&
        widget.subject.rawScore != oldWidget.subject.rawScore) {
      _rawScoreController.text = _formatDouble(widget.subject.rawScore);
    }
    if (!_avgFocus.hasFocus &&
        widget.subject.subjectAverage != oldWidget.subject.subjectAverage) {
      _avgController.text = _formatDouble(widget.subject.subjectAverage);
    }
    if (!_totalStudentsFocus.hasFocus &&
        widget.subject.totalStudents != oldWidget.subject.totalStudents) {
      _totalStudentsController.text =
          widget.subject.totalStudents?.toString() ?? '';
    }
    if (!_myRankFocus.hasFocus &&
        widget.subject.myRank != oldWidget.subject.myRank) {
      _myRankController.text = widget.subject.myRank?.toString() ?? '';
    }
    if (!_tiedCountFocus.hasFocus &&
        widget.subject.tiedCount != oldWidget.subject.tiedCount) {
      _tiedCountController.text = widget.subject.tiedCount?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _rawScoreController.dispose();
    _avgController.dispose();
    _totalStudentsController.dispose();
    _myRankController.dispose();
    _tiedCountController.dispose();
    _rawScoreFocus.dispose();
    _avgFocus.dispose();
    _totalStudentsFocus.dispose();
    _myRankFocus.dispose();
    _tiedCountFocus.dispose();
    super.dispose();
  }

  String _formatDouble(double? value) {
    if (value == null) return '';
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  double? _parseDouble(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return double.tryParse(trimmed);
  }

  int? _parseInt(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    return int.tryParse(trimmed);
  }

  void _emitUpdate() {
    final updated = widget.subject.withScoreInputs(
      rawScore: _parseDouble(_rawScoreController.text),
      subjectAverage: _parseDouble(_avgController.text),
      totalStudents: _parseInt(_totalStudentsController.text),
      myRank: _parseInt(_myRankController.text),
      tiedCount: _parseInt(_tiedCountController.text),
    );
    widget.onScoreChanged(updated);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subject = widget.subject;
    final grade = subject.estimatedGrade;
    final percentile = subject.topPercentile;
    final rankError = subject.rankValidationError;
    final scoreError = subject.scoreValidationError;
    final validationMessage = rankError ?? scoreError;
    final diff = subject.scoreDiffFromAverage;

    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppHighlighterPalette.colorAt(subject.colorIndex),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subject.name,
                  style: AppTextStyles.title(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Container(
                key: Key('subject_grade_badge_${subject.id}'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: grade == null
                      ? palette.background
                      : (subject.isTargetAchieved
                          ? palette.primary
                          : palette.surfaceElevated),
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(
                    color: grade != null && subject.isTargetAchieved
                        ? palette.primary
                        : palette.border,
                    width: 1,
                  ),
                ),
                child: Text(
                  grade != null ? '$grade등급' : '미산출',
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontWeight: FontWeight.w700,
                      color: grade == null
                          ? palette.textSecondary
                          : (subject.isTargetAchieved
                              ? palette.onPrimary
                              : palette.textPrimary),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Text(
            '${subject.credits}학점 · 목표 ${subject.targetGrade}등급',
            style: AppTextStyles.tabular(AppTextStyles.caption(context)),
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Row(
            children: <Widget>[
              Expanded(
                child: _ScoreField(
                  fieldKey: Key('raw_score_${subject.id}'),
                  controller: _rawScoreController,
                  focusNode: _rawScoreFocus,
                  label: '원점수',
                  hintText: '0~100',
                  decimal: true,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _emitUpdate(),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: _ScoreField(
                  fieldKey: Key('subject_avg_${subject.id}'),
                  controller: _avgController,
                  focusNode: _avgFocus,
                  label: '과목 평균',
                  hintText: '0~100',
                  decimal: true,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _emitUpdate(),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            children: <Widget>[
              Expanded(
                child: _ScoreField(
                  fieldKey: Key('total_students_${subject.id}'),
                  controller: _totalStudentsController,
                  focusNode: _totalStudentsFocus,
                  label: '수강자 수',
                  hintText: '200',
                  decimal: false,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _emitUpdate(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScoreField(
                  fieldKey: Key('my_rank_${subject.id}'),
                  controller: _myRankController,
                  focusNode: _myRankFocus,
                  label: '내 석차',
                  hintText: '15',
                  decimal: false,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => _emitUpdate(),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ScoreField(
                  fieldKey: Key('tied_count_${subject.id}'),
                  controller: _tiedCountController,
                  focusNode: _tiedCountFocus,
                  label: '동석차(선택)',
                  hintText: '본인포함',
                  decimal: false,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => _emitUpdate(),
                ),
              ),
            ],
          ),
          if (validationMessage != null) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(color: palette.textPrimary, width: 1),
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
                      validationMessage,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (grade != null && percentile != null) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '예상 $grade등급 · 상위 ${percentile.toStringAsFixed(1)}%',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.tabular(
                            AppTextStyles.bodySemiBold(context),
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.elementGap),
                      Text(
                        subject.isTargetAchieved
                            ? '목표 달성'
                            : '목표까지 ${grade - subject.targetGrade}등급',
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(
                            fontWeight: FontWeight.w700,
                            color: subject.isTargetAchieved
                                ? palette.primary
                                : palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (subject.hasTiedRank && subject.midpointRank != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      '동석차 ${subject.tiedCount}명 반영 · 중간석차 ${_formatDouble(subject.midpointRank)}등',
                      key: Key('subject_midpoint_rank_${subject.id}'),
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          color: palette.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  if (diff != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.elementGap),
                    Text(
                      '원점수 ${_formatDouble(subject.rawScore)}점 · 평균 대비 ${diff >= 0 ? '+' : ''}${diff.toStringAsFixed(1)}점',
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ScoreField extends StatelessWidget {
  const _ScoreField({
    required this.fieldKey,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.hintText,
    required this.decimal,
    required this.textInputAction,
    required this.onChanged,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final FocusNode focusNode;
  final String label;
  final String hintText;
  final bool decimal;
  final TextInputAction textInputAction;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return TextField(
      key: fieldKey,
      controller: controller,
      focusNode: focusNode,
      style: AppTextStyles.tabular(AppTextStyles.body(context)),
      scrollPadding: const EdgeInsets.only(bottom: 120),
      keyboardType: decimal
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.number,
      textInputAction: textInputAction,
      inputFormatters: <TextInputFormatter>[
        decimal
            ? FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))
            : FilteringTextInputFormatter.digitsOnly,
      ],
      decoration: InputDecoration(
        labelText: label,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        labelStyle: AppTextStyles.caption(context).copyWith(
          color: palette.textSecondary,
          fontWeight: FontWeight.w600,
        ),
        hintText: hintText,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 14,
        ),
      ),
      onChanged: onChanged,
    );
  }
}
