import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/daily_planner_page.dart';
import '../../models/exam_info.dart';
import '../../models/study_log_entry.dart';
import '../../models/study_subject.dart';
import '../../models/user_study_profile.dart';
import '../../services/study_card_sharer.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../utils/focus_time_formatter.dart';
import '../../utils/yearly_rgb_palette.dart';
import '../../widgets/segmented_pill_bar.dart';
import '../planner/widgets/daily_study_sheet_card.dart';
import '../planner/widgets/focus_comparison_card.dart';
import '../planner/widgets/monthly_focus_heatmap_card.dart';
import '../planner/widgets/yearly_rgb_ring_card.dart';

/// 공유 인증샷 카드 템플릿 유형.
enum StudyShareTemplate {
  focusCompare,
  dailyPlanner,
  monthlyGrass,
  annualJourney,
}

/// 공유 인증샷 카드 비율·스티커 형식.
enum StudyShareAspect {
  story9x16,
  feed4x5,
  stickerOverlay,
}

/// 1탭 공스타그램 9:16 / 4:5 / 투명 스티커 공부 인증 카드 생성·공유 시트를 연다.
Future<void> showStudyShareCardSheet(
  BuildContext context, {
  required DateTime selectedDate,
  required ExamInfo examInfo,
  required UserStudyProfile profile,
  required DailyPlannerPage page,
  required Map<String, DailyPlannerPage> dailyPages,
  required int selectedDateFocusSeconds,
  required Map<String, int> dailyFocusSeconds,
  required List<StudyLogEntry> studyLogs,
  required List<StudySubject> subjects,
  DateTime? journeyStartDate,
  StudyShareTemplate initialTemplate = StudyShareTemplate.focusCompare,
  StudyCardPngSharer? pngSharer,
  VoidCallback? onOpenFullCapture,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _StudyShareCardSheet(
      selectedDate: selectedDate,
      examInfo: examInfo,
      profile: profile,
      page: page,
      dailyPages: dailyPages,
      selectedDateFocusSeconds: selectedDateFocusSeconds,
      dailyFocusSeconds: dailyFocusSeconds,
      studyLogs: studyLogs,
      subjects: subjects,
      journeyStartDate: journeyStartDate,
      initialTemplate: initialTemplate,
      pngSharer: pngSharer,
      onOpenFullCapture: onOpenFullCapture,
    ),
  );
}

class _StudyShareCardSheet extends StatefulWidget {
  const _StudyShareCardSheet({
    required this.selectedDate,
    required this.examInfo,
    required this.profile,
    required this.page,
    required this.dailyPages,
    required this.selectedDateFocusSeconds,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    required this.subjects,
    this.journeyStartDate,
    required this.initialTemplate,
    this.pngSharer,
    this.onOpenFullCapture,
  });

  final DateTime selectedDate;
  final ExamInfo examInfo;
  final UserStudyProfile profile;
  final DailyPlannerPage page;
  final Map<String, DailyPlannerPage> dailyPages;
  final int selectedDateFocusSeconds;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final List<StudySubject> subjects;
  final DateTime? journeyStartDate;
  final StudyShareTemplate initialTemplate;
  final StudyCardPngSharer? pngSharer;
  final VoidCallback? onOpenFullCapture;

  @override
  State<_StudyShareCardSheet> createState() => _StudyShareCardSheetState();
}

class _StudyShareCardSheetState extends State<_StudyShareCardSheet> {
  static const List<AppThemeMode> _cardThemes = <AppThemeMode>[
    AppThemeMode.natural,
    AppThemeMode.mint,
    AppThemeMode.light,
    AppThemeMode.dark,
  ];

  final GlobalKey _boundaryKey = GlobalKey();
  late StudyShareTemplate _template;
  StudyShareAspect _aspect = StudyShareAspect.story9x16;
  AppThemeMode _cardThemeMode = AppThemeMode.natural;
  bool _cardThemeInitialized = false;
  bool _isExporting = false;

  @override
  void initState() {
    super.initState();
    _template = widget.initialTemplate;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_cardThemeInitialized) {
      _cardThemeMode = AppPalette.of(context).mode;
      _cardThemeInitialized = true;
    }
  }

  String _buildShareText() {
    final dateLabel = formatPlannerFullDate(widget.selectedDate);
    final actualHm = formatTimetableKoreanHm(
      widget.selectedDateFocusSeconds ~/ 60,
    );
    final targetHm = formatTimetableKoreanHm(widget.page.plannedMinutes);
    final quote = widget.page.quote.trim();
    final streakDays = computeFocusStreakDays(
      widget.dailyFocusSeconds,
      today: widget.selectedDate,
    );

    final buffer = StringBuffer()
      ..writeln('[모두의 시험] $dateLabel 공부 인증 (${widget.profile.track.shortLabel})')
      ..writeln(
        '· 오늘 실제 순공: $actualHm (${formatFocusHms(widget.selectedDateFocusSeconds)})',
      )
      ..writeln(
        '· 오늘 목표 시간: $targetHm (달성 ${widget.page.planAdherencePercent}%)',
      );
    if (streakDays > 0) {
      buffer.writeln('· 연속 공부: $streakDays일째');
    }
    if (widget.page.tasks.isNotEmpty) {
      buffer.writeln(
        '· 오늘 할 일 완료: ${widget.page.completedTaskCount} / ${widget.page.tasks.length}',
      );
    }
    if (quote.isNotEmpty) {
      buffer.writeln('· 오늘의 다짐: "$quote"');
    }
    buffer.writeln('#모두의시험 #공스타그램');
    return buffer.toString().trimRight();
  }

  Future<void> _copyTextSummary() async {
    HapticFeedback.lightImpact();
    try {
      await Clipboard.setData(
        ClipboardData(text: _buildShareText()),
      ).timeout(const Duration(milliseconds: 250));
    } catch (_) {}
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('공부 인증 텍스트를 클립보드에 복사했어요!'),
        duration: Duration(seconds: 2),
      ),
    );
  }

  Future<void> _shareOrSavePngCard() async {
    if (_isExporting) return;
    HapticFeedback.lightImpact();
    setState(() => _isExporting = true);
    try {
      final renderObject = _boundaryKey.currentContext?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        return;
      }
      final image = await renderObject.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (byteData == null || !mounted) return;

      final bytes = byteData.buffer.asUint8List();
      final dateKey = focusDateKey(widget.selectedDate);
      final sharer = widget.pngSharer ?? shareOrSaveStudyCardPng;
      final outcome = await sharer(
        bytes,
        fileName: 'modu_exam_${dateKey}_${_template.name}.png',
        caption: _buildShareText(),
      );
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
              content: Text('인증샷 공유 시트를 열었어요!'),
              duration: Duration(seconds: 2),
            ),
          );
        case ShareCardOutcome.downloadedFile:
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('고화질 인증샷 PNG가 저장되었어요!'),
              duration: Duration(seconds: 2),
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
        final palette = AppPalette.of(dialogContext);
        return Dialog(
          key: const Key('share_png_preview_dialog'),
          backgroundColor: palette.surface,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  '인증샷 이미지 미리보기',
                  style: AppTextStyles.title(dialogContext),
                ),
                const SizedBox(height: 6),
                Text(
                  _aspect == StudyShareAspect.stickerOverlay
                      ? '투명 배경 스티커 이미지예요. 인스타 스토리에 얹어 활용해 보세요.'
                      : '인스타 스토리/피드 올리기용 고해상도 이미지예요.',
                  textAlign: TextAlign.center,
                  style: AppTextStyles.caption(dialogContext),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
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
    final palette = AppPalette.of(context);
    final cardPalette = AppPalette.forMode(_cardThemeMode);
    final isStory = _aspect == StudyShareAspect.story9x16;
    final isSticker = _aspect == StudyShareAspect.stickerOverlay;
    final canvasHeight = isSticker ? 250.0 : (isStory ? 533.0 : 375.0);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        key: const Key('study_share_card_sheet'),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 18),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '오늘 공부 인증샷 카드',
                      style: AppTextStyles.title(context),
                    ),
                  ),
                  if (widget.onOpenFullCapture != null) ...<Widget>[
                    Material(
                      color: palette.primaryTint,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      clipBehavior: Clip.hardEdge,
                      child: InkWell(
                        key: const Key('open_full_capture_from_card_sheet'),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          final callback = widget.onOpenFullCapture!;
                          Navigator.of(context).pop();
                          callback();
                        },
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(
                                Icons.screenshot_rounded,
                                size: 13,
                                color: palette.primary,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '순공 전체 캡처',
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: palette.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ],
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close, color: palette.textSecondary),
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SegmentedPillBar<StudyShareTemplate>(
                height: 36,
                items: const <({
                  Key? key,
                  String label,
                  StudyShareTemplate value,
                })>[
                  (
                    key: Key('share_tpl_focus'),
                    label: 'Focus 비교',
                    value: StudyShareTemplate.focusCompare,
                  ),
                  (
                    key: Key('share_tpl_daily'),
                    label: 'Daily',
                    value: StudyShareTemplate.dailyPlanner,
                  ),
                  (
                    key: Key('share_tpl_monthly'),
                    label: '월간 잔디',
                    value: StudyShareTemplate.monthlyGrass,
                  ),
                  (
                    key: Key('share_tpl_annual'),
                    label: '365 여정',
                    value: StudyShareTemplate.annualJourney,
                  ),
                ],
                selectedValue: _template,
                onChanged: (next) => setState(() => _template = next),
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _AspectChipButton(
                      buttonKey: const Key('share_ratio_story'),
                      label: '9:16 스토리',
                      selected: _aspect == StudyShareAspect.story9x16,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _aspect = StudyShareAspect.story9x16);
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _AspectChipButton(
                      buttonKey: const Key('share_ratio_feed'),
                      label: '4:5 피드',
                      selected: _aspect == StudyShareAspect.feed4x5,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _aspect = StudyShareAspect.feed4x5);
                      },
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _AspectChipButton(
                      buttonKey: const Key('share_ratio_sticker'),
                      label: '투명 스티커',
                      selected: isSticker,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(
                          () => _aspect = StudyShareAspect.stickerOverlay,
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Text(
                    '카드 색감',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  for (var i = 0; i < _cardThemes.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 5),
                    Expanded(
                      child: _CardThemePill(
                        buttonKey: Key('share_theme_${_cardThemes[i].name}'),
                        mode: _cardThemes[i],
                        selected: _cardThemeMode == _cardThemes[i],
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _cardThemeMode = _cardThemes[i]);
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSticker
                      ? palette.surfaceElevated
                      : palette.background,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: palette.border, width: 1),
                ),
                alignment: Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: RepaintBoundary(
                      key: _boundaryKey,
                      child: SizedBox(
                        width: 300,
                        height: canvasHeight,
                        child: isSticker
                            ? _StickerOverlayCanvas(
                                cardPalette: cardPalette,
                                selectedDate: widget.selectedDate,
                                examInfo: widget.examInfo,
                                profile: widget.profile,
                                page: widget.page,
                                selectedDateFocusSeconds:
                                    widget.selectedDateFocusSeconds,
                                dailyFocusSeconds: widget.dailyFocusSeconds,
                              )
                            : _SharePosterCanvas(
                                cardPalette: cardPalette,
                                template: _template,
                                isStory: isStory,
                                selectedDate: widget.selectedDate,
                                examInfo: widget.examInfo,
                                profile: widget.profile,
                                page: widget.page,
                                dailyPages: widget.dailyPages,
                                selectedDateFocusSeconds:
                                    widget.selectedDateFocusSeconds,
                                dailyFocusSeconds: widget.dailyFocusSeconds,
                                studyLogs: widget.studyLogs,
                                subjects: widget.subjects,
                                journeyStartDate: widget.journeyStartDate,
                              ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('share_copy_text_button'),
                      onPressed: _copyTextSummary,
                      icon: const Icon(Icons.copy_rounded, size: 17),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('텍스트 복사'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('share_save_png_button'),
                      onPressed: _isExporting ? null : _shareOrSavePngCard,
                      icon: const Icon(Icons.ios_share_rounded, size: 18),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 48),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(_isExporting ? '생성 중...' : '1탭 바로 공유'),
                      ),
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

class _AspectChipButton extends StatelessWidget {
  const _AspectChipButton({
    required this.buttonKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key buttonKey;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primaryTint : palette.background,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 1,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: selected ? palette.primary : palette.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardThemePill extends StatelessWidget {
  const _CardThemePill({
    required this.buttonKey,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final Key buttonKey;
  final AppThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primary : palette.background,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: mode.previewSwatch,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? palette.onPrimary.withValues(alpha: 0.7)
                        : palette.textPrimary.withValues(alpha: 0.35),
                    width: 0.9,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    mode.label,
                    maxLines: 1,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: selected ? palette.onPrimary : palette.textBody,
                    ),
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

/// 책상·공부 인증 사진 위에 얹어 쓰는 투명 배경 스탬프 스티커 카드.
class _StickerOverlayCanvas extends StatelessWidget {
  const _StickerOverlayCanvas({
    required this.cardPalette,
    required this.selectedDate,
    required this.examInfo,
    required this.profile,
    required this.page,
    required this.selectedDateFocusSeconds,
    required this.dailyFocusSeconds,
  });

  final AppPalette cardPalette;
  final DateTime selectedDate;
  final ExamInfo examInfo;
  final UserStudyProfile profile;
  final DailyPlannerPage page;
  final int selectedDateFocusSeconds;
  final Map<String, int> dailyFocusSeconds;

  @override
  Widget build(BuildContext context) {
    final streakDays = computeFocusStreakDays(
      dailyFocusSeconds,
      today: selectedDate,
    );
    final dateStr = formatPlannerFullDate(selectedDate);
    final quote = page.quote.trim();

    return ColoredBox(
      color: Colors.transparent,
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: cardPalette.surface.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: cardPalette.border, width: 1.2),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Flexible(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: cardPalette.primaryTint,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        profile.track.shortLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.primary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    examInfo.dDayLabel(),
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: cardPalette.textSecondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (streakDays > 0)
                    Text(
                      '$streakDays일 연속',
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: cardPalette.primary,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                dateStr,
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: cardPalette.textSecondary,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  formatFocusHms(selectedDateFocusSeconds),
                  style: AppTextStyles.displayNumeric(context).copyWith(
                    fontSize: 36,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                    color: cardPalette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: cardPalette.background.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cardPalette.border, width: 1),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '목표 ${formatTimetableKoreanHm(page.plannedMinutes)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.tabular(
                          AppTextStyles.caption(context).copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: cardPalette.textBody,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '달성 ${page.planAdherencePercent}%',
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: cardPalette.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (quote.isNotEmpty) ...<Widget>[
                const SizedBox(height: 8),
                Text(
                  '"$quote"',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 10.5,
                    color: cardPalette.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Text(
                    '모두의 시험',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: cardPalette.textPrimary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '#공스타그램',
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: cardPalette.primary,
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

class _SharePosterCanvas extends StatelessWidget {
  const _SharePosterCanvas({
    required this.cardPalette,
    required this.template,
    required this.isStory,
    required this.selectedDate,
    required this.examInfo,
    required this.profile,
    required this.page,
    required this.dailyPages,
    required this.selectedDateFocusSeconds,
    required this.dailyFocusSeconds,
    required this.studyLogs,
    required this.subjects,
    this.journeyStartDate,
  });

  final AppPalette cardPalette;
  final StudyShareTemplate template;
  final bool isStory;
  final DateTime selectedDate;
  final ExamInfo examInfo;
  final UserStudyProfile profile;
  final DailyPlannerPage page;
  final Map<String, DailyPlannerPage> dailyPages;
  final int selectedDateFocusSeconds;
  final Map<String, int> dailyFocusSeconds;
  final List<StudyLogEntry> studyLogs;
  final List<StudySubject> subjects;
  final DateTime? journeyStartDate;

  @override
  Widget build(BuildContext context) {
    final palette = cardPalette;
    final colors = FocusCompareColors.forPalette(palette);
    final dateStr = formatPlannerFullDate(selectedDate);
    final quote = page.quote.trim();

    return Container(
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.border, width: 1.2),
      ),
      padding: EdgeInsets.fromLTRB(
        14,
        isStory ? 18 : 13,
        14,
        isStory ? 14 : 11,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Text(
                  profile.track.shortLabel,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: palette.textBody,
                  ),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  examInfo.dDayLabel(),
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            dateStr,
            style: AppTextStyles.tabular(
              AppTextStyles.title(context).copyWith(
                fontSize: 15,
                color: palette.textPrimary,
              ),
            ),
          ),
          if (quote.isNotEmpty) ...<Widget>[
            const SizedBox(height: 3),
            Text(
              '"$quote"',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: palette.textSecondary,
              ),
            ),
          ],
          SizedBox(height: isStory ? 10 : 7),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: palette.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: palette.border, width: 1),
              ),
              padding: const EdgeInsets.all(10),
              child: _buildTemplateBody(context, palette, colors),
            ),
          ),
          SizedBox(height: isStory ? 10 : 7),
          Row(
            children: <Widget>[
              Text(
                '모두의 시험',
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: palette.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '목표와 순공의 기록',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 9.5,
                    color: palette.textMuted,
                  ),
                ),
              ),
              Text(
                '#공스타그램',
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTemplateBody(
    BuildContext context,
    AppPalette palette,
    FocusCompareColors colors,
  ) {
    switch (template) {
      case StudyShareTemplate.focusCompare:
        return _buildFocusTemplate(context, palette, colors);
      case StudyShareTemplate.dailyPlanner:
        return _buildDailyTemplate(context, palette);
      case StudyShareTemplate.monthlyGrass:
        return _buildMonthlyGrassTemplate(context, palette);
      case StudyShareTemplate.annualJourney:
        return _buildAnnualTemplate(context, palette);
    }
  }

  Widget _buildFocusTemplate(
    BuildContext context,
    AppPalette palette,
    FocusCompareColors colors,
  ) {
    final actualMins = selectedDateFocusSeconds ~/ 60;
    final rowH = isStory ? 11.5 : 7.0;
    final gridH = DailyPlannerPage.defaultVisibleHourCount * rowH;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _ShareKpiColumn(
                label: '오늘 목표',
                value: formatTimetableKoreanHm(page.plannedMinutes),
                accent: colors.plannedBorder,
                labelColor: palette.textSecondary,
              ),
            ),
            Container(width: 1, height: 28, color: palette.border),
            const SizedBox(width: 8),
            Expanded(
              child: _ShareKpiColumn(
                label: '타이머 순공',
                value: formatTimetableKoreanHm(actualMins),
                accent: colors.actualStroke,
                labelColor: palette.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            _ShareMiniTag(
              text: '달성 ${formatDurationMinutesKorean(page.matchedMinutes)}',
              color: palette.primaryTint,
              textColor: colors.actualStroke,
            ),
            const SizedBox(width: 4),
            _ShareMiniTag(
              text: '미달성 ${formatDurationMinutesKorean(page.plannedOnlyMinutes)}',
              color: palette.background,
              textColor: colors.plannedBorder,
            ),
            const SizedBox(width: 4),
            _ShareMiniTag(
              text: '계획외 ${formatDurationMinutesKorean(page.extraFocusMinutes)}',
              color: palette.background,
              textColor: colors.actualStroke,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: double.infinity,
                height: math.min(gridH, isStory ? 240 : 145),
                child: CustomPaint(
                  painter: FocusComparisonTimetablePainter(
                    visibleHourCount: DailyPlannerPage.defaultVisibleHourCount,
                    rowHeight: rowH,
                    hourColWidth: 18,
                    plannedSlots: page.slotSubjects,
                    focusSlots: page.focusSlots,
                    inspectedSpan: null,
                    palette: palette,
                    colors: colors,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildDailyTemplate(BuildContext context, AppPalette palette) {
    final subjectColorMap = <String, Color>{
      DailyPlannerPage.defaultSubjectId: AppHighlighterPalette.colorAt(0),
      for (final s in subjects) s.id: AppHighlighterPalette.colorAt(s.colorIndex),
    };
    final rowH = isStory ? 11.5 : 7.0;
    final tasks = page.tasks.take(isStory ? 6 : 3).toList(growable: false);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '목표 ${formatTimetableKoreanHm(page.plannedMinutes)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabular(
                  AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 13,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '할 일 ${page.completedTaskCount}/${page.tasks.length}',
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                flex: 55,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    if (tasks.isEmpty)
                      Text(
                        '등록된 할 일이 없습니다.',
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10,
                          color: palette.textMuted,
                        ),
                      )
                    else
                      for (final t in tasks)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Row(
                            children: <Widget>[
                              Icon(
                                t.isDone
                                    ? Icons.check_box_rounded
                                    : Icons.check_box_outline_blank_rounded,
                                size: 12,
                                color: t.isDone
                                    ? palette.primary
                                    : palette.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  t.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.caption(context).copyWith(
                                    fontSize: 10,
                                    decoration: t.isDone
                                        ? TextDecoration.lineThrough
                                        : null,
                                    color: t.isDone
                                        ? palette.textMuted
                                        : palette.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                flex: 45,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: SizedBox(
                      width: double.infinity,
                      height: DailyPlannerPage.defaultVisibleHourCount * rowH,
                      child: CustomPaint(
                        painter: TenMinuteTimetablePainter(
                          visibleHourCount:
                              DailyPlannerPage.defaultVisibleHourCount,
                          rowHeight: rowH,
                          hourColWidth: 16,
                          slotSubjects: page.slotSubjects,
                          subjectColors: subjectColorMap,
                          inspectedSpan: null,
                          palette: palette,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Color _grassFillColor(AppPalette palette, int level) {
    switch (level) {
      case 1:
        return palette.primary.withValues(alpha: 0.18);
      case 2:
        return palette.primary.withValues(alpha: 0.40);
      case 3:
        return palette.primary.withValues(alpha: 0.68);
      case 4:
        return palette.primary;
      default:
        return palette.background;
    }
  }

  Widget _buildMonthlyGrassTemplate(BuildContext context, AppPalette palette) {
    final norm = normalizePlannerDate(selectedDate);
    final stats = MonthlyFocusStats.compute(
      year: norm.year,
      month: norm.month,
      dailyFocusSeconds: dailyFocusSeconds,
    );
    final firstDay = DateTime(norm.year, norm.month, 1);
    final leadingEmpty = firstDay.weekday % 7;
    final rowCount = ((leadingEmpty + stats.daysInMonth) / 7).ceil();
    final cellHeight = isStory ? 28.0 : 18.0;
    const weekdays = <String>['일', '월', '화', '수', '목', '금', '토'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '${norm.year}년 ${norm.month}월 공부 잔디',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabular(
                  AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 12.5,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${stats.activeStudyDays}/${stats.daysInMonth}일',
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '월간 총 ${formatFocusCompactDuration(stats.totalFocusSeconds)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '최장 연속 ${stats.longestMonthlyStreak}일',
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            for (var i = 0; i < weekdays.length; i++) ...<Widget>[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                child: Center(
                  child: Text(
                    weekdays[i],
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 8.5,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 4),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              for (var row = 0; row < rowCount; row++) ...<Widget>[
                if (row > 0) const SizedBox(height: 3),
                Row(
                  children: <Widget>[
                    for (var col = 0; col < 7; col++) ...<Widget>[
                      if (col > 0) const SizedBox(width: 3),
                      Expanded(
                        child: Builder(
                          builder: (context) {
                            final dayNum = row * 7 + col - leadingEmpty + 1;
                            if (dayNum < 1 || dayNum > stats.daysInMonth) {
                              return SizedBox(height: cellHeight);
                            }
                            final key = focusDateKey(
                              DateTime(norm.year, norm.month, dayNum),
                            );
                            final sec = dailyFocusSeconds[key] ?? 0;
                            final level = MonthlyFocusStats.intensityLevel(sec);
                            final isSelected = dayNum == norm.day;
                            final fill = _grassFillColor(palette, level);
                            final textColor = level >= 3
                                ? palette.onPrimary
                                : palette.textPrimary;

                            return Container(
                              height: cellHeight,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: fill,
                                borderRadius: BorderRadius.circular(5),
                                border: Border.all(
                                  color: isSelected
                                      ? palette.textPrimary
                                      : palette.border.withValues(alpha: 0.45),
                                  width: isSelected ? 1.4 : 0.7,
                                ),
                              ),
                              child: Text(
                                '$dayNum',
                                style: AppTextStyles.tabular(
                                  AppTextStyles.caption(context).copyWith(
                                    fontSize: isStory ? 9.5 : 7.5,
                                    fontWeight: isSelected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: textColor,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildAnnualTemplate(BuildContext context, AppPalette palette) {
    final anchor = resolveJourneyStartDate(
      customStartDate: journeyStartDate,
      fallbackDate: selectedDate,
      dailyPages: dailyPages,
      dailyFocusSeconds: dailyFocusSeconds,
      studyLogs: studyLogs,
    );
    final range = studyJourneyRangeFor(anchor);
    final recordedDays = collectRecordedDaysForRange(
      range: range,
      dailyPages: dailyPages,
      dailyFocusSeconds: dailyFocusSeconds,
      studyLogs: studyLogs,
    );
    final longestStreak = computeLongestStreakForYear(
      recordedDays,
      totalDays: range.totalDays,
    );
    final journeySec = computeJourneyFocusSeconds(
      range: range,
      dailyFocusSeconds: dailyFocusSeconds,
    );
    final wheelSize = isStory ? 175.0 : 126.0;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        Text(
          range.yearSpanTitle,
          style: AppTextStyles.tabular(
            AppTextStyles.title(context).copyWith(
              fontSize: 16,
              color: palette.textPrimary,
            ),
          ),
        ),
        Text(
          range.periodLabel,
          style: AppTextStyles.tabular(
            AppTextStyles.caption(context).copyWith(
              fontSize: 9.5,
              color: palette.textSecondary,
            ),
          ),
        ),
        SizedBox(height: isStory ? 12 : 6),
        SizedBox(
          width: wheelSize,
          height: wheelSize,
          child: Stack(
            alignment: Alignment.center,
            children: <Widget>[
              Positioned.fill(
                child: CustomPaint(
                  painter: YearlyRgbWheelPainter(
                    range: range,
                    totalDays: range.totalDays,
                    recordedDays: recordedDays,
                    trackColor: palette.surfaceElevated,
                    tickColor: palette.textSecondary,
                    selectedDotColor: palette.textPrimary,
                    ringWidth: isStory ? 12 : 9,
                    showMonthLabels: isStory,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '${recordedDays.length}',
                    style: AppTextStyles.displayNumeric(context).copyWith(
                      fontSize: isStory ? 24 : 20,
                      color: palette.textPrimary,
                    ),
                  ),
                  Text(
                    '/ ${range.totalDays}일',
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 9.5,
                        color: palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: isStory ? 12 : 6),
        Text(
          '최장 연속 $longestStreak일 · 여정 순공 ${formatTimetableKoreanHm(journeySec ~/ 60)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.tabular(
            AppTextStyles.caption(context).copyWith(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: palette.textBody,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareKpiColumn extends StatelessWidget {
  const _ShareKpiColumn({
    required this.label,
    required this.value,
    required this.accent,
    required this.labelColor,
  });

  final String label;
  final String value;
  final Color accent;
  final Color labelColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: AppTextStyles.caption(context).copyWith(
            fontSize: 9.5,
            color: labelColor,
          ),
        ),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: AppTextStyles.displayNumeric(context).copyWith(
              fontSize: 15.5,
              color: accent,
            ),
          ),
        ),
      ],
    );
  }
}

class _ShareMiniTag extends StatelessWidget {
  const _ShareMiniTag({
    required this.text,
    required this.color,
    required this.textColor,
  });

  final String text;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(6),
        ),
        alignment: Alignment.center,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            maxLines: 1,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
