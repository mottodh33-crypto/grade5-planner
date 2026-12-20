import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'data/planner_storage.dart';
import 'services/ad_service.dart';
import 'services/dnd_service.dart';
import 'services/focus_lock_service.dart';
import 'services/screen_wake_service.dart';
import 'services/study_card_sharer.dart';
import 'services/timetable_image_picker.dart';
import 'theme/app_colors.dart';
import 'theme/app_theme.dart';
import 'widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeMobileAds();
  runApp(const Grade5PlannerApp(enableOnboarding: true));
}

/// 모두의 시험 루트 위젯 (내츄럴 기본 · 화이트 · 블랙 3종 테마 전환 지원).
class Grade5PlannerApp extends StatefulWidget {
  const Grade5PlannerApp({
    super.key,
    this.storage,
    this.enableMobileAds = true,
    this.enableOnboarding = false,
    this.clock,
    this.dndService,
    this.wakeService,
    this.focusLockService,
    this.studyCardPngSharer,
    this.timetableImagePicker,
    this.initialThemeMode,
    this.initialIsDarkMode,
  });

  final PlannerStorage? storage;
  final bool enableMobileAds;
  final bool enableOnboarding;
  final DateTime Function()? clock;
  final DndService? dndService;
  final ScreenWakeService? wakeService;
  final FocusLockService? focusLockService;
  final StudyCardPngSharer? studyCardPngSharer;
  final TimetableImagePicker? timetableImagePicker;
  final AppThemeMode? initialThemeMode;
  final bool? initialIsDarkMode;

  @override
  State<Grade5PlannerApp> createState() => _Grade5PlannerAppState();
}

class _Grade5PlannerAppState extends State<Grade5PlannerApp> {
  late PlannerStorage _storage;
  late AppThemeMode _themeMode;

  @override
  void initState() {
    super.initState();
    _storage = widget.storage ?? PlannerStorage();
    if (widget.initialThemeMode != null) {
      _themeMode = widget.initialThemeMode!;
    } else if (widget.initialIsDarkMode != null) {
      _themeMode =
          widget.initialIsDarkMode! ? AppThemeMode.dark : AppThemeMode.light;
    } else {
      _themeMode = AppThemeMode.natural;
      unawaited(_loadThemeMode());
    }
  }

  Future<void> _loadThemeMode() async {
    final loaded = await _storage.loadAppThemeMode();
    if (!mounted) return;
    if (loaded != _themeMode) {
      setState(() => _themeMode = loaded);
    }
  }

  Future<void> _toggleThemeMode() async {
    final next = _themeMode.next;
    setState(() => _themeMode = next);
    await _storage.saveAppThemeMode(next);
  }

  Future<void> _setThemeMode(AppThemeMode mode) async {
    if (_themeMode == mode) return;
    setState(() => _themeMode = mode);
    await _storage.saveAppThemeMode(mode);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '모두의 시험',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.fromMode(_themeMode),
      scrollBehavior: const _SmoothAppScrollBehavior(),
      locale: const Locale('ko', 'KR'),
      supportedLocales: const <Locale>[
        Locale('ko', 'KR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: AppShell(
        storage: _storage,
        enableMobileAds: widget.enableMobileAds,
        enableOnboarding: widget.enableOnboarding,
        clock: widget.clock,
        dndService: widget.dndService,
        wakeService: widget.wakeService,
        focusLockService: widget.focusLockService,
        studyCardPngSharer: widget.studyCardPngSharer,
        timetableImagePicker: widget.timetableImagePicker,
        themeMode: _themeMode,
        onToggleThemeMode: _toggleThemeMode,
        onSelectThemeMode: _setThemeMode,
        onSyncThemeMode: (mode) {
          if (_themeMode != mode && mounted) {
            setState(() => _themeMode = mode);
          }
        },
      ),
    );
  }
}

/// 모바일 웹(iOS Safari/Chrome) 및 저사양 환경에서 풀스크린 WebGL 스트래치 셰이더를 끄고
/// 부드러운 스크롤 물리를 적용하는 공용 ScrollBehavior.
class _SmoothAppScrollBehavior extends MaterialScrollBehavior {
  const _SmoothAppScrollBehavior();

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return child;
  }

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    if (kIsWeb) {
      return const _CalmMobileWebScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      );
    }
    return super.getScrollPhysics(context);
  }
}

/// 모바일 웹 터치 스크롤 시 연속 스와이프 가속 중첩(`carriedMomentum`)과 급가속 감쇠를 억제해
/// 손가락 움직임대로 차분하게 멈추는 스크롤 물리.
class _CalmMobileWebScrollPhysics extends ClampingScrollPhysics {
  const _CalmMobileWebScrollPhysics({super.parent});

  @override
  _CalmMobileWebScrollPhysics applyTo(ScrollPhysics? ancestor) {
    return _CalmMobileWebScrollPhysics(parent: buildParent(ancestor));
  }

  @override
  double get maxFlingVelocity => 2200.0;

  @override
  double carriedMomentum(double existingVelocity) => 0.0;

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    if (position.outOfRange) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    if (velocity.abs() < tolerance.velocity) {
      return null;
    }
    if (velocity > 0.0 && position.pixels >= position.maxScrollExtent) {
      return null;
    }
    if (velocity < 0.0 && position.pixels <= position.minScrollExtent) {
      return null;
    }
    final dampedVelocity =
        velocity.clamp(-maxFlingVelocity, maxFlingVelocity) * 0.72;
    return FrictionSimulation(
      0.08,
      position.pixels,
      dampedVelocity,
      tolerance: tolerance,
      constantDeceleration: 120.0,
    );
  }
}
