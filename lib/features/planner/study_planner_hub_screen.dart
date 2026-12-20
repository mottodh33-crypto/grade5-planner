import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/daily_planner_page.dart';
import '../../models/exam_info.dart';
import '../../models/exam_session.dart';
import '../../models/study_log_entry.dart';
import '../../models/study_subject.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/segmented_pill_bar.dart';
import '../../widgets/theme_mode_button.dart';
import 'widgets/daily_quote_sheet.dart';
import 'widgets/daily_study_sheet_card.dart';
import 'widgets/daily_task_sheet.dart';
import 'widgets/exam_info_sheet.dart';
import 'widgets/focus_comparison_card.dart';
import 'widgets/monthly_focus_heatmap_card.dart';
import 'widgets/study_log_card.dart';
import 'widgets/study_log_sheet.dart';
import 'widgets/study_stats_card.dart';
import 'widgets/subject_form_sheet.dart';
import 'widgets/time_block_editor_sheet.dart';
import 'widgets/weekly_strip_navigator.dart';
import 'widgets/yearly_rgb_ring_card.dart';

enum _PlannerHubTab {
  daily,
  focus,
  annual,
}

/// 3번 탭('플래너'): 일간 스터디 플래너 · 365일 RGB 통계를 모아보는 전용 허브.
class StudyPlannerHubScreen extends StatefulWidget {
  const StudyPlannerHubScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    this.allSubjects = const <StudySubject>[],
    required this.studyLogs,
    required this.selectedDate,
    this.today,
    required this.isSelectedDateToday,
    required this.dailyPage,
    required this.dailyPages,
    required this.selectedDateFocusSeconds,
    this.selectedDateSelfStudySeconds = 0,
    this.selectedDateExamSeconds = 0,
    required this.dailyFocusSeconds,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
    this.weekStartOnMonday = false,
    this.onToggleWeekStartOnMonday,
    this.journeyStartDate,
    this.onUpdateJourneyStartDate,
    this.themeMode = AppThemeMode.natural,
    this.onToggleThemeMode,
    required this.isLoading,
    required this.onSaveExamInfo,
    required this.onDeleteActiveSession,
    required this.onAddSubject,
    required this.onUpdateSubject,
    required this.onAddStudyLog,
    required this.onDeleteStudyLog,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onSelectDate,
    required this.onJumpToday,
    required this.onSaveDailyQuote,
    required this.onAddDailyTask,
    this.onAddDailyTasks,
    required this.onUpdateDailyTask,
    required this.onToggleDailyTask,
    required this.onDeleteDailyTask,
    required this.onUpdateDailyTimeSlots,
    this.onOpenShareCard,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final List<StudySubject> allSubjects;
  final List<StudyLogEntry> studyLogs;
  final DateTime selectedDate;
  final DateTime? today;
  final bool isSelectedDateToday;
  final DailyPlannerPage dailyPage;
  final Map<String, DailyPlannerPage> dailyPages;
  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final Map<String, int> dailyFocusSeconds;
  final bool includeExamInFocus;
  final ValueChanged<bool>? onToggleIncludeExamInFocus;
  final bool weekStartOnMonday;
  final ValueChanged<bool>? onToggleWeekStartOnMonday;
  final DateTime? journeyStartDate;
  final Future<void> Function(DateTime? startDate)? onUpdateJourneyStartDate;
  final AppThemeMode themeMode;
  final VoidCallback? onToggleThemeMode;
  final bool isLoading;
  final Future<void> Function(ExamInfo info) onSaveExamInfo;
  final Future<void> Function() onDeleteActiveSession;
  final Future<void> Function(StudySubject subject) onAddSubject;
  final Future<void> Function(StudySubject subject) onUpdateSubject;
  final Future<void> Function(StudyLogEntry entry) onAddStudyLog;
  final Future<void> Function(String logId) onDeleteStudyLog;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onJumpToday;
  final Future<void> Function(String quote) onSaveDailyQuote;
  final Future<void> Function(DailyTaskItem task) onAddDailyTask;
  final Future<void> Function(List<DailyTaskItem> tasks)? onAddDailyTasks;
  final Future<void> Function(DailyTaskItem task) onUpdateDailyTask;
  final Future<void> Function(String taskId) onToggleDailyTask;
  final Future<void> Function(String taskId) onDeleteDailyTask;
  final Future<void> Function(Map<int, String> nextSlotSubjects)
      onUpdateDailyTimeSlots;
  final void Function(int hubTabIndex)? onOpenShareCard;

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

  Future<StudySubject?> _addSubjectAndReturn(BuildContext context) async {
    HapticFeedback.lightImpact();
    final created = await showSubjectFormSheet(
      context,
      existingSubjects: widget.activeSession.subjects,
      plannerQuickMode: true,
    );
    if (created == null) return null;
    await widget.onAddSubject(created);
    return created;
  }

  Future<void> _addSubject(BuildContext context) async {
    await _addSubjectAndReturn(context);
  }

  Future<void> _editSubject(BuildContext context, StudySubject target) async {
    final updated = await showSubjectFormSheet(
      context,
      initial: target,
      existingSubjects: widget.activeSession.subjects,
      plannerQuickMode: true,
    );
    if (updated == null) return;
    await widget.onUpdateSubject(updated);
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

  Future<StudySubject> _ensureSubjectByName(String name) async {
    final trimmed = name.trim();
    for (final s in widget.activeSession.subjects) {
      if (s.name.trim() == trimmed) {
        return s;
      }
    }
    final existing = widget.activeSession.subjects;
    final created = StudySubject(
      id: 'subj_tag_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      credits: 4,
      targetGrade: 2,
      colorIndex: AppHighlighterPalette.nextAutoColorIndex(
        existing.map((s) => s.colorIndex),
        lastColorIndex: existing.isEmpty ? null : existing.last.colorIndex,
      ),
    );
    await widget.onAddSubject(created);
    return created;
  }

  Future<void> _addDailyTask(
    BuildContext context, {
    String? initialSubjectId,
  }) async {
    final createdTasks = await showDailyTasksAddSheet(
      context,
      subjects: widget.activeSession.subjects,
      initialSubjectId: initialSubjectId,
    );
    if (createdTasks == null || createdTasks.isEmpty) return;

    var tasksToSave = createdTasks;
    final first = createdTasks.first;
    if (first.subjectId.isEmpty && first.subjectTag.trim().isNotEmpty) {
      final promotedSubject = await _ensureSubjectByName(first.subjectTag);
      tasksToSave = createdTasks
          .map(
            (item) => item.copyWith(
              subjectId: promotedSubject.id,
              subjectTag: promotedSubject.name,
            ),
          )
          .toList(growable: false);
    }

    if (widget.onAddDailyTasks != null) {
      await widget.onAddDailyTasks!(tasksToSave);
      return;
    }
    for (final task in tasksToSave) {
      await widget.onAddDailyTask(task);
    }
  }

  Future<void> _promoteLegacyTag(BuildContext context, String tagLabel) async {
    final trimmed = tagLabel.trim();
    if (trimmed.isEmpty) return;
    final subject = await _ensureSubjectByName(trimmed);
    for (final task in widget.dailyPage.tasks) {
      final taskTag =
          task.subjectTag.trim().isEmpty ? '기타 할 일' : task.subjectTag.trim();
      if (task.subjectId.isEmpty && taskTag == trimmed) {
        await widget.onUpdateDailyTask(
          task.copyWith(subjectId: subject.id, subjectTag: subject.name),
        );
      }
    }
    if (!context.mounted) return;
    final picked = await showQuickColorPickerSheet(
      context,
      subject: subject,
      allSubjects: <StudySubject>[
        ...widget.activeSession.subjects,
        if (!widget.activeSession.subjects.any((s) => s.id == subject.id))
          subject,
      ],
    );
    if (!context.mounted || picked == null) return;
    if (picked == -1) {
      await _editSubject(context, subject);
      return;
    }
    if (picked != subject.colorIndex) {
      await widget.onUpdateSubject(subject.copyWith(colorIndex: picked));
    }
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
    final dateText = formatPlannerFullDate(widget.selectedDate);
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
                          8,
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
                                      height: 32,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 9,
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
                                            fontSize: 11.5,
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
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: <Widget>[
                                          InkWell(
                                            key: const Key('prev_day_button'),
                                            onTap: () {
                                              HapticFeedback.lightImpact();
                                              widget.onPrevDate();
                                            },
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
                                            key: const Key('pick_date_button'),
                                            onTap: () {
                                              HapticFeedback.lightImpact();
                                              _pickDate(context);
                                            },
                                            borderRadius:
                                                BorderRadius.circular(6),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 3,
                                                vertical: 4,
                                              ),
                                              child: Text(
                                                dateText,
                                                key: const Key(
                                                  'planner_full_date_text',
                                                ),
                                                style: AppTextStyles.tabular(
                                                  AppTextStyles.bodySemiBold(
                                                    context,
                                                  ).copyWith(fontSize: 14.5),
                                                ),
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            key: const Key('next_day_button'),
                                            onTap: () {
                                              HapticFeedback.lightImpact();
                                              widget.onNextDate();
                                            },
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
                                      key: const Key('today_jump_button'),
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        widget.onJumpToday();
                                      },
                                      borderRadius:
                                          BorderRadius.circular(AppRadius.pill),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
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
                                if (widget.onOpenShareCard != null) ...<Widget>[
                                  const SizedBox(width: 4),
                                  Tooltip(
                                    message: '공부 인증샷 카드 저장·공유',
                                    child: Material(
                                      color: palette.surfaceElevated,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      clipBehavior: Clip.antiAlias,
                                      child: InkWell(
                                        key: const Key(
                                          'planner_share_card_button',
                                        ),
                                        onTap: () => widget.onOpenShareCard!(
                                          _tab.index,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        child: Container(
                                          width: 30,
                                          height: 30,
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
                                            Icons.ios_share_rounded,
                                            size: 14.5,
                                            color: palette.textBody,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                if (widget.onToggleThemeMode != null) ...<Widget>[
                                  const SizedBox(width: 5),
                                  ThemeModeButton(
                                    buttonKey: const Key(
                                      'planner_toggle_theme_button',
                                    ),
                                    themeMode: widget.themeMode,
                                    onPressed: widget.onToggleThemeMode!,
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            SegmentedPillBar<_PlannerHubTab>(
                              items: const <({
                                Key? key,
                                String label,
                                _PlannerHubTab value,
                              })>[
                                (
                                  key: Key('planner_tab_daily'),
                                  label: 'Daily',
                                  value: _PlannerHubTab.daily,
                                ),
                                (
                                  key: Key('planner_tab_focus'),
                                  label: 'Focus',
                                  value: _PlannerHubTab.focus,
                                ),
                                (
                                  key: Key('planner_tab_stats'),
                                  label: 'Annual',
                                  value: _PlannerHubTab.annual,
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
                              ScrollViewKeyboardDismissBehavior.manual,
                          padding: EdgeInsets.fromLTRB(
                            (_tab == _PlannerHubTab.daily &&
                                    _isCompactPlannerView)
                                ? 10
                                : AppSpacing.screenHorizontal,
                            (_tab == _PlannerHubTab.daily &&
                                    _isCompactPlannerView)
                                ? 0
                                : 2,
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
                                DailyStudySheetCard(
                                  page: widget.dailyPage,
                                  subjects: subjects,
                                  allSubjects: widget.allSubjects.isNotEmpty
                                      ? widget.allSubjects
                                      : subjects,
                                  isCompactView: _isCompactPlannerView,
                                  onToggleCompactView: () {
                                    setState(() {
                                      _isCompactPlannerView =
                                          !_isCompactPlannerView;
                                    });
                                  },
                                  onAddSubject: () => _addSubject(context),
                                  onAddSubjectAndReturn: () =>
                                      _addSubjectAndReturn(context),
                                  onEditSubject: (subject) =>
                                      _editSubject(context, subject),
                                  onQuickUpdateSubject: widget.onUpdateSubject,
                                  onPromoteLegacyTag: (tag) =>
                                      _promoteLegacyTag(context, tag),
                                  onAddTask: (subjectId) => _addDailyTask(
                                    context,
                                    initialSubjectId: subjectId,
                                  ),
                                  onEditTask: (task) =>
                                      _editDailyTask(context, task),
                                  onToggleTask: widget.onToggleDailyTask,
                                  onDeleteTask: widget.onDeleteDailyTask,
                                  onUpdateTimeSlots:
                                      widget.onUpdateDailyTimeSlots,
                                ),
                              ] else if (_tab ==
                                  _PlannerHubTab.focus) ...<Widget>[
                                FocusComparisonCard(
                                  page: widget.dailyPage.filterExamFocusSlots(
                                    includeExam: widget.includeExamInFocus,
                                  ),
                                  selectedDateFocusSeconds:
                                      widget.selectedDateFocusSeconds,
                                  selectedDateSelfStudySeconds:
                                      widget.selectedDateSelfStudySeconds,
                                  selectedDateExamSeconds:
                                      widget.selectedDateExamSeconds,
                                  includeExamInFocus: widget.includeExamInFocus,
                                  onToggleIncludeExamInFocus:
                                      widget.onToggleIncludeExamInFocus,
                                  subjects: subjects,
                                  allSubjects: widget.allSubjects.isNotEmpty
                                      ? widget.allSubjects
                                      : subjects,
                                  onEditQuote: () => _editQuote(context),
                                ),
                                const SizedBox(height: AppSpacing.elementGap),
                                RepaintBoundary(
                                  child: WeeklyStripNavigator(
                                    selectedDate: widget.selectedDate,
                                    today: widget.today ?? DateTime.now(),
                                    dailyPages: widget.dailyPages,
                                    dailyFocusSeconds: widget.dailyFocusSeconds,
                                    studyLogs: widget.studyLogs,
                                    subjects: widget.allSubjects.isNotEmpty
                                        ? widget.allSubjects
                                        : subjects,
                                    startOnMonday: widget.weekStartOnMonday,
                                    onSelectDate: widget.onSelectDate,
                                    onToggleStartOnMonday: (value) => widget
                                        .onToggleWeekStartOnMonday
                                        ?.call(value),
                                  ),
                                ),
                              ] else ...<Widget>[
                                YearlyRgbRingCard(
                                  selectedDate: widget.selectedDate,
                                  dailyPages: widget.dailyPages,
                                  dailyFocusSeconds: widget.dailyFocusSeconds,
                                  studyLogs: widget.studyLogs,
                                  journeyStartDate: widget.journeyStartDate,
                                  onUpdateJourneyStartDate:
                                      widget.onUpdateJourneyStartDate,
                                  onGoToPlanner: () =>
                                      _selectTab(_PlannerHubTab.daily),
                                  onSelectDate: (date) {
                                    widget.onSelectDate(date);
                                    _selectTab(_PlannerHubTab.daily);
                                  },
                                ),
                                const SizedBox(height: AppSpacing.sectionGap),
                                RepaintBoundary(
                                  child: MonthlyFocusHeatmapCard(
                                    selectedDate: widget.selectedDate,
                                    today: widget.today ?? DateTime.now(),
                                    dailyFocusSeconds: widget.dailyFocusSeconds,
                                    dailyPages: widget.dailyPages,
                                    startOnMonday: widget.weekStartOnMonday,
                                    onSelectDate: (date) {
                                      widget.onSelectDate(date);
                                      _selectTab(_PlannerHubTab.daily);
                                    },
                                  ),
                                ),
                                const SizedBox(height: AppSpacing.sectionGap),
                                StudyStatsCard(
                                  subjects: subjects,
                                  dailyFocusSeconds: widget.dailyFocusSeconds,
                                  selectedDate: widget.selectedDate,
                                  selectedDateFocusSeconds:
                                      widget.selectedDateFocusSeconds,
                                  timetableMinutes:
                                      widget.dailyPage.timetableMinutes,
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
