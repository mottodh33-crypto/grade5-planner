import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/csat_schedule.dart';
import '../../services/dnd_service.dart';
import '../../services/focus_lock_service.dart';
import '../../services/screen_wake_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../utils/focus_time_formatter.dart';
import '../../widgets/flat_card.dart';
import '../../widgets/ios_dnd_guide_sheet.dart';
import '../../widgets/pressable_scale.dart';
import '../../widgets/progress_bar.dart';
import '../../widgets/segmented_pill_bar.dart';
import '../../widgets/theme_mode_button.dart';
import 'csat_timer_screen.dart';

enum _ExamTimerMode {
  preset,
  manual,
}

/// 26종 시험 대비모드 화면: 시험 유형 선택, D-Day, 방해금지 자동 전환, 공식·직접 추가 시간표 타이머.
class CsatModeScreen extends StatefulWidget {
  const CsatModeScreen({
    super.key,
    required this.initialSettings,
    required this.dndService,
    required this.onUpdateSettings,
    required this.onSaveCsatSession,
    this.wakeService,
    this.focusLockService,
    this.keepScreenOn = true,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
    this.clock,
    this.initialManualMode = false,
    this.embeddedInTab = false,
    this.themeMode = AppThemeMode.natural,
    this.onToggleThemeMode,
  });

  final CsatSettings initialSettings;
  final DndService dndService;
  final Future<void> Function(CsatSettings updated) onUpdateSettings;
  final Future<void> Function(CsatPeriod period, int elapsedSeconds)
      onSaveCsatSession;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final bool keepScreenOn;
  final bool includeExamInFocus;
  final Future<void> Function(bool include)? onToggleIncludeExamInFocus;
  final DateTime Function()? clock;
  final bool initialManualMode;
  final bool embeddedInTab;
  final AppThemeMode themeMode;
  final VoidCallback? onToggleThemeMode;

  @override
  State<CsatModeScreen> createState() => _CsatModeScreenState();
}

/// 26종 시험 전체 선택 바텀시트를 연다.
Future<ExamPreset?> showExamPresetPickerSheet(
  BuildContext context, {
  required String selectedPresetId,
}) {
  return showModalBottomSheet<ExamPreset>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _ExamPresetPickerSheet(
      selectedPresetId: selectedPresetId,
    ),
  );
}

class _CsatModeScreenState extends State<CsatModeScreen>
    with WidgetsBindingObserver {
  static const List<String> _quickPresetIds = <String>[
    'csat',
    'civil_service',
    'police',
    'firefighter',
    'leet',
    'cpa',
    'realtor',
    'language',
    'certificate',
  ];

  late CsatSettings _settings;
  DndAvailability _dndAvailability = DndAvailability.unsupported;
  _ExamTimerMode _mode = _ExamTimerMode.preset;

  // 수동 즉석 타이머 상태
  final TextEditingController _manualSubjectController = TextEditingController();
  final TextEditingController _manualMinutesController =
      TextEditingController(text: '50');
  int _manualWarningMinutes = 5;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _mode = widget.initialManualMode
        ? _ExamTimerMode.manual
        : _ExamTimerMode.preset;
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshDndAvailability());
  }

  @override
  void didUpdateWidget(covariant CsatModeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialSettings != oldWidget.initialSettings) {
      _settings = widget.initialSettings;
    }
  }

  @override
  void dispose() {
    _manualSubjectController.dispose();
    _manualMinutesController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshDndAvailability());
    }
  }

  Future<void> _refreshDndAvailability() async {
    final availability = await widget.dndService.getAvailability();
    if (!mounted) return;
    setState(() => _dndAvailability = availability);
  }

  Future<void> _saveSettings(CsatSettings next) async {
    setState(() => _settings = next);
    await widget.onUpdateSettings(next);
  }

  Future<void> _selectPreset(String presetId) async {
    if (_settings.selectedPresetId == presetId) return;
    HapticFeedback.lightImpact();
    await _saveSettings(_settings.copyWith(selectedPresetId: presetId));
  }

  Future<void> _openPresetPicker() async {
    HapticFeedback.lightImpact();
    final picked = await showExamPresetPickerSheet(
      context,
      selectedPresetId: _settings.selectedPresetId,
    );
    if (picked == null || !mounted) return;
    await _selectPreset(picked.id);
  }

  Future<void> _pickExamDate() async {
    HapticFeedback.lightImpact();
    final now = _now();
    final currentTarget = _settings.effectiveExamDateOrNull(now) ?? now;
    final first = DateTime(2020, 1, 1);
    final last = DateTime(2035, 12, 31);
    var initial = DateTime(
      currentTarget.year,
      currentTarget.month,
      currentTarget.day,
    );
    if (initial.isBefore(first)) initial = first;
    if (initial.isAfter(last)) initial = last;

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      locale: const Locale('ko', 'KR'),
      helpText: '${_settings.activePreset.name} 목표 시험일 선택',
      cancelText: '취소',
      confirmText: '선택',
    );
    if (picked == null || !mounted) return;
    await _saveSettings(
      _settings.copyWith(
        customExamDate: DateTime(picked.year, picked.month, picked.day),
      ),
    );
  }

  Future<void> _resetExamDate() async {
    HapticFeedback.lightImpact();
    await _saveSettings(_settings.copyWith(clearCustomExamDate: true));
  }

  Future<void> _toggleAutoDnd(bool value) async {
    HapticFeedback.lightImpact();
    await _saveSettings(_settings.copyWith(autoDndEnabled: value));
  }

  Future<void> _openDndSettings() async {
    HapticFeedback.lightImpact();
    await widget.dndService.openPolicyAccessSettings();
  }

  Future<void> _editPeriodDuration(CsatPeriod period) async {
    HapticFeedback.lightImpact();
    final currentMinutes = _settings.durationMinutesFor(period);
    final resultMinutes = await showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _DurationEditorSheet(
        period: period,
        currentMinutes: currentMinutes,
      ),
    );
    if (resultMinutes == null || !mounted) return;
    await _saveSettings(_settings.setCustomDuration(period, resultMinutes));
  }

  Future<void> _addCustomPeriod() async {
    HapticFeedback.lightImpact();
    final created = await showModalBottomSheet<CsatPeriod>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CustomPeriodSheet(
        examName: _settings.activePreset.name,
      ),
    );
    if (created == null || !mounted) return;
    await _saveSettings(
      _settings.addCustomPeriod(_settings.activePreset.id, created),
    );
  }

  Future<void> _deleteCustomPeriod(CsatPeriod period) async {
    HapticFeedback.lightImpact();
    await _saveSettings(
      _settings.deleteCustomPeriod(_settings.activePreset.id, period.id),
    );
  }

  Future<void> _addManualPeriod() async {
    HapticFeedback.lightImpact();
    final created = await showModalBottomSheet<CsatPeriod>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const _CustomPeriodSheet(examName: '수동 시간표'),
    );
    if (created == null || !mounted) return;
    await _saveSettings(
      _settings.addCustomPeriod(CsatSettings.manualPresetId, created),
    );
  }

  Future<void> _deleteManualPeriod(CsatPeriod period) async {
    HapticFeedback.lightImpact();
    await _saveSettings(
      _settings.deleteCustomPeriod(CsatSettings.manualPresetId, period.id),
    );
  }

  Future<void> _startPeriodSequence(
    List<CsatPeriod> periods, {
    required String examTitle,
  }) async {
    if (periods.isEmpty) return;
    if (periods.length == 1) {
      await _startPeriodTimer(periods.first);
      return;
    }
    HapticFeedback.lightImpact();
    final sequence = periods
        .map(
          (p) => (
            period: p,
            durationMinutes: _settings.durationMinutesFor(p),
          ),
        )
        .toList(growable: false);

    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CsatTimerScreen(
          period: sequence.first.period,
          durationMinutes: sequence.first.durationMinutes,
          autoDndEnabled: _settings.autoDndEnabled,
          dndService: widget.dndService,
          wakeService: widget.wakeService,
          focusLockService: widget.focusLockService,
          keepScreenOn: widget.keepScreenOn,
          clock: widget.clock,
          examTitle: examTitle,
          periodSequence: sequence,
          onSaveSession: (elapsedSeconds) async {
            await widget.onSaveCsatSession(
              sequence.first.period,
              elapsedSeconds,
            );
          },
          onSavePeriodInSequence: (period, elapsedSeconds) async {
            await widget.onSaveCsatSession(period, elapsedSeconds);
            final todayKey = focusDateKey(_now());
            if (mounted) {
              setState(() {
                _settings = _settings.markCompleted(todayKey, period.id);
              });
            }
          },
        ),
      ),
    );
  }

  Future<void> _startQuickManualTimer() async {
    final parsed = int.tryParse(_manualMinutesController.text.trim());
    final minutes = (parsed ?? 50).clamp(1, 300);
    final subjectName = _manualSubjectController.text.trim().isEmpty
        ? '수동 집중'
        : _manualSubjectController.text.trim();
    final quickPeriod = CsatPeriod(
      id: 'manual_quick_${DateTime.now().microsecondsSinceEpoch}',
      periodLabel: '수동',
      subjectName: subjectName,
      startHour: 9,
      startMinute: 0,
      endHour: (9 + minutes ~/ 60).clamp(9, 23),
      endMinute: minutes % 60,
      durationMinutes: minutes,
      warningBeforeMinutes: _manualWarningMinutes,
      detailNote: _manualWarningMinutes > 0
          ? '직접 설정 $minutes분 · $_manualWarningMinutes분 전 예비령'
          : '직접 설정 $minutes분',
      isCustom: true,
    );
    await _startPeriodTimer(quickPeriod);
  }

  Future<void> _startPeriodTimer(CsatPeriod period) async {
    HapticFeedback.lightImpact();
    final durationMinutes = _settings.durationMinutesFor(period);
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => CsatTimerScreen(
          period: period,
          durationMinutes: durationMinutes,
          autoDndEnabled: _settings.autoDndEnabled,
          dndService: widget.dndService,
          wakeService: widget.wakeService,
          focusLockService: widget.focusLockService,
          keepScreenOn: widget.keepScreenOn,
          clock: widget.clock,
          onSaveSession: (elapsedSeconds) async {
            await widget.onSaveCsatSession(period, elapsedSeconds);
            final todayKey = focusDateKey(_now());
            if (mounted) {
              setState(() {
                _settings = _settings.markCompleted(todayKey, period.id);
              });
            }
          },
        ),
      ),
    );
  }

  List<ExamPreset> get _quickPresets {
    final ids = <String>[
      if (!_quickPresetIds.contains(_settings.activePreset.id))
        _settings.activePreset.id,
      ..._quickPresetIds,
    ];
    return ids.map(examPresetById).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final now = _now();
    final todayKey = focusDateKey(now);
    final activePreset = _settings.activePreset;
    final allPeriods = _settings.periodsForPreset(activePreset);
    final examDate = _settings.effectiveExamDateOrNull(now);
    final dDayText =
        examDate != null ? formatCsatDDay(now, examDate) : 'D-?';
    final examDateText = examDate != null
        ? formatCsatDateWithWeekday(examDate)
        : '시험 날짜를 설정해 보세요';
    final completedToday =
        _settings.completedCountOn(todayKey, preset: activePreset);
    final todayProgress =
        allPeriods.isEmpty ? 0.0 : completedToday / allPeriods.length;
    final totalAutoMinutes = _settings.totalDurationMinutesFor(allPeriods);
    final manualPeriods = _settings.manualPeriods;
    final totalManualMinutes = _settings.totalDurationMinutesFor(manualPeriods);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        automaticallyImplyLeading: !widget.embeddedInTab,
        title: Text(
          _mode == _ExamTimerMode.preset
              ? '${activePreset.name} 대비모드'
              : '수동 시험 타이머',
        ),
        actions: <Widget>[
          if (widget.embeddedInTab && widget.onToggleThemeMode != null)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Center(
                child: ThemeModeButton(
                  buttonKey: const Key('exam_tab_toggle_theme_button'),
                  themeMode: widget.themeMode,
                  onPressed: widget.onToggleThemeMode!,
                ),
              ),
            ),
        ],
      ),
      body: Center(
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
                child: SegmentedPillBar<_ExamTimerMode>(
                  items: const <({
                    Key? key,
                    String label,
                    _ExamTimerMode value,
                  })>[
                    (
                      key: Key('csat_mode_preset'),
                      label: '26종 시험 자동',
                      value: _ExamTimerMode.preset,
                    ),
                    (
                      key: Key('csat_mode_manual'),
                      label: '수동 타이머',
                      value: _ExamTimerMode.manual,
                    ),
                  ],
                  selectedValue: _mode,
                  onChanged: (next) => setState(() => _mode = next),
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  keyboardDismissBehavior: _mode == _ExamTimerMode.manual
                      ? ScrollViewKeyboardDismissBehavior.onDrag
                      : ScrollViewKeyboardDismissBehavior.manual,
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontal,
                    2,
                    AppSpacing.screenHorizontal,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                if (_mode == _ExamTimerMode.manual) ...<Widget>[
                  _ManualTimerSection(
                    subjectController: _manualSubjectController,
                    minutesController: _manualMinutesController,
                    warningMinutes: _manualWarningMinutes,
                    onSelectWarning: (w) =>
                        setState(() => _manualWarningMinutes = w),
                    onSelectMinutes: (m) => setState(
                      () => _manualMinutesController.text = m.toString(),
                    ),
                    onStartQuick: _startQuickManualTimer,
                    manualPeriods: manualPeriods,
                    totalManualMinutes: totalManualMinutes,
                    settings: _settings,
                    todayKey: todayKey,
                    onAddManualPeriod: _addManualPeriod,
                    onStartSequence: () => _startPeriodSequence(
                      manualPeriods,
                      examTitle: '수동 시험 시간표',
                    ),
                    onEditDuration: _editPeriodDuration,
                    onStartPeriod: _startPeriodTimer,
                    onDeletePeriod: _deleteManualPeriod,
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  _CsatDndSettingsCard(
                    autoDndEnabled: _settings.autoDndEnabled,
                    availability: _dndAvailability,
                    onToggle: _toggleAutoDnd,
                    onOpenSettings: _openDndSettings,
                  ),
                ] else ...<Widget>[
                  _ExamPresetSelectorCard(
                    activePreset: activePreset,
                    quickPresets: _quickPresets,
                    onSelectPreset: _selectPreset,
                    onOpenPicker: _openPresetPicker,
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                FlatCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              activePreset.fullTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.title(context),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.elementGap),
                          if (_settings.customExamDate != null) ...<Widget>[
                            TextButton(
                              key: const Key('csat_reset_date_button'),
                              onPressed: _resetExamDate,
                              style: TextButton.styleFrom(
                                minimumSize: const Size(
                                  0,
                                  AppSpacing.buttonMinHeight,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.innerGap,
                                ),
                              ),
                              child: Text(
                                activePreset.id == 'csat' ? '기본 수능일' : '지우기',
                              ),
                            ),
                            const SizedBox(width: AppSpacing.buttonGap),
                          ],
                          OutlinedButton(
                            key: const Key('csat_pick_date_button'),
                            onPressed: _pickExamDate,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(
                                0,
                                AppSpacing.buttonMinHeight,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: AppSpacing.cardPadding,
                                vertical: AppSpacing.innerGap,
                              ),
                            ),
                            child: const Text('날짜 변경'),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: <Widget>[
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                dDayText,
                                key: const Key('csat_d_day_text'),
                                style:
                                    AppTextStyles.displayNumeric(context).copyWith(
                                  color: examDate != null
                                      ? palette.primary
                                      : palette.textSecondary,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.elementGap),
                          Expanded(
                            child: Text(
                              examDateText,
                              key: const Key('csat_exam_date_text'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sectionGap),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Flexible(
                            child: Text(
                              '오늘 응시 완료',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.caption(context),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.elementGap),
                          Text(
                            '$completedToday / ${allPeriods.length} 영역',
                            key: const Key('csat_today_progress_text'),
                            style: AppTextStyles.tabular(
                              AppTextStyles.caption(context).copyWith(
                                fontWeight: FontWeight.w700,
                                color: (allPeriods.isNotEmpty &&
                                        completedToday == allPeriods.length)
                                    ? palette.primary
                                    : palette.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      StudyProgressBar(progress: todayProgress),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                _CsatDndSettingsCard(
                  autoDndEnabled: _settings.autoDndEnabled,
                  availability: _dndAvailability,
                  onToggle: _toggleAutoDnd,
                  onOpenSettings: _openDndSettings,
                  includeExamInFocus: widget.includeExamInFocus,
                  onToggleIncludeExamInFocus: widget.onToggleIncludeExamInFocus,
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '${activePreset.name} 시간표 (${allPeriods.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.title(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.elementGap),
                    FilledButton(
                      key: const Key('csat_add_custom_period_button'),
                      onPressed: _addCustomPeriod,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                      ),
                      child: const Text('+ 과목 추가'),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '시험을 선택하면 1교시부터 마지막 교시까지 자동 연속 또는 개별 타이머로 실행할 수 있어요.',
                  style: AppTextStyles.caption(context),
                ),
                if (allPeriods.isNotEmpty) ...<Widget>[
                  const SizedBox(height: AppSpacing.innerGap),
                  PressableScale(
                    pressedScale: 0.96,
                    child: FilledButton.icon(
                      key: const Key('csat_start_full_exam_button'),
                      onPressed: () => _startPeriodSequence(
                        allPeriods,
                        examTitle: activePreset.name,
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 20),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '1교시~${allPeriods.length}교시 자동 연속 시작 (총 $totalAutoMinutes분)',
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.elementGap),
                for (var i = 0; i < allPeriods.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: AppSpacing.elementGap),
                  _CsatPeriodCard(
                    period: allPeriods[i],
                    effectiveMinutes:
                        _settings.durationMinutesFor(allPeriods[i]),
                    completedToday: _settings.isCompletedOn(
                      todayKey,
                      allPeriods[i].id,
                    ),
                    onEditDuration: () => _editPeriodDuration(allPeriods[i]),
                    onStartTimer: () => _startPeriodTimer(allPeriods[i]),
                    onDeleteCustom: allPeriods[i].isCustom
                        ? () => _deleteCustomPeriod(allPeriods[i])
                        : null,
                  ),
                  if (activePreset.lunchBreakAfterPeriodId ==
                          allPeriods[i].id &&
                      activePreset.lunchBreakLabel != null) ...<Widget>[
                    const SizedBox(height: AppSpacing.elementGap),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        border: Border.all(color: palette.border, width: 1),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            Icons.restaurant_outlined,
                            size: 16,
                            color: palette.textSecondary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              activePreset.lunchBreakLabel!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ],
            ],
          ),
        ),
      ),
      ],
    ),
    ),
    ),
    );
  }
}

class _ExamPresetSelectorCard extends StatefulWidget {
  const _ExamPresetSelectorCard({
    required this.activePreset,
    required this.quickPresets,
    required this.onSelectPreset,
    required this.onOpenPicker,
  });

  final ExamPreset activePreset;
  final List<ExamPreset> quickPresets;
  final ValueChanged<String> onSelectPreset;
  final VoidCallback onOpenPicker;

  @override
  State<_ExamPresetSelectorCard> createState() =>
      _ExamPresetSelectorCardState();
}

class _ExamPresetSelectorCardState extends State<_ExamPresetSelectorCard> {
  bool _isExpanded = false;

  void _toggleExpanded() {
    HapticFeedback.lightImpact();
    setState(() => _isExpanded = !_isExpanded);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return FlatCard(
      key: const Key('exam_preset_selector_card'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      widget.activePreset.category.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        color: palette.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '목표 시험 선택 (26종 자동 시간표)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemiBold(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              OutlinedButton(
                key: const Key('open_exam_preset_picker_button'),
                onPressed: widget.onOpenPicker,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                ),
                child: const Text('시험 변경 (26종)'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              for (final preset in widget.quickPresets)
                _PresetChip(
                  key: Key('quick_exam_chip_${preset.id}'),
                  label: preset.name,
                  selected: preset.id == widget.activePreset.id,
                  onTap: () => widget.onSelectPreset(preset.id),
                ),
              Material(
                color: _isExpanded
                    ? palette.primaryTint
                    : palette.background,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.hardEdge,
                child: InkWell(
                  key: const Key('quick_exam_all_chip'),
                  onTap: _toggleExpanded,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: _isExpanded ? palette.primary : palette.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          _isExpanded ? '접기' : '전체 26종 펼치기',
                          style: AppTextStyles.caption(context).copyWith(
                            color: _isExpanded
                                ? palette.primary
                                : palette.textBody,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          _isExpanded
                              ? Icons.keyboard_arrow_up_rounded
                              : Icons.keyboard_arrow_down_rounded,
                          size: 16,
                          color: _isExpanded
                              ? palette.primary
                              : palette.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_isExpanded) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Container(
              key: const Key('csat_inline_all_exams_panel'),
              width: double.infinity,
              padding: const EdgeInsets.only(top: AppSpacing.elementGap),
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(color: palette.border, width: 1),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  for (final group in ExamCategoryGroup.values) ...<Widget>[
                    Text(
                      group.label,
                      style: AppTextStyles.caption(context).copyWith(
                        color: palette.textSecondary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final preset in allExamPresets
                            .where((p) => p.category == group))
                          _PresetChip(
                            key: Key('inline_exam_chip_${preset.id}'),
                            label: preset.name,
                            selected: preset.id == widget.activePreset.id,
                            onTap: () {
                              widget.onSelectPreset(preset.id);
                              setState(() => _isExpanded = false);
                            },
                          ),
                      ],
                    ),
                    if (group != ExamCategoryGroup.values.last)
                      const SizedBox(height: AppSpacing.elementGap),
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

class _ExamPresetPickerSheet extends StatefulWidget {
  const _ExamPresetPickerSheet({required this.selectedPresetId});

  final String selectedPresetId;

  @override
  State<_ExamPresetPickerSheet> createState() => _ExamPresetPickerSheetState();
}

class _ExamPresetPickerSheetState extends State<_ExamPresetPickerSheet> {
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ExamPreset> _presetsForCategory(ExamCategoryGroup group) {
    final normalized = _query.trim().toLowerCase();
    return allExamPresets.where((preset) {
      if (preset.category != group) return false;
      if (normalized.isEmpty) return true;
      return preset.name.toLowerCase().contains(normalized) ||
          preset.fullTitle.toLowerCase().contains(normalized);
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final sections = <({ExamCategoryGroup group, List<ExamPreset> items})>[
      for (final group in ExamCategoryGroup.values)
        (group: group, items: _presetsForCategory(group)),
    ].where((entry) => entry.items.isNotEmpty).toList(growable: false);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '시험 선택 (26종 자동 시간 설정)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title(context),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      tooltip: '닫기',
                      icon: Icon(Icons.close, color: palette.textSecondary),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  '시험을 선택하면 공식 교시별 시험 시간이 자동으로 맞춰집니다.',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('exam_preset_search_field'),
                  controller: _searchController,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  decoration: InputDecoration(
                    hintText: '시험 검색 (예: 공인중개사, LEET, 경찰, 세무사)',
                    prefixIcon: Icon(
                      Icons.search,
                      size: 18,
                      color: palette.textSecondary,
                    ),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: Icon(
                              Icons.clear,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          )
                        : null,
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                if (sections.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    child: Center(
                      child: Text(
                        '일치하는 시험이 없어요',
                        style: AppTextStyles.body(context),
                      ),
                    ),
                  )
                else
                  for (var s = 0; s < sections.length; s++) ...<Widget>[
                    if (s > 0) const SizedBox(height: AppSpacing.sectionGap),
                    Text(
                      sections[s].group.label,
                      style: AppTextStyles.caption(context).copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final preset in sections[s].items)
                          _PresetChip(
                            key: Key('exam_preset_chip_${preset.id}'),
                            label: preset.name,
                            selected: preset.id == widget.selectedPresetId,
                            onTap: () {
                              HapticFeedback.lightImpact();
                              Navigator.of(context).pop(preset);
                            },
                          ),
                      ],
                    ),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CsatDndSettingsCard extends StatelessWidget {
  const _CsatDndSettingsCard({
    required this.autoDndEnabled,
    required this.availability,
    required this.onToggle,
    required this.onOpenSettings,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
  });

  final bool autoDndEnabled;
  final DndAvailability availability;
  final ValueChanged<bool> onToggle;
  final VoidCallback onOpenSettings;
  final bool includeExamInFocus;
  final Future<void> Function(bool include)? onToggleIncludeExamInFocus;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final String statusText;
    if (!autoDndEnabled) {
      statusText = '자동 방해금지 기능이 꺼져 있습니다. 필요 시 상단 바에서 직접 켜세요.';
    } else if (availability == DndAvailability.granted) {
      statusText =
          '방해금지 권한 허용됨 · 타이머 시작 시 자동 켜짐, 일시정지·종료 시 자동 해제됩니다.';
    } else if (availability == DndAvailability.needsPermission) {
      statusText =
          'Android 방해금지 접근 권한을 1회 허용하면 타이머 작동 중 알림이 자동 차단됩니다.';
    } else {
      statusText =
          '웹 미리보기 또는 미지원 기기에서는 폰 상단 바에서 방해금지 모드를 수동으로 켜서 사용해 주세요.';
    }

    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.do_not_disturb_on_outlined,
                  size: 18,
                  color: palette.primary,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: Text(
                  '타이머 작동 시 방해금지 자동 켜기',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySemiBold(context),
                ),
              ),
              const SizedBox(width: 8),
              Switch(
                key: const Key('csat_auto_dnd_switch'),
                value: autoDndEnabled,
                onChanged: onToggle,
                activeThumbColor: palette.onPrimary,
                activeTrackColor: palette.primary,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            statusText,
            key: const Key('csat_dnd_status_text'),
            style: AppTextStyles.caption(context),
          ),
          if (autoDndEnabled &&
              availability == DndAvailability.needsPermission) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('csat_dnd_permission_button'),
                onPressed: onOpenSettings,
                child: const Text('방해금지 권한 허용하기'),
              ),
            ),
          ],
          if (autoDndEnabled &&
              availability == DndAvailability.unsupported) ...<Widget>[
            const SizedBox(height: AppSpacing.innerGap),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const Key('csat_ios_dnd_guide_button'),
                onPressed: () => showIosAutoDndGuideSheet(context),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, AppSpacing.buttonMinHeight),
                ),
                icon: const Icon(Icons.phone_iphone_rounded, size: 17),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('아이폰(iOS) 자동 방해금지 10초 설정 가이드'),
                ),
              ),
            ),
          ],
          if (onToggleIncludeExamInFocus != null) ...<Widget>[
            Divider(height: 18, color: palette.border),
            Row(
              children: <Widget>[
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                  ),
                  alignment: Alignment.center,
                  child: Icon(
                    includeExamInFocus
                        ? Icons.merge_type_rounded
                        : Icons.call_split_rounded,
                    size: 18,
                    color: palette.primary,
                  ),
                ),
                const SizedBox(width: AppSpacing.elementGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '시험 공부시간을 순공시간에 합산',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        includeExamInFocus
                            ? '시험 타이머 기록을 오늘의 순공시간에 하나로 합쳐 표기해요'
                            : '일반 순공시간과 시험 공부시간을 따로 분리해 표기해요',
                        style: AppTextStyles.caption(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Switch(
                  key: const Key('csat_include_exam_in_focus_switch'),
                  value: includeExamInFocus,
                  onChanged: (value) {
                    HapticFeedback.selectionClick();
                    onToggleIncludeExamInFocus!(value);
                  },
                  activeThumbColor: palette.onPrimary,
                  activeTrackColor: palette.primary,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _CsatPeriodCard extends StatelessWidget {
  const _CsatPeriodCard({
    required this.period,
    required this.effectiveMinutes,
    required this.completedToday,
    required this.onEditDuration,
    required this.onStartTimer,
    this.onDeleteCustom,
  });

  final CsatPeriod period;
  final int effectiveMinutes;
  final bool completedToday;
  final VoidCallback onEditDuration;
  final VoidCallback onStartTimer;
  final VoidCallback? onDeleteCustom;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final isCustomized = effectiveMinutes != period.durationMinutes;

    return FlatCard(
      key: Key('csat_period_card_${period.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  period.periodLabel,
                  style: AppTextStyles.caption(context).copyWith(
                    color: palette.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  period.subjectName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title(context),
                ),
              ),
              if (completedToday) ...<Widget>[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: palette.primary, width: 1),
                  ),
                  child: Text(
                    '오늘 완료',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
              ],
              if (onDeleteCustom != null) ...<Widget>[
                const SizedBox(width: 4),
                IconButton(
                  key: Key('csat_delete_custom_${period.id}'),
                  onPressed: onDeleteCustom,
                  tooltip: '삭제',
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  padding: EdgeInsets.zero,
                  icon: Icon(
                    Icons.delete_outline,
                    size: 18,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  isCustomized
                      ? '${period.timeRangeLabel} · 맞춤 $effectiveMinutes분 (공식 ${period.durationMinutes}분)'
                      : '${period.timeRangeLabel} · $effectiveMinutes분',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.bodySemiBold(context).copyWith(
                      color: isCustomized ? palette.primary : palette.textBody,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            period.detailNote,
            style: AppTextStyles.caption(context),
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            children: <Widget>[
              Expanded(
                flex: 4,
                child: OutlinedButton(
                  key: Key('csat_edit_duration_${period.id}'),
                  onPressed: onEditDuration,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('시간 조정'),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                flex: 5,
                child: FilledButton(
                  key: Key('csat_start_${period.id}'),
                  onPressed: onStartTimer,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: const FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('시험 시작'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DurationEditorSheet extends StatefulWidget {
  const _DurationEditorSheet({
    required this.period,
    required this.currentMinutes,
  });

  final CsatPeriod period;
  final int currentMinutes;

  @override
  State<_DurationEditorSheet> createState() => _DurationEditorSheetState();
}

class _DurationEditorSheetState extends State<_DurationEditorSheet> {
  static const List<int> _quickPresets = <int>[20, 30, 50, 60, 90, 120];

  late final TextEditingController _controller;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: widget.currentMinutes.toString());
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _selectPreset(int minutes) {
    HapticFeedback.lightImpact();
    setState(() {
      _controller.text = minutes.toString();
      _validationError = null;
    });
  }

  void _submit() {
    final parsed = int.tryParse(_controller.text.trim());
    if (parsed == null || parsed < 1 || parsed > 300) {
      setState(() {
        _validationError = '1분 이상 300분 이하로 입력해 주세요';
      });
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final currentParsed = int.tryParse(_controller.text.trim());

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${widget.period.periodLabel} ${widget.period.subjectName} 시간 조정',
                  style: AppTextStyles.title(context),
                ),
                const SizedBox(height: 6),
                Text(
                  '하프 모의고사나 짧은 집중 연습을 위해 시험 시간을 바꿀 수 있어요. (기본 ${widget.period.durationMinutes}분)',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    _PresetChip(
                      key: const Key('csat_restore_duration_button'),
                      label: '공식 ${widget.period.durationMinutes}분',
                      selected: currentParsed == widget.period.durationMinutes,
                      onTap: () => _selectPreset(widget.period.durationMinutes),
                    ),
                    for (final preset in _quickPresets)
                      if (preset != widget.period.durationMinutes)
                        _PresetChip(
                          label: '$preset분',
                          selected: currentParsed == preset,
                          onTap: () => _selectPreset(preset),
                        ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('csat_duration_field'),
                  controller: _controller,
                  style: AppTextStyles.tabular(AppTextStyles.body(context)),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    hintText: '시험 시간 (1~300분)',
                    suffixText: '분',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                if (_validationError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.elementGap),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      border: Border.all(
                        color: palette.textPrimary,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _validationError!,
                      style: AppTextStyles.caption(context).copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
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
                        key: const Key('csat_save_duration_button'),
                        onPressed: _submit,
                        child: const Text('적용'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomPeriodSheet extends StatefulWidget {
  const _CustomPeriodSheet({required this.examName});

  final String examName;

  @override
  State<_CustomPeriodSheet> createState() => _CustomPeriodSheetState();
}

class _CustomPeriodSheetState extends State<_CustomPeriodSheet> {
  static int _customSeq = 0;
  static const List<int> _minutePresets = <int>[20, 30, 50, 60, 90, 120];
  static const List<int> _warningPresets = <int>[0, 5, 10, 15];

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _labelController =
      TextEditingController(text: '직접 추가');
  final TextEditingController _minutesController =
      TextEditingController(text: '60');
  int _warningMinutes = 5;
  String? _validationError;

  @override
  void dispose() {
    _nameController.dispose();
    _labelController.dispose();
    _minutesController.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _validationError = '과목명을 입력해 주세요');
      return;
    }
    final minutes = int.tryParse(_minutesController.text.trim());
    if (minutes == null || minutes < 1 || minutes > 300) {
      setState(() => _validationError = '1분 이상 300분 이하로 입력해 주세요');
      return;
    }

    final rawLabel = _labelController.text.trim();
    final label = rawLabel.isEmpty ? '직접 추가' : rawLabel;
    const startHour = 9;
    const startMinute = 0;
    final totalEnd = (startHour * 60) + startMinute + minutes;
    final endHour = (totalEnd ~/ 60) % 24;
    final endMinute = totalEnd % 60;

    _customSeq += 1;
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(
      CsatPeriod(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}_$_customSeq',
        periodLabel: label,
        subjectName: name,
        startHour: startHour,
        startMinute: startMinute,
        endHour: endHour,
        endMinute: endMinute,
        durationMinutes: minutes,
        warningBeforeMinutes: _warningMinutes,
        detailNote: _warningMinutes > 0
            ? '직접 추가 · 종료 $_warningMinutes분 전 예비령'
            : '직접 추가 · $minutes분 실전 타이머',
        isCustom: true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final currentParsed = int.tryParse(_minutesController.text.trim());

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${widget.examName} 과목 · 시간 직접 추가',
                  style: AppTextStyles.title(context),
                ),
                const SizedBox(height: 6),
                Text(
                  '원하는 과목 이름과 시험 시간(1~300분)을 자유롭게 추가하세요.',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('과목명', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('custom_period_name_field'),
                  controller: _nameController,
                  autofocus: true,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    hintText: '예: 민법 하프 모의고사, 행정법 40제',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text(
                  '교시 · 구분 (선택)',
                  style: AppTextStyles.bodySemiBold(context),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('custom_period_label_field'),
                  controller: _labelController,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  textInputAction: TextInputAction.next,
                  maxLength: 12,
                  decoration: const InputDecoration(
                    hintText: '예: 1교시, 하프',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('시험 시간 (분)', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final preset in _minutePresets)
                      _PresetChip(
                        label: '$preset분',
                        selected: currentParsed == preset,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _minutesController.text = preset.toString();
                            _validationError = null;
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('custom_period_minutes_field'),
                  controller: _minutesController,
                  style: AppTextStyles.tabular(AppTextStyles.body(context)),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    hintText: '직접 입력 (1~300분)',
                    suffixText: '분',
                  ),
                  onChanged: (_) => setState(() => _validationError = null),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Text('예비령 알림', style: AppTextStyles.bodySemiBold(context)),
                const SizedBox(height: AppSpacing.elementGap),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final warn in _warningPresets)
                      _PresetChip(
                        label: warn == 0 ? '없음' : '$warn분 전',
                        selected: _warningMinutes == warn,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() => _warningMinutes = warn);
                        },
                      ),
                  ],
                ),
                if (_validationError != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.elementGap),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      border: Border.all(
                        color: palette.textPrimary,
                        width: 1,
                      ),
                    ),
                    child: Text(
                      _validationError!,
                      style: AppTextStyles.caption(context).copyWith(
                        color: palette.textPrimary,
                        fontWeight: FontWeight.w600,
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
                        key: const Key('save_custom_period_button'),
                        onPressed: _submit,
                        child: const Text('과목 추가'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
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
      color: selected ? palette.primaryTint : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Text(
            label,
            style: AppTextStyles.caption(context).copyWith(
              color: selected ? palette.primary : palette.textBody,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}

class _ManualTimerSection extends StatelessWidget {
  const _ManualTimerSection({
    required this.subjectController,
    required this.minutesController,
    required this.warningMinutes,
    required this.onSelectWarning,
    required this.onSelectMinutes,
    required this.onStartQuick,
    required this.manualPeriods,
    required this.totalManualMinutes,
    required this.settings,
    required this.todayKey,
    required this.onAddManualPeriod,
    required this.onStartSequence,
    required this.onEditDuration,
    required this.onStartPeriod,
    required this.onDeletePeriod,
  });

  static const List<int> _quickMinutes = <int>[25, 50, 60, 80, 100, 120];
  static const List<int> _warningOptions = <int>[0, 5, 10];

  final TextEditingController subjectController;
  final TextEditingController minutesController;
  final int warningMinutes;
  final ValueChanged<int> onSelectWarning;
  final ValueChanged<int> onSelectMinutes;
  final VoidCallback onStartQuick;
  final List<CsatPeriod> manualPeriods;
  final int totalManualMinutes;
  final CsatSettings settings;
  final String todayKey;
  final VoidCallback onAddManualPeriod;
  final VoidCallback onStartSequence;
  final ValueChanged<CsatPeriod> onEditDuration;
  final ValueChanged<CsatPeriod> onStartPeriod;
  final ValueChanged<CsatPeriod> onDeletePeriod;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final currentMin = int.tryParse(minutesController.text.trim());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FlatCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('즉석 수동 타이머', style: AppTextStyles.title(context)),
              const SizedBox(height: 4),
              Text(
                '원하는 과목과 시간을 직접 정해 바로 실전 카운트다운을 시작하세요.',
                style: AppTextStyles.caption(context),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              TextField(
                key: const Key('manual_quick_subject_field'),
                controller: subjectController,
                decoration: const InputDecoration(
                  labelText: '과목명 (선택)',
                  hintText: '예: 모의고사 1회, 기출 하프',
                ),
              ),
              const SizedBox(height: AppSpacing.elementGap),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final m in _quickMinutes)
                    _PresetChip(
                      key: Key('manual_quick_min_$m'),
                      label: '$m분',
                      selected: currentMin == m,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onSelectMinutes(m);
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.elementGap),
              TextField(
                key: const Key('manual_quick_minutes_field'),
                controller: minutesController,
                keyboardType: TextInputType.number,
                inputFormatters: <TextInputFormatter>[
                  FilteringTextInputFormatter.digitsOnly,
                ],
                decoration: const InputDecoration(
                  labelText: '직접 시간 입력 (1 ~ 300분)',
                ),
              ),
              const SizedBox(height: AppSpacing.elementGap),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final w in _warningOptions)
                    _PresetChip(
                      label: w == 0 ? '예비령 없음' : '$w분 전 예비령',
                      selected: warningMinutes == w,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        onSelectWarning(w);
                      },
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              FilledButton.icon(
                key: const Key('manual_quick_start_button'),
                onPressed: onStartQuick,
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text('수동 타이머 바로 시작'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '내 수동 시간표 (${manualPeriods.length})',
                style: AppTextStyles.title(context),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              key: const Key('manual_add_period_button'),
              onPressed: onAddManualPeriod,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 40),
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              child: const Text('+ 수동 교시 추가'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (manualPeriods.isNotEmpty) ...<Widget>[
          FilledButton.icon(
            key: const Key('manual_start_sequence_button'),
            onPressed: onStartSequence,
            icon: const Icon(Icons.playlist_play_rounded, size: 20),
            label: Text(
              '1~${manualPeriods.length}교시 자동 연속 시작 (총 $totalManualMinutes분)',
            ),
          ),
          const SizedBox(height: AppSpacing.elementGap),
          for (var i = 0; i < manualPeriods.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(height: AppSpacing.elementGap),
            _CsatPeriodCard(
              period: manualPeriods[i],
              effectiveMinutes: settings.durationMinutesFor(manualPeriods[i]),
              completedToday:
                  settings.isCompletedOn(todayKey, manualPeriods[i].id),
              onEditDuration: () => onEditDuration(manualPeriods[i]),
              onStartTimer: () => onStartPeriod(manualPeriods[i]),
              onDeleteCustom: () => onDeletePeriod(manualPeriods[i]),
            ),
          ],
        ] else
          FlatCard(
            child: Text(
              '내가 원하는 교시들을 추가하면 1교시부터 마지막 교시까지 자동으로 이어서 타이머가 실행됩니다.',
              style: AppTextStyles.body(context).copyWith(
                color: palette.textSecondary,
              ),
            ),
          ),
      ],
    );
  }
}
