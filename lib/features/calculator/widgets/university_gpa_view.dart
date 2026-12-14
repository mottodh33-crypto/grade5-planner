import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/university_gpa.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/progress_bar.dart';

/// 대학생용 1·2·3·4학년 학점 + 1~4학년 전체 총 학점 계산기 뷰 (에브리타임 4.5 / 4.3 스타일).
class UniversityGpaView extends StatefulWidget {
  const UniversityGpaView({
    super.key,
    required this.data,
    required this.onChanged,
  });

  final UniversityGpaData data;
  final ValueChanged<UniversityGpaData> onChanged;

  @override
  State<UniversityGpaView> createState() => _UniversityGpaViewState();
}

class _UniversityGpaViewState extends State<UniversityGpaView> {
  static int _courseSeq = 0;

  /// null이면 1~4학년 전체 총 학점 뷰, 1~4이면 해당 학년 뷰.
  int? _selectedYear;

  /// null이면 해당 학년 전체 학기, 1=1학기 / 2=2학기 / 3=계절.
  int? _selectedSemester;

  String _nextCourseId() {
    _courseSeq++;
    return 'uni_${DateTime.now().microsecondsSinceEpoch}_$_courseSeq';
  }

  Future<void> _editTargetCredits() async {
    HapticFeedback.lightImpact();
    final controller = TextEditingController(
      text: widget.data.targetGraduationCredits.toString(),
    );
    final updated = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text('졸업 목표 학점 설정', style: AppTextStyles.title(context)),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: <TextInputFormatter>[
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: const InputDecoration(
              labelText: '목표 학점 (60 ~ 200)',
              hintText: '예: 130',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(controller.text.trim());
                if (parsed == null) {
                  Navigator.of(context).pop();
                  return;
                }
                Navigator.of(context).pop(parsed.clamp(60, 200));
              },
              child: const Text('저장'),
            ),
          ],
        );
      },
    );
    controller.dispose();
    if (updated != null && mounted) {
      widget.onChanged(
        widget.data.copyWith(targetGraduationCredits: updated),
      );
    }
  }

  Future<void> _openCourseForm({UniversityCourse? existing}) async {
    HapticFeedback.lightImpact();
    final result = await showModalBottomSheet<UniversityCourse>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _UniversityCourseSheet(
        scale: widget.data.scale,
        initialYear: existing?.year ?? _selectedYear ?? 1,
        initialSemester: existing?.semester ?? _selectedSemester ?? 1,
        existing: existing,
        idGenerator: _nextCourseId,
      ),
    );
    if (result == null || !mounted) return;
    if (existing != null) {
      widget.onChanged(widget.data.updateCourse(result));
    } else {
      widget.onChanged(widget.data.addCourse(result));
    }
  }

  void _changeScale(GpaScale nextScale) {
    if (widget.data.scale == nextScale) return;
    HapticFeedback.lightImpact();
    widget.onChanged(widget.data.copyWith(scale: nextScale));
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final data = widget.data;
    final overall = data.overallSummary;
    final scale = data.scale;
    final creditProgress = data.targetGraduationCredits > 0
        ? (overall.earnedCredits / data.targetGraduationCredits).clamp(0.0, 1.0)
        : 0.0;

    final selectedYear = _selectedYear;
    final filteredCourses = selectedYear == null
        ? data.courses
        : data.coursesForYear(selectedYear, semester: _selectedSemester);
    final selectedSummary = selectedYear == null
        ? overall
        : _selectedSemester == null
            ? data.summaryForYear(selectedYear)
            : data.summaryForTerm(selectedYear, _selectedSemester!);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FlatCard(
          key: const Key('uni_total_summary_card'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '1~4학년 총 학점',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: palette.border, width: 1),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        _ScaleTogglePill(
                          key: const Key('uni_scale_45'),
                          label: '4.5',
                          selected: scale == GpaScale.scale45,
                          onTap: () => _changeScale(GpaScale.scale45),
                        ),
                        _ScaleTogglePill(
                          key: const Key('uni_scale_43'),
                          label: '4.3',
                          selected: scale == GpaScale.scale43,
                          onTap: () => _changeScale(GpaScale.scale43),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('전체 평점', style: AppTextStyles.caption(context)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: <Widget>[
                                Text(
                                  overall.overallGpa != null
                                      ? overall.overallGpa!.toStringAsFixed(2)
                                      : '--.--',
                                  key: const Key('uni_total_gpa'),
                                  style: AppTextStyles.displayNumeric(context)
                                      .copyWith(
                                    color: overall.overallGpa != null
                                        ? palette.primary
                                        : palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '/ ${scale.maxPoint.toStringAsFixed(1)}',
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSpacing.elementGap),
                    Container(width: 1, color: palette.border),
                    const SizedBox(width: AppSpacing.elementGap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text('전공 평점', style: AppTextStyles.caption(context)),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.baseline,
                              textBaseline: TextBaseline.alphabetic,
                              children: <Widget>[
                                Text(
                                  overall.majorGpa != null
                                      ? overall.majorGpa!.toStringAsFixed(2)
                                      : '--.--',
                                  key: const Key('uni_major_gpa'),
                                  style: AppTextStyles.displayNumeric(context)
                                      .copyWith(
                                    color: overall.majorGpa != null
                                        ? palette.textPrimary
                                        : palette.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  '/ ${scale.maxPoint.toStringAsFixed(1)}',
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '취득 학점 · ${overall.earnedCredits} / ${data.targetGraduationCredits}학점',
                      key: const Key('uni_total_credits'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: InkWell(
                      key: const Key('uni_edit_target_credits'),
                      onTap: _editTargetCredits,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: palette.border, width: 1),
                        ),
                        child: Text(
                          '목표 학점',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              StudyProgressBar(progress: creditProgress),
              const SizedBox(height: AppSpacing.sectionGap),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Row(
                  children: <Widget>[
                    for (var y = 1; y <= 4; y++) ...<Widget>[
                      if (y > 1)
                        Container(width: 1, height: 24, color: palette.border),
                      Expanded(
                        child: InkWell(
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              _selectedYear = y;
                              _selectedSemester = null;
                            });
                          },
                          borderRadius: BorderRadius.circular(6),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 2),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Text(
                                  '$y학년',
                                  style: AppTextStyles.caption(context)
                                      .copyWith(fontSize: 10),
                                ),
                                const SizedBox(height: 2),
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    data.summaryForYear(y).overallGpa != null
                                        ? data
                                            .summaryForYear(y)
                                            .overallGpa!
                                            .toStringAsFixed(2)
                                        : '-',
                                    style: AppTextStyles.tabular(
                                      AppTextStyles.bodySemiBold(context)
                                          .copyWith(
                                        fontSize: 12,
                                        color: _selectedYear == y
                                            ? palette.primary
                                            : palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.elementGap),
        Row(
          children: <Widget>[
            _YearTabButton(
              key: const Key('uni_year_tab_all'),
              label: '전체(1~4)',
              selected: selectedYear == null,
              onTap: () {
                HapticFeedback.lightImpact();
                setState(() {
                  _selectedYear = null;
                  _selectedSemester = null;
                });
              },
            ),
            for (var y = 1; y <= 4; y++) ...<Widget>[
              const SizedBox(width: 6),
              _YearTabButton(
                key: Key('uni_year_tab_$y'),
                label: '$y학년',
                selected: selectedYear == y,
                onTap: () {
                  HapticFeedback.lightImpact();
                  setState(() {
                    _selectedYear = y;
                    _selectedSemester = null;
                  });
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: AppSpacing.elementGap),
        if (selectedYear == null)
          FlatCard(
            key: const Key('uni_all_years_breakdown_card'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  '학년별 평점 추이 (1~4학년)',
                  style: AppTextStyles.bodySemiBold(context),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                for (var y = 1; y <= 4; y++) ...<Widget>[
                  if (y > 1) const SizedBox(height: 10),
                  _YearProgressRow(
                    year: y,
                    summary: data.summaryForYear(y),
                    maxPoint: scale.maxPoint,
                  ),
                ],
              ],
            ),
          )
        else ...<Widget>[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _SemesterChip(
                  key: const Key('uni_sem_all'),
                  label: '$selectedYear학년 전체',
                  selected: _selectedSemester == null,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedSemester = null);
                  },
                ),
                const SizedBox(width: 6),
                _SemesterChip(
                  key: const Key('uni_sem_1'),
                  label: '1학기',
                  selected: _selectedSemester == 1,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedSemester = 1);
                  },
                ),
                const SizedBox(width: 6),
                _SemesterChip(
                  key: const Key('uni_sem_2'),
                  label: '2학기',
                  selected: _selectedSemester == 2,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedSemester = 2);
                  },
                ),
                const SizedBox(width: 6),
                _SemesterChip(
                  key: const Key('uni_sem_3'),
                  label: '계절학기',
                  selected: _selectedSemester == 3,
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _selectedSemester = 3);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.elementGap),
          FlatCard(
            key: const Key('uni_selected_year_gpa'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    _selectedSemester == null
                        ? '$selectedYear학년 평점 · ${selectedSummary.earnedCredits}학점'
                        : '$selectedYear학년 ${_selectedSemester == 3 ? '계절학기' : '$_selectedSemester학기'} · ${selectedSummary.earnedCredits}학점',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabular(
                      AppTextStyles.bodySemiBold(context),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  selectedSummary.overallGpa != null
                      ? '${selectedSummary.overallGpa!.toStringAsFixed(2)} (전공 ${selectedSummary.majorGpa != null ? selectedSummary.majorGpa!.toStringAsFixed(2) : '-'})'
                      : '미입력',
                  style: AppTextStyles.tabular(
                    AppTextStyles.bodySemiBold(context).copyWith(
                      color: selectedSummary.overallGpa != null
                          ? palette.primary
                          : palette.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.elementGap),
        FilledButton.icon(
          key: const Key('uni_add_course_button'),
          onPressed: () => _openCourseForm(),
          icon: const Icon(Icons.add, size: 18),
          label: Text(
            selectedYear == null ? '과목 추가' : '$selectedYear학년 과목 추가',
          ),
        ),
        const SizedBox(height: AppSpacing.elementGap),
        if (filteredCourses.isEmpty)
          FlatCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '등록된 대학 과목이 없어요',
                  style: AppTextStyles.title(context),
                ),
                const SizedBox(height: 6),
                Text(
                  '수강한 전공·교양 과목의 학점과 성적(A+~F, P/NP)을 입력하면 1~4학년 학년별·총 평점이 자동 계산됩니다.',
                  style: AppTextStyles.body(context),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < filteredCourses.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.elementGap),
            _CourseTile(
              course: filteredCourses[i],
              onEdit: () => _openCourseForm(existing: filteredCourses[i]),
              onDelete: () {
                HapticFeedback.lightImpact();
                widget.onChanged(data.deleteCourse(filteredCourses[i].id));
              },
            ),
          ],
      ],
    );
  }
}

class _ScaleTogglePill extends StatelessWidget {
  const _ScaleTogglePill({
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
      color: selected ? palette.primaryTint : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            label,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? palette.primary : palette.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearTabButton extends StatelessWidget {
  const _YearTabButton({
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
    return Expanded(
      child: Material(
        color: selected ? palette.primaryTint : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(
            color: selected ? palette.primary : palette.border,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 36,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight:
                          selected ? FontWeight.w700 : FontWeight.w500,
                      color:
                          selected ? palette.primary : palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _YearProgressRow extends StatelessWidget {
  const _YearProgressRow({
    required this.year,
    required this.summary,
    required this.maxPoint,
  });

  final int year;
  final UniversityGpaSummary summary;
  final double maxPoint;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final gpa = summary.overallGpa;
    final ratio = gpa != null && maxPoint > 0
        ? (gpa / maxPoint).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              '$year학년',
              style: AppTextStyles.bodySemiBold(context).copyWith(fontSize: 12),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                gpa != null
                    ? '전체 ${gpa.toStringAsFixed(2)} · 전공 ${summary.majorGpa != null ? summary.majorGpa!.toStringAsFixed(2) : '-'} · ${summary.earnedCredits}학점'
                    : '기록 없음',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    color:
                        gpa != null ? palette.textPrimary : palette.textMuted,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        StudyProgressBar(progress: ratio),
      ],
    );
  }
}

class _SemesterChip extends StatelessWidget {
  const _SemesterChip({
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
      color: selected ? palette.primaryTint : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
        side: BorderSide(
          color: selected ? palette.primary : palette.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          child: Text(
            label,
            style: AppTextStyles.caption(context).copyWith(
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.primary : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _CourseTile extends StatelessWidget {
  const _CourseTile({
    required this.course,
    required this.onEdit,
    required this.onDelete,
  });

  final UniversityCourse course;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return FlatCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: course.isMajor
                            ? palette.primaryTint
                            : palette.background,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(
                          color:
                              course.isMajor ? palette.primary : palette.border,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        course.isMajor ? '전공' : '교양',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: course.isMajor
                              ? palette.primary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${course.year}학년 ${course.semesterLabel} · ${course.credits}학점',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  course.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySemiBold(context),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: palette.border, width: 1),
            ),
            child: Text(
              course.grade,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  color: (course.grade == 'F' || course.grade == 'NP')
                      ? palette.textMuted
                      : palette.primary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          SizedBox(
            width: 30,
            height: 30,
            child: IconButton(
              onPressed: onEdit,
              tooltip: '수정',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: Icon(
                Icons.edit_outlined,
                size: 18,
                color: palette.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: 2),
          SizedBox(
            width: 30,
            height: 30,
            child: IconButton(
              onPressed: onDelete,
              tooltip: '삭제',
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              icon: Icon(
                Icons.delete_outline,
                size: 18,
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _UniversityCourseSheet extends StatefulWidget {
  const _UniversityCourseSheet({
    required this.scale,
    required this.initialYear,
    required this.initialSemester,
    required this.idGenerator,
    this.existing,
  });

  final GpaScale scale;
  final int initialYear;
  final int initialSemester;
  final String Function() idGenerator;
  final UniversityCourse? existing;

  @override
  State<_UniversityCourseSheet> createState() => _UniversityCourseSheetState();
}

class _UniversityCourseSheetState extends State<_UniversityCourseSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late int _year;
  late int _semester;
  late int _credits;
  late String _grade;
  late bool _isMajor;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameController = TextEditingController(text: e?.name ?? '');
    _year = (e?.year ?? widget.initialYear).clamp(1, 4);
    _semester = (e?.semester ?? widget.initialSemester).clamp(1, 3);
    _credits = (e?.credits ?? 3).clamp(1, 6);
    final grades = widget.scale.grades;
    _grade = (e != null && grades.contains(e.grade)) ? e.grade : grades.first;
    _isMajor = e?.isMajor ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      UniversityCourse(
        id: widget.existing?.id ?? widget.idGenerator(),
        name: _nameController.text.trim(),
        year: _year,
        semester: _semester,
        credits: _credits,
        grade: _grade,
        isMajor: _isMajor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final grades = widget.scale.grades;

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
                    widget.existing != null ? '대학 과목 수정' : '대학 과목 추가',
                    style: AppTextStyles.title(context),
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('과목명', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  TextFormField(
                    key: const Key('uni_course_name_field'),
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: '예: 자료구조, 대학영어',
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return '과목명을 입력해 주세요';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('학년', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Row(
                    children: <Widget>[
                      for (var y = 1; y <= 4; y++) ...<Widget>[
                        if (y > 1) const SizedBox(width: 6),
                        Expanded(
                          child: _FormChoiceChip(
                            key: Key('uni_form_year_$y'),
                            label: '$y학년',
                            selected: _year == y,
                            onTap: () => setState(() => _year = y),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('학기', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Row(
                    children: <Widget>[
                      for (final sem in const <(int, String)>[
                        (1, '1학기'),
                        (2, '2학기'),
                        (3, '계절'),
                      ]) ...<Widget>[
                        if (sem.$1 > 1) const SizedBox(width: 6),
                        Expanded(
                          child: _FormChoiceChip(
                            key: Key('uni_form_sem_${sem.$1}'),
                            label: sem.$2,
                            selected: _semester == sem.$1,
                            onTap: () => setState(() => _semester = sem.$1),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('학점 (이수 단위)',
                      style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Row(
                    children: <Widget>[
                      for (var c = 1; c <= 6; c++) ...<Widget>[
                        if (c > 1) const SizedBox(width: 6),
                        Expanded(
                          child: _FormChoiceChip(
                            key: Key('uni_form_credit_$c'),
                            label: '$c',
                            selected: _credits == c,
                            onTap: () => setState(() => _credits = c),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('성적 (${widget.scale.label})',
                      style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: AppSpacing.elementGap),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      for (final g in grades)
                        Material(
                          color: _grade == g
                              ? palette.primaryTint
                              : palette.surface,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                            side: BorderSide(
                              color: _grade == g
                                  ? palette.primary
                                  : palette.border,
                              width: 1,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            key: Key('uni_form_grade_$g'),
                            onTap: () => setState(() => _grade = g),
                            child: SizedBox(
                              width: 48,
                              height: 36,
                              child: Center(
                                child: Text(
                                  g,
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context).copyWith(
                                      fontWeight: _grade == g
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: _grade == g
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
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Material(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: InkWell(
                      key: const Key('uni_form_major_toggle'),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _isMajor = !_isMajor);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            Icon(
                              _isMajor
                                  ? Icons.check_box
                                  : Icons.check_box_outline_blank,
                              size: 20,
                              color: _isMajor
                                  ? palette.primary
                                  : palette.textSecondary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '전공 과목 (체크 해제 시 교양)',
                                style: AppTextStyles.body(context),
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
                          key: const Key('uni_course_save_button'),
                          onPressed: _submit,
                          child: Text(widget.existing != null ? '수정' : '추가'),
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

class _FormChoiceChip extends StatelessWidget {
  const _FormChoiceChip({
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
      color: selected ? palette.primaryTint : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: selected ? palette.primary : palette.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 36,
          child: Center(
            child: Text(
              label,
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? palette.primary : palette.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
