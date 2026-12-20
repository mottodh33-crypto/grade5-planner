import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/daily_planner_page.dart';
import '../../models/exam_info.dart';
import '../../models/exam_session.dart';
import '../../models/study_subject.dart';
import '../../models/user_study_profile.dart';
import '../../services/dnd_service.dart';
import '../../services/focus_lock_service.dart';
import '../../services/screen_wake_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../utils/focus_time_formatter.dart';
import '../../widgets/theme_mode_button.dart';
import '../focus/focus_timer_screen.dart';
import 'widgets/delete_confirm_dialog.dart';
import 'widgets/exam_info_sheet.dart';
import 'widgets/pure_study_hero_card.dart';
import 'widgets/subject_form_sheet.dart';
import 'widgets/timer_subject_list.dart';

/// 1번 탭('순공'): 열품타(YPT) 스타일 순공시간 히어로 대시보드 + 과목별 순공 타이머.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({
    super.key,
    required this.sessions,
    required this.activeSession,
    required this.selectedDate,
    required this.isSelectedDateToday,
    required this.selectedDateFocusSeconds,
    this.selectedDateSelfStudySeconds = 0,
    this.selectedDateExamSeconds = 0,
    required this.dailyFocusSeconds,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
    this.clock,
    required this.dndService,
    this.wakeService,
    this.focusLockService,
    required this.autoDndEnabled,
    this.userProfile = const UserStudyProfile(),
    this.hasStudyData = false,
    this.themeMode = AppThemeMode.natural,
    this.onToggleThemeMode,
    required this.isLoading,
    required this.onSaveExamInfo,
    required this.onDeleteActiveSession,
    required this.onAddSubject,
    required this.onUpdateSubject,
    required this.onDeleteSubject,
    required this.onSaveFocusSession,
    required this.onPrevDate,
    required this.onNextDate,
    required this.onSelectDate,
    required this.onJumpToday,
    this.dailyGoalMinutes = 480,
    this.onUpdateDailyGoalMinutes,
    this.onToggleAutoDnd,
    this.onToggleStrictExitPause,
    this.onToggleKeepScreenOn,
    this.onOpenShareCard,
    this.onOpenSettings,
  });

  final List<ExamSession> sessions;
  final ExamSession activeSession;
  final DateTime selectedDate;
  final bool isSelectedDateToday;
  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final Map<String, int> dailyFocusSeconds;
  final bool includeExamInFocus;
  final Future<void> Function(bool include)? onToggleIncludeExamInFocus;
  final DateTime Function()? clock;
  final DndService dndService;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final bool autoDndEnabled;
  final UserStudyProfile userProfile;
  final bool hasStudyData;
  final AppThemeMode themeMode;
  final VoidCallback? onToggleThemeMode;
  final bool isLoading;
  final Future<void> Function(ExamInfo info) onSaveExamInfo;
  final Future<void> Function() onDeleteActiveSession;
  final Future<void> Function(StudySubject subject) onAddSubject;
  final Future<void> Function(StudySubject subject) onUpdateSubject;
  final Future<void> Function(String subjectId) onDeleteSubject;
  final Future<void> Function(
    StudySubject subject,
    int elapsedSeconds, {
    List<FocusTimeSegment> segments,
  }) onSaveFocusSession;
  final VoidCallback onPrevDate;
  final VoidCallback onNextDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback onJumpToday;
  final int dailyGoalMinutes;
  final Future<void> Function(int minutes)? onUpdateDailyGoalMinutes;
  final Future<void> Function(bool enabled)? onToggleAutoDnd;
  final Future<void> Function(bool strict)? onToggleStrictExitPause;
  final Future<void> Function(bool keepOn)? onToggleKeepScreenOn;
  final VoidCallback? onOpenShareCard;
  final VoidCallback? onOpenSettings;

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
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
          wakeService: widget.wakeService,
          focusLockService: widget.focusLockService,
          autoDndEnabled: widget.autoDndEnabled,
          onAutoDndChanged: widget.onToggleAutoDnd,
          strictExitPause: widget.userProfile.strictExitPause,
          keepScreenOn: widget.userProfile.keepScreenOn,
          onStrictExitPauseChanged: widget.onToggleStrictExitPause,
          onKeepScreenOnChanged: widget.onToggleKeepScreenOn,
          onShareAfterFinish: widget.onOpenShareCard,
          onSaveFocus: (elapsedSeconds, segments) => widget.onSaveFocusSession(
            subject,
            elapsedSeconds,
            segments: segments,
          ),
        ),
      ),
    );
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

  Future<void> _editDailyGoal(BuildContext context) async {
    final updatedMinutes = await showDailyGoalSheet(
      context,
      currentMinutes: widget.dailyGoalMinutes,
    );
    if (updatedMinutes == null || !mounted) return;
    await widget.onUpdateDailyGoalMinutes?.call(updatedMinutes);
  }

  Future<void> _quickAddSubject(String name) async {
    final subjects = widget.activeSession.subjects;
    final created = StudySubject(
      id: 'subj_quick_${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      credits: 4,
      targetGrade: 2,
      colorIndex: AppHighlighterPalette.nextAutoColorIndex(
        subjects.map((s) => s.colorIndex),
        lastColorIndex: subjects.isEmpty ? null : subjects.last.colorIndex,
      ),
    );
    await widget.onAddSubject(created);
  }

  Future<void> _handleQuickStartFocus(BuildContext context) async {
    const freeSubject = StudySubject(
      id: '_free_focus',
      name: '자유 순공',
      credits: 1,
      targetGrade: 1,
    );
    final subjects = widget.activeSession.subjects;
    if (subjects.isEmpty) {
      await _openFocusTimer(context, freeSubject);
      return;
    }
    if (subjects.length == 1) {
      await _openFocusTimer(context, subjects.first);
      return;
    }

    final picked = await showModalBottomSheet<StudySubject>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        final palette = AppPalette.of(sheetContext);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '어떤 과목 순공을 시작할까요?',
                  style: AppTextStyles.title(sheetContext),
                ),
                const SizedBox(height: 12),
                for (final subject in subjects)
                  ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                    leading: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: AppHighlighterPalette.colorAt(subject.colorIndex),
                        shape: BoxShape.circle,
                      ),
                    ),
                    title: Text(
                      subject.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemiBold(sheetContext),
                    ),
                    trailing: Text(
                      formatFocusHms(subject.focusSeconds),
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(sheetContext).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    onTap: () => Navigator.of(sheetContext).pop(subject),
                  ),
                Divider(
                  height: 1,
                  color: palette.border.withValues(alpha: 0.6),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  leading: Icon(
                    Icons.timer_outlined,
                    size: 18,
                    color: palette.primary,
                  ),
                  title: Text(
                    '자유 순공 (과목 미지정)',
                    style: AppTextStyles.bodySemiBold(sheetContext).copyWith(
                      color: palette.primary,
                    ),
                  ),
                  onTap: () => Navigator.of(sheetContext).pop(freeSubject),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    await _openFocusTimer(this.context, picked);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final examInfo = widget.activeSession.examInfo;
    final subjects = widget.activeSession.subjects;
    final totalSubjectFocusSeconds =
        subjects.fold<int>(0, (sum, item) => sum + item.focusSeconds);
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
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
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
                        themeMode: widget.themeMode,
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
                        onOpenShareCard: widget.onOpenShareCard,
                        onOpenSettings: widget.onOpenSettings,
                        onToggleTheme: widget.onToggleThemeMode,
                      ),
                      const SizedBox(height: 10),
                      _IdentityStatusBar(
                        profile: widget.userProfile,
                        hasUnbackedData: widget.hasStudyData &&
                            widget.userProfile.lastBackupAt == null,
                        onOpenSettings: widget.onOpenSettings,
                      ),
                      const SizedBox(height: 10),
                      RepaintBoundary(
                        child: PureStudyHeroCard(
                          selectedDateFocusSeconds:
                              widget.selectedDateFocusSeconds,
                          selectedDateSelfStudySeconds:
                              widget.selectedDateSelfStudySeconds,
                          selectedDateExamSeconds:
                              widget.selectedDateExamSeconds,
                          dailyGoalMinutes: widget.dailyGoalMinutes,
                          dailyFocusSeconds: widget.dailyFocusSeconds,
                          includeExamInFocus: widget.includeExamInFocus,
                          onToggleIncludeExamInFocus: (include) =>
                              widget.onToggleIncludeExamInFocus?.call(include),
                          selectedDate: widget.selectedDate,
                          today: (widget.clock ?? DateTime.now)(),
                          isSelectedDateToday: widget.isSelectedDateToday,
                          examInfo: examInfo,
                          subjects: subjects,
                          onJumpToday: widget.onJumpToday,
                          onEditDailyGoal: () => _editDailyGoal(context),
                          onQuickStartFocus: () =>
                              _handleQuickStartFocus(context),
                          onOpenShareCard: widget.onOpenShareCard,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              '과목별 순공 타이머',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.title(context),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: palette.primaryTint,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                            child: Text(
                              subjects.isEmpty
                                  ? '과목별 측정'
                                  : '${subjects.length}과목 · 총 ${formatFocusCompactDuration(totalSubjectFocusSeconds)}',
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: palette.primary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      TimerSubjectList(
                        subjects: subjects,
                        onAddSubject: () => _addSubject(context),
                        onQuickAddSubject: _quickAddSubject,
                        onStartFocus: (subject) =>
                            _openFocusTimer(context, subject),
                        onEditSubject: (subject) =>
                            _editSubject(context, subject),
                        onDeleteSubject: (subject) =>
                            _deleteSubject(context, subject),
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
    required this.themeMode,
    required this.onEditExam,
    required this.onPrevDate,
    required this.onPickDate,
    required this.onNextDate,
    this.onOpenShareCard,
    this.onOpenSettings,
    required this.onToggleTheme,
  });

  final ExamInfo examInfo;
  final String dateText;
  final AppThemeMode themeMode;
  final VoidCallback onEditExam;
  final VoidCallback onPrevDate;
  final VoidCallback onPickDate;
  final VoidCallback onNextDate;
  final VoidCallback? onOpenShareCard;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onToggleTheme;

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
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 9),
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
                            fontSize: 14.5,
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
        if (onOpenShareCard != null) ...<Widget>[
          const SizedBox(width: 4),
          _TopIconActionButton(
            buttonKey: const Key('open_share_card_button'),
            tooltip: '9:16 공부 인증샷 카드 저장·공유',
            icon: Icons.ios_share_rounded,
            onTap: onOpenShareCard!,
          ),
        ],
        if (onOpenSettings != null) ...<Widget>[
          const SizedBox(width: 4),
          _TopIconActionButton(
            buttonKey: const Key('open_settings_sheet_button'),
            tooltip: '맞춤 트랙 · 타이머 설정 · JSON 백업',
            icon: Icons.tune_rounded,
            onTap: onOpenSettings!,
          ),
        ],
        if (onToggleTheme != null) ...<Widget>[
          const SizedBox(width: 4),
          ThemeModeButton(
            buttonKey: const Key('toggle_theme_button'),
            themeMode: themeMode,
            onPressed: onToggleTheme!,
          ),
        ],
      ],
    );
  }
}

class _TopIconActionButton extends StatelessWidget {
  const _TopIconActionButton({
    required this.buttonKey,
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(color: palette.border, width: 1),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 15, color: palette.textBody),
          ),
        ),
      ),
    );
  }
}

class _IdentityStatusBar extends StatelessWidget {
  const _IdentityStatusBar({
    required this.profile,
    required this.hasUnbackedData,
    this.onOpenSettings,
  });

  final UserStudyProfile profile;
  final bool hasUnbackedData;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const Key('identity_status_bar'),
        onTap: onOpenSettings,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: palette.border, width: 1),
          ),
          child: Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  profile.track.shortLabel,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: palette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  profile.track.tagline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    hasUnbackedData
                        ? Icons.backup_outlined
                        : Icons.verified_user_outlined,
                    size: 13,
                    color:
                        hasUnbackedData ? palette.primary : palette.textMuted,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    hasUnbackedData ? '백업' : '설정',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: hasUnbackedData
                          ? palette.primary
                          : palette.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
