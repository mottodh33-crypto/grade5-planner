import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/planner_storage.dart';
import '../features/calculator/calculator_screen.dart';
import '../features/csat/csat_mode_screen.dart';
import '../features/focus/focus_timer_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/planner/planner_screen.dart';
import '../features/planner/study_planner_hub_screen.dart';
import '../features/planner/widgets/create_session_sheet.dart';
import '../features/planner/widgets/weekly_timetable_tab.dart';
import '../features/settings/study_settings_backup_sheet.dart';
import '../features/share/pure_study_screenshot_sheet.dart';
import '../features/share/study_share_card_sheet.dart';
import '../models/csat_schedule.dart';
import '../models/daily_planner_page.dart';
import '../models/exam_info.dart';
import '../models/exam_session.dart';
import '../models/study_log_entry.dart';
import '../models/study_subject.dart';
import '../models/university_gpa.dart';
import '../models/user_study_profile.dart';
import '../models/weekly_timetable.dart';
import '../services/dnd_service.dart';
import '../services/focus_lock_service.dart';
import '../services/screen_wake_service.dart';
import '../services/screenshot_listener_service.dart';
import '../services/study_card_sharer.dart';
import '../services/timetable_image_picker.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../utils/focus_time_formatter.dart';
import 'ad_banner_slot.dart';
import 'animated_bottom_nav_bar.dart';

/// 하단 2개 탭과 50px 배너 광고 슬롯을 포함하고
/// 다중 시험 세션, 순공시간, 날짜별 공부 기록 상태를 공유하는 앱 셸.
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.storage,
    this.enableMobileAds = true,
    this.enableOnboarding = false,
    this.clock,
    this.dndService,
    this.wakeService,
    this.focusLockService,
    this.screenshotListener,
    this.studyCardPngSharer,
    this.timetableImagePicker,
    this.themeMode = AppThemeMode.natural,
    this.onToggleThemeMode,
    this.onSelectThemeMode,
    this.onSyncThemeMode,
  });

  final PlannerStorage storage;
  final bool enableMobileAds;
  final bool enableOnboarding;
  final DateTime Function()? clock;
  final DndService? dndService;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final ScreenshotListenerService? screenshotListener;
  final StudyCardPngSharer? studyCardPngSharer;
  final TimetableImagePicker? timetableImagePicker;
  final AppThemeMode themeMode;
  final VoidCallback? onToggleThemeMode;
  final ValueChanged<AppThemeMode>? onSelectThemeMode;
  final ValueChanged<AppThemeMode>? onSyncThemeMode;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  static int _idSequence = 0;

  final ValueNotifier<int> _stateVersion = ValueNotifier<int>(0);
  int _currentIndex = 0;
  final Set<int> _visitedTabs = <int>{0};
  List<ExamSession> _sessions = <ExamSession>[
    ExamSession(
      id: PlannerStorage.defaultSessionId,
      examInfo: ExamInfo(),
    ),
  ];
  String _activeSessionId = PlannerStorage.defaultSessionId;
  List<StudyLogEntry> _studyLogs = const <StudyLogEntry>[];
  Map<String, int> _dailyFocusSeconds = const <String, int>{};
  Map<String, int> _dailyExamSeconds = const <String, int>{};
  Map<String, DailyPlannerPage> _dailyPages = const <String, DailyPlannerPage>{};
  CsatSettings _csatSettings = const CsatSettings();
  UniversityGpaData _universityGpa = const UniversityGpaData();
  WeeklyTimetableStore _weeklyTimetable = const WeeklyTimetableStore();
  int _dailyGoalMinutes = PlannerStorage.defaultDailyGoalMinutes;
  bool _weekStartOnMonday = false;
  DateTime? _journeyStartDate;
  UserStudyProfile _userProfile = const UserStudyProfile();
  bool _showOnboardingOverlay = false;
  late DateTime _selectedDate;
  bool _isLoading = true;
  ScreenshotListenerService? _ownedScreenshotListener;
  StreamSubscription<void>? _screenshotSub;
  bool _isQuickShareSheetOpen = false;
  DateTime? _lastScreenshotHandledAt;

  DndService get _dndService => widget.dndService ?? const PlatformDndService();

  ScreenWakeService get _wakeService =>
      widget.wakeService ?? const PlatformScreenWakeService();

  FocusLockService get _focusLockService =>
      widget.focusLockService ?? const PlatformFocusLockService();

  bool get _hasExistingStudyData =>
      _sessions.any((s) => s.subjects.isNotEmpty) ||
      _dailyFocusSeconds.values.any((sec) => sec > 0) ||
      _dailyExamSeconds.values.any((sec) => sec > 0) ||
      _dailyPages.values.any((p) => !p.isEmpty) ||
      _studyLogs.isNotEmpty;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  String get _selectedDateKey => focusDateKey(_selectedDate);

  bool get _isSelectedDateToday => _selectedDateKey == focusDateKey(_now());

  int get _selectedDateSelfStudySeconds =>
      _dailyFocusSeconds[_selectedDateKey] ?? 0;

  int get _selectedDateExamSeconds => _dailyExamSeconds[_selectedDateKey] ?? 0;

  Map<String, int> get _effectiveDailyFocusSeconds {
    if (!_userProfile.includeExamInFocus || _dailyExamSeconds.isEmpty) {
      return _dailyFocusSeconds;
    }
    final merged = Map<String, int>.from(_dailyFocusSeconds);
    _dailyExamSeconds.forEach((dateKey, examSec) {
      if (examSec > 0) {
        merged[dateKey] = (merged[dateKey] ?? 0) + examSec;
      }
    });
    return Map<String, int>.unmodifiable(merged);
  }

  int get _selectedDateFocusSeconds =>
      _effectiveDailyFocusSeconds[_selectedDateKey] ?? 0;

  DailyPlannerPage get _selectedDailyPage =>
      _dailyPages[_selectedDateKey] ??
      DailyPlannerPage(dateKey: _selectedDateKey);

  DailyPlannerPage get _effectiveSelectedDailyPage =>
      _selectedDailyPage.filterExamFocusSlots(
        includeExam: _userProfile.includeExamInFocus,
      );

  ExamSession get _activeSession {
    for (final session in _sessions) {
      if (session.id == _activeSessionId) {
        return session;
      }
    }
    return _sessions.first;
  }

  List<StudySubject> get _allSubjectsAcrossSessions {
    final result = <StudySubject>[];
    final seenIds = <String>{};
    for (final subject in _activeSession.subjects) {
      if (subject.id.isNotEmpty && seenIds.add(subject.id)) {
        result.add(subject);
      }
    }
    for (final session in _sessions) {
      for (final subject in session.subjects) {
        if (subject.id.isNotEmpty && seenIds.add(subject.id)) {
          result.add(subject);
        }
      }
    }
    return List<StudySubject>.unmodifiable(result);
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = normalizePlannerDate(_now());
    _bindScreenshotListener();
    _loadData();
  }

  void _bindScreenshotListener() {
    final listener = widget.screenshotListener ??
        (_ownedScreenshotListener = PlatformScreenshotListenerService());
    _screenshotSub = listener.onScreenshot.listen((_) {
      _handleScreenshotDetected();
    });
  }

  void _handleScreenshotDetected() {
    if (!mounted ||
        _isLoading ||
        _showOnboardingOverlay ||
        _isQuickShareSheetOpen) {
      return;
    }
    final now = _now();
    if (_lastScreenshotHandledAt != null &&
        now.difference(_lastScreenshotHandledAt!).abs() <
            const Duration(milliseconds: 1500)) {
      return;
    }
    if (_currentIndex != 0 && _currentIndex != 2) {
      return;
    }
    _lastScreenshotHandledAt = now;
    _openPureStudyScreenshotSheet(triggeredByScreenshot: true);
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.screenshotListener != oldWidget.screenshotListener) {
      _screenshotSub?.cancel();
      _ownedScreenshotListener?.dispose();
      _ownedScreenshotListener = null;
      _bindScreenshotListener();
    }
    if (widget.themeMode != oldWidget.themeMode) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _stateVersion.value++;
        }
      });
    }
  }

  @override
  void dispose() {
    _screenshotSub?.cancel();
    _ownedScreenshotListener?.dispose();
    _stateVersion.dispose();
    super.dispose();
  }

  void _commitState(VoidCallback fn) {
    setState(fn);
    _stateVersion.value++;
  }

  Future<void> _loadData() async {
    final loadedSessions = await widget.storage.loadSessions();
    final loadedActiveId =
        await widget.storage.loadActiveSessionId(loadedSessions);
    final loadedLogs = await widget.storage.loadStudyLogs();
    final loadedDailyFocus = await widget.storage.loadDailyFocusSeconds();
    final loadedDailyExam = await widget.storage.loadDailyExamSeconds();
    final loadedDailyPages = await widget.storage.loadDailyPlannerPages();
    final loadedCsatSettings = await widget.storage.loadCsatSettings();
    final loadedUniversityGpa = await widget.storage.loadUniversityGpa();
    final loadedWeeklyTimetable = await widget.storage.loadWeeklyTimetable();
    final loadedDailyGoalMinutes = await widget.storage.loadDailyGoalMinutes();
    final loadedWeekStartOnMonday = await widget.storage.loadWeekStartOnMonday();
    final loadedJourneyStartDate = await widget.storage.loadJourneyStartDate();
    final loadedUserProfile = await widget.storage.loadUserStudyProfile();
    if (!mounted) return;
    _commitState(() {
      _sessions = loadedSessions;
      _activeSessionId = loadedActiveId;
      _studyLogs = loadedLogs;
      _dailyFocusSeconds = loadedDailyFocus;
      _dailyExamSeconds = loadedDailyExam;
      _dailyPages = loadedDailyPages;
      _csatSettings = loadedCsatSettings;
      _universityGpa = loadedUniversityGpa;
      _weeklyTimetable = loadedWeeklyTimetable;
      _dailyGoalMinutes = loadedDailyGoalMinutes;
      _weekStartOnMonday = loadedWeekStartOnMonday;
      _journeyStartDate = loadedJourneyStartDate;
      _userProfile = loadedUserProfile;
      _isLoading = false;
    });
  }

  String _nextId(String prefix) {
    _idSequence++;
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idSequence';
  }

  Future<void> _selectSession(String sessionId) async {
    if (_activeSessionId == sessionId) return;
    _commitState(() => _activeSessionId = sessionId);
    await widget.storage.saveActiveSessionId(sessionId);
  }

  Future<void> _openCreateSession({int? initialSchoolYear}) async {
    final current = _activeSession;
    final result = await showCreateSessionSheet(
      context,
      hasExistingSubjects: current.subjects.isNotEmpty,
      initialSchoolYear: initialSchoolYear ?? current.schoolYear,
    );
    if (result == null || !mounted) return;

    final copiedSubjects = result.copySubjects
        ? current.subjects
            .map(
              (item) => StudySubject(
                id: _nextId('subj'),
                name: item.name,
                credits: item.credits,
                targetGrade: item.targetGrade,
                scopeMemo: item.scopeMemo,
                colorIndex: item.colorIndex,
              ),
            )
            .toList(growable: false)
        : const <StudySubject>[];

    final newSession = ExamSession(
      id: _nextId('session'),
      examInfo: result.examInfo,
      schoolYear: result.schoolYear,
      subjects: copiedSubjects,
    );

    final updatedSessions = <ExamSession>[..._sessions, newSession];
    _commitState(() {
      _sessions = updatedSessions;
      _activeSessionId = newSession.id;
    });
    await widget.storage.saveSessions(updatedSessions);
    await widget.storage.saveActiveSessionId(newSession.id);
  }

  Future<void> _deleteActiveSession() async {
    if (_sessions.length <= 1) return;
    final updatedSessions = _sessions
        .where((item) => item.id != _activeSession.id)
        .toList(growable: false);
    final nextActiveId = updatedSessions.first.id;
    _commitState(() {
      _sessions = updatedSessions;
      _activeSessionId = nextActiveId;
    });
    await widget.storage.saveSessions(updatedSessions);
    await widget.storage.saveActiveSessionId(nextActiveId);
  }

  Future<void> _saveActiveSession(ExamSession updatedSession) async {
    final updatedSessions = _sessions
        .map((item) => item.id == updatedSession.id ? updatedSession : item)
        .toList(growable: false);
    _commitState(() => _sessions = updatedSessions);
    await widget.storage.saveSessions(updatedSessions);
  }

  Future<void> _saveExamInfo(ExamInfo info) async {
    await _saveActiveSession(_activeSession.copyWith(examInfo: info));
  }

  Future<void> _updateActiveSessionSchoolYear(int schoolYear) async {
    final normalized = schoolYear.clamp(1, 3);
    if (_activeSession.schoolYear == normalized) return;
    await _saveActiveSession(_activeSession.copyWith(schoolYear: normalized));
  }

  Future<void> _updateUniversityGpa(UniversityGpaData next) async {
    _commitState(() => _universityGpa = next);
    await widget.storage.saveUniversityGpa(next);
  }

  Future<void> _updateWeeklyTimetable(WeeklyTimetableStore next) async {
    _commitState(() => _weeklyTimetable = next);
    await widget.storage.saveWeeklyTimetable(next);
  }

  Future<void> _updateDailyGoalMinutes(int minutes) async {
    final normalized = minutes.clamp(30, 960);
    _commitState(() => _dailyGoalMinutes = normalized);
    await widget.storage.saveDailyGoalMinutes(normalized);
  }

  Future<void> _addSubject(StudySubject created) async {
    final current = _activeSession;
    final updatedSubjects = <StudySubject>[...current.subjects, created];
    await _saveActiveSession(current.copyWith(subjects: updatedSubjects));
  }

  Future<void> _updateSubject(StudySubject updated) async {
    final current = _activeSession;
    final updatedSubjects = current.subjects
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
    await _saveActiveSession(current.copyWith(subjects: updatedSubjects));
  }

  Future<void> _recordFocusSession(
    StudySubject subject,
    int elapsedSeconds, {
    List<FocusTimeSegment> segments = const <FocusTimeSegment>[],
  }) async {
    if (elapsedSeconds <= 0) return;

    final now = _now();
    final todayKey = focusDateKey(now);
    final updatedDaily = Map<String, int>.from(_dailyFocusSeconds);
    updatedDaily[todayKey] = (updatedDaily[todayKey] ?? 0) + elapsedSeconds;

    final current = _activeSession;
    final updatedSubjects = current.subjects
        .map(
          (item) => item.id == subject.id
              ? item.copyWith(focusSeconds: item.focusSeconds + elapsedSeconds)
              : item,
        )
        .toList(growable: false);
    final updatedSession = current.copyWith(subjects: updatedSubjects);
    final updatedSessions = _sessions
        .map((item) => item.id == updatedSession.id ? updatedSession : item)
        .toList(growable: false);

    final focusLog = StudyLogEntry(
      id: _nextId('log'),
      sessionId: current.id,
      sessionTitle: current.displayTitle,
      subjectId: subject.id,
      subjectName: subject.name,
      actionLabel: '순공 완료',
      memo: '${formatFocusKoreanDuration(elapsedSeconds)} 집중',
      studyMinutes: elapsedSeconds >= 60 ? (elapsedSeconds / 60).round() : null,
      recordedAt: now,
    );
    final updatedLogs = <StudyLogEntry>[focusLog, ..._studyLogs];

    final intervals = segments.isNotEmpty
        ? segments
            .map((seg) => (start: seg.start, end: seg.end))
            .toList(growable: false)
        : <({DateTime start, DateTime end})>[
            (
              start: now.subtract(Duration(seconds: elapsedSeconds)),
              end: now,
            ),
          ];
    final slotsByDate =
        DailyPlannerPage.computeSlotsByDateForIntervals(intervals);
    final paintSubjectId = subject.id == '_free_focus'
        ? DailyPlannerPage.defaultSubjectId
        : subject.id;
    final updatedDailyPages = Map<String, DailyPlannerPage>.from(_dailyPages);
    slotsByDate.forEach((dateKey, slotSet) {
      if (slotSet.isEmpty) return;
      final existingPage =
          updatedDailyPages[dateKey] ?? DailyPlannerPage(dateKey: dateKey);
      updatedDailyPages[dateKey] =
          existingPage.addFocusSlots(slotSet, paintSubjectId);
    });

    _commitState(() {
      _dailyFocusSeconds = updatedDaily;
      _sessions = updatedSessions;
      _studyLogs = updatedLogs;
      _dailyPages = updatedDailyPages;
    });

    await widget.storage.saveDailyFocusSeconds(updatedDaily);
    await widget.storage.saveSessions(updatedSessions);
    await widget.storage.saveStudyLogs(updatedLogs);
    await widget.storage.saveDailyPlannerPages(updatedDailyPages);
  }

  Future<void> _deleteSubject(String subjectId) async {
    final current = _activeSession;
    final updatedSubjects = current.subjects
        .where((item) => item.id != subjectId)
        .toList(growable: false);
    await _saveActiveSession(current.copyWith(subjects: updatedSubjects));
  }

  Future<void> _addStudyLog(StudyLogEntry entry) async {
    final updatedLogs = <StudyLogEntry>[entry, ..._studyLogs];
    setState(() => _studyLogs = updatedLogs);
    await widget.storage.saveStudyLogs(updatedLogs);
  }

  Future<void> _deleteStudyLog(String logId) async {
    final removedIndex = _studyLogs.indexWhere((item) => item.id == logId);
    if (removedIndex < 0) return;
    final removedEntry = _studyLogs[removedIndex];
    final updatedLogs =
        _studyLogs.where((item) => item.id != logId).toList(growable: false);
    setState(() => _studyLogs = updatedLogs);
    await widget.storage.saveStudyLogs(updatedLogs);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('공부 기록을 삭제했어요'),
        action: SnackBarAction(
          label: '실행 취소',
          onPressed: () async {
            if (!mounted) return;
            final restored = List<StudyLogEntry>.from(_studyLogs);
            if (!restored.any((item) => item.id == removedEntry.id)) {
              final insertAt = removedIndex.clamp(0, restored.length);
              restored.insert(insertAt, removedEntry);
            }
            setState(() => _studyLogs = restored);
            await widget.storage.saveStudyLogs(restored);
          },
        ),
      ),
    );
  }

  void _shiftSelectedDate(int deltaDays) {
    setState(() {
      _selectedDate = normalizePlannerDate(
        _selectedDate.add(Duration(days: deltaDays)),
      );
    });
  }

  void _selectDate(DateTime date) {
    setState(() {
      _selectedDate = normalizePlannerDate(date);
    });
  }

  void _jumpToToday() {
    _selectDate(_now());
  }

  Future<void> _saveDailyPage(DailyPlannerPage page) async {
    final nextPages = Map<String, DailyPlannerPage>.from(_dailyPages);
    if (page.isEmpty) {
      nextPages.remove(page.dateKey);
    } else {
      nextPages[page.dateKey] = page;
    }
    setState(() => _dailyPages = nextPages);
    await widget.storage.saveDailyPlannerPages(nextPages);
  }

  Future<void> _saveDailyQuote(String quote) async {
    await _saveDailyPage(_selectedDailyPage.copyWith(quote: quote));
  }

  Future<void> _addDailyTask(DailyTaskItem task) async {
    final currentPage = _selectedDailyPage;
    final nextTasks = <DailyTaskItem>[...currentPage.tasks, task];
    await _saveDailyPage(currentPage.copyWith(tasks: nextTasks));
  }

  Future<void> _addDailyTasks(List<DailyTaskItem> tasks) async {
    if (tasks.isEmpty) return;
    final currentPage = _selectedDailyPage;
    final nextTasks = <DailyTaskItem>[...currentPage.tasks, ...tasks];
    await _saveDailyPage(currentPage.copyWith(tasks: nextTasks));
  }

  Future<void> _toggleDailyTask(String taskId) async {
    final currentPage = _selectedDailyPage;
    final nextTasks = currentPage.tasks
        .map(
          (item) =>
              item.id == taskId ? item.copyWith(isDone: !item.isDone) : item,
        )
        .toList(growable: false);
    await _saveDailyPage(currentPage.copyWith(tasks: nextTasks));
  }

  Future<void> _updateDailyTask(DailyTaskItem updated) async {
    final currentPage = _selectedDailyPage;
    final nextTasks = currentPage.tasks
        .map((item) => item.id == updated.id ? updated : item)
        .toList(growable: false);
    await _saveDailyPage(currentPage.copyWith(tasks: nextTasks));
  }

  Future<void> _deleteDailyTask(String taskId) async {
    final currentPage = _selectedDailyPage;
    final removedIndex =
        currentPage.tasks.indexWhere((item) => item.id == taskId);
    if (removedIndex < 0) return;
    final removedTask = currentPage.tasks[removedIndex];
    final nextTasks = currentPage.tasks
        .where((item) => item.id != taskId)
        .toList(growable: false);
    await _saveDailyPage(currentPage.copyWith(tasks: nextTasks));
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(
      SnackBar(
        content: const Text('할 일을 삭제했어요'),
        action: SnackBarAction(
          label: '실행 취소',
          onPressed: () async {
            if (!mounted) return;
            final targetPage =
                _dailyPages[currentPage.dateKey] ?? currentPage;
            final restored = List<DailyTaskItem>.from(targetPage.tasks);
            if (!restored.any((item) => item.id == removedTask.id)) {
              final insertAt = removedIndex.clamp(0, restored.length);
              restored.insert(insertAt, removedTask);
            }
            await _saveDailyPage(targetPage.copyWith(tasks: restored));
          },
        ),
      ),
    );
  }

  Future<void> _updateDailyTimeSlots(Map<int, String> nextSlotSubjects) async {
    await _saveDailyPage(_selectedDailyPage.withSlotSubjects(nextSlotSubjects));
  }

  Future<void> _updateCsatSettings(CsatSettings updated) async {
    setState(() => _csatSettings = updated);
    await widget.storage.saveCsatSettings(updated);
  }

  Future<void> _setAutoDndEnabled(bool enabled) async {
    if (_csatSettings.autoDndEnabled == enabled) return;
    await _updateCsatSettings(_csatSettings.copyWith(autoDndEnabled: enabled));
  }

  Future<void> _updateWeekStartOnMonday(bool startOnMonday) async {
    if (_weekStartOnMonday == startOnMonday) return;
    _commitState(() => _weekStartOnMonday = startOnMonday);
    await widget.storage.saveWeekStartOnMonday(startOnMonday);
  }

  Future<void> _updateJourneyStartDate(DateTime? startDate) async {
    final normalized = startDate == null
        ? null
        : DateTime(startDate.year, startDate.month, startDate.day);
    _commitState(() => _journeyStartDate = normalized);
    await widget.storage.saveJourneyStartDate(normalized);
  }

  Future<void> _completeOnboarding(OnboardingResult result) async {
    final updatedProfile = _userProfile.copyWith(
      track: result.track,
      goalExamPresetId: result.goalExamPresetId,
      onboardingCompleted: true,
    );
    final updatedCsat =
        _csatSettings.copyWith(selectedPresetId: result.goalExamPresetId);
    final updatedTimetable =
        _weeklyTimetable.selectScope(level: result.track.defaultTimetableLevel);
    final updatedGoalMinutes = result.dailyGoalMinutes.clamp(30, 960);

    var updatedSession = _activeSession;
    if (updatedSession.examInfo.title.trim().isEmpty) {
      updatedSession = updatedSession.copyWith(
        examInfo: updatedSession.examInfo.copyWith(
          title: examPresetById(result.goalExamPresetId).name,
        ),
      );
    }
    if (result.createStarterSubjects && updatedSession.subjects.isEmpty) {
      final starters = result.track.starterSubjectNames;
      final createdSubjects = <StudySubject>[
        for (var i = 0; i < starters.length; i++)
          StudySubject(
            id: _nextId('subj_init'),
            name: starters[i],
            credits: 4,
            targetGrade: 2,
            colorIndex: i % AppHighlighterPalette.presets.length,
          ),
      ];
      updatedSession = updatedSession.copyWith(subjects: createdSubjects);
    }
    final updatedSessions = _sessions
        .map((item) => item.id == updatedSession.id ? updatedSession : item)
        .toList(growable: false);

    _commitState(() {
      _userProfile = updatedProfile;
      _csatSettings = updatedCsat;
      _weeklyTimetable = updatedTimetable;
      _dailyGoalMinutes = updatedGoalMinutes;
      _sessions = updatedSessions;
      _showOnboardingOverlay = false;
    });

    await widget.storage.saveUserStudyProfile(updatedProfile);
    await widget.storage.saveCsatSettings(updatedCsat);
    await widget.storage.saveWeeklyTimetable(updatedTimetable);
    await widget.storage.saveDailyGoalMinutes(updatedGoalMinutes);
    await widget.storage.saveSessions(updatedSessions);
  }

  Future<void> _skipOnboarding() async {
    final updatedProfile = _userProfile.copyWith(onboardingCompleted: true);
    _commitState(() {
      _userProfile = updatedProfile;
      _showOnboardingOverlay = false;
    });
    await widget.storage.saveUserStudyProfile(updatedProfile);
  }

  Future<void> _updateStrictExitPause(bool strict) async {
    final updatedProfile = _userProfile.copyWith(strictExitPause: strict);
    _commitState(() => _userProfile = updatedProfile);
    await widget.storage.saveUserStudyProfile(updatedProfile);
  }

  Future<void> _updateKeepScreenOn(bool keepOn) async {
    final updatedProfile = _userProfile.copyWith(keepScreenOn: keepOn);
    _commitState(() => _userProfile = updatedProfile);
    await widget.storage.saveUserStudyProfile(updatedProfile);
  }

  Future<void> _updateIncludeExamInFocus(bool include) async {
    if (_userProfile.includeExamInFocus == include) return;
    final updatedProfile = _userProfile.copyWith(includeExamInFocus: include);
    _commitState(() => _userProfile = updatedProfile);
    await widget.storage.saveUserStudyProfile(updatedProfile);
  }

  Future<String> _exportBackupJson() async {
    final updatedProfile = _userProfile.copyWith(lastBackupAt: _now());
    _commitState(() => _userProfile = updatedProfile);
    await widget.storage.saveUserStudyProfile(updatedProfile);
    return widget.storage.exportFullBackupJson(now: _now());
  }

  Future<BackupRestoreResult> _importBackupJson(String rawJson) async {
    final result = await widget.storage.importFullBackupJson(rawJson);
    await _loadData();
    final restoredTheme = await widget.storage.loadAppThemeMode();
    widget.onSyncThemeMode?.call(restoredTheme);
    return result;
  }

  void _openShareCardSheet({
    StudyShareTemplate initialTemplate = StudyShareTemplate.focusCompare,
  }) {
    HapticFeedback.lightImpact();
    showStudyShareCardSheet(
      context,
      selectedDate: _selectedDate,
      examInfo: _activeSession.examInfo,
      profile: _userProfile,
      page: _effectiveSelectedDailyPage,
      dailyPages: _dailyPages,
      selectedDateFocusSeconds: _selectedDateFocusSeconds,
      dailyFocusSeconds: _effectiveDailyFocusSeconds,
      studyLogs: _studyLogs,
      subjects: _allSubjectsAcrossSessions,
      journeyStartDate: _journeyStartDate,
      initialTemplate: initialTemplate,
      pngSharer: widget.studyCardPngSharer,
      onOpenFullCapture: () =>
          _openPureStudyScreenshotSheet(triggeredByScreenshot: false),
    );
  }

  Future<void> _openPureStudyScreenshotSheet({
    bool triggeredByScreenshot = false,
  }) async {
    if (!mounted || _isQuickShareSheetOpen) return;
    _isQuickShareSheetOpen = true;
    try {
      await showPureStudyScreenshotShareSheet(
        context,
        selectedDate: _selectedDate,
        today: _now(),
        isSelectedDateToday: _isSelectedDateToday,
        examInfo: _activeSession.examInfo,
        profile: _userProfile,
        page: _effectiveSelectedDailyPage,
        selectedDateFocusSeconds: _selectedDateFocusSeconds,
        selectedDateSelfStudySeconds: _selectedDateSelfStudySeconds,
        selectedDateExamSeconds: _selectedDateExamSeconds,
        dailyGoalMinutes: _dailyGoalMinutes,
        dailyFocusSeconds: _effectiveDailyFocusSeconds,
        includeExamInFocus: _userProfile.includeExamInFocus,
        subjects: _activeSession.subjects,
        triggeredByScreenshot: triggeredByScreenshot,
        pngSharer: widget.studyCardPngSharer,
        onOpenFullCardStudio: () => _openShareCardSheet(
          initialTemplate: StudyShareTemplate.focusCompare,
        ),
      );
    } finally {
      _isQuickShareSheetOpen = false;
    }
  }

  void _openSettingsBackupSheet() {
    HapticFeedback.lightImpact();
    var totalSubjects = 0;
    for (final s in _sessions) {
      totalSubjects += s.subjects.length;
    }
    var plannerDays = 0;
    _dailyPages.forEach((_, page) {
      if (!page.isEmpty) plannerDays++;
    });
    var focusDays = 0;
    var totalFocusSeconds = 0;
    _effectiveDailyFocusSeconds.forEach((_, sec) {
      if (sec > 0) {
        focusDays++;
        totalFocusSeconds += sec;
      }
    });
    showStudySettingsBackupSheet(
      context,
      profile: _userProfile,
      subjectCount: totalSubjects,
      plannerDayCount: plannerDays,
      focusDayCount: focusDays,
      totalFocusSeconds: totalFocusSeconds,
      themeMode: widget.themeMode,
      onSelectThemeMode: widget.onSelectThemeMode,
      onReopenOnboarding: () => setState(() => _showOnboardingOverlay = true),
      onToggleStrictExitPause: _updateStrictExitPause,
      onToggleKeepScreenOn: _updateKeepScreenOn,
      onExportBackupJson: _exportBackupJson,
      onImportBackupJson: _importBackupJson,
    );
  }

  Future<void> _recordCsatSession(
    CsatPeriod period,
    int elapsedSeconds,
  ) async {
    if (elapsedSeconds <= 0) return;

    final now = _now();
    final todayKey = focusDateKey(now);
    final updatedExamDaily = Map<String, int>.from(_dailyExamSeconds);
    updatedExamDaily[todayKey] =
        (updatedExamDaily[todayKey] ?? 0) + elapsedSeconds;

    final activePreset = _csatSettings.activePreset;
    final updatedSettings = _csatSettings.markCompleted(todayKey, period.id);
    final csatLog = StudyLogEntry(
      id: _nextId('log'),
      sessionId: _activeSession.id,
      sessionTitle: '${activePreset.name} 대비모드',
      subjectId: 'csat_${period.id}',
      subjectName: '${period.periodLabel} ${period.subjectName}',
      actionLabel: activePreset.id == 'csat'
          ? '수능 실전'
          : '${activePreset.name} 실전',
      memo: '${formatFocusKoreanDuration(elapsedSeconds)} 응시',
      studyMinutes: elapsedSeconds >= 60 ? (elapsedSeconds / 60).round() : null,
      recordedAt: now,
    );
    final updatedLogs = <StudyLogEntry>[csatLog, ..._studyLogs];
    final csatIntervals = <({DateTime start, DateTime end})>[
      (
        start: now.subtract(Duration(seconds: elapsedSeconds)),
        end: now,
      ),
    ];
    final slotsByDate =
        DailyPlannerPage.computeSlotsByDateForIntervals(csatIntervals);
    final updatedDailyPages = Map<String, DailyPlannerPage>.from(_dailyPages);
    slotsByDate.forEach((dateKey, slotSet) {
      if (slotSet.isEmpty) return;
      final existingPage =
          updatedDailyPages[dateKey] ?? DailyPlannerPage(dateKey: dateKey);
      updatedDailyPages[dateKey] =
          existingPage.addFocusSlots(slotSet, 'csat_${period.id}');
    });

    _commitState(() {
      _dailyExamSeconds = updatedExamDaily;
      _csatSettings = updatedSettings;
      _studyLogs = updatedLogs;
      _dailyPages = updatedDailyPages;
    });

    await widget.storage.saveDailyExamSeconds(updatedExamDaily);
    await widget.storage.saveCsatSettings(updatedSettings);
    await widget.storage.saveStudyLogs(updatedLogs);
    await widget.storage.saveDailyPlannerPages(updatedDailyPages);
  }

  void _onTabSelected(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.lightImpact();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _currentIndex = index;
      _visitedTabs.add(index);
    });
  }

  Future<void> _openCalculatorScreen({required bool universityMode}) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ValueListenableBuilder<int>(
          valueListenable: _stateVersion,
          builder: (_, _, _) => CalculatorScreen(
            sessions: _sessions,
            activeSession: _activeSession,
            isLoading: _isLoading,
            onSelectSession: _selectSession,
            onCreateSession: () => _openCreateSession(),
            onCreateSessionForYear: (year) =>
                _openCreateSession(initialSchoolYear: year),
            onUpdateSessionSchoolYear: _updateActiveSessionSchoolYear,
            onAddSubject: _addSubject,
            onUpdateSubject: _updateSubject,
            universityGpa: _universityGpa,
            onUpdateUniversityGpa: _updateUniversityGpa,
            themeMode: widget.themeMode,
            onToggleThemeMode: widget.onToggleThemeMode,
            initialUniversityMode: universityMode,
          ),
        ),
      ),
    );
  }

  Widget _buildActiveTabBody(AppPalette palette) {
    return IndexedStack(
      index: _currentIndex,
      children: List<Widget>.generate(
        4,
        (index) => _visitedTabs.contains(index)
            ? _buildTabAt(index, palette)
            : const SizedBox.shrink(),
      ),
    );
  }

  Widget _buildTabAt(int index, AppPalette palette) {
    switch (index) {
      case 0:
        return PlannerScreen(
          sessions: _sessions,
          activeSession: _activeSession,
          selectedDate: _selectedDate,
          isSelectedDateToday: _isSelectedDateToday,
          selectedDateFocusSeconds: _selectedDateFocusSeconds,
          selectedDateSelfStudySeconds: _selectedDateSelfStudySeconds,
          selectedDateExamSeconds: _selectedDateExamSeconds,
          dailyFocusSeconds: _effectiveDailyFocusSeconds,
          includeExamInFocus: _userProfile.includeExamInFocus,
          onToggleIncludeExamInFocus: _updateIncludeExamInFocus,
          clock: widget.clock,
          dndService: _dndService,
          wakeService: _wakeService,
          focusLockService: _focusLockService,
          autoDndEnabled: _csatSettings.autoDndEnabled,
          userProfile: _userProfile,
          hasStudyData: _hasExistingStudyData,
          themeMode: widget.themeMode,
          onToggleThemeMode: widget.onToggleThemeMode,
          isLoading: _isLoading,
          onSaveExamInfo: _saveExamInfo,
          onDeleteActiveSession: _deleteActiveSession,
          onAddSubject: _addSubject,
          onUpdateSubject: _updateSubject,
          onDeleteSubject: _deleteSubject,
          onSaveFocusSession: _recordFocusSession,
          onPrevDate: () => _shiftSelectedDate(-1),
          onNextDate: () => _shiftSelectedDate(1),
          onSelectDate: _selectDate,
          onJumpToday: _jumpToToday,
          dailyGoalMinutes: _dailyGoalMinutes,
          onUpdateDailyGoalMinutes: _updateDailyGoalMinutes,
          onToggleAutoDnd: _setAutoDndEnabled,
          onToggleStrictExitPause: _updateStrictExitPause,
          onToggleKeepScreenOn: _updateKeepScreenOn,
          onOpenShareCard: () => _openShareCardSheet(
            initialTemplate: StudyShareTemplate.focusCompare,
          ),
          onOpenFullCapture: () =>
              _openPureStudyScreenshotSheet(triggeredByScreenshot: false),
          onOpenSettings: _openSettingsBackupSheet,
        );
      case 1:
        return CsatModeScreen(
          initialSettings: _csatSettings,
          dndService: _dndService,
          wakeService: _wakeService,
          focusLockService: _focusLockService,
          keepScreenOn: _userProfile.keepScreenOn,
          includeExamInFocus: _userProfile.includeExamInFocus,
          onToggleIncludeExamInFocus: _updateIncludeExamInFocus,
          clock: widget.clock,
          embeddedInTab: true,
          themeMode: widget.themeMode,
          onToggleThemeMode: widget.onToggleThemeMode,
          onUpdateSettings: _updateCsatSettings,
          onSaveCsatSession: _recordCsatSession,
        );
      case 2:
        return StudyPlannerHubScreen(
          sessions: _sessions,
          activeSession: _activeSession,
          allSubjects: _allSubjectsAcrossSessions,
          studyLogs: _studyLogs,
          selectedDate: _selectedDate,
          today: _now(),
          isSelectedDateToday: _isSelectedDateToday,
          dailyPage: _selectedDailyPage,
          dailyPages: _dailyPages,
          selectedDateFocusSeconds: _selectedDateFocusSeconds,
          selectedDateSelfStudySeconds: _selectedDateSelfStudySeconds,
          selectedDateExamSeconds: _selectedDateExamSeconds,
          dailyFocusSeconds: _effectiveDailyFocusSeconds,
          includeExamInFocus: _userProfile.includeExamInFocus,
          onToggleIncludeExamInFocus: _updateIncludeExamInFocus,
          weekStartOnMonday: _weekStartOnMonday,
          onToggleWeekStartOnMonday: _updateWeekStartOnMonday,
          journeyStartDate: _journeyStartDate,
          onUpdateJourneyStartDate: _updateJourneyStartDate,
          themeMode: widget.themeMode,
          onToggleThemeMode: widget.onToggleThemeMode,
          isLoading: _isLoading,
          onSaveExamInfo: _saveExamInfo,
          onDeleteActiveSession: _deleteActiveSession,
          onAddSubject: _addSubject,
          onUpdateSubject: _updateSubject,
          onAddStudyLog: _addStudyLog,
          onDeleteStudyLog: _deleteStudyLog,
          onPrevDate: () => _shiftSelectedDate(-1),
          onNextDate: () => _shiftSelectedDate(1),
          onSelectDate: _selectDate,
          onJumpToday: _jumpToToday,
          onSaveDailyQuote: _saveDailyQuote,
          onAddDailyTask: _addDailyTask,
          onAddDailyTasks: _addDailyTasks,
          onUpdateDailyTask: _updateDailyTask,
          onToggleDailyTask: _toggleDailyTask,
          onDeleteDailyTask: _deleteDailyTask,
          onUpdateDailyTimeSlots: _updateDailyTimeSlots,
          onOpenShareCard: (tabIndex) {
            final template = tabIndex == 0
                ? StudyShareTemplate.dailyPlanner
                : (tabIndex == 1
                    ? StudyShareTemplate.focusCompare
                    : StudyShareTemplate.annualJourney);
            _openShareCardSheet(initialTemplate: template);
          },
        );
      default:
        return Scaffold(
          backgroundColor: palette.background,
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: ListView(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(800),
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontal,
                    AppSpacing.elementGap,
                    AppSpacing.screenHorizontal,
                    24,
                  ),
                  children: <Widget>[
                    WeeklyTimetableTab(
                      store: _weeklyTimetable,
                      onChanged: _updateWeeklyTimetable,
                      imagePicker: widget.timetableImagePicker,
                      sessions: _sessions,
                      universityGpa: _universityGpa,
                      onOpenCalculator: _openCalculatorScreen,
                      themeMode: widget.themeMode,
                      onToggleThemeMode: widget.onToggleThemeMode,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final showOnboarding = !_isLoading &&
        (_showOnboardingOverlay ||
            (widget.enableOnboarding &&
                !_userProfile.onboardingCompleted &&
                !_hasExistingStudyData));
    if (showOnboarding) {
      return OnboardingScreen(
        initialProfile: _userProfile,
        existingHasSubjects: _sessions.any((s) => s.subjects.isNotEmpty),
        onComplete: _completeOnboarding,
        onSkip: _skipOnboarding,
      );
    }

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: () {
        final focus = FocusManager.instance.primaryFocus;
        if (focus != null && focus.hasPrimaryFocus) {
          focus.unfocus();
        }
      },
      child: Scaffold(
        backgroundColor: palette.background,
        resizeToAvoidBottomInset: false,
        body: _buildActiveTabBody(palette),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AdBannerSlot(enableMobileAds: widget.enableMobileAds),
            AnimatedBottomNavBar(
              currentIndex: _currentIndex,
              onTap: _onTabSelected,
              items: const <AnimatedNavBarItem>[
                AnimatedNavBarItem(
                  key: Key('nav_tab_focus'),
                  icon: Icons.timer_outlined,
                  activeIcon: Icons.timer_rounded,
                  label: '순공',
                ),
                AnimatedNavBarItem(
                  key: Key('nav_tab_exam'),
                  icon: Icons.assignment_outlined,
                  activeIcon: Icons.assignment_rounded,
                  label: '시험',
                ),
                AnimatedNavBarItem(
                  key: Key('nav_tab_planner'),
                  icon: Icons.edit_calendar_outlined,
                  activeIcon: Icons.edit_calendar_rounded,
                  label: '플래너',
                ),
                AnimatedNavBarItem(
                  key: Key('nav_tab_timetable'),
                  icon: Icons.grid_view_outlined,
                  activeIcon: Icons.grid_view_rounded,
                  label: '시간표',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
