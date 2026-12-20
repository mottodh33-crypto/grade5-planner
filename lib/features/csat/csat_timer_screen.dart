import 'dart:async';
import 'dart:math' as math;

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
import '../../widgets/focus_pin_info_dialog.dart';
import '../../widgets/ios_dnd_guide_sheet.dart';
import '../../widgets/progress_bar.dart';

/// 공식 시험 교시별 카운트다운, 1교시→마지막교시 자동 연속 실행, 고사실 가상 시계, 예비령 알림,
/// 방해금지 모드(DND) 자동 제어 및 앱 이탈 자동 일시정지를 지원하는 전체 화면 시험 타이머.
class CsatTimerScreen extends StatefulWidget {
  const CsatTimerScreen({
    super.key,
    required this.period,
    required this.durationMinutes,
    required this.autoDndEnabled,
    required this.onSaveSession,
    this.dndService,
    this.wakeService,
    this.focusLockService,
    this.keepScreenOn = true,
    this.clock,
    this.examTitle,
    this.periodSequence,
    this.initialSequenceIndex = 0,
    this.onSavePeriodInSequence,
  });

  final CsatPeriod period;
  final int durationMinutes;
  final bool autoDndEnabled;
  final Future<void> Function(int elapsedSeconds) onSaveSession;
  final DndService? dndService;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final bool keepScreenOn;
  final DateTime Function()? clock;
  final String? examTitle;
  final List<({CsatPeriod period, int durationMinutes})>? periodSequence;
  final int initialSequenceIndex;
  final Future<void> Function(CsatPeriod period, int elapsedSeconds)?
      onSavePeriodInSequence;

  @override
  State<CsatTimerScreen> createState() => _CsatTimerScreenState();
}

class _CsatTimerScreenState extends State<CsatTimerScreen>
    with WidgetsBindingObserver {
  Timer? _uiTicker;
  Timer? _transitionTicker;
  Duration _accumulated = Duration.zero;
  DateTime? _runningStartedAt;
  bool _wasAutoPausedOnExit = false;
  bool _showAutoPausedBanner = false;
  bool _zeroSecondHint = false;
  bool _warningVibrated = false;
  bool _isFinished = false;
  bool _isSaving = false;
  bool _isInTransition = false;
  int _transitionSecondsLeft = 10;
  late int _currentIndex;

  DndAvailability _dndAvailability = DndAvailability.unsupported;
  bool _dndActive = false;
  bool _pinningSupported = false;
  bool _isAppPinned = false;
  int _exitCount = 0;

  DndService get _dnd => widget.dndService ?? const PlatformDndService();

  ScreenWakeService get _wake =>
      widget.wakeService ?? const PlatformScreenWakeService();

  FocusLockService get _focusLock =>
      widget.focusLockService ?? const PlatformFocusLockService();

  bool get _hasSequence =>
      widget.periodSequence != null && widget.periodSequence!.length > 1;

  List<({CsatPeriod period, int durationMinutes})> get _sequence =>
      widget.periodSequence ??
      <({CsatPeriod period, int durationMinutes})>[
        (period: widget.period, durationMinutes: widget.durationMinutes),
      ];

  bool get _isLastInSequence =>
      !_hasSequence || _currentIndex >= _sequence.length - 1;

  CsatPeriod get _activePeriod =>
      _hasSequence ? _sequence[_currentIndex].period : widget.period;

  int get _effectiveMinutes {
    if (_hasSequence) {
      final mins = _sequence[_currentIndex].durationMinutes;
      return mins > 0 ? mins : _activePeriod.durationMinutes;
    }
    return widget.durationMinutes > 0
        ? widget.durationMinutes
        : widget.period.durationMinutes;
  }

  int get _totalSeconds => _effectiveMinutes * 60;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  bool get _isRunning =>
      _runningStartedAt != null && !_isFinished && !_isInTransition;

  Duration get _currentElapsed {
    final started = _runningStartedAt;
    final raw = started == null
        ? _accumulated
        : () {
            final delta = _now().difference(started);
            return delta.isNegative ? _accumulated : _accumulated + delta;
          }();
    final maxDuration = Duration(seconds: _totalSeconds);
    return raw > maxDuration ? maxDuration : raw;
  }

  @override
  void initState() {
    super.initState();
    _currentIndex = _hasSequence
        ? widget.initialSequenceIndex.clamp(0, _sequence.length - 1)
        : 0;
    WidgetsBinding.instance.addObserver(this);
    _runningStartedAt = _now();
    _uiTicker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && _isRunning) {
        setState(_evaluateMilestones);
      }
    });
    unawaited(_syncDnd(refreshAvailability: true));
    unawaited(_syncWakeLock());
    unawaited(_initFocusPinState());
  }

  Future<void> _initFocusPinState() async {
    final supported = await _focusLock.isPinningSupported();
    final pinned = supported ? await _focusLock.isPinned() : false;
    if (!mounted) return;
    setState(() {
      _pinningSupported = supported;
      _isAppPinned = pinned;
    });
  }

  Future<void> _refreshPinnedState() async {
    if (!_pinningSupported) return;
    final pinned = await _focusLock.isPinned();
    if (!mounted || pinned == _isAppPinned) return;
    setState(() => _isAppPinned = pinned);
  }

  void _releaseAppPinning() {
    if (_isAppPinned) {
      _isAppPinned = false;
      unawaited(_focusLock.stopPinning());
    }
  }

  Future<void> _toggleAppPinning() async {
    if (_isSaving) return;
    HapticFeedback.selectionClick();
    if (!_pinningSupported) {
      await showFocusAppPinInfoDialog(context, strictMode: true);
      return;
    }
    if (_isAppPinned) {
      await _focusLock.stopPinning();
      if (!mounted) return;
      setState(() => _isAppPinned = false);
      return;
    }
    final started = await _focusLock.startPinning();
    if (!mounted) return;
    setState(() => _isAppPinned = started);
  }

  Future<void> _syncWakeLock() async {
    final shouldKeep = widget.keepScreenOn && _isRunning && !_isSaving;
    await _wake.setKeepScreenOn(shouldKeep);
  }

  @override
  void dispose() {
    _uiTicker?.cancel();
    _transitionTicker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_wake.setKeepScreenOn(false));
    _releaseAppPinning();
    if (_dndActive) {
      _dndActive = false;
      unawaited(_dnd.restoreDnd());
    }
    super.dispose();
  }

  void _evaluateMilestones() {
    final elapsedSec = _currentElapsed.inSeconds;
    final remainingSec = _totalSeconds - elapsedSec;

    if (remainingSec <= 0) {
      _accumulated = Duration(seconds: _totalSeconds);
      _runningStartedAt = null;
      HapticFeedback.heavyImpact();
      if (_dndActive) {
        _dndActive = false;
        unawaited(_dnd.restoreDnd());
      }
      if (!_isLastInSequence) {
        unawaited(_completeCurrentAndEnterTransition(_totalSeconds));
      } else {
        _isFinished = true;
      }
      return;
    }

    final warningSec = _activePeriod.warningBeforeMinutes * 60;
    if (warningSec > 0 &&
        _totalSeconds > warningSec &&
        remainingSec <= warningSec &&
        !_warningVibrated) {
      _warningVibrated = true;
      HapticFeedback.heavyImpact();
    }
  }

  Future<void> _savePeriodRecord(CsatPeriod period, int seconds) async {
    if (widget.onSavePeriodInSequence != null) {
      await widget.onSavePeriodInSequence!(period, seconds);
    } else {
      await widget.onSaveSession(seconds);
    }
  }

  Future<void> _completeCurrentAndEnterTransition(int elapsedSeconds) async {
    if (_isInTransition || _isSaving) return;
    final completedPeriod = _activePeriod;
    if (elapsedSeconds > 0) {
      await _savePeriodRecord(completedPeriod, elapsedSeconds);
    }
    if (!mounted) return;
    _transitionTicker?.cancel();
    setState(() {
      _isInTransition = true;
      _transitionSecondsLeft = 10;
    });
    _transitionTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || !_isInTransition) return;
      if (_transitionSecondsLeft <= 1) {
        _advanceToNextPeriod();
      } else {
        setState(() {
          _transitionSecondsLeft -= 1;
        });
      }
    });
  }

  Future<void> _skipToNextPeriod() async {
    if (_isSaving || _isLastInSequence || _isInTransition) return;
    HapticFeedback.lightImpact();
    final elapsedSec = _currentElapsed.inSeconds;
    final shouldRestoreDnd = _dndActive;
    setState(() {
      _accumulated = _currentElapsed;
      _runningStartedAt = null;
      _dndActive = false;
    });
    if (shouldRestoreDnd) {
      unawaited(_dnd.restoreDnd());
    }
    await _completeCurrentAndEnterTransition(elapsedSec);
  }

  void _advanceToNextPeriod() {
    if (!mounted || _isLastInSequence) return;
    _transitionTicker?.cancel();
    HapticFeedback.mediumImpact();
    setState(() {
      _currentIndex += 1;
      _accumulated = Duration.zero;
      _runningStartedAt = _now();
      _warningVibrated = false;
      _isFinished = false;
      _isInTransition = false;
      _showAutoPausedBanner = false;
      _zeroSecondHint = false;
    });
    unawaited(_syncDnd(refreshAvailability: true));
    unawaited(_syncWakeLock());
  }

  Future<void> _finishSequenceDuringTransition() async {
    _transitionTicker?.cancel();
    _releaseAppPinning();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text('연속 시험 기록 완료', style: AppTextStyles.title(dialogContext)),
          content: Text(
            '${widget.examTitle ?? ''} ${_currentIndex + 1}교시까지 응시 기록을 저장했어요.',
            key: const Key('csat_complete_message'),
            style: AppTextStyles.body(dialogContext),
          ),
          actions: <Widget>[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('csat_complete_confirm_button'),
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('확인'),
              ),
            ),
          ],
        );
      },
    );
    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _syncDnd({bool refreshAvailability = false}) async {
    final service = _dnd;
    if (refreshAvailability) {
      final availability = await service.getAvailability();
      if (!mounted) return;
      setState(() => _dndAvailability = availability);
    }

    final shouldActivate = widget.autoDndEnabled &&
        _dndAvailability == DndAvailability.granted &&
        _isRunning &&
        !_isSaving;

    if (shouldActivate) {
      if (!_dndActive) {
        final enabled = await service.enableDnd();
        if (mounted && _isRunning && !_isSaving) {
          setState(() => _dndActive = enabled);
        } else if (enabled) {
          await service.restoreDnd();
        }
      }
    } else if (_dndActive) {
      await service.restoreDnd();
      if (mounted) {
        setState(() => _dndActive = false);
      }
    }
  }

  Future<void> _openDndSettings() async {
    HapticFeedback.lightImpact();
    await _dnd.openPolicyAccessSettings();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_isRunning) {
        setState(() {
          _accumulated = _currentElapsed;
          _runningStartedAt = null;
          _wasAutoPausedOnExit = true;
          _exitCount += 1;
          _dndActive = false;
        });
        unawaited(_dnd.restoreDnd());
      }
      unawaited(_wake.setKeepScreenOn(false));
    } else if (state == AppLifecycleState.resumed) {
      if (_wasAutoPausedOnExit && mounted) {
        setState(() {
          _wasAutoPausedOnExit = false;
          _showAutoPausedBanner = true;
        });
      }
      unawaited(_syncDnd(refreshAvailability: true));
      unawaited(_syncWakeLock());
      unawaited(_refreshPinnedState());
    }
  }

  void _togglePauseResume() {
    if (_isSaving || _isFinished) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (_isRunning) {
        _accumulated = _currentElapsed;
        _runningStartedAt = null;
      } else {
        _runningStartedAt = _now();
        _showAutoPausedBanner = false;
        _zeroSecondHint = false;
      }
    });
    unawaited(_syncDnd());
    unawaited(_syncWakeLock());
  }

  Future<void> _finishAndSave() async {
    if (_isSaving) return;
    final elapsedSeconds = _currentElapsed.inSeconds;
    if (elapsedSeconds <= 0) {
      HapticFeedback.lightImpact();
      setState(() {
        _zeroSecondHint = true;
      });
      return;
    }

    HapticFeedback.lightImpact();
    final shouldRestoreDnd = _dndActive;
    _releaseAppPinning();
    setState(() {
      _accumulated = _currentElapsed;
      _runningStartedAt = null;
      _isSaving = true;
      _showAutoPausedBanner = false;
      _zeroSecondHint = false;
      _dndActive = false;
    });
    unawaited(_wake.setKeepScreenOn(false));
    if (shouldRestoreDnd) {
      unawaited(_dnd.restoreDnd());
    }

    await _savePeriodRecord(_activePeriod, elapsedSeconds);
    if (!mounted) return;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text(
            _hasSequence ? '전체 시험 실전 기록 완료' : '실전 기록 저장 완료',
            style: AppTextStyles.title(dialogContext),
          ),
          content: Text(
            '${_activePeriod.periodLabel} ${_activePeriod.subjectName} ${formatFocusKoreanDuration(elapsedSeconds)} 응시 완료!',
            key: const Key('csat_complete_message'),
            style: AppTextStyles.tabular(AppTextStyles.body(dialogContext)),
          ),
          actions: <Widget>[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('csat_complete_confirm_button'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  Navigator.of(dialogContext).pop();
                },
                child: const Text('확인'),
              ),
            ),
          ],
        );
      },
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleExitRequest() async {
    if (_isSaving) return;
    if (_currentElapsed.inSeconds <= 0) {
      _releaseAppPinning();
      if (_dndActive) {
        _dndActive = false;
        unawaited(_dnd.restoreDnd());
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
      return;
    }

    HapticFeedback.lightImpact();
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final palette = AppPalette.of(dialogContext);
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text('저장하지 않고 나갈까요?', style: AppTextStyles.title(dialogContext)),
          content: Text(
            '지금 나가면 현재 응시 중인 수능 타이머 기록은 저장되지 않습니다.',
            style: AppTextStyles.body(dialogContext),
          ),
          actions: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('계속 응시'),
                  ),
                ),
                const SizedBox(width: AppSpacing.elementGap),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(true),
                    style: FilledButton.styleFrom(
                      backgroundColor: palette.textPrimary,
                      foregroundColor: palette.surface,
                    ),
                    child: const Text('나가기'),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (shouldLeave == true && mounted) {
      _releaseAppPinning();
      if (_dndActive) {
        _dndActive = false;
        unawaited(_dnd.restoreDnd());
      }
      if (mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final elapsed = _currentElapsed;
    final elapsedSeconds = elapsed.inSeconds;
    final remainingSeconds = math.max(0, _totalSeconds - elapsedSeconds);
    final warningSeconds = _activePeriod.warningBeforeMinutes * 60;
    final showWarningBanner = !_isFinished &&
        !_isInTransition &&
        warningSeconds > 0 &&
        _totalSeconds > warningSeconds &&
        remainingSeconds > 0 &&
        remainingSeconds <= warningSeconds;
    final progress = _totalSeconds == 0
        ? 0.0
        : (elapsedSeconds / _totalSeconds).clamp(0.0, 1.0);

    final String statusLabel;
    if (_isInTransition) {
      statusLabel = '다음 교시 대기';
    } else if (_isFinished) {
      statusLabel = '시험 종료';
    } else if (_isRunning) {
      statusLabel = '실전 응시 중';
    } else {
      statusLabel = '일시정지됨';
    }

    final nextItem = (!_isLastInSequence && _hasSequence)
        ? _sequence[_currentIndex + 1]
        : null;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleExitRequest();
      },
      child: Scaffold(
        backgroundColor: palette.background,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      AppSpacing.elementGap,
                      AppSpacing.screenHorizontal,
                      0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    '${_activePeriod.periodLabel} · ${_activePeriod.subjectName}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.title(context),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${_activePeriod.timeRangeLabel} · $_effectiveMinutes분 타이머',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.tabular(
                                      AppTextStyles.caption(context),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: _isAppPinned
                                  ? palette.primaryTint
                                  : palette.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              clipBehavior: Clip.hardEdge,
                              child: InkWell(
                                key: const Key('csat_app_pin_toggle'),
                                onTap: _isSaving ? null : _toggleAppPinning,
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                                child: Container(
                                  height: 32,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.pill),
                                    border: Border.all(
                                      color: _isAppPinned
                                          ? palette.primary
                                          : palette.border,
                                      width: 1,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        Icons.phonelink_lock_rounded,
                                        size: 13.5,
                                        color: _isAppPinned
                                            ? palette.primary
                                            : palette.textSecondary,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        _isAppPinned ? '잠금 ON' : '앱 잠금',
                                        style: AppTextStyles.caption(context)
                                            .copyWith(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: _isAppPinned
                                              ? palette.primary
                                              : palette.textBody,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            IconButton(
                              key: const Key('csat_timer_close_button'),
                              onPressed: _handleExitRequest,
                              tooltip: '닫기',
                              constraints: const BoxConstraints(
                                minWidth: 44,
                                minHeight: 44,
                              ),
                              icon: Icon(
                                Icons.close,
                                color: palette.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.elementGap),
                        if (_hasSequence) ...<Widget>[
                          Container(
                            key: const Key('csat_sequence_progress_bar'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                            ),
                            child: Row(
                              children: <Widget>[
                                Text(
                                  '${_currentIndex + 1} / ${_sequence.length} 교시',
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context).copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: palette.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Row(
                                    children: <Widget>[
                                      for (var i = 0;
                                          i < _sequence.length;
                                          i++) ...<Widget>[
                                        if (i > 0) const SizedBox(width: 4),
                                        Expanded(
                                          child: Container(
                                            height: 5,
                                            decoration: BoxDecoration(
                                              color: i <= _currentIndex
                                                  ? palette.primary
                                                  : palette.border,
                                              borderRadius:
                                                  BorderRadius.circular(3),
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
                        ],
                        _CsatDndBanner(
                          availability: _dndAvailability,
                          autoDndEnabled: widget.autoDndEnabled,
                          dndActive: _dndActive,
                          onOpenSettings: _openDndSettings,
                        ),
                        if (showWarningBanner) ...<Widget>[
                          const SizedBox(height: AppSpacing.elementGap),
                          Container(
                            key: const Key('csat_warning_banner'),
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.primaryTint,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                              border: Border.all(
                                color: palette.primary,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.notifications_active_outlined,
                                  size: 18,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: AppSpacing.elementGap),
                                Expanded(
                                child: Text(
                                  '예비령 · 종료 ${_activePeriod.warningBeforeMinutes}분 전입니다. OMR 마킹을 점검하세요.',
                                  style: AppTextStyles.caption(context).copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        if (_showAutoPausedBanner) ...<Widget>[
                          const SizedBox(height: AppSpacing.elementGap),
                          Container(
                            key: const Key('csat_auto_paused_banner'),
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.surface,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                              border: Border.all(
                                color: palette.primary,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.pause_circle_outline,
                                  size: 18,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: AppSpacing.elementGap),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: <Widget>[
                                      Text(
                                        '앱을 벗어나 타이머가 자동 일시정지되었습니다. 계속하려면 재개해 주세요.',
                                        style: AppTextStyles.caption(context)
                                            .copyWith(
                                          color: palette.textPrimary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      if (_exitCount > 0) ...<Widget>[
                                        const SizedBox(height: 3),
                                        Text(
                                          '시험 이탈 $_exitCount회',
                                          key: const Key(
                                            'csat_distraction_summary',
                                          ),
                                          style: AppTextStyles.tabular(
                                            AppTextStyles.caption(context)
                                                .copyWith(
                                              fontSize: 11,
                                              color: palette.primary,
                                              fontWeight: FontWeight.w700,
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
                        ],
                        if (_isFinished) ...<Widget>[
                          const SizedBox(height: AppSpacing.elementGap),
                          Container(
                            key: const Key('csat_finished_banner'),
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: palette.primaryTint,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.control),
                              border: Border.all(
                                color: palette.primary,
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: <Widget>[
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                  color: palette.primary,
                                ),
                                const SizedBox(width: AppSpacing.elementGap),
                                Expanded(
                                  child: Text(
                                    '시험 시간이 종료되었습니다! 저장 버튼을 눌러 기록을 남겨 주세요.',
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      color: palette.textPrimary,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(
                          AppSpacing.screenHorizontal,
                        ),
                        child: _isInTransition && nextItem != null
                            ? FlatCard(
                                key: const Key('csat_transition_banner'),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.cardPadding,
                                  vertical: 28,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Text(
                                      '${_activePeriod.periodLabel} ${_activePeriod.subjectName} 완료',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.title(context),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '다음: ${nextItem.period.periodLabel} ${nextItem.period.subjectName} (${nextItem.durationMinutes}분)',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.bodySemiBold(context)
                                          .copyWith(color: palette.primary),
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      '$_transitionSecondsLeft초 후 자동 시작',
                                      style: AppTextStyles.tabular(
                                        AppTextStyles.displayNumeric(context)
                                            .copyWith(fontSize: 30),
                                      ),
                                    ),
                                    const SizedBox(height: 20),
                                    SizedBox(
                                      width: double.infinity,
                                      child: FilledButton(
                                        key: const Key(
                                          'csat_start_next_period_button',
                                        ),
                                        onPressed: _advanceToNextPeriod,
                                        child: const Text('다음 교시 바로 시작'),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      width: double.infinity,
                                      child: OutlinedButton(
                                        onPressed:
                                            _finishSequenceDuringTransition,
                                        child: const Text('여기서 시험 종료'),
                                      ),
                                    ),
                                  ],
                                ),
                              )
                            : FlatCard(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.cardPadding,
                                  vertical: 28,
                                ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Wrap(
                                alignment: WrapAlignment.center,
                                spacing: 8,
                                runSpacing: 8,
                                children: <Widget>[
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _isRunning
                                          ? palette.primaryTint
                                          : palette.background,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                    ),
                                    child: Text(
                                      statusLabel,
                                      style: AppTextStyles.caption(context)
                                          .copyWith(
                                        color: _isRunning
                                            ? palette.primary
                                            : palette.textSecondary,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.background,
                                      borderRadius: BorderRadius.circular(
                                        AppRadius.pill,
                                      ),
                                      border: Border.all(
                                        color: palette.border,
                                        width: 1,
                                      ),
                                    ),
                                    child: Text(
                                      '수능 시계 ${_activePeriod.virtualClockLabel(elapsed, effectiveMinutes: _effectiveMinutes)}',
                                      key: const Key('csat_virtual_clock'),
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
                              const SizedBox(height: AppSpacing.sectionGap),
                              Text('남은 시간', style: AppTextStyles.caption(context)),
                              const SizedBox(height: 6),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  formatFocusHms(remainingSeconds),
                                  key: const Key('csat_remaining_time'),
                                  style: AppTextStyles.displayNumeric(context)
                                      .copyWith(
                                    fontSize: 48,
                                    color: _isRunning
                                        ? palette.textPrimary
                                        : palette.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sectionGap),
                              StudyProgressBar(progress: progress),
                              const SizedBox(height: AppSpacing.elementGap),
                              Text(
                                '경과 ${formatFocusHms(elapsedSeconds)} · 전체 $_effectiveMinutes분',
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context),
                                ),
                              ),
                              if (_zeroSecondHint) ...<Widget>[
                                const SizedBox(height: AppSpacing.elementGap),
                                Text(
                                  '1초 이상 응시한 뒤 저장할 수 있어요.',
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    color: palette.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!_isInTransition)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.screenHorizontal,
                        AppSpacing.elementGap,
                        AppSpacing.screenHorizontal,
                        20,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          if (_hasSequence && !_isLastInSequence) ...<Widget>[
                            OutlinedButton(
                              key: const Key('csat_skip_to_next_button'),
                              onPressed: _isSaving ? null : _skipToNextPeriod,
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                              ),
                              child: Text(
                                '다음 교시로 (${nextItem?.period.periodLabel ?? ''} ${nextItem?.period.subjectName ?? ''})',
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                          Row(
                            children: <Widget>[
                              Expanded(
                                child: OutlinedButton(
                                  key: const Key('csat_pause_resume_button'),
                                  onPressed: (_isSaving || _isFinished)
                                      ? null
                                      : _togglePauseResume,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(_isRunning ? '일시정지' : '재개'),
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.elementGap),
                              Expanded(
                                child: FilledButton(
                                  key: const Key('csat_finish_save_button'),
                                  onPressed:
                                      _isSaving ? null : _finishAndSave,
                                  style: FilledButton.styleFrom(
                                    minimumSize: const Size(0, 52),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                    ),
                                  ),
                                  child: const FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text('시험 종료 및 저장'),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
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

class _CsatDndBanner extends StatelessWidget {
  const _CsatDndBanner({
    required this.availability,
    required this.autoDndEnabled,
    required this.dndActive,
    required this.onOpenSettings,
  });

  final DndAvailability availability;
  final bool autoDndEnabled;
  final bool dndActive;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final String message;
    final bool highlightBorder;
    final bool showPermissionAction;
    final bool showIosGuideAction =
        autoDndEnabled && availability == DndAvailability.unsupported;

    if (!autoDndEnabled) {
      message = '방해금지 자동 전환이 꺼져 있습니다';
      highlightBorder = false;
      showPermissionAction = false;
    } else if (availability == DndAvailability.granted) {
      message = dndActive
          ? '방해금지 모드 자동 작동 중 (일시정지·종료 시 자동 해제)'
          : '타이머 재개 시 방해금지 모드가 자동으로 켜집니다';
      highlightBorder = dndActive;
      showPermissionAction = false;
    } else if (availability == DndAvailability.needsPermission) {
      message = '방해금지 권한을 허용하면 시험 중 알림이 자동 차단됩니다';
      highlightBorder = false;
      showPermissionAction = true;
    } else {
      message = '집중을 위해 폰 상단 바에서 방해금지 모드를 켜보세요';
      highlightBorder = false;
      showPermissionAction = false;
    }

    return Container(
      key: const Key('csat_timer_dnd_banner'),
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: highlightBorder ? palette.primaryTint : palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.control),
        border: Border.all(
          color: highlightBorder ? palette.primary : palette.border,
          width: 1,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            Icons.do_not_disturb_on_outlined,
            size: 18,
            color: palette.primary,
          ),
          const SizedBox(width: AppSpacing.elementGap),
          Expanded(
            child: Text(
              message,
              style: AppTextStyles.caption(context).copyWith(
                color: highlightBorder
                    ? palette.textPrimary
                    : palette.textSecondary,
                fontWeight: highlightBorder ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ),
          if (showPermissionAction) ...<Widget>[
            const SizedBox(width: 8),
            Material(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              child: InkWell(
                key: const Key('csat_timer_dnd_permission_button'),
                onTap: onOpenSettings,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    '권한 설정',
                    style: AppTextStyles.caption(context).copyWith(
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (showIosGuideAction) ...<Widget>[
            const SizedBox(width: 8),
            Material(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              clipBehavior: Clip.hardEdge,
              child: InkWell(
                key: const Key('csat_timer_ios_dnd_guide_button'),
                onTap: () => showIosAutoDndGuideSheet(context),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  child: Text(
                    'iOS 설정 가이드',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
