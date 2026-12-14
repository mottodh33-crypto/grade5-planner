import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_session.dart';
import '../../../models/grade_summary.dart';
import '../../../models/study_subject.dart';
import '../../../models/university_gpa.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/exam_session_bar.dart';
import '../../../widgets/flat_card.dart';
import '../planner/widgets/subject_form_sheet.dart';
import 'widgets/grade_summary_card.dart';
import 'widgets/subject_grade_card.dart';
import 'widgets/university_gpa_view.dart';

enum _CalculatorMode {
  highSchool,
  university,
}

/// 2번 탭: 5등급제 내신 계산기 (1~3학년 학년별/전체) + 대학 학점 계산기 (1~4학년 학년별/총 학점).
class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    required this.isLoading,
    required this.onSelectSession,
    required this.onCreateSession,
    this.onCreateSessionForYear,
    this.onUpdateSessionSchoolYear,
    required this.onAddSubject,
    required this.onUpdateSubject,
    this.universityGpa = const UniversityGpaData(),
    this.onUpdateUniversityGpa,
    this.isDarkMode = true,
    this.onToggleThemeMode,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final bool isLoading;
  final ValueChanged<String> onSelectSession;
  final VoidCallback onCreateSession;
  final ValueChanged<int>? onCreateSessionForYear;
  final Future<void> Function(int year)? onUpdateSessionSchoolYear;
  final Future<void> Function(StudySubject subject) onAddSubject;
  final Future<void> Function(StudySubject subject) onUpdateSubject;
  final UniversityGpaData universityGpa;
  final ValueChanged<UniversityGpaData>? onUpdateUniversityGpa;
  final bool isDarkMode;
  final VoidCallback? onToggleThemeMode;

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  _CalculatorMode _mode = _CalculatorMode.highSchool;

  /// null이면 전체 학년, 1~3이면 고등 1~3학년 필터.
  int? _selectedHighSchoolYear;

  Future<void> _addFirstSubject(BuildContext context, int targetCount) async {
    HapticFeedback.lightImpact();
    final created = await showSubjectFormSheet(
      context,
      defaultColorIndex: targetCount,
    );
    if (created == null) return;
    await widget.onAddSubject(created);
  }

  void _selectHighSchoolYear(int? year) {
    HapticFeedback.lightImpact();
    setState(() {
      _selectedHighSchoolYear = year;
    });
    if (year != null) {
      final filtered = widget.sessions
          .where((s) => s.schoolYear == year)
          .toList(growable: false);
      if (filtered.isNotEmpty &&
          !filtered.any((s) => s.id == widget.activeSession.id)) {
        widget.onSelectSession(filtered.first.id);
      }
    }
  }

  String _formatGradeCell(double? value) {
    return value != null ? '${value.toStringAsFixed(2)}등급' : '-';
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final keyboardBottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final selectedHsYear = _selectedHighSchoolYear;
    final filteredSessions = selectedHsYear == null
        ? widget.sessions
        : widget.sessions
            .where((s) => s.schoolYear == selectedHsYear)
            .toList(growable: false);
    final hasFilteredSession = filteredSessions.isNotEmpty;
    final displaySession = !hasFilteredSession
        ? widget.activeSession
        : filteredSessions.any((s) => s.id == widget.activeSession.id)
            ? widget.activeSession
            : filteredSessions.first;

    final subjects = displaySession.subjects;
    final summary = GradeSummary.fromSubjects(subjects);
    final summaryPool =
        selectedHsYear == null ? widget.sessions : filteredSessions;
    final cumulativeSummary = GradeSummary.fromSessions(summaryPool);

    final overallAllSummary = GradeSummary.fromSessions(widget.sessions);
    final yearSummaries = <int, GradeSummary>{
      for (var y = 1; y <= 3; y++)
        y: GradeSummary.fromSessions(
          widget.sessions
              .where((s) => s.schoolYear == y)
              .toList(growable: false),
        ),
    };

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: Text(
          _mode == _CalculatorMode.highSchool ? '5등급제 내신 계산기' : '대학 학점 계산기',
        ),
        actions: <Widget>[
          if (widget.onToggleThemeMode != null)
            IconButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                widget.onToggleThemeMode?.call();
              },
              tooltip: widget.isDarkMode ? '라이트 모드로 전환' : '다크 모드로 전환',
              icon: Icon(
                widget.isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 20,
                color: palette.textSecondary,
              ),
            ),
        ],
      ),
      body: widget.isLoading
          ? Center(
              child: CircularProgressIndicator(
                color: palette.primary,
                strokeWidth: 2.5,
              ),
            )
          : SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                AppSpacing.screenHorizontal,
                AppSpacing.elementGap,
                AppSpacing.screenHorizontal,
                24 + keyboardBottomInset,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _ModeTabButton(
                              key: const Key('calc_mode_high_school'),
                              label: '고등 내신 (1~3학년)',
                              selected: _mode == _CalculatorMode.highSchool,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                setState(
                                  () => _mode = _CalculatorMode.highSchool,
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _ModeTabButton(
                              key: const Key('calc_mode_university'),
                              label: '대학 학점 (1~4학년)',
                              selected: _mode == _CalculatorMode.university,
                              onTap: () {
                                HapticFeedback.lightImpact();
                                setState(
                                  () => _mode = _CalculatorMode.university,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      if (_mode == _CalculatorMode.university) ...<Widget>[
                        UniversityGpaView(
                          data: widget.universityGpa,
                          onChanged: widget.onUpdateUniversityGpa ?? (_) {},
                        ),
                      ] else ...<Widget>[
                        Row(
                          children: <Widget>[
                            _HsYearTabButton(
                              key: const Key('hs_year_tab_all'),
                              label: '전체',
                              selected: selectedHsYear == null,
                              onTap: () => _selectHighSchoolYear(null),
                            ),
                            for (var y = 1; y <= 3; y++) ...<Widget>[
                              const SizedBox(width: 6),
                              _HsYearTabButton(
                                key: Key('hs_year_tab_$y'),
                                label: '$y학년',
                                selected: selectedHsYear == y,
                                onTap: () => _selectHighSchoolYear(y),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                        FlatCard(
                          key: const Key('hs_year_breakdown_card'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 10,
                          ),
                          child: Row(
                            children: <Widget>[
                              for (var y = 1; y <= 3; y++) ...<Widget>[
                                Expanded(
                                  child: _HsBreakdownCell(
                                    label: '$y학년',
                                    valueKey: Key('hs_year_avg_$y'),
                                    value: _formatGradeCell(
                                      yearSummaries[y]!.weightedAverageGrade,
                                    ),
                                    highlighted: selectedHsYear == y,
                                  ),
                                ),
                                Container(
                                  width: 1,
                                  height: 26,
                                  color: palette.border,
                                ),
                              ],
                              Expanded(
                                child: _HsBreakdownCell(
                                  label: '1~3 전체',
                                  valueKey: const Key('hs_year_avg_all'),
                                  value: _formatGradeCell(
                                    overallAllSummary.weightedAverageGrade,
                                  ),
                                  highlighted: selectedHsYear == null &&
                                      overallAllSummary.weightedAverageGrade !=
                                          null,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                        if (selectedHsYear != null && !hasFilteredSession)
                          FlatCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '$selectedHsYear학년 시험이 아직 없어요',
                                  style: AppTextStyles.title(context),
                                ),
                                const SizedBox(height: AppSpacing.elementGap),
                                Text(
                                  '$selectedHsYear학년 시험을 추가하면 1·2·3학년별 내신과 1~3학년 전체 누적 등급을 따로 관리할 수 있어요.',
                                  style: AppTextStyles.body(context),
                                ),
                                const SizedBox(height: AppSpacing.sectionGap),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    key: const Key(
                                      'hs_create_year_session_button',
                                    ),
                                    onPressed: () {
                                      if (widget.onCreateSessionForYear !=
                                          null) {
                                        widget.onCreateSessionForYear!(
                                          selectedHsYear,
                                        );
                                      } else {
                                        widget.onCreateSession();
                                      }
                                    },
                                    child: Text('+ $selectedHsYear학년 시험 추가하기'),
                                  ),
                                ),
                              ],
                            ),
                          )
                        else ...<Widget>[
                          ExamSessionBar(
                            sessions: filteredSessions,
                            activeSessionId: displaySession.id,
                            onSelectSession: widget.onSelectSession,
                            onCreateSession: () {
                              if (selectedHsYear != null &&
                                  widget.onCreateSessionForYear != null) {
                                widget.onCreateSessionForYear!(selectedHsYear);
                              } else {
                                widget.onCreateSession();
                              }
                            },
                          ),
                          if (widget.onUpdateSessionSchoolYear !=
                              null) ...<Widget>[
                            const SizedBox(height: 8),
                            Row(
                              children: <Widget>[
                                Text(
                                  '현재 시험 학년',
                                  style: AppTextStyles.caption(context),
                                ),
                                const Spacer(),
                                for (var y = 1; y <= 3; y++) ...<Widget>[
                                  if (y > 1) const SizedBox(width: 6),
                                  _AssignYearPill(
                                    key: Key('hs_assign_year_$y'),
                                    label: '$y학년',
                                    selected: displaySession.schoolYear == y,
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      widget.onUpdateSessionSchoolYear!(y);
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ],
                          const SizedBox(height: AppSpacing.elementGap),
                          GradeSummaryCard(
                            summary: summary,
                            cumulativeSummary: cumulativeSummary,
                            sessionCount: summaryPool.length,
                          ),
                          const SizedBox(height: AppSpacing.sectionGap),
                          if (subjects.isEmpty)
                            FlatCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Container(
                                    width: 44,
                                    height: 44,
                                    decoration: BoxDecoration(
                                      color: palette.primaryTint,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.control,
                                      ),
                                    ),
                                    alignment: Alignment.center,
                                    child: Icon(
                                      Icons.calculate_outlined,
                                      size: 22,
                                      color: palette.primary,
                                    ),
                                  ),
                                  const SizedBox(height: AppSpacing.sectionGap),
                                  Text(
                                    '등록된 과목이 없어요',
                                    style: AppTextStyles.title(context),
                                  ),
                                  const SizedBox(height: AppSpacing.elementGap),
                                  Text(
                                    '과목을 추가하면 시험 회독 플래너와 5등급제 내신 계산기에 자동으로 함께 반영됩니다.',
                                    style: AppTextStyles.body(context),
                                  ),
                                  const SizedBox(height: AppSpacing.sectionGap),
                                  SizedBox(
                                    width: double.infinity,
                                    child: FilledButton(
                                      key: const Key(
                                        'calculator_empty_add_subject_button',
                                      ),
                                      onPressed: () => _addFirstSubject(
                                        context,
                                        subjects.length,
                                      ),
                                      child: const Text('+ 첫 과목 추가하기'),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          else
                            for (var i = 0; i < subjects.length; i++) ...<Widget>[
                              if (i > 0)
                                const SizedBox(height: AppSpacing.elementGap),
                              SubjectGradeCard(
                                key: ValueKey<String>(
                                  '${displaySession.id}_${subjects[i].id}',
                                ),
                                subject: subjects[i],
                                onScoreChanged: widget.onUpdateSubject,
                              ),
                            ],
                        ],
                      ],
                      const SizedBox(height: AppSpacing.sectionGap),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Text(
                          '본 계산 결과는 단순 참고용이며 실제 학교 산출 기준과 다를 수 있습니다.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption(context),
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

class _ModeTabButton extends StatelessWidget {
  const _ModeTabButton({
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
          height: 40,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 13,
                    color: selected
                        ? palette.onPrimary
                        : palette.textSecondary,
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

class _HsYearTabButton extends StatelessWidget {
  const _HsYearTabButton({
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
              child: Text(
                label,
                style: AppTextStyles.caption(context).copyWith(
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

class _HsBreakdownCell extends StatelessWidget {
  const _HsBreakdownCell({
    required this.label,
    required this.valueKey,
    required this.value,
    this.highlighted = false,
  });

  final String label;
  final Key valueKey;
  final String value;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context).copyWith(fontSize: 10),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              key: valueKey,
              maxLines: 1,
              style: AppTextStyles.tabular(
                AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 13,
                  color:
                      highlighted ? palette.primary : palette.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AssignYearPill extends StatelessWidget {
  const _AssignYearPill({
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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Text(
            label,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.primary : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}
