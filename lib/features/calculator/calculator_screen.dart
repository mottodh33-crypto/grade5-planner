import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_session.dart';
import '../../../models/grade_summary.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/exam_session_bar.dart';
import '../../../widgets/flat_card.dart';
import '../planner/widgets/subject_form_sheet.dart';
import 'widgets/grade_summary_card.dart';
import 'widgets/subject_grade_card.dart';

/// 2번 탭: 5등급제 내신 계산기 화면.
class CalculatorScreen extends StatelessWidget {
  const CalculatorScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    required this.isLoading,
    required this.onSelectSession,
    required this.onCreateSession,
    required this.onAddSubject,
    required this.onUpdateSubject,
    this.isDarkMode = true,
    this.onToggleThemeMode,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final bool isLoading;
  final ValueChanged<String> onSelectSession;
  final VoidCallback onCreateSession;
  final Future<void> Function(StudySubject subject) onAddSubject;
  final Future<void> Function(StudySubject subject) onUpdateSubject;
  final bool isDarkMode;
  final VoidCallback? onToggleThemeMode;

  Future<void> _addFirstSubject(BuildContext context) async {
    HapticFeedback.lightImpact();
    final created = await showSubjectFormSheet(
      context,
      defaultColorIndex: activeSession.subjects.length,
    );
    if (created == null) return;
    await onAddSubject(created);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subjects = activeSession.subjects;
    final summary = GradeSummary.fromSubjects(subjects);
    final cumulativeSummary = GradeSummary.fromSessions(sessions);
    final keyboardBottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('5등급제 내신 계산기'),
        actions: <Widget>[
          if (onToggleThemeMode != null)
            IconButton(
              onPressed: () {
                HapticFeedback.lightImpact();
                onToggleThemeMode?.call();
              },
              tooltip: isDarkMode ? '라이트 모드로 전환' : '다크 모드로 전환',
              icon: Icon(
                isDarkMode
                    ? Icons.light_mode_outlined
                    : Icons.dark_mode_outlined,
                size: 20,
                color: palette.textSecondary,
              ),
            ),
        ],
      ),
      body: isLoading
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
                      ExamSessionBar(
                        sessions: sessions,
                        activeSessionId: activeSession.id,
                        onSelectSession: onSelectSession,
                        onCreateSession: onCreateSession,
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      GradeSummaryCard(
                        summary: summary,
                        cumulativeSummary: cumulativeSummary,
                        sessionCount: sessions.length,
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
                                  onPressed: () => _addFirstSubject(context),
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
                              '${activeSession.id}_${subjects[i].id}',
                            ),
                            subject: subjects[i],
                            onScoreChanged: onUpdateSubject,
                          ),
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
