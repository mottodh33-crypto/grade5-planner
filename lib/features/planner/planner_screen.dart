import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/csat_schedule.dart';
import '../../../models/daily_planner_page.dart';
import '../../../models/exam_info.dart';
import '../../../models/exam_session.dart';
import '../../../models/study_log_entry.dart';
import '../../../models/study_subject.dart';
import '../../../models/weekly_timetable.dart';
import '../../../services/dnd_service.dart';
import '../../../services/timetable_image_picker.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/exam_session_bar.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/progress_bar.dart';
import '../csat/csat_mode_screen.dart';
import '../csat/csat_timer_screen.dart';
import '../focus/focus_timer_screen.dart';
import 'widgets/daily_quote_sheet.dart';
import 'widgets/daily_study_sheet_card.dart';
import 'widgets/daily_task_sheet.dart';
import 'widgets/delete_confirm_dialog.dart';
import 'widgets/exam_info_sheet.dart';
import 'widgets/home_exam_timer_card.dart';
import 'widgets/study_log_card.dart';
import 'widgets/study_log_sheet.dart';
import 'widgets/study_stats_card.dart';
import 'widgets/subject_card.dart';
import 'widgets/subject_form_sheet.dart';
import 'widgets/timer_subject_list.dart';
import 'widgets/weekly_timetable_tab.dart';
import 'widgets/yearly_rgb_ring_card.dart';

/// 1번 탭: 열품타(YPT) 감성 대형 순공 타이머 홈 + 4개 서브탭(타이머 · 교재 · 통계 · 플래너).
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    required this.studyLogs,
    required this.selectedDate,
    required this.isSelectedDateToday,
    required this.dailyPage,
    required this.dailyPages,
    required this.selectedDateFocusSeconds,
    required this.dailyFocusSeconds,
    this.clock,
    required this.dndService,
    required this.csatSettings,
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
    required this.onToggleDailyTask,
    required this.onDeleteDailyTask,
    required this.onToggleDailyTimeSlot,
    required this.onUpdateCsatSettings,
    required this.onSaveCsatSession,
    this.weeklyTimetable = const WeeklyTimetableStore(),
    this.onUpdateWeeklyTimetable,
    this.timetableImagePicker,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final List<StudyLogEntry> studyLogs;
  final DateTime selectedDate;
  final bool isSelectedDateToday;
  final DailyPlannerPage dailyPage;
  final Map<String, DailyPlannerPage> dailyPages;
  final int selectedDateFocusSeconds;
  final Map<String, int> dailyFocusSeconds;
  final DateTime Function()? clock;
  final DndService dndService;
  final CsatSettings csatSettings;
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
  final Future<void> Function(StudySubject subject, int elapsedSeconds)
      onSaveFocusSession;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onJumpToday;
  final Future<void> Function(String quote) onSaveDailyQuote;
  final Future<void> Function(DailyTaskItem task) onAddDailyTask;
  final Future<void> Function(String taskId) onToggleDailyTask;
  final Future<void> Function(String taskId) onDeleteDailyTask;
  final Future<void> Function(int slotIndex) onToggleDailyTimeSlot;
  final Future<void> Function(CsatSettings updated) onUpdateCsatSettings;
  final Future<void> Function(CsatPeriod period, int elapsedSeconds)
      onSaveCsatSession;
  final WeeklyTimetableStore weeklyTimetable;
  final Future<void> Function(WeeklyTimetableStore next)?
      onUpdateWeeklyTimetable;
  final TimetableImagePicker? timetableImagePicker;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  int _subTabIndex = 0;

  void _selectSubTab(int index) {
    if (_subTabIndex == index) return;
    HapticFeedback.lightImpact();
    setState(() => _subTabIndex = index);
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
      defaultColorIndex: widget.activeSession.subjects.length,
    );
    if (created == null) return;
    await widget.onAddSubject(created);
  }

  Future<void> _editSubject(BuildContext context, StudySubject target) async {
    final updated = await showSubjectFormSheet(context, initial: target);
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
          autoDndEnabled: widget.csatSettings.autoDndEnabled,
          onSaveFocus: (elapsedSeconds) =>
              widget.onSaveFocusSession(subject, elapsedSeconds),
        ),
      ),
    );
  }

  Future<void> _openCsatMode(
    BuildContext context, {
    bool initialManualMode = false,
  }) async {
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CsatModeScreen(
          initialSettings: widget.csatSettings,
          dndService: widget.dndService,
          clock: widget.clock,
          initialManualMode: initialManualMode,
          onUpdateSettings: widget.onUpdateCsatSettings,
          onSaveCsatSession: widget.onSaveCsatSession,
        ),
      ),
    );
  }

  Future<void> _selectExamPreset(String presetId) async {
    if (widget.csatSettings.selectedPresetId == presetId) return;
    await widget.onUpdateCsatSettings(
      widget.csatSettings.copyWith(selectedPresetId: presetId),
    );
  }

  Future<void> _openExamPresetPicker(BuildContext context) async {
    final picked = await showExamPresetPickerSheet(
      context,
      selectedPresetId: widget.csatSettings.selectedPresetId,
    );
    if (picked == null || !mounted) return;
    await _selectExamPreset(picked.id);
  }

  Future<void> _startCsatSinglePeriod(
    BuildContext context,
    CsatPeriod period,
  ) async {
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    final durationMinutes = widget.csatSettings.durationMinutesFor(period);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CsatTimerScreen(
          period: period,
          durationMinutes: durationMinutes,
          autoDndEnabled: widget.csatSettings.autoDndEnabled,
          dndService: widget.dndService,
          clock: widget.clock,
          onSaveSession: (elapsedSeconds) =>
              widget.onSaveCsatSession(period, elapsedSeconds),
        ),
      ),
    );
  }

  Future<void> _startCsatPeriodSequence(
    BuildContext context,
    List<CsatPeriod> periods, {
    required String examTitle,
  }) async {
    if (periods.isEmpty) return;
    if (periods.length == 1) {
      await _startCsatSinglePeriod(context, periods.first);
      return;
    }
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    final sequence = periods
        .map(
          (p) => (
            period: p,
            durationMinutes: widget.csatSettings.durationMinutesFor(p),
          ),
        )
        .toList(growable: false);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CsatTimerScreen(
          period: sequence.first.period,
          durationMinutes: sequence.first.durationMinutes,
          autoDndEnabled: widget.csatSettings.autoDndEnabled,
          dndService: widget.dndService,
          clock: widget.clock,
          examTitle: examTitle,
          periodSequence: sequence,
          onSaveSession: (elapsedSeconds) => widget.onSaveCsatSession(
            sequence.first.period,
            elapsedSeconds,
          ),
          onSavePeriodInSequence: (period, elapsedSeconds) =>
              widget.onSaveCsatSession(period, elapsedSeconds),
        ),
      ),
    );
  }

  Future<void> _startQuickManualTimer(
    BuildContext context, {
    required String subjectName,
    required int minutes,
    required int warningMinutes,
  }) async {
    final safeMinutes = minutes.clamp(1, 300);
    final quickPeriod = CsatPeriod(
      id: 'home_manual_${DateTime.now().microsecondsSinceEpoch}',
      periodLabel: '수동',
      subjectName: subjectName,
      startHour: 9,
      startMinute: 0,
      endHour: (9 + safeMinutes ~/ 60).clamp(9, 23),
      endMinute: safeMinutes % 60,
      durationMinutes: safeMinutes,
      warningBeforeMinutes: warningMinutes,
      detailNote: warningMinutes > 0
          ? '직접 설정 $safeMinutes분 · $warningMinutes분 전 예비령'
          : '직접 설정 $safeMinutes분',
      isCustom: true,
    );
    await _startCsatSinglePeriod(context, quickPeriod);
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

  Future<void> _editQuote(BuildContext context) async {
    final updatedQuote = await showDailyQuoteSheet(
      context,
      initialQuote: widget.dailyPage.quote,
    );
    if (updatedQuote == null) return;
    await widget.onSaveDailyQuote(updatedQuote);
  }

  Future<void> _addDailyTask(BuildContext context) async {
    final createdTask = await showDailyTaskSheet(
      context,
      subjects: widget.activeSession.subjects,
    );
    if (createdTask == null) return;
    await widget.onAddDailyTask(createdTask);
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
    final hasExamTitle = examInfo.title.trim().isNotEmpty;
    final hasExamDate = examInfo.examDate != null;
    final dateText =
        '${widget.selectedDate.month}. ${widget.selectedDate.day} (${koreanWeekdayShort(widget.selectedDate)})';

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
            : SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screenHorizontal,
                  AppSpacing.elementGap,
                  AppSpacing.screenHorizontal,
                  24,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 540),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _YptTopBar(
                          examInfo: examInfo,
                          dateText: dateText,
                          isDarkMode: widget.isDarkMode,
                          activeExamShortName:
                              widget.csatSettings.activePreset.name,
                          onEditExam: () => _editExamInfo(context),
                          onPrevDate: () {
                            HapticFeedback.lightImpact();
                            widget.onPrevDate();
                          },
                          onPickDate: () {
                            HapticFeedback.lightImpact();
                            _pickDate(context);
                          },
                          onNextDate: () {
                            HapticFeedback.lightImpact();
                            widget.onNextDate();
                          },
                          onToggleTheme: widget.onToggleThemeMode,
                          onOpenCsatMode: () => _openCsatMode(context),
                        ),
                        const SizedBox(height: 14),
                        FlatCard(
                          padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Wrap(
                                alignment: WrapAlignment.center,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 6,
                                runSpacing: 2,
                                children: <Widget>[
                                  Text(
                                    hasExamTitle
                                        ? examInfo.title.trim()
                                        : '시험 일정을 설정해 주세요',
                                    style: AppTextStyles.caption(context)
                                        .copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: hasExamTitle
                                          ? palette.textBody
                                          : palette.textSecondary,
                                    ),
                                  ),
                                  if (hasExamDate)
                                    Text(
                                      '시험일 ${examInfo.formattedDate}',
                                      style: AppTextStyles.tabular(
                                        AppTextStyles.caption(context),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Center(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    formatFocusHms(
                                        widget.selectedDateFocusSeconds),
                                    key: const Key('today_focus_time'),
                                    style: AppTextStyles.displayNumeric(context)
                                        .copyWith(
                                      fontSize: 46,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: -0.5,
                                      color: widget.selectedDateFocusSeconds > 0
                                          ? palette.textPrimary
                                          : palette.textBody,
                                    ),
                                  ),
                                ),
                              ),
                              if (!widget.isSelectedDateToday) ...<Widget>[
                                const SizedBox(height: 6),
                                Center(
                                  child: Material(
                                    color: palette.primaryTint,
                                    borderRadius: BorderRadius.circular(
                                      AppRadius.pill,
                                    ),
                                    child: InkWell(
                                      onTap: () {
                                        HapticFeedback.lightImpact();
                                        widget.onJumpToday();
                                      },
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          '오늘로 돌아가기',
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
                                ),
                              ],
                              const SizedBox(height: 14),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: palette.border.withValues(alpha: 0.55),
                              ),
                              const SizedBox(height: 12),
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
                        const SizedBox(height: 10),
                        Row(
                          children: <Widget>[
                            Text(
                              '내신·회독',
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textMuted,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ExamSessionBar(
                                sessions: widget.sessions,
                                activeSessionId: widget.activeSession.id,
                                onSelectSession: widget.onSelectSession,
                                onCreateSession: widget.onCreateSession,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        _SubTabBar(
                          selectedIndex: _subTabIndex,
                          onSelect: _selectSubTab,
                        ),
                        const SizedBox(height: AppSpacing.sectionGap),
                        if (_subTabIndex == 0) ...<Widget>[
                          HomeExamTimerCard(
                            csatSettings: widget.csatSettings,
                            now: (widget.clock ?? DateTime.now)(),
                            onSelectPreset: _selectExamPreset,
                            onOpenPresetPicker: () =>
                                _openExamPresetPicker(context),
                            onStartFullExam: () {
                              final preset = widget.csatSettings.activePreset;
                              final periods =
                                  widget.csatSettings.periodsForPreset(preset);
                              _startCsatPeriodSequence(
                                context,
                                periods,
                                examTitle: preset.name,
                              );
                            },
                            onStartSinglePeriod: (period) =>
                                _startCsatSinglePeriod(context, period),
                            onStartQuickManual: ({
                              required subjectName,
                              required minutes,
                              required warningMinutes,
                            }) =>
                                _startQuickManualTimer(
                              context,
                              subjectName: subjectName,
                              minutes: minutes,
                              warningMinutes: warningMinutes,
                            ),
                            onStartManualSequence: () =>
                                _startCsatPeriodSequence(
                              context,
                              widget.csatSettings.manualPeriods,
                              examTitle: '수동 시험 시간표',
                            ),
                            onOpenFullSettings: () => _openCsatMode(context),
                            onOpenManualSettings: () => _openCsatMode(
                              context,
                              initialManualMode: true,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sectionGap),
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: Text(
                                  '내 공부 과목 · 자유 순공',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodySemiBold(context)
                                      .copyWith(fontSize: 14.5),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                '스톱워치 · 회독 연동',
                                style: AppTextStyles.caption(context),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.elementGap),
                          TimerSubjectList(
                            subjects: subjects,
                            onAddSubject: () => _addSubject(context),
                            onStartFocus: (subject) =>
                                _openFocusTimer(context, subject),
                            onEditSubject: (subject) =>
                                _editSubject(context, subject),
                            onDeleteSubject: (subject) =>
                                _deleteSubject(context, subject),
                            onOpenTextbookTab: () => _selectSubTab(1),
                          ),
                        ] else if (_subTabIndex == 1)
                          _TextbookSubTab(
                            subjects: subjects,
                            onAddSubject: () => _addSubject(context),
                            onEditSubject: (subject) =>
                                _editSubject(context, subject),
                            onDeleteSubject: (subject) =>
                                _deleteSubject(context, subject),
                            onToggleStudyStep: widget.onToggleStudyStep,
                            onStartFocus: (subject) =>
                                _openFocusTimer(context, subject),
                          )
                        else if (_subTabIndex == 2) ...<Widget>[
                          YearlyRgbRingCard(
                            selectedDate: widget.selectedDate,
                            dailyPages: widget.dailyPages,
                            dailyFocusSeconds: widget.dailyFocusSeconds,
                            studyLogs: widget.studyLogs,
                            onGoToPlanner: () => _selectSubTab(3),
                            onSelectDate: (date) {
                              widget.onSelectDate(date);
                              _selectSubTab(3);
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
                        ] else if (_subTabIndex == 3) ...<Widget>[
                          YearlyRgbMiniBadge(
                            selectedDate: widget.selectedDate,
                            dailyPages: widget.dailyPages,
                            dailyFocusSeconds: widget.dailyFocusSeconds,
                            studyLogs: widget.studyLogs,
                            onTap: () => _selectSubTab(2),
                          ),
                          const SizedBox(height: AppSpacing.elementGap),
                          DailyStudySheetCard(
                            selectedDate: widget.selectedDate,
                            isToday: widget.isSelectedDateToday,
                            page: widget.dailyPage,
                            onPrevDate: widget.onPrevDate,
                            onNextDate: widget.onNextDate,
                            onPickDate: () => _pickDate(context),
                            onJumpToday: widget.onJumpToday,
                            onEditQuote: () => _editQuote(context),
                            onAddTask: () => _addDailyTask(context),
                            onToggleTask: widget.onToggleDailyTask,
                            onDeleteTask: widget.onDeleteDailyTask,
                            onToggleTimeSlot: widget.onToggleDailyTimeSlot,
                          ),
                        ] else
                          WeeklyTimetableTab(
                            store: widget.weeklyTimetable,
                            onChanged: (next) {
                              widget.onUpdateWeeklyTimetable?.call(next);
                            },
                            imagePicker: widget.timetableImagePicker,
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

class _YptTopBar extends StatelessWidget {
  const _YptTopBar({
    required this.examInfo,
    required this.dateText,
    required this.isDarkMode,
    required this.activeExamShortName,
    required this.onEditExam,
    required this.onPrevDate,
    required this.onPickDate,
    required this.onNextDate,
    required this.onToggleTheme,
    required this.onOpenCsatMode,
  });

  final ExamInfo examInfo;
  final String dateText;
  final bool isDarkMode;
  final String activeExamShortName;
  final VoidCallback onEditExam;
  final VoidCallback onPrevDate;
  final VoidCallback onPickDate;
  final VoidCallback onNextDate;
  final VoidCallback? onToggleTheme;
  final VoidCallback onOpenCsatMode;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final hasExamDate = examInfo.examDate != null;

    return Row(
      children: <Widget>[
        Material(
          color: palette.surfaceElevated,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: InkWell(
            key: const Key('edit_exam_button'),
            onTap: () {
              HapticFeedback.lightImpact();
              onEditExam();
            },
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(color: palette.border, width: 1),
              ),
              alignment: Alignment.center,
              child: Text(
                examInfo.dDayLabel(),
                key: const Key('d_day_label'),
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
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
                    key: const Key('header_prev_day_button'),
                    onTap: onPrevDate,
                    borderRadius: BorderRadius.circular(6),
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
                    key: const Key('header_pick_date_button'),
                    onTap: onPickDate,
                    borderRadius: BorderRadius.circular(6),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                      child: Text(
                        dateText,
                        style: AppTextStyles.tabular(
                          AppTextStyles.bodySemiBold(context).copyWith(
                            fontSize: 15,
                          ),
                        ),
                      ),
                    ),
                  ),
                  InkWell(
                    key: const Key('header_next_day_button'),
                    onTap: onNextDate,
                    borderRadius: BorderRadius.circular(6),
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
        const SizedBox(width: 6),
        if (onToggleTheme != null) ...<Widget>[
          Tooltip(
            message: isDarkMode ? '라이트 모드로 전환' : '다크 모드로 전환',
            child: Material(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: InkWell(
                key: const Key('toggle_theme_button'),
                onTap: () {
                  HapticFeedback.lightImpact();
                  onToggleTheme?.call();
                },
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    isDarkMode
                        ? Icons.light_mode_outlined
                        : Icons.dark_mode_outlined,
                    size: 17,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
        ],
        Material(
          color: palette.primaryTint,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: InkWell(
            key: const Key('open_csat_mode_button'),
            onTap: onOpenCsatMode,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            child: Container(
              height: 34,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                border: Border.all(
                  color: palette.primary.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.schedule_outlined,
                      size: 14,
                      color: palette.primary,
                    ),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '$activeExamShortName 대비',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context).copyWith(
                          color: palette.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SubTabBar extends StatelessWidget {
  const _SubTabBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;

  static const List<({Key key, String label})> _tabs =
      <({Key key, String label})>[
    (key: Key('subtab_timer'), label: '타이머'),
    (key: Key('subtab_textbook'), label: '교재'),
    (key: Key('subtab_stats'), label: '통계'),
    (key: Key('subtab_planner'), label: '플래너'),
    (key: Key('subtab_timetable'), label: '시간표'),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: palette.border.withValues(alpha: 0.55),
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: List<Widget>.generate(_tabs.length, (index) {
          final tab = _tabs[index];
          final selected = selectedIndex == index;
          return Expanded(
            child: InkWell(
              key: tab.key,
              onTap: () => onSelect(index),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 11),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color:
                          selected ? palette.primary : Colors.transparent,
                      width: 2.5,
                    ),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  tab.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.body(context).copyWith(
                    fontSize: 13.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color:
                        selected ? palette.textPrimary : palette.textSecondary,
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _TextbookSubTab extends StatelessWidget {
  const _TextbookSubTab({
    required this.subjects,
    required this.onAddSubject,
    required this.onEditSubject,
    required this.onDeleteSubject,
    required this.onToggleStudyStep,
    required this.onStartFocus,
  });

  final List<StudySubject> subjects;
  final VoidCallback onAddSubject;
  final ValueChanged<StudySubject> onEditSubject;
  final ValueChanged<StudySubject> onDeleteSubject;
  final Future<void> Function(
    StudySubject original,
    String stepLabel,
    StudySubject updated,
    bool isNowDone,
  ) onToggleStudyStep;
  final ValueChanged<StudySubject> onStartFocus;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '과목별 교재 · 회독 (${subjects.length})',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabular(AppTextStyles.title(context)),
              ),
            ),
            const SizedBox(width: AppSpacing.elementGap),
            FilledButton(
              key: const Key('textbook_add_subject_button'),
              onPressed: onAddSubject,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 44),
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
                    borderRadius: BorderRadius.circular(AppRadius.control),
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
                    key: const Key('textbook_empty_add_subject_button'),
                    onPressed: onAddSubject,
                    child: const Text('+ 첫 과목 추가하기'),
                  ),
                ),
              ],
            ),
          )
        else
          for (var i = 0; i < subjects.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.elementGap),
            SubjectCard(
              subject: subjects[i],
              onEdit: () => onEditSubject(subjects[i]),
              onDelete: () => onDeleteSubject(subjects[i]),
              onToggleRound1: () {
                final nextDone = !subjects[i].round1Done;
                onToggleStudyStep(
                  subjects[i],
                  '1회독',
                  subjects[i].copyWith(round1Done: nextDone),
                  nextDone,
                );
              },
              onToggleRound2: () {
                final nextDone = !subjects[i].round2Done;
                onToggleStudyStep(
                  subjects[i],
                  '2회독',
                  subjects[i].copyWith(round2Done: nextDone),
                  nextDone,
                );
              },
              onToggleRound3: () {
                final nextDone = !subjects[i].round3Done;
                onToggleStudyStep(
                  subjects[i],
                  '3회독',
                  subjects[i].copyWith(round3Done: nextDone),
                  nextDone,
                );
              },
              onToggleWrongNote: () {
                final nextDone = !subjects[i].wrongNoteDone;
                onToggleStudyStep(
                  subjects[i],
                  '오답정리',
                  subjects[i].copyWith(wrongNoteDone: nextDone),
                  nextDone,
                );
              },
              onStartFocus: () => onStartFocus(subjects[i]),
            ),
          ],
      ],
    );
  }
}
