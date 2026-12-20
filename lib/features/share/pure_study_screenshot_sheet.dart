import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/daily_planner_page.dart';
import '../../models/exam_info.dart';
import '../../models/study_subject.dart';
import '../../models/user_study_profile.dart';
import '../../services/study_card_sharer.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../utils/focus_time_formatter.dart';
import '../../widgets/pressable_scale.dart';

/// 스크린샷 감지 또는 1탭 `전체 캡처` 버튼으로 열리는 다크 `공유하기` 바텀시트.
/// 광고 배너·하단 탭바·편집 버튼을 제외하고 스크롤 아래 과목까지 모두 담은
/// `오늘 순공 전체 화면` 이미지를 즉시 렌더링해 공유·저장·인스타 스토리로 전달한다.
Future<void> showPureStudyScreenshotShareSheet(
  BuildContext context, {
  required DateTime selectedDate,
  required DateTime today,
  required bool isSelectedDateToday,
  required ExamInfo examInfo,
  required UserStudyProfile profile,
  required DailyPlannerPage page,
  required int selectedDateFocusSeconds,
  required int selectedDateSelfStudySeconds,
  required int selectedDateExamSeconds,
  required int dailyGoalMinutes,
  required Map<String, int> dailyFocusSeconds,
  required bool includeExamInFocus,
  required List<StudySubject> subjects,
  bool triggeredByScreenshot = false,
  StudyCardPngSharer? pngSharer,
  VoidCallback? onOpenFullCardStudio,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.72),
    builder: (_) => _PureStudyScreenshotSheet(
      selectedDate: selectedDate,
      today: today,
      isSelectedDateToday: isSelectedDateToday,
      examInfo: examInfo,
      profile: profile,
      page: page,
      selectedDateFocusSeconds: selectedDateFocusSeconds,
      selectedDateSelfStudySeconds: selectedDateSelfStudySeconds,
      selectedDateExamSeconds: selectedDateExamSeconds,
      dailyGoalMinutes: dailyGoalMinutes,
      dailyFocusSeconds: dailyFocusSeconds,
      includeExamInFocus: includeExamInFocus,
      subjects: subjects,
      triggeredByScreenshot: triggeredByScreenshot,
      pngSharer: pngSharer,
      onOpenFullCardStudio: onOpenFullCardStudio,
    ),
  );
}

class _PureStudyScreenshotSheet extends StatefulWidget {
  const _PureStudyScreenshotSheet({
    required this.selectedDate,
    required this.today,
    required this.isSelectedDateToday,
    required this.examInfo,
    required this.profile,
    required this.page,
    required this.selectedDateFocusSeconds,
    required this.selectedDateSelfStudySeconds,
    required this.selectedDateExamSeconds,
    required this.dailyGoalMinutes,
    required this.dailyFocusSeconds,
    required this.includeExamInFocus,
    required this.subjects,
    required this.triggeredByScreenshot,
    this.pngSharer,
    this.onOpenFullCardStudio,
  });

  final DateTime selectedDate;
  final DateTime today;
  final bool isSelectedDateToday;
  final ExamInfo examInfo;
  final UserStudyProfile profile;
  final DailyPlannerPage page;
  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final int dailyGoalMinutes;
  final Map<String, int> dailyFocusSeconds;
  final bool includeExamInFocus;
  final List<StudySubject> subjects;
  final bool triggeredByScreenshot;
  final StudyCardPngSharer? pngSharer;
  final VoidCallback? onOpenFullCardStudio;

  @override
  State<_PureStudyScreenshotSheet> createState() =>
      _PureStudyScreenshotSheetState();
}

class _PureStudyScreenshotSheetState extends State<_PureStudyScreenshotSheet> {
  static const Color _sheetBg = Color(0xFF111214);
  static const Color _sheetBorder = Color(0xFF26282E);
  static const Color _actionBg = Color(0xFF24262B);
  static const Color _frameBg = Color(0xFF0A0B0D);
  static const Color _frameBorder = Color(0xFF2D3038);
  static const Color _mutedText = Color(0xFF9CA3AF);

  static const List<AppThemeMode> _themeChoices = <AppThemeMode>[
    AppThemeMode.natural,
    AppThemeMode.mint,
    AppThemeMode.light,
    AppThemeMode.dark,
  ];

  final GlobalKey _captureBoundaryKey = GlobalKey();
  AppThemeMode _cardThemeMode = AppThemeMode.natural;
  bool _themeInitialized = false;
  bool _isExporting = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_themeInitialized) {
      _cardThemeMode = AppPalette.of(context).mode;
      _themeInitialized = true;
    }
  }

  String _buildCaption() {
    final dateLabel = formatPlannerFullDate(widget.selectedDate);
    final actualHm = formatTimetableKoreanHm(
      widget.selectedDateFocusSeconds ~/ 60,
    );
    final goalSeconds = widget.dailyGoalMinutes * 60;
    final goalPercent = goalSeconds <= 0
        ? 0
        : ((widget.selectedDateFocusSeconds * 100) / goalSeconds).round();
    final streakDays = computeFocusStreakDays(
      widget.dailyFocusSeconds,
      today: widget.today,
    );

    final buffer = StringBuffer()
      ..writeln('[모두의 시험] $dateLabel 순공 전체 기록 (${widget.profile.track.shortLabel})')
      ..writeln(
        '· 오늘 총 순공: $actualHm (${formatFocusHms(widget.selectedDateFocusSeconds)})',
      )
      ..writeln('· 목표 달성률: $goalPercent%');
    if (streakDays > 0) {
      buffer.writeln('· 연속 순공: $streakDays일째');
    }
    if (widget.subjects.isNotEmpty) {
      final sorted = List<StudySubject>.from(widget.subjects)
        ..sort((a, b) => b.focusSeconds.compareTo(a.focusSeconds));
      for (final subject in sorted) {
        if (subject.focusSeconds > 0) {
          buffer.writeln(
            '  - ${subject.name}: ${formatFocusHms(subject.focusSeconds)}',
          );
        }
      }
    }
    buffer.writeln('#모두의시험 #공스타그램 #순공인증');
    return buffer.toString().trimRight();
  }

  Future<void> _export(ShareCardDestination destination) async {
    if (_isExporting) return;
    HapticFeedback.lightImpact();
    setState(() => _isExporting = true);
    try {
      final renderObject =
          _captureBoundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        return;
      }
      final image = await renderObject.toImage(pixelRatio: 2.5);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null || !mounted) return;

      final bytes = byteData.buffer.asUint8List();
      final dateKey = focusDateKey(widget.selectedDate);
      final fileName = 'modu_exam_${dateKey}_full_focus.png';
      final caption = _buildCaption();

      final ShareCardOutcome outcome;
      if (widget.pngSharer != null) {
        outcome = await widget.pngSharer!(
          bytes,
          fileName: fileName,
          caption: caption,
        );
      } else {
        outcome = await shareStudyCardPngWithDestination(
          bytes,
          fileName: fileName,
          caption: caption,
          destination: destination,
        );
      }
      if (!mounted) return;

      switch (outcome) {
        case ShareCardOutcome.sharedInstagramStory:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('인스타그램 스토리 편집 화면으로 보냈어요!'),
              duration: Duration(seconds: 2),
            ),
          );
        case ShareCardOutcome.sharedNative:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('공부 인증샷 공유 시트를 열었어요!'),
              duration: Duration(seconds: 2),
            ),
          );
        case ShareCardOutcome.downloadedFile:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                destination == ShareCardDestination.instagramStory
                    ? '전체 순공 이미지를 저장했어요! 인스타그램 스토리에서 선택해 올려보세요.'
                    : '전체 순공 고화질 PNG가 저장되었어요!',
              ),
              duration: const Duration(seconds: 2),
            ),
          );
        case ShareCardOutcome.cancelled:
          break;
        case ShareCardOutcome.fallbackPreview:
          await _showFallbackPreview(bytes);
      }
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }
  }

  Future<void> _showFallbackPreview(Uint8List bytes) {
    return showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          key: const Key('screenshot_png_preview_dialog'),
          backgroundColor: _sheetBg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: _sheetBorder, width: 1),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text(
                  '순공 전체 이미지 미리보기',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: AppSpacing.innerGap),
                const Text(
                  '광고와 하단바를 제외한 오늘 순공 전체 캡처 이미지예요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: _mutedText),
                ),
                const SizedBox(height: AppSpacing.cardPadding),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 360),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(bytes, fit: BoxFit.contain),
                  ),
                ),
                const SizedBox(height: AppSpacing.cardPadding),
                SizedBox(
                  width: double.infinity,
                  height: AppSpacing.buttonMinHeight,
                  child: FilledButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: const Text('닫기'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final previewMaxHeight = math.max(210.0, math.min(screenHeight * 0.48, 390.0));
    final cardPalette = AppPalette.forMode(_cardThemeMode);

    return Container(
      key: const Key('pure_study_screenshot_sheet'),
      decoration: const BoxDecoration(
        color: _sheetBg,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(
          top: BorderSide(color: _sheetBorder, width: 1),
          left: BorderSide(color: _sheetBorder, width: 1),
          right: BorderSide(color: _sheetBorder, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.cardPadding,
                AppSpacing.cardPadding,
                AppSpacing.innerGap,
                AppSpacing.innerGap,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          '공유하기',
                          style: TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.triggeredByScreenshot
                              ? '스크린샷 감지 · 광고·하단바 없는 순공 전체 화면'
                              : '광고·하단바 없는 오늘 순공 전체 화면',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: _mutedText,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSpacing.innerGap),
                  SizedBox(
                    width: AppSpacing.buttonMinHeight,
                    height: AppSpacing.buttonMinHeight,
                    child: Center(
                      child: PressableScale(
                        pressedScale: 0.92,
                        child: Material(
                          color: _actionBg,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.hardEdge,
                          child: InkWell(
                            key: const Key('screenshot_share_close_button'),
                            onTap: () => Navigator.of(context).pop(),
                            child: const SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                Icons.close_rounded,
                                size: 22,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 카드 색감 퀵 셀렉터
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.cardPadding,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  for (var i = 0; i < _themeChoices.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: AppSpacing.innerGap),
                    _DarkThemeDotPill(
                      mode: _themeChoices[i],
                      selected: _cardThemeMode == _themeChoices[i],
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _cardThemeMode = _themeChoices[i]);
                      },
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.cardPadding),
            // 중앙 폰 목업 프레임 미리보기
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sectionGap,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 266,
                    maxHeight: previewMaxHeight,
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: _frameBg,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: _frameBorder, width: 1.5),
                    ),
                    padding: const EdgeInsets.all(6),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: SingleChildScrollView(
                        physics: const BouncingScrollPhysics(),
                        child: FittedBox(
                          fit: BoxFit.fitWidth,
                          alignment: Alignment.topCenter,
                          child: RepaintBoundary(
                            key: _captureBoundaryKey,
                            child: SizedBox(
                              width: 340,
                              child: PureStudyFullCaptureCanvas(
                                cardPalette: cardPalette,
                                selectedDate: widget.selectedDate,
                                today: widget.today,
                                isSelectedDateToday: widget.isSelectedDateToday,
                                examInfo: widget.examInfo,
                                profile: widget.profile,
                                page: widget.page,
                                selectedDateFocusSeconds:
                                    widget.selectedDateFocusSeconds,
                                selectedDateSelfStudySeconds:
                                    widget.selectedDateSelfStudySeconds,
                                selectedDateExamSeconds:
                                    widget.selectedDateExamSeconds,
                                dailyGoalMinutes: widget.dailyGoalMinutes,
                                dailyFocusSeconds: widget.dailyFocusSeconds,
                                includeExamInFocus: widget.includeExamInFocus,
                                subjects: widget.subjects,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.innerGap),
            if (_isExporting)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.innerGap),
                child: Center(
                  child: Text(
                    '고화질 순공 전체 이미지 생성 중...',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFFD1D5DB),
                    ),
                  ),
                ),
              )
            else if (widget.subjects.length >= 4)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.innerGap),
                child: Center(
                  child: Text(
                    '미리보기를 아래로 내려 모든 과목을 확인해 보세요 · 저장 시 전체가 담겨요',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 10.5, color: _mutedText),
                  ),
                ),
              ),
            const Divider(height: 1, thickness: 1, color: _sheetBorder),
            // 하단 원형 액션 바 (공유 · 이미지 저장 · Instagram 스토리 · 카드 편집)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.innerGap,
                AppSpacing.cardPadding,
                AppSpacing.innerGap,
                AppSpacing.cardPadding,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: _CircularShareAction(
                      buttonKey: const Key('quick_share_system_button'),
                      icon: Icons.ios_share_rounded,
                      label: '공유',
                      enabled: !_isExporting,
                      onTap: () => _export(ShareCardDestination.systemShare),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.buttonGap),
                  Expanded(
                    child: _CircularShareAction(
                      buttonKey: const Key('quick_share_save_button'),
                      icon: Icons.download_rounded,
                      label: '이미지 저장',
                      enabled: !_isExporting,
                      onTap: () => _export(ShareCardDestination.saveImage),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.buttonGap),
                  Expanded(
                    child: _CircularShareAction(
                      buttonKey: const Key('quick_share_instagram_story_button'),
                      icon: Icons.add_circle_outline_rounded,
                      iconColor: const Color(0xFFF43F7E),
                      instagramRing: true,
                      label: 'Instagram\n스토리',
                      enabled: !_isExporting,
                      onTap: () => _export(ShareCardDestination.instagramStory),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.buttonGap),
                  Expanded(
                    child: _CircularShareAction(
                      buttonKey: const Key('quick_share_templates_button'),
                      icon: Icons.auto_awesome_mosaic_rounded,
                      label: '카드 편집',
                      enabled: !_isExporting &&
                          widget.onOpenFullCardStudio != null,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        final callback = widget.onOpenFullCardStudio;
                        Navigator.of(context).pop();
                        callback?.call();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DarkThemeDotPill extends StatelessWidget {
  const _DarkThemeDotPill({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final targetPalette = AppPalette.forMode(mode);
    final label = switch (mode) {
      AppThemeMode.natural => '내츄럴',
      AppThemeMode.mint => '민트',
      AppThemeMode.light => '라이트',
      AppThemeMode.dark => '다크',
    };

    return PressableScale(
      pressedScale: 0.94,
      child: Material(
        color: selected ? const Color(0xFF2B2E36) : const Color(0xFF1A1C21),
        borderRadius: BorderRadius.circular(AppRadius.pill),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          key: Key('screenshot_theme_${mode.name}'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              border: Border.all(
                color: selected ? Colors.white : const Color(0xFF2D3038),
                width: 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(
                    color: targetPalette.primary,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.5),
                      width: 0.7,
                    ),
                  ),
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? Colors.white : const Color(0xFF9CA3AF),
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

class _CircularShareAction extends StatelessWidget {
  const _CircularShareAction({
    required this.buttonKey,
    required this.icon,
    required this.label,
    required this.enabled,
    required this.onTap,
    this.iconColor = Colors.white,
    this.instagramRing = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  final Color iconColor;
  final bool instagramRing;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 54,
          height: 54,
          padding: EdgeInsets.all(instagramRing ? 2.0 : 0.0),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: instagramRing
                ? const LinearGradient(
                    begin: Alignment.bottomLeft,
                    end: Alignment.topRight,
                    colors: <Color>[
                      Color(0xFFF58529),
                      Color(0xFFDD2A7B),
                      Color(0xFF8134AF),
                    ],
                  )
                : null,
          ),
          child: Container(
            decoration: const BoxDecoration(
              color: Color(0xFF24262B),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Icon(
              icon,
              size: 24,
              color: enabled ? iconColor : const Color(0xFF6B7280),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.innerGap),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            height: 1.25,
            fontWeight: FontWeight.w500,
            color: enabled ? Colors.white : const Color(0xFF6B7280),
          ),
        ),
      ],
    );

    return PressableScale(
      pressedScale: 0.94,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.hardEdge,
        child: InkWell(
          key: buttonKey,
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
            child: content,
          ),
        ),
      ),
    );
  }
}

/// 광고·내비게이션 바·편집 버튼 없이 오늘 순공 요약과 모든 과목을 세로 전체로 그린 캡처 전용 캔버스.
class PureStudyFullCaptureCanvas extends StatelessWidget {
  const PureStudyFullCaptureCanvas({
    super.key,
    required this.cardPalette,
    required this.selectedDate,
    required this.today,
    required this.isSelectedDateToday,
    required this.examInfo,
    required this.profile,
    required this.page,
    required this.selectedDateFocusSeconds,
    required this.selectedDateSelfStudySeconds,
    required this.selectedDateExamSeconds,
    required this.dailyGoalMinutes,
    required this.dailyFocusSeconds,
    required this.includeExamInFocus,
    required this.subjects,
  });

  final AppPalette cardPalette;
  final DateTime selectedDate;
  final DateTime today;
  final bool isSelectedDateToday;
  final ExamInfo examInfo;
  final UserStudyProfile profile;
  final DailyPlannerPage page;
  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final int dailyGoalMinutes;
  final Map<String, int> dailyFocusSeconds;
  final bool includeExamInFocus;
  final List<StudySubject> subjects;

  @override
  Widget build(BuildContext context) {
    final goalSeconds = dailyGoalMinutes * 60;
    final goalRatio = goalSeconds <= 0
        ? 0.0
        : (selectedDateFocusSeconds / goalSeconds).clamp(0.0, 1.0);
    final goalPercent = goalSeconds <= 0
        ? 0
        : ((selectedDateFocusSeconds * 100) / goalSeconds).round();
    final remainingSeconds = goalSeconds - selectedDateFocusSeconds;
    final recent7Seconds = computeRecentFocusSeconds(
      dailyFocusSeconds,
      anchorDate: selectedDate,
      days: 7,
    );
    final streakDays = computeFocusStreakDays(
      dailyFocusSeconds,
      today: today,
    );
    final avgDailySeconds = recent7Seconds ~/ 7;

    final sortedSubjects = List<StudySubject>.from(subjects)
      ..sort((a, b) => b.focusSeconds.compareTo(a.focusSeconds));
    final totalSubjectSeconds =
        subjects.fold<int>(0, (sum, item) => sum + item.focusSeconds);

    final subjectById = <String, StudySubject>{
      for (final s in subjects) s.id: s,
    };

    return Container(
      key: const Key('pure_study_full_capture_canvas'),
      color: cardPalette.background,
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 상단 헤더: 날짜 · D-Day · 트랙
          Row(
            children: <Widget>[
              if (examInfo.examDate != null) ...<Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: cardPalette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    examInfo.dDayLabel(),
                    style: AppTextStyles.tabular(
                      TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: cardPalette.primary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.innerGap),
              ],
              Expanded(
                child: Text(
                  formatPlannerFullDate(selectedDate),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: cardPalette.textPrimary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.innerGap),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: cardPalette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: cardPalette.border, width: 1),
                ),
                child: Text(
                  profile.track.shortLabel,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: cardPalette.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.cardPadding),
          // 히어로 순공 카드
          Container(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            decoration: BoxDecoration(
              color: cardPalette.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: cardPalette.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: cardPalette.primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isSelectedDateToday
                            ? '오늘의 순공시간'
                            : '${selectedDate.month}/${selectedDate.day} 순공시간',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.textBody,
                        ),
                      ),
                    ),
                    Text(
                      '목표 ${formatFocusCompactDuration(goalSeconds)}',
                      style: AppTextStyles.tabular(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.innerGap),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      formatFocusHms(selectedDateFocusSeconds),
                      style: AppTextStyles.tabular(
                        TextStyle(
                          fontSize: 40,
                          height: 1.08,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1.0,
                          color: cardPalette.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
                if (examInfo.title.trim().isNotEmpty ||
                    selectedDateExamSeconds > 0) ...<Widget>[
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 4,
                    children: <Widget>[
                      if (examInfo.title.trim().isNotEmpty)
                        Text(
                          examInfo.title.trim(),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: cardPalette.textSecondary,
                          ),
                        ),
                      if (selectedDateExamSeconds > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: cardPalette.primaryTint,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            includeExamInFocus
                                ? '자습 ${formatFocusCompactDuration(selectedDateSelfStudySeconds)} + 시험 ${formatFocusCompactDuration(selectedDateExamSeconds)}'
                                : '시험 분리 ${formatFocusHms(selectedDateExamSeconds)}',
                            style: AppTextStyles.tabular(
                              TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: cardPalette.primary,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.cardPadding),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      '목표 달성률 $goalPercent%',
                      style: AppTextStyles.tabular(
                        TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: remainingSeconds <= 0
                              ? cardPalette.primary
                              : cardPalette.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      remainingSeconds <= 0
                          ? '목표 초과 +${formatFocusCompactDuration(-remainingSeconds)}'
                          : '남은 시간 ${formatFocusCompactDuration(remainingSeconds)}',
                      style: AppTextStyles.tabular(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: remainingSeconds <= 0
                              ? cardPalette.primary
                              : cardPalette.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: SizedBox(
                    height: 7,
                    width: double.infinity,
                    child: Stack(
                      children: <Widget>[
                        ColoredBox(
                          color: cardPalette.border,
                          child: const SizedBox.expand(),
                        ),
                        FractionallySizedBox(
                          widthFactor: goalRatio,
                          alignment: Alignment.centerLeft,
                          child: ColoredBox(
                            color: cardPalette.primary,
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.cardPadding),
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.innerGap,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    color: cardPalette.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(
                      color: cardPalette.border.withValues(alpha: 0.7),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: _CaptureStatCell(
                          palette: cardPalette,
                          label: '최근 7일',
                          value: formatFocusCompactDuration(recent7Seconds),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 22,
                        color: cardPalette.border,
                      ),
                      Expanded(
                        child: _CaptureStatCell(
                          palette: cardPalette,
                          label: '연속 순공',
                          value: '$streakDays일째',
                          highlight: streakDays > 0,
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 22,
                        color: cardPalette.border,
                      ),
                      Expanded(
                        child: _CaptureStatCell(
                          palette: cardPalette,
                          label: '7일 평균',
                          value: formatFocusCompactDuration(avgDailySeconds),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 24시간 집중 분포 바 (기록된 순공 타임슬롯이 있을 때)
          if (page.focusSlots.isNotEmpty) ...<Widget>[
            const SizedBox(height: AppSpacing.innerGap),
            Container(
              padding: const EdgeInsets.all(AppSpacing.cardPadding),
              decoration: BoxDecoration(
                color: cardPalette.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: cardPalette.border, width: 1),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        '오늘 집중 타임라인',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.textPrimary,
                        ),
                      ),
                      Text(
                        '06:00 ~ 05:00',
                        style: AppTextStyles.tabular(
                          TextStyle(
                            fontSize: 10,
                            color: cardPalette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.innerGap),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 14,
                      child: Row(
                        children: List<Widget>.generate(
                          DailyPlannerPage.totalSlots,
                          (slot) {
                            final subjectId = page.focusSlots[slot];
                            final color = subjectId == null
                                ? cardPalette.surfaceElevated
                                : AppHighlighterPalette.colorAt(
                                    subjectById[subjectId]?.colorIndex ?? 0,
                                  );
                            return Expanded(child: ColoredBox(color: color));
                          },
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.innerGap),
          // 전체 과목별 순공 기록 카드 (잘림 없이 모든 과목 출력)
          Container(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            decoration: BoxDecoration(
              color: cardPalette.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: cardPalette.border, width: 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '과목별 순공 기록',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: cardPalette.textPrimary,
                        ),
                      ),
                    ),
                    Text(
                      sortedSubjects.isEmpty
                          ? '자유 순공'
                          : '${sortedSubjects.length}과목 · 총 ${formatFocusCompactDuration(totalSubjectSeconds)}',
                      style: AppTextStyles.tabular(
                        TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.innerGap),
                if (sortedSubjects.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      '자유 순공 타이머로 공부 시간을 기록하고 있어요.',
                      style: TextStyle(
                        fontSize: 12,
                        color: cardPalette.textSecondary,
                      ),
                    ),
                  )
                else
                  for (var i = 0; i < sortedSubjects.length; i++) ...<Widget>[
                    if (i > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Divider(
                          height: 1,
                          color: cardPalette.border.withValues(alpha: 0.65),
                        ),
                      ),
                    _CaptureSubjectRow(
                      palette: cardPalette,
                      subject: sortedSubjects[i],
                      totalSeconds: totalSubjectSeconds,
                    ),
                  ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.cardPadding),
          // 하단 워터마크 (광고·내비게이션 바 없음)
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '모두의 시험',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.2,
                  color: cardPalette.primary,
                ),
              ),
              Text(
                '#공스타그램 · 순공 전체 기록',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: cardPalette.textMuted,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CaptureStatCell extends StatelessWidget {
  const _CaptureStatCell({
    required this.palette,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final AppPalette palette;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.tabular(
            TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: highlight ? palette.primary : palette.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

class _CaptureSubjectRow extends StatelessWidget {
  const _CaptureSubjectRow({
    required this.palette,
    required this.subject,
    required this.totalSeconds,
  });

  final AppPalette palette;
  final StudySubject subject;
  final int totalSeconds;

  @override
  Widget build(BuildContext context) {
    final swatch = AppHighlighterPalette.colorAt(subject.colorIndex);
    final ratio = totalSeconds <= 0
        ? 0.0
        : (subject.focusSeconds / totalSeconds).clamp(0.0, 1.0);
    final percent = (ratio * 100).round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: swatch,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
            const SizedBox(width: AppSpacing.innerGap),
            Expanded(
              child: Text(
                subject.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textPrimary,
                ),
              ),
            ),
            if (totalSeconds > 0 && subject.focusSeconds > 0) ...<Widget>[
              Text(
                '$percent%',
                style: AppTextStyles.tabular(
                  TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              formatFocusHms(subject.focusSeconds),
              style: AppTextStyles.tabular(
                TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: subject.focusSeconds > 0
                      ? palette.textPrimary
                      : palette.textMuted,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: SizedBox(
            height: 5,
            child: Stack(
              children: <Widget>[
                ColoredBox(
                  color: palette.surfaceElevated,
                  child: const SizedBox.expand(),
                ),
                FractionallySizedBox(
                  widthFactor: ratio,
                  alignment: Alignment.centerLeft,
                  child: ColoredBox(
                    color: swatch,
                    child: const SizedBox.expand(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
