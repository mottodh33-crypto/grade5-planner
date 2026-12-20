import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/study_subject.dart';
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

/// 한 번의 일시정지 없이 연속 집중한 시작·종료 시각 구간.
class FocusTimeSegment {
  const FocusTimeSegment({
    required this.start,
    required this.end,
  });

  final DateTime start;
  final DateTime end;
}

/// 하단 탭·배너 없이 집중만 돕는 전체 화면 순공 타이머.
///
/// 특수 권한 없이 Flutter의 [WidgetsBindingObserver]로 앱 이탈을 감지하여
/// 백그라운드/다른 앱 전환 시 즉시 타이머를 자동 일시정지하며,
/// Android 기기에서는 방해금지 접근 권한 허용 시 타이머 중 자동으로 DND를 켜고 복구한다.
class FocusTimerScreen extends StatefulWidget {
  const FocusTimerScreen({
    super.key,
    required this.subject,
    required this.onSaveFocus,
    this.clock,
    this.dndService,
    this.wakeService,
    this.focusLockService,
    this.autoDndEnabled = true,
    this.onAutoDndChanged,
    this.strictExitPause = true,
    this.keepScreenOn = true,
    this.onStrictExitPauseChanged,
    this.onKeepScreenOnChanged,
    this.onShareAfterFinish,
  });

  final StudySubject subject;
  final Future<void> Function(
    int elapsedSeconds,
    List<FocusTimeSegment> segments,
  ) onSaveFocus;
  final DateTime Function()? clock;
  final DndService? dndService;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final bool autoDndEnabled;
  final Future<void> Function(bool enabled)? onAutoDndChanged;
  final bool strictExitPause;
  final bool keepScreenOn;
  final Future<void> Function(bool strict)? onStrictExitPauseChanged;
  final Future<void> Function(bool keepOn)? onKeepScreenOnChanged;
  final VoidCallback? onShareAfterFinish;

  @override
  State<FocusTimerScreen> createState() => _FocusTimerScreenState();
}

class _FocusTimerScreenState extends State<FocusTimerScreen>
    with WidgetsBindingObserver {
  Timer? _uiTicker;
  Duration _accumulated = Duration.zero;
  DateTime? _runningStartedAt;
  final List<FocusTimeSegment> _completedSegments = <FocusTimeSegment>[];
  bool _wasAutoPausedOnExit = false;
  bool _showAutoPausedBanner = false;
  bool _zeroSecondHint = false;
  bool _isSaving = false;

  void _closeCurrentSegment(DateTime endedAt) {
    final startedAt = _runningStartedAt;
    if (startedAt != null && !endedAt.isBefore(startedAt)) {
      _completedSegments.add(FocusTimeSegment(start: startedAt, end: endedAt));
    }
  }

  DndAvailability _dndAvailability = DndAvailability.unsupported;
  bool _dndActive = false;
  late bool _autoDndEnabled;
  late bool _strictExitPause;
  late bool _keepScreenOn;
  bool _oledDeskClockMode = false;
  bool _pinningSupported = false;
  bool _isAppPinned = false;
  int _exitCount = 0;
  DateTime? _exitedAt;
  Duration _totalAwayDuration = Duration.zero;

  DndService get _dnd => widget.dndService ?? const PlatformDndService();

  ScreenWakeService get _wake =>
      widget.wakeService ?? const PlatformScreenWakeService();

  FocusLockService get _focusLock =>
      widget.focusLockService ?? const PlatformFocusLockService();

  DateTime _now() => (widget.clock ?? DateTime.now)();

  bool get _isRunning => _runningStartedAt != null;

  Duration get _currentElapsed {
    final started = _runningStartedAt;
    if (started == null) {
      return _accumulated;
    }
    final delta = _now().difference(started);
    if (delta.isNegative) {
      return _accumulated;
    }
    return _accumulated + delta;
  }

  @override
  void initState() {
    super.initState();
    _autoDndEnabled = widget.autoDndEnabled;
    _strictExitPause = widget.strictExitPause;
    _keepScreenOn = widget.keepScreenOn;
    WidgetsBinding.instance.addObserver(this);
    _runningStartedAt = _now();
    _uiTicker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted && _isRunning) {
        setState(() {});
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

  @override
  void didUpdateWidget(covariant FocusTimerScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.autoDndEnabled != oldWidget.autoDndEnabled &&
        _autoDndEnabled != widget.autoDndEnabled) {
      _autoDndEnabled = widget.autoDndEnabled;
      unawaited(_syncDnd());
    }
    if (widget.strictExitPause != oldWidget.strictExitPause &&
        _strictExitPause != widget.strictExitPause) {
      _strictExitPause = widget.strictExitPause;
    }
    if (widget.keepScreenOn != oldWidget.keepScreenOn &&
        _keepScreenOn != widget.keepScreenOn) {
      _keepScreenOn = widget.keepScreenOn;
      unawaited(_syncWakeLock());
    }
  }

  @override
  void dispose() {
    _uiTicker?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_wake.setKeepScreenOn(false));
    _releaseAppPinning();
    if (_dndActive) {
      _dndActive = false;
      unawaited(_dnd.restoreDnd());
    }
    super.dispose();
  }

  Future<void> _syncWakeLock() async {
    final shouldKeep = _keepScreenOn && _isRunning && !_isSaving;
    await _wake.setKeepScreenOn(shouldKeep);
  }

  Future<void> _toggleStrictMode() async {
    if (_isSaving) return;
    final next = !_strictExitPause;
    HapticFeedback.selectionClick();
    setState(() => _strictExitPause = next);
    await widget.onStrictExitPauseChanged?.call(next);
  }

  Future<void> _toggleKeepScreenOn() async {
    if (_isSaving) return;
    final next = !_keepScreenOn;
    HapticFeedback.selectionClick();
    setState(() => _keepScreenOn = next);
    await _syncWakeLock();
    await widget.onKeepScreenOnChanged?.call(next);
  }

  void _enterOledDeskClock() {
    HapticFeedback.lightImpact();
    setState(() => _oledDeskClockMode = true);
  }

  Future<void> _toggleAppPinning() async {
    if (_isSaving) return;
    HapticFeedback.selectionClick();
    if (!_pinningSupported) {
      await showFocusAppPinInfoDialog(
        context,
        strictMode: _strictExitPause,
      );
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

  Future<void> _syncDnd({bool refreshAvailability = false}) async {
    final service = _dnd;
    if (refreshAvailability) {
      final availability = await service.getAvailability();
      if (!mounted) return;
      setState(() => _dndAvailability = availability);
    }

    final shouldActivate = _autoDndEnabled &&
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

  Future<void> _toggleAutoDnd() async {
    if (_isSaving) return;
    final next = !_autoDndEnabled;
    HapticFeedback.selectionClick();
    setState(() => _autoDndEnabled = next);
    await widget.onAutoDndChanged?.call(next);
    await _syncDnd(refreshAvailability: next);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      if (_isRunning) {
        if (_strictExitPause) {
          final now = _now();
          setState(() {
            _accumulated = _currentElapsed;
            _closeCurrentSegment(now);
            _runningStartedAt = null;
            _wasAutoPausedOnExit = true;
            _exitCount += 1;
            _exitedAt = now;
            _dndActive = false;
          });
          unawaited(_dnd.restoreDnd());
          unawaited(_wake.setKeepScreenOn(false));
        } else {
          // 절전 연속 측정 모드: 화면 잠금·앱 이탈에도 타임스탬프를 계속 유지한다.
          unawaited(_wake.setKeepScreenOn(false));
        }
      }
    } else if (state == AppLifecycleState.resumed) {
      if (_exitedAt != null) {
        final away = _now().difference(_exitedAt!);
        if (!away.isNegative) {
          _totalAwayDuration += away;
        }
        _exitedAt = null;
      }
      if (_strictExitPause && _wasAutoPausedOnExit && mounted) {
        setState(() {
          _wasAutoPausedOnExit = false;
          _showAutoPausedBanner = true;
        });
      } else if (mounted) {
        setState(() {});
      }
      unawaited(_syncDnd(refreshAvailability: true));
      unawaited(_syncWakeLock());
      unawaited(_refreshPinnedState());
    }
  }

  void _togglePauseResume() {
    if (_isSaving) return;
    HapticFeedback.lightImpact();
    setState(() {
      if (_isRunning) {
        final now = _now();
        _accumulated = _currentElapsed;
        _closeCurrentSegment(now);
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
    final now = _now();
    _releaseAppPinning();
    setState(() {
      _accumulated = _currentElapsed;
      _closeCurrentSegment(now);
      _runningStartedAt = null;
      _isSaving = true;
      _showAutoPausedBanner = false;
      _zeroSecondHint = false;
      _dndActive = false;
    });
    if (shouldRestoreDnd) {
      unawaited(_dnd.restoreDnd());
    }
    unawaited(_wake.setKeepScreenOn(false));

    await widget.onSaveFocus(
      elapsedSeconds,
      List<FocusTimeSegment>.unmodifiable(_completedSegments),
    );
    if (!mounted) return;

    final awaySeconds = _totalAwayDuration.inSeconds;
    final String completeIntegrityText;
    if (!_strictExitPause) {
      completeIntegrityText = '절전 연속 측정으로 완료';
    } else if (_exitCount == 0) {
      completeIntegrityText = '완벽 집중 달성 · 이탈 0회';
    } else if (awaySeconds >= 1) {
      completeIntegrityText =
          '엄격 집중 · 이탈 $_exitCount회 (${formatFocusKoreanDuration(awaySeconds)} 자리비움)';
    } else {
      completeIntegrityText = '엄격 집중 · 이탈 $_exitCount회';
    }

    final shouldShare = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final dialogPalette = AppPalette.of(dialogContext);
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text('집중 기록 저장 완료', style: AppTextStyles.title(dialogContext)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                '${widget.subject.name} ${formatFocusKoreanDuration(elapsedSeconds)} 집중 완료!',
                key: const Key('focus_complete_message'),
                style: AppTextStyles.tabular(AppTextStyles.body(dialogContext)),
              ),
              const SizedBox(height: 10),
              Container(
                key: const Key('focus_complete_integrity_badge'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: dialogPalette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  border: Border.all(color: dialogPalette.border, width: 1),
                ),
                child: Text(
                  completeIntegrityText,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(dialogContext).copyWith(
                      fontWeight: FontWeight.w600,
                      color: _exitCount == 0 && _strictExitPause
                          ? dialogPalette.primary
                          : dialogPalette.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (widget.onShareAfterFinish != null) ...<Widget>[
                  OutlinedButton.icon(
                    key: const Key('focus_complete_share_button'),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      Navigator.of(dialogContext).pop(true);
                    },
                    icon: const Icon(Icons.ios_share_rounded, size: 16),
                    label: const Text('오늘 공부 인증샷 1탭 공유'),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  key: const Key('focus_complete_confirm_button'),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(dialogContext).pop(false);
                  },
                  child: const Text('확인'),
                ),
              ],
            ),
          ],
        );
      },
    );

    if (mounted) {
      Navigator.of(context).pop();
      if (shouldShare == true) {
        widget.onShareAfterFinish?.call();
      }
    }
  }

  Future<void> _handleExitRequest() async {
    if (_isSaving) return;
    if (_currentElapsed.inSeconds <= 0) {
      _releaseAppPinning();
      Navigator.of(context).pop();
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
            '지금 나가면 현재 측정 중인 순공시간은 저장되지 않습니다.',
            style: AppTextStyles.body(dialogContext),
          ),
          actions: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(dialogContext).pop(false),
                    child: const Text('계속 공부'),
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
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subjectColor = AppHighlighterPalette.colorAt(widget.subject.colorIndex);
    final elapsedSeconds = _currentElapsed.inSeconds;

    if (_oledDeskClockMode) {
      return PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          setState(() => _oledDeskClockMode = false);
        },
        child: Scaffold(
          backgroundColor: const Color(0xFF000000),
          body: GestureDetector(
            key: const Key('focus_oled_clock_surface'),
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _oledDeskClockMode = false);
            },
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              color: subjectColor,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              widget.subject.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySemiBold(context).copyWith(
                                color: const Color(0xFF9CA3AF),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formatFocusHms(elapsedSeconds),
                          key: const Key('focus_timer_display'),
                          style: AppTextStyles.displayNumeric(context).copyWith(
                            fontSize: 56,
                            color: _isRunning
                                ? const Color(0xFFE5E7EB)
                                : const Color(0xFF6B7280),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        _isRunning
                            ? (_strictExitPause
                                ? '엄격 집중 중 (화면 유지)'
                                : '화면 꺼짐 연속 측정 중')
                            : '일시정지됨',
                        style: AppTextStyles.caption(context).copyWith(
                          color: const Color(0xFF6B7280),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 28),
                      Text(
                        '화면을 탭하면 일반 타이머로 돌아갑니다',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 11.5,
                          color: const Color(0xFF4B5563),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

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
                            Container(
                              width: 12,
                              height: 12,
                              decoration: BoxDecoration(
                                color: subjectColor,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.subject.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.title(context),
                              ),
                            ),
                            const SizedBox(width: AppSpacing.elementGap),
                            IconButton(
                              key: const Key('focus_close_button'),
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
                        _FocusDndBanner(
                          availability: _dndAvailability,
                          autoDndEnabled: _autoDndEnabled,
                          dndActive: _dndActive,
                          onOpenSettings: _openDndSettings,
                          onToggleAutoDnd: _toggleAutoDnd,
                        ),
                        const SizedBox(height: 8),
                        _FocusQuickControlStrip(
                          strictExitPause: _strictExitPause,
                          keepScreenOn: _keepScreenOn,
                          isAppPinned: _isAppPinned,
                          onToggleStrict: _toggleStrictMode,
                          onToggleAppPin: _toggleAppPinning,
                          onToggleKeepScreenOn: _toggleKeepScreenOn,
                          onEnterOledClock: _enterOledDeskClock,
                        ),
                        if (_showAutoPausedBanner) ...<Widget>[
                          const SizedBox(height: AppSpacing.elementGap),
                          Container(
                            key: const Key('auto_paused_banner'),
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
                                      const SizedBox(height: 3),
                                      Text(
                                        _totalAwayDuration.inSeconds >= 1
                                            ? '이탈 $_exitCount회 · 자리비움 ${formatFocusKoreanDuration(_totalAwayDuration.inSeconds)}'
                                            : '이탈 $_exitCount회',
                                        key: const Key(
                                          'focus_distraction_summary',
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
                        child: FlatCard(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.cardPadding,
                            vertical: 28,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              if (_isAppPinned) ...<Widget>[
                                Container(
                                  key: const Key('focus_pin_active_badge'),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: palette.primaryTint,
                                    borderRadius:
                                        BorderRadius.circular(AppRadius.pill),
                                    border: Border.all(
                                      color: palette.primary,
                                      width: 1,
                                    ),
                                  ),
                                  child: Text(
                                    '화면 고정 ON · 다른 앱 전환 차단 중',
                                    style:
                                        AppTextStyles.caption(context).copyWith(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: palette.primary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _isRunning
                                      ? palette.primaryTint
                                      : palette.background,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                ),
                                child: Text(
                                  _isRunning ? '집중 중' : '일시정지됨',
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    color: _isRunning
                                        ? palette.primary
                                        : palette.textSecondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(height: AppSpacing.sectionGap),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  formatFocusHms(elapsedSeconds),
                                  key: const Key('focus_timer_display'),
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
                              Text(
                                '기존 누적 ${formatFocusHms(widget.subject.focusSeconds)}',
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _strictExitPause
                                    ? (_exitCount == 0
                                        ? '완벽 집중 유지 중 · 이탈 0회'
                                        : '집중 이탈 $_exitCount회 감지')
                                    : '화면 꺼짐 연속 측정 중',
                                key: const Key('focus_integrity_label'),
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context).copyWith(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: _strictExitPause && _exitCount == 0
                                        ? palette.primary
                                        : palette.textSecondary,
                                  ),
                                ),
                              ),
                              if (_zeroSecondHint) ...<Widget>[
                                const SizedBox(height: AppSpacing.elementGap),
                                Text(
                                  '1초 이상 집중한 뒤 저장할 수 있어요.',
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      AppSpacing.elementGap,
                      AppSpacing.screenHorizontal,
                      20,
                    ),
                    child: Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('focus_pause_resume_button'),
                            onPressed: _isSaving ? null : _togglePauseResume,
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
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
                            key: const Key('focus_finish_save_button'),
                            onPressed: _isSaving ? null : _finishAndSave,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('공부 종료 및 저장'),
                            ),
                          ),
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

class _FocusQuickControlStrip extends StatelessWidget {
  const _FocusQuickControlStrip({
    required this.strictExitPause,
    required this.keepScreenOn,
    required this.isAppPinned,
    required this.onToggleStrict,
    required this.onToggleAppPin,
    required this.onToggleKeepScreenOn,
    required this.onEnterOledClock,
  });

  final bool strictExitPause;
  final bool keepScreenOn;
  final bool isAppPinned;
  final VoidCallback onToggleStrict;
  final VoidCallback onToggleAppPin;
  final VoidCallback onToggleKeepScreenOn;
  final VoidCallback onEnterOledClock;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _TimerControlPill(
            buttonKey: const Key('focus_strict_mode_toggle'),
            icon: strictExitPause
                ? Icons.lock_outline_rounded
                : Icons.bedtime_outlined,
            label: strictExitPause ? '엄격 집중' : '절전 측정',
            active: strictExitPause,
            tooltip: strictExitPause
                ? '앱 이탈 시 자동 일시정지 (탭해 절전 연속 측정으로 전환)'
                : '화면 꺼짐·앱 이동 중에도 타이머 연속 측정 (탭해 엄격 모드로 전환)',
            onTap: onToggleStrict,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _TimerControlPill(
            buttonKey: const Key('focus_app_pin_toggle'),
            icon: Icons.phonelink_lock_rounded,
            label: '앱 잠금',
            active: isAppPinned,
            tooltip: 'Android 화면 고정으로 공부 중 다른 앱 전환 차단',
            onTap: onToggleAppPin,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _TimerControlPill(
            buttonKey: const Key('focus_wakelock_toggle'),
            icon: keepScreenOn
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
            label: '화면 유지',
            active: keepScreenOn,
            tooltip: '타이머 작동 중 화면이 자동으로 꺼지지 않도록 유지',
            onTap: onToggleKeepScreenOn,
          ),
        ),
        const SizedBox(width: 5),
        Expanded(
          child: _TimerControlPill(
            buttonKey: const Key('focus_oled_clock_toggle'),
            icon: Icons.dark_mode_outlined,
            label: '절전 시계',
            active: false,
            tooltip: '배터리를 아끼는 순수 블랙 책상 시계 모드',
            onTap: onEnterOledClock,
          ),
        ),
      ],
    );
  }
}

class _TimerControlPill extends StatelessWidget {
  const _TimerControlPill({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.active,
    required this.tooltip,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool active;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: active ? palette.primaryTint : palette.surface,
        borderRadius: BorderRadius.circular(10),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          key: buttonKey,
          onTap: onTap,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: active ? palette.primary : palette.border,
                width: 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 13.5,
                  color: active ? palette.primary : palette.textSecondary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: active ? palette.primary : palette.textBody,
                      ),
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

class _FocusDndBanner extends StatelessWidget {
  const _FocusDndBanner({
    required this.availability,
    required this.autoDndEnabled,
    required this.dndActive,
    required this.onOpenSettings,
    required this.onToggleAutoDnd,
  });

  final DndAvailability availability;
  final bool autoDndEnabled;
  final bool dndActive;
  final VoidCallback onOpenSettings;
  final VoidCallback onToggleAutoDnd;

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
      message = '방해금지 권한을 허용하면 타이머 중 알림이 자동 차단됩니다';
      highlightBorder = false;
      showPermissionAction = true;
    } else {
      message = '집중을 위해 폰 상단 바에서 방해금지 모드를 켜보세요';
      highlightBorder = false;
      showPermissionAction = false;
    }

    return Container(
      key: const Key('focus_dnd_banner'),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                autoDndEnabled
                    ? Icons.do_not_disturb_on_outlined
                    : Icons.notifications_active_outlined,
                size: 18,
                color: autoDndEnabled ? palette.primary : palette.textMuted,
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: Text(
                  message,
                  style: AppTextStyles.caption(context).copyWith(
                    color: highlightBorder
                        ? palette.textPrimary
                        : palette.textSecondary,
                    fontWeight:
                        highlightBorder ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Semantics(
                toggled: autoDndEnabled,
                button: true,
                label: '방해금지 자동 전환',
                child: Material(
                  color: autoDndEnabled ? palette.primary : palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.hardEdge,
                  child: InkWell(
                    key: const Key('focus_dnd_toggle_button'),
                    onTap: onToggleAutoDnd,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: autoDndEnabled
                              ? palette.primary
                              : palette.border,
                          width: 1,
                        ),
                      ),
                      child: Text(
                        autoDndEnabled ? '자동 ON' : '자동 OFF',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: autoDndEnabled
                              ? palette.onPrimary
                              : palette.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (showPermissionAction) ...<Widget>[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: Material(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.hardEdge,
                child: InkWell(
                  key: const Key('focus_dnd_permission_button'),
                  onTap: onOpenSettings,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    child: Text(
                      '권한 설정',
                      style: AppTextStyles.caption(context).copyWith(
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
          if (showIosGuideAction) ...<Widget>[
            const SizedBox(height: AppSpacing.innerGap),
            Material(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              clipBehavior: Clip.hardEdge,
              child: InkWell(
                key: const Key('focus_ios_dnd_guide_button'),
                onTap: () => showIosAutoDndGuideSheet(context),
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(
                      color: palette.primary.withValues(alpha: 0.4),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.phone_iphone_rounded,
                        size: 13,
                        color: palette.primary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '아이폰(iOS) 자동 방해금지 10초 설정 가이드',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: palette.primary,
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
    );
  }
}
