import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/daily_planner_page.dart';
import '../../models/exam_info.dart';
import '../../models/exam_session.dart';
import '../../models/study_log_entry.dart';
import '../../models/study_subject.dart';
import '../../services/dnd_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/exam_session_bar.dart';
import '../../widgets/flat_card.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/segmented_pill_bar.dart';
import '../focus/focus_timer_screen.dart';
import 'widgets/daily_quote_sheet.dart';
import 'widgets/daily_study_sheet_card.dart';
import 'widgets/daily_task_sheet.dart';
import 'widgets/delete_confirm_dialog.dart';
import 'widgets/exam_info_sheet.dart';
import 'widgets/study_log_card.dart';
import 'widgets/study_log_sheet.dart';
import 'widgets/study_stats_card.dart';
import 'widgets/subject_card.dart';
import 'widgets/subject_form_sheet.dart';
import 'widgets/yearly_rgb_ring_card.dart';

enum _PlannerHubTab {
  daily,
  textbook,
  stats,
}

/// 3번 탭('플래너'): 일간 플래너 · 교재 회독 · 365일 RGB 통계를 모아보는 전용 허브.
class StudyPlannerHubScreen extends StatefulWidget {
  const StudyPlannerHubScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    this.allSubjects = const <StudySubject>[],
    required this.studyLogs,
    required this.selectedDate,
    required this.isSelectedDateToday,
    required this.dailyPage,
    required this.dailyPages,
    required this.selectedDateFocusSeconds,
    required this.dailyFocusSeconds,
    required this.dndService,
    required this.autoDndEnabled,
    this.clock,
    this.isDarkMode = true,
    this.onToggleThemeMode,
    required this.isLoading,
    required this.onSelectSession,
    required this.onCreateSession,
    required this.onSaveExamInfo,
    required this.onDeleteActiveSession,
    required this.onAddSubject,
    required this.onUpdateSubject,
    required this.onToggleStudyStep,
    required this.onDeleteSubject,
    required this.onAddStudyLog,
    required this.onDeleteStudyLog,
    required this.onSaveFocusSession,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onSelectDate,
    required this.onJumpToday,
    required this.onSaveDailyQuote,
    required this.onAddDailyTask,
    required this.onUpdateDailyTask,
    required this.onToggleDailyTask,
    required this.onDeleteDailyTask,
    required this.onUpdateDailyTimeSlots,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final List<StudySubject> allSubjects;
  final List<StudyLogEntry> studyLogs;
  final DateTime selectedDate;
  final bool isSelectedDateToday;
  final DailyPlannerPage dailyPage;
  final Map<String, DailyPlannerPage> dailyPages;
  final int selectedDateFocusSeconds;
  final Map<String, int> dailyFocusSeconds;
  final DndService dndService;
  final bool autoDndEnabled;
  final DateTime Function()? clock;
  final bool isDarkMode;
  final VoidCallback? onToggleThemeMode;
  final bool isLoading;
  final ValueChanged<String> onSelectSession;
  final VoidCallback onCreateSession;
  final Future<void> Function(ExamInfo info) onSaveExamInfo;
  final Future<void> Function() onDeleteActiveSession;
  final Future<void> Function(StudySubject subject) onAddSubject;
  final Future<void> Function(StudySubject subject) onUpdateSubject;
  final Future<void> Function(
    StudySubject original,
    String stepLabel,
    StudySubject updated,
    bool isNowDone,
  ) onToggleStudyStep;
  final Future<void> Function(String subjectId) onDeleteSubject;
  final Future<void> Function(StudyLogEntry entry) onAddStudyLog;
  final Future<void> Function(String logId) onDeleteStudyLog;
  final Future<void> Function(
    StudySubject subject,
    int elapsedSeconds, {
    List<FocusTimeSegment> segments,
  }) onSaveFocusSession;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onJumpToday;
  final Future<void> Function(String quote) onSaveDailyQuote;
  final Future<void> Function(DailyTaskItem task) onAddDailyTask;
  final Future<void> Function(DailyTaskItem task) onUpdateDailyTask;
  final Future<void> Function(String taskId) onToggleDailyTask;
  final Future<void> Function(String taskId) onDeleteDailyTask;
  final Future<void> Function(Map<int, String> nextSlotSubjects)
      onUpdateDailyTimeSlots;

  @override
  State<StudyPlannerHubScreen> createState() => _StudyPlannerHubScreenState();
}

class _StudyPlannerHubScreenState extends State<StudyPlannerHubScreen> {
  _PlannerHubTab _tab = _PlannerHubTab.daily;
  bool _isCompactPlannerView = false;
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _selectTab(_PlannerHubTab next) {
    if (_tab == next) return;
    HapticFeedback.lightImpact();
    setState(() => _tab = next);
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  Future<void> _pickDate(BuildContext context) async {
    final first = DateTime(2020, 1, 1);
    final last = DateTime(2035, 12, 31);
    var initial = normalizePlannerDate(widget.selectedDate);
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      locale: const Locale('ko', 'KR'),
      helpText: '플래너 날짜 선택',
      cancelText: '취소',
      confirmText: '선택',
    );
    if (picked == null) return;
    widget.onSelectDate(picked);
  }

  Future<void> _editExamInfo(BuildContext context) async {
    final result = await showExamInfoSheet(
      context,
      initial: widget.activeSession.examInfo,
      canDelete: widget.sessions.length > 1,
    );
    if (result == null) return;
    if (result.deleted) {
      await widget.onDeleteActiveSession();
      return;
    }
    if (result.updated != null) {
      await widget.onSaveExamInfo(result.updated!);
    }
  }

  Future<void> _addSubject(BuildContext context) async {
    HapticFeedback.lightImpact();
    final created = await showSubjectFormSheet(
      context,
      existingSubjects: widget.activeSession.subjects,
    );
    if (created == null) return;
    await widget.onAddSubject(created);
  }

  Future<void> _editSubject(BuildContext context, StudySubject target) async {
    final updated = await showSubjectFormSheet(
      context,
      initial: target,
      existingSubjects: widget.activeSession.subjects,
    );
    if (updated == null) return;
    await widget.onUpdateSubject(updated);
  }

  Future<void> _deleteSubject(
    BuildContext context,
    StudySubject target,
  ) async {
    final confirmed = await showDeleteConfirmDialog(context, subject: target);
    if (!confirmed) return;
    await widget.onDeleteSubject(target.id);
  }

  Future<void> _openFocusTimer(
    BuildContext context,
    StudySubject subject,
  ) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FocusTimerScreen(
          subject: subject,
          clock: widget.clock,
          dndService: widget.dndService,
          autoDndEnabled: widget.autoDndEnabled,
          onSaveFocus: (elapsedSeconds, segments) => widget.onSaveFocusSession(
            subject,
            elapsedSeconds,
            segments: segments,
          ),
        ),
      ),
    );
  }

  Future<void> _openStudyLogSheet(BuildContext context) async {
    final created = await showStudyLogSheet(
      context,
      subjects: widget.activeSession.subjects,
      sessionId: widget.activeSession.id,
      sessionTitle: widget.activeSession.displayTitle,
    );
    if (created == null) return;
    await widget.onAddStudyLog(created);
  }

  Future<void> _editQuote(BuildContext context) async {
    final updatedQuote = await showDailyQuoteSheet(
      context,
      initialQuote: widget.dailyPage.quote,
    );
    if (updatedQuote == null) return;
    await widget.onSaveDailyQuote(updatedQuote);
  }

  Future<void> _addDailyTask(
    BuildContext context, {
    String? initialSubjectId,
  }) async {
    final createdTask = await showDailyTaskSheet(
      context,
      subjects: widget.activeSession.subjects,
      initialSubjectId: initialSubjectId,
    );
    if (createdTask == null) return;
    await widget.onAddDailyTask(createdTask);
  }

  Future<void> _editDailyTask(
    BuildContext context,
    DailyTaskItem task,
  ) async {
    final updatedTask = await showDailyTaskSheet(
      context,
      subjects: widget.activeSession.subjects,
      initialTask: task,
    );
    if (updatedTask == null) return;
    await widget.onUpdateDailyTask(updatedTask);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final examInfo = widget.activeSession.examInfo;
    final subjects = widget.activeSession.subjects;
    final totalCompleted = widget.activeSession.totalCompletedSteps;
    final totalSteps = widget.activeSession.totalSteps;
    final overallProgress =
        totalSteps == 0 ? 0.0 : totalCompleted / totalSteps;
    final overallPercent = (overallProgress * 100).round();
    final dateText =
        '${widget.selectedDate.month}. ${widget.selectedDate.day} (${koreanWeekdayShort(widget.selectedDate)})';
    final hasExamDate = examInfo.examDate != null;

    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        bottom: false,
        child: widget.isLoading
            ? Center(
                child: CircularProgressIndicator(
                  color: palette.primary,
                  strokeWidth: 2.5,
                ),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 540),
                  child: Column(
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.screenHorizontal,
                          AppSpacing.elementGap,
                          AppSpacing.screenHorizontal,
                          10,
                        ),
                        child: Column(
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Material(
                                  color: palette.surfaceElevated,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  child: InkWell(
                                    key: const Key('edit_exam_button'),
                                    onTap: () {
                                      HapticFeedback.lightImpact();
                                      _editExamInfo(context);
                                    },
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.pill),
                                    child: Container(
                                      height: 34,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        border: Border.all(
                                          color: palette.border,
                                          width: 1,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        examInfo.dDayLabel(),
                                        key: const Key('d_day_label'),
                                        style: AppTextStyles.tabular(
                                          AppTextStyles.caption(context)
                                              .copyWith(
                                            fontWeight: FontWeight.w700,
                                            color: hasExamDate
                                                ? palette.primary
                                                : palette.textSecondary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          InkWell(
                                            key: const Key(
                                              'header_prev_day_button',
                                            ),
                                            onTap: widget.onPrevDate,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.chevron_left,
                                                size: 18,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            key: const Key(
                                              'header_pick_date_button',
                                            ),
                                            onTap: () => _pickDate(context),
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 4,
                                                vertical: 4,
                                              ),
                                              child: Text(
                                                dateText,
                                                style: AppTextStyles.tabular(
                                                  AppTextStyles.bodySemiBold(
                                                    context,
                                                  ).copyWith(fontSize: 15),
                                                ),
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            key: const Key(
                                              'header_next_day_button',
                                            ),
                                            onTap: widget.onNextDate,
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding: const EdgeInsets.all(4),
                                              child: Icon(
                                                Icons.chevron_right,
                                                size: 18,
                                                color: palette.textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                if (!widget.isSelectedDateToday) ...<Widget>[
                                  const SizedBox(width: 4),
                                  Material(
                                    color: palette.primaryTint,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.pill),
                                    child: InkWell(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        widget.onJumpToday();
                                      },
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.pill),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 9,
                                          vertical: 5,
                                        ),
                                        child: Text(
                                          '오늘',
                                          style: AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: palette.primary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                if (widget.onToggleThemeMode != null) ...<Widget>[
                                  const SizedBox(width: 6),
                                  Tooltip(
                                    message: widget.isDarkMode
                                        ? '라이트 모드로 전환'
                                        : '다크 모드로 전환',
                                    child: Material(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      child: InkWell(
                                        key: const Key(
                                          'planner_toggle_theme_button',
                                        ),
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          widget.onToggleThemeMode?.call();
                                        },
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        child: Container(
                                          width: 34,
                                          height: 34,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              AppRadius.pill,
                                            ),
                                            border: Border.all(
                                              color: palette.border,
                                              width: 1,
                                            ),
                                          ),
                                          alignment: Alignment.center,
                                          child: Icon(
                                            widget.isDarkMode
                                                ? Icons.light_mode_outlined
                                                : Icons.dark_mode_outlined,
                                            size: 17,
                                            color: palette.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 10),
                            SegmentedPillBar<_PlannerHubTab>(
                              items: const <({
                                Key? key,
                                String label,
                                _PlannerHubTab value,
                              })>[
                                (
                                  key: Key('planner_tab_daily'),
                                  label: '일간',
                                  value: _PlannerHubTab.daily,
                                ),
                                (
                                  key: Key('planner_tab_textbook'),
                                  label: '교재',
                                  value: _PlannerHubTab.textbook,
                                ),
                                (
                                  key: Key('planner_tab_stats'),
                                  label: '통계',
                                  value: _PlannerHubTab.stats,
                                ),
                              ],
                              selectedValue: _tab,
                              onChanged: _selectTab,
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EdgeInsets.fromLTRB(
                            (_tab == _PlannerHubTab.daily &&
                                    _isCompactPlannerView)
                                ? 10
                                : AppSpacing.screenHorizontal,
                            (_tab == _PlannerHubTab.daily &&
                                    _isCompactPlannerView)
                                ? 2
                                : 4,
                            (_tab == _PlannerHubTab.daily &&
                                    _isCompactPlannerView)
                                ? 10
                                : AppSpacing.screenHorizontal,
                            24,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                      if (_tab == _PlannerHubTab.daily) ...<Widget>[
                        if (!_isCompactPlannerView) ...<Widget>[
                          YearlyRgbMiniBadge(
                            selectedDate: widget.selectedDate,
                            dailyPages: widget.dailyPages,
                            dailyFocusSeconds: widget.dailyFocusSeconds,
                            studyLogs: widget.studyLogs,
                            onTap: () => _selectTab(_PlannerHubTab.stats),
                          ),
                          const SizedBox(height: AppSpacing.elementGap),
                        ],
                        DailyStudySheetCard(
                          selectedDate: widget.selectedDate,
                          isToday: widget.isSelectedDateToday,
                          page: widget.dailyPage,
                          subjects: subjects,
                          allSubjects: widget.allSubjects.isNotEmpty
                              ? widget.allSubjects
                              : subjects,
                          isCompactView: _isCompactPlannerView,
                          onToggleCompactView: () {
                            setState(() {
                              _isCompactPlannerView = !_isCompactPlannerView;
                            });
                          },
                          onPrevDate: widget.onPrevDate,
                          onNextDate: widget.onNextDate,
                          onPickDate: () => _pickDate(context),
                          onJumpToday: widget.onJumpToday,
                          onEditQuote: () => _editQuote(context),
                          onAddSubject: () => _addSubject(context),
                          onEditSubject: (subject) =>
                              _editSubject(context, subject),
                          onAddTask: (subjectId) => _addDailyTask(
                            context,
                            initialSubjectId: subjectId,
                          ),
                          onEditTask: (task) => _editDailyTask(context, task),
                          onToggleTask: widget.onToggleDailyTask,
                          onDeleteTask: widget.onDeleteDailyTask,
                          onUpdateTimeSlots: widget.onUpdateDailyTimeSlots,
                        ),
                      ] else if (_tab == _PlannerHubTab.textbook) ...<Widget>[
                        ExamSessionBar(
                          sessions: widget.sessions,
                          activeSessionId: widget.activeSession.id,
                          onSelectSession: widget.onSelectSession,
                          onCreateSession: widget.onCreateSession,
                        ),
                        const SizedBox(height: 12),
                        FlatCard(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: <Widget>[
                                  Flexible(
                                    child: Text(
                                      '전체 회독 진행률',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption(context),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.elementGap),
                                  Text(
                                    '$totalCompleted / $totalSteps 완료 · $overallPercent%',
                                    key: const Key('overall_progress_text'),
                                    style: AppTextStyles.tabular(
                                      AppTextStyles.caption(context).copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: (totalSteps > 0 &&
                                                totalCompleted == totalSteps)
                                            ? palette.primary
                                            : palette.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              StudyProgressBar(progress: overallProgress),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                '과목별 교재 · 회독 (${subjects.length})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.tabular(
                                  AppTextStyles.title(context),
                                ),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.elementGap),
                            FilledButton(
                              key: const Key('textbook_add_subject_button'),
                              onPressed: () => _addSubject(context),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                              ),
                              child: const Text('+ 과목 추가'),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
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
                                    Icons.fact_check_outlined,
                                    size: 22,
                                    color: palette.primary,
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sectionGap),
                                Text(
                                  '등록된 시험 과목이 없어요',
                                  style: AppTextStyles.title(context),
                                ),
                                const SizedBox(height: AppSpacing.elementGap),
                                Text(
                                  '과목을 추가하고 1회독, 2회독, 3회독, 오답정리 단계를 하나씩 체크해 보세요.',
                                  style: AppTextStyles.body(context),
                                ),
                                const SizedBox(height: AppSpacing.sectionGap),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    key: const Key(
                                      'textbook_empty_add_subject_button',
                                    ),
                                    onPressed: () => _addSubject(context),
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
                            SubjectCard(
                              subject: subjects[i],
                              onEdit: () => _editSubject(context, subjects[i]),
                              onDelete: () =>
                                  _deleteSubject(context, subjects[i]),
                              onToggleRound1: () {
                                final nextDone = !subjects[i].round1Done;
                                widget.onToggleStudyStep(
                                  subjects[i],
                                  '1회독',
                                  subjects[i].copyWith(round1Done: nextDone),
                                  nextDone,
                                );
                              },
                              onToggleRound2: () {
                                final nextDone = !subjects[i].round2Done;
                                widget.onToggleStudyStep(
                                  subjects[i],
                                  '2회독',
                                  subjects[i].copyWith(round2Done: nextDone),
                                  nextDone,
                                );
                              },
                              onToggleRound3: () {
                                final nextDone = !subjects[i].round3Done;
                                widget.onToggleStudyStep(
                                  subjects[i],
                                  '3회독',
                                  subjects[i].copyWith(round3Done: nextDone),
                                  nextDone,
                                );
                              },
                              onToggleWrongNote: () {
                                final nextDone = !subjects[i].wrongNoteDone;
                                widget.onToggleStudyStep(
                                  subjects[i],
                                  '오답정리',
                                  subjects[i].copyWith(wrongNoteDone: nextDone),
                                  nextDone,
                                );
                              },
                              onStartFocus: () =>
                                  _openFocusTimer(context, subjects[i]),
                            ),
                          ],
                      ] else ...<Widget>[
                        YearlyRgbRingCard(
                          selectedDate: widget.selectedDate,
                          dailyPages: widget.dailyPages,
                          dailyFocusSeconds: widget.dailyFocusSeconds,
                          studyLogs: widget.studyLogs,
                          onGoToPlanner: () => _selectTab(_PlannerHubTab.daily),
                          onSelectDate: (date) {
                            widget.onSelectDate(date);
                            _selectTab(_PlannerHubTab.daily);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        StudyStatsCard(
                          subjects: subjects,
                          dailyFocusSeconds: widget.dailyFocusSeconds,
                          selectedDate: widget.selectedDate,
                          selectedDateFocusSeconds:
                              widget.selectedDateFocusSeconds,
                          timetableMinutes: widget.dailyPage.timetableMinutes,
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        StudyLogCard(
                          logs: widget.studyLogs,
                          onAddLog: () => _openStudyLogSheet(context),
                          onDeleteLog: widget.onDeleteStudyLog,
                        ),
                      ],
                    ],
                  ),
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
