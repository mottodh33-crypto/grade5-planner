import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'data/planner_storage.dart';
import 'services/ad_service.dart';
import 'services/dnd_service.dart';
import 'services/timetable_image_picker.dart';
import 'theme/app_theme.dart';
import 'widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeMobileAds();
  runApp(const Grade5PlannerApp());
}

/// 모두의 시험 루트 위젯 (다크 모드 기본 · 라이트 모드 전환 지원).
class Grade5PlannerApp extends StatefulWidget {
  const Grade5PlannerApp({
    super.key,
    this.storage,
    this.enableMobileAds = true,
    this.clock,
    this.dndService,
    this.timetableImagePicker,
    this.initialIsDarkMode,
  });

  final PlannerStorage? storage;
  final bool enableMobileAds;
  final DateTime Function()? clock;
  final DndService? dndService;
  final TimetableImagePicker? timetableImagePicker;
  final bool? initialIsDarkMode;

  @override
  State<Grade5PlannerApp> createState() => _Grade5PlannerAppState();
}

class _Grade5PlannerAppState extends State<Grade5PlannerApp> {
  late PlannerStorage _storage;
  late bool _isDarkMode;

  @override
  void initState() {
    super.initState();
    _storage = widget.storage ?? PlannerStorage();
    _isDarkMode = widget.initialIsDarkMode ?? true;
    if (widget.initialIsDarkMode == null) {
      unawaited(_loadThemeMode());
    }
  }

  Future<void> _loadThemeMode() async {
    final isDark = await _storage.loadIsDarkMode();
    if (!mounted) return;
    if (isDark != _isDarkMode) {
      setState(() => _isDarkMode = isDark);
    }
  }

  Future<void> _toggleThemeMode() async {
    final next = !_isDarkMode;
    setState(() => _isDarkMode = next);
    await _storage.saveIsDarkMode(next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '모두의 시험',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      locale: const Locale('ko', 'KR'),
      supportedLocales: const <Locale>[
        Locale('ko', 'KR'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: AppShell(
        storage: _storage,
        enableMobileAds: widget.enableMobileAds,
        clock: widget.clock,
        dndService: widget.dndService,
        timetableImagePicker: widget.timetableImagePicker,
        isDarkMode: _isDarkMode,
        onToggleThemeMode: _toggleThemeMode,
      ),
    );
  }
}
