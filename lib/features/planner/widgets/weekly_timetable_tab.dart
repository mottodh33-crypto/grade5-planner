import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_session.dart';
import '../../../models/grade_summary.dart';
import '../../../models/university_gpa.dart';
import '../../../models/weekly_timetable.dart';
import '../../../services/timetable_exporter.dart';
import '../../../services/timetable_image_picker.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/pressable_scale.dart';
import '../../../widgets/segmented_pill_bar.dart';
import '../../../widgets/theme_mode_button.dart';

/// 에브리타임(에타) 감성의 주간 시간표 + 학점/내신 요약 카드.
class WeeklyTimetableTab extends StatefulWidget {
  const WeeklyTimetableTab({
    super.key,
    required this.store,
    required this.onChanged,
    this.imagePicker,
    this.sessions = const <ExamSession>[],
    this.universityGpa = const UniversityGpaData(),
    this.onOpenCalculator,
    this.themeMode = AppThemeMode.natural,
    this.onToggleThemeMode,
  });

  final WeeklyTimetableStore store;
  final ValueChanged<WeeklyTimetableStore> onChanged;
  final TimetableImagePicker? imagePicker;
  final List<ExamSession> sessions;
  final UniversityGpaData universityGpa;
  final void Function({required bool universityMode})? onOpenCalculator;
  final AppThemeMode themeMode;
  final VoidCallback? onToggleThemeMode;

  @override
  State<WeeklyTimetableTab> createState() => _WeeklyTimetableTabState();
}

class _WeeklyTimetableTabState extends State<WeeklyTimetableTab> {
  static int _blockSeq = 0;

  final GlobalKey _boundaryKey = GlobalKey();
  String? _activeStampSubject;
  bool _isExporting = false;
  bool _isCompactView = false;
  bool? _gpaModeOverride;

  TimetableImagePicker get _picker =>
      widget.imagePicker ?? GalleryTimetableImagePicker();

  String _nextBlockId() {
    _blockSeq++;
    return 'tt_${DateTime.now().microsecondsSinceEpoch}_$_blockSeq';
  }

  @override
  void didUpdateWidget(covariant WeeklyTimetableTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.store.activeKey != oldWidget.store.activeKey) {
      if (widget.store.activeLevel != oldWidget.store.activeLevel) {
        _gpaModeOverride = null;
      }
      if (_activeStampSubject != null) {
        final hasInNewPage = widget.store.activePage.distinctSubjectNames.any(
          (n) =>
              WeeklyTimetablePage.normalizeSubjectKey(n) ==
              WeeklyTimetablePage.normalizeSubjectKey(_activeStampSubject!),
        );
        if (!hasInNewPage) {
          _activeStampSubject = null;
        }
      }
    }
  }

  void _shiftStartHour(int delta) {
    final settings = widget.store.activePage.settings;
    final nextStart = (settings.startHour + delta).clamp(0, settings.endHour - 2);
    if (nextStart == settings.startHour) return;
    HapticFeedback.lightImpact();
    widget.onChanged(
      widget.store.updateActiveSettings(
        settings.copyWith(startHour: nextStart),
      ),
    );
  }

  void _shiftEndHour(int delta) {
    final settings = widget.store.activePage.settings;
    final nextEnd = (settings.endHour + delta).clamp(settings.startHour + 2, 24);
    if (nextEnd == settings.endHour) return;
    HapticFeedback.lightImpact();
    widget.onChanged(
      widget.store.updateActiveSettings(
        settings.copyWith(endHour: nextEnd),
      ),
    );
  }

  void _stampAtEmptySlot(int dayOfWeek, int startMinute) {
    final stampName = _activeStampSubject;
    if (stampName == null || stampName.trim().isEmpty) return;

    HapticFeedback.lightImpact();
    final page = widget.store.activePage;
    final periods = page.settings.generatePeriods(maxPeriods: 12);

    var blockStart = startMinute;
    var blockEnd = (startMinute + page.settings.classDurationMinutes)
        .clamp(startMinute + 10, 24 * 60);
    int? matchedPeriod;
    for (final slot in periods) {
      if (slot.startMinute >= startMinute &&
          slot.startMinute < startMinute + 60) {
        blockStart = slot.startMinute;
        blockEnd = slot.endMinute;
        matchedPeriod = slot.periodNumber;
        break;
      }
    }

    var matchedColor = page.blocks.length % AppSubjectColors.palette.length;
    for (final b in page.blocks) {
      if (WeeklyTimetablePage.normalizeSubjectKey(b.subjectName) ==
          WeeklyTimetablePage.normalizeSubjectKey(stampName)) {
        matchedColor = b.colorIndex;
        break;
      }
    }

    final created = WeeklyTimetableBlock(
      id: _nextBlockId(),
      dayOfWeek: dayOfWeek,
      startMinute: blockStart,
      endMinute: blockEnd,
      periodNumber: matchedPeriod,
      subjectName: stampName.trim(),
      colorIndex: matchedColor,
    );
    widget.onChanged(widget.store.upsertBlock(created));
  }

  Future<void> _editTitle() async {
    HapticFeedback.lightImpact();
    final page = widget.store.activePage;
    final savedTitle = await showDialog<String>(
      context: context,
      builder: (context) => _TitleEditorDialog(initialTitle: page.title),
    );
    if (savedTitle != null && mounted) {
      widget.onChanged(widget.store.updateActiveTitle(savedTitle));
    }
  }

  Future<void> _openBatchPhotoSheet() async {
    HapticFeedback.lightImpact();
    if (widget.store.activePage.distinctSubjectNames.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('먼저 시간표에 수업을 1개 이상 추가해 주세요.')),
      );
      return;
    }

    var liveStore = widget.store;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _BatchSubjectPhotoSheet(
        initialStore: liveStore,
        imagePicker: _picker,
        onStoreChanged: (updated) {
          liveStore = updated;
          widget.onChanged(updated);
        },
      ),
    );
  }

  Future<void> _openCopySeasonSheet() async {
    HapticFeedback.lightImpact();
    final candidates = widget.store.pages.values
        .where(
          (p) =>
              p.pageKey != widget.store.activeKey && p.blocks.isNotEmpty,
        )
        .toList(growable: false);

    if (candidates.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('복사할 다른 학기/방학 시간표가 아직 없어요.')),
      );
      return;
    }

    final selectedSourceKey = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        final palette = AppPalette.of(context);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('다른 시즌에서 시간표 복사', style: AppTextStyles.title(context)),
                const SizedBox(height: 6),
                Text(
                  '수업 배치, 교시 설정, 과목 공통 사진까지 한 번에 복사합니다.',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                for (var i = 0; i < candidates.length; i++) ...<Widget>[
                  if (i > 0) const SizedBox(height: 8),
                  Material(
                    color: palette.background,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      side: BorderSide(color: palette.border, width: 1),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: Key('tt_copy_source_${candidates[i].pageKey}'),
                      onTap: () =>
                          Navigator.of(context).pop(candidates[i].pageKey),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                describeScopeKey(candidates[i].pageKey),
                                style: AppTextStyles.bodySemiBold(context),
                              ),
                            ),
                            Text(
                              '${candidates[i].blocks.length}개 수업',
                              style: AppTextStyles.caption(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sectionGap),
                OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('닫기'),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (selectedSourceKey != null && mounted) {
      widget.onChanged(
        widget.store.copyPageFrom(
          selectedSourceKey,
          idGenerator: _nextBlockId,
        ),
      );
    }
  }

  Future<void> _exportTimetableImage() async {
    HapticFeedback.lightImpact();
    setState(() => _isExporting = true);
    await WidgetsBinding.instance.endOfFrame;

    Uint8List? pngBytes;
    bool downloaded = false;
    try {
      final renderObject = _boundaryKey.currentContext?.findRenderObject();
      if (renderObject is RenderRepaintBoundary) {
        final image = await renderObject.toImage(pixelRatio: 2.0);
        final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (byteData != null) {
          pngBytes = byteData.buffer.asUint8List();
          downloaded = await downloadTimetablePng(
            pngBytes,
            'modu_timetable.png',
          );
        }
      }
    } catch (_) {
      pngBytes = null;
    } finally {
      if (mounted) {
        setState(() => _isExporting = false);
      }
    }

    if (!mounted || pngBytes == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('이미지 생성 중 잠시 문제가 발생했어요.')),
        );
      }
      return;
    }

    final capturedBytes = pngBytes;
    await showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          key: const Key('tt_export_preview_dialog'),
          title: Text('시간표 이미지 저장', style: AppTextStyles.title(context)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                downloaded
                    ? 'PNG 파일(modu_timetable.png) 다운로드를 시작했어요! 아래 이미지를 길게 눌러 저장할 수도 있어요.'
                    : '시간표 이미지를 생성했어요! 화면을 캡처하거나 공유용으로 바로 활용하세요.',
                style: AppTextStyles.caption(context),
              ),
              const SizedBox(height: 12),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 280),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.control),
                  child: Image.memory(
                    capturedBytes,
                    fit: BoxFit.contain,
                  ),
                ),
              ),
            ],
          ),
          actions: <Widget>[
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('확인'),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _openBellSettings() async {
    HapticFeedback.lightImpact();
    final updated = await showModalBottomSheet<TimetableBellSettings>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _BellSettingsSheet(
        initial: widget.store.activePage.settings,
      ),
    );
    if (updated != null && mounted) {
      widget.onChanged(widget.store.updateActiveSettings(updated));
    }
  }

  Future<void> _openBlockEditor({
    WeeklyTimetableBlock? existing,
    int? initialDay,
    int? initialStartMinute,
  }) async {
    HapticFeedback.lightImpact();
    final page = widget.store.activePage;
    final result = await showModalBottomSheet<_BlockEditorResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _BlockEditorSheet(
        page: page,
        existing: existing,
        initialDay: initialDay ?? 1,
        initialStartMinute:
            initialStartMinute ?? page.settings.firstPeriodStartMinute,
        imagePicker: _picker,
        idGenerator: _nextBlockId,
      ),
    );
    if (result == null || !mounted) return;

    if (result.deleted) {
      widget.onChanged(widget.store.deleteBlock(result.blocks.first.id));
      return;
    }

    var nextStore = widget.store.upsertBlocks(result.blocks);
    if (result.updateSharedImage && result.blocks.isNotEmpty) {
      final shared = result.sharedImage;
      final subjectName = result.blocks.first.subjectName;
      if (shared != null && shared.hasImage) {
        nextStore = nextStore.setSubjectSharedImage(subjectName, shared);
      } else {
        nextStore = nextStore.clearSubjectSharedImage(subjectName);
      }
    }
    widget.onChanged(nextStore);
  }

  Future<void> _openTimetableListSheet() async {
    HapticFeedback.lightImpact();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TimetableListSheet(
        initialStore: widget.store,
        onSelectStore: widget.onChanged,
        onRequestCopySeason: _openCopySeasonSheet,
        onRequestAddBlock: () => _openBlockEditor(),
      ),
    );
  }

  Future<void> _openTimetableSettingsSheet() async {
    HapticFeedback.lightImpact();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _TimetableSettingsSheet(
        initialStore: widget.store,
        initialStampSubject: _activeStampSubject,
        onShiftStartHour: _shiftStartHour,
        onShiftEndHour: _shiftEndHour,
        onOpenBellSettings: _openBellSettings,
        onOpenBatchPhoto: _openBatchPhotoSheet,
        onEditTitle: _editTitle,
        onSelectStampSubject: (subject) {
          setState(() => _activeStampSubject = subject);
        },
      ),
    );
  }

  Future<void> _openTimetableActionsSheet() async {
    HapticFeedback.lightImpact();
    final palette = AppPalette.of(context);
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (sheetContext) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('시간표 관리', style: AppTextStyles.title(sheetContext)),
                const SizedBox(height: 8),
                ListTile(
                  key: const Key('tt_menu_list_item'),
                  leading: Icon(
                    Icons.list_alt_rounded,
                    color: palette.textPrimary,
                  ),
                  title: const Text('시간표 목록 (학기 · 과정 변경)'),
                  onTap: () => Navigator.of(sheetContext).pop('list'),
                ),
                ListTile(
                  key: const Key('tt_copy_season_button'),
                  leading: Icon(
                    Icons.content_copy_outlined,
                    color: palette.textPrimary,
                  ),
                  title: const Text('다른 시즌에서 시간표 복사'),
                  onTap: () => Navigator.of(sheetContext).pop('copy'),
                ),
                ListTile(
                  key: const Key('tt_export_image_button'),
                  leading: Icon(
                    Icons.download_outlined,
                    color: palette.primary,
                  ),
                  title: const Text('이미지(PNG)로 저장'),
                  onTap: () => Navigator.of(sheetContext).pop('export'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (!mounted || action == null) return;
    if (action == 'list') {
      await _openTimetableListSheet();
    } else if (action == 'copy') {
      await _openCopySeasonSheet();
    } else if (action == 'export') {
      await _exportTimetableImage();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final store = widget.store;
    final page = store.activePage;
    final scopeTitle = describeScopeKey(store.activeKey);
    final headerTitle =
        page.title.trim().isNotEmpty ? page.title.trim() : '시간표';
    final isUniversityView =
        _gpaModeOverride ?? (store.activeLevel == TimetableSchoolLevel.university);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.innerGap),
          child: Row(
            children: <Widget>[
              Expanded(
                child: InkWell(
                  key: const Key('tt_open_list_button'),
                  onTap: _openTimetableListSheet,
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: 4,
                      horizontal: 0,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          scopeTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 12,
                            color: palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                headerTitle,
                                key: const Key('tt_custom_title_text'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.title(context).copyWith(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 22,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                key: const Key('tt_add_block_button'),
                onPressed: () => _openBlockEditor(),
                tooltip: '수업 추가',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                icon: Icon(
                  Icons.add_rounded,
                  size: 24,
                  color: palette.textPrimary,
                ),
              ),
              IconButton(
                key: const Key('tt_settings_button'),
                onPressed: _openTimetableSettingsSheet,
                tooltip: '시간표 설정',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                icon: Icon(
                  Icons.settings_outlined,
                  size: 21,
                  color: palette.textPrimary,
                ),
              ),
              IconButton(
                key: const Key('tt_actions_button'),
                onPressed: _openTimetableActionsSheet,
                tooltip: '시간표 관리',
                padding: const EdgeInsets.all(6),
                constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                icon: Icon(
                  Icons.library_books_outlined,
                  size: 20,
                  color: palette.textPrimary,
                ),
              ),
              if (widget.onToggleThemeMode != null) ...<Widget>[
                const SizedBox(width: 2),
                ThemeModeButton(
                  buttonKey: const Key('tt_toggle_theme_button'),
                  themeMode: widget.themeMode,
                  onPressed: widget.onToggleThemeMode!,
                  compact: true,
                ),
              ],
            ],
          ),
        ),
        if (_activeStampSubject != null) ...<Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: palette.primaryTint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '도장 모드: "$_activeStampSubject" · 아래 빈 칸 터치로 즉시 추가',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: palette.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                InkWell(
                  key: const Key('tt_stamp_off'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _activeStampSubject = null);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      '끄기',
                      style: AppTextStyles.caption(context).copyWith(
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.innerGap),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '${page.settings.showWeekend ? '월~일' : '월~금'} · ${formatHourAmPm(page.settings.startHour)} ~ ${formatHourAmPm(page.settings.endHour)}',
                  key: const Key('tt_grid_summary_label'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: palette.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppSpacing.innerGap),
              PressableScale(
                pressedScale: 0.95,
                child: Material(
                color: _isCompactView ? palette.primary : palette.surface,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('tt_compact_view_button'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    setState(() => _isCompactView = !_isCompactView);
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    height: 28,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color:
                            _isCompactView ? palette.primary : palette.border,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          _isCompactView
                              ? Icons.unfold_more_rounded
                              : Icons.crop_free_rounded,
                          size: 13.5,
                          color: _isCompactView
                              ? palette.onPrimary
                              : palette.textPrimary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          _isCompactView ? '일반 뷰' : '한눈에 보기',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: _isCompactView
                                ? palette.onPrimary
                                : palette.textPrimary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ),
            ],
          ),
        ),
        RepaintBoundary(
          key: _boundaryKey,
          child: Container(
            key: const Key('weekly_timetable_grid'),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: palette.border, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (_isExporting)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      border: Border(
                        bottom: BorderSide(color: palette.border, width: 1),
                      ),
                    ),
                    child: Text(
                      page.title.trim().isNotEmpty
                          ? page.title.trim()
                          : '$scopeTitle 시간표',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemiBold(context),
                    ),
                  ),
                _WeeklyTimetableGrid(
                  page: page,
                  compact: _isCompactView,
                  onTapEmptySlot: (day, startMinute) {
                    if (_activeStampSubject != null) {
                      _stampAtEmptySlot(day, startMinute);
                    } else {
                      _openBlockEditor(
                        initialDay: day,
                        initialStartMinute: startMinute,
                      );
                    }
                  },
                  onTapBlock: (block) => _openBlockEditor(existing: block),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        _TimetableGpaSummaryCard(
          isUniversityView: isUniversityView,
          sessions: widget.sessions,
          universityGpa: widget.universityGpa,
          onToggleMode: (nextUniv) {
            HapticFeedback.lightImpact();
            setState(() => _gpaModeOverride = nextUniv);
          },
          onOpenCalculator: () {
            HapticFeedback.lightImpact();
            widget.onOpenCalculator?.call(universityMode: isUniversityView);
          },
        ),
      ],
    );
  }
}

class _TimetableGpaSummaryCard extends StatelessWidget {
  const _TimetableGpaSummaryCard({
    required this.isUniversityView,
    required this.sessions,
    required this.universityGpa,
    required this.onToggleMode,
    required this.onOpenCalculator,
  });

  static const Color _everytimeAccent = Color(0xFFE25547);

  final bool isUniversityView;
  final List<ExamSession> sessions;
  final UniversityGpaData universityGpa;
  final ValueChanged<bool> onToggleMode;
  final VoidCallback onOpenCalculator;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final uniSummary = universityGpa.overallSummary;
    final hsSummary = GradeSummary.fromSessions(sessions);

    return FlatCard(
      key: const Key('tt_gpa_summary_card'),
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: onOpenCalculator,
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Text(
                    isUniversityView ? '학점계산기' : '내신 계산기',
                    style: AppTextStyles.title(context).copyWith(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  _ModeMicroChip(
                    key: const Key('tt_gpa_mode_univ'),
                    label: '대학',
                    selected: isUniversityView,
                    onTap: () => onToggleMode(true),
                  ),
                  const SizedBox(width: 4),
                  _ModeMicroChip(
                    key: const Key('tt_gpa_mode_hs'),
                    label: '고등',
                    selected: !isUniversityView,
                    onTap: () => onToggleMode(false),
                  ),
                  const Spacer(),
                  IconButton(
                    key: const Key('tt_open_calculator_button'),
                    onPressed: onOpenCalculator,
                    tooltip: '계산기 편집',
                    constraints: const BoxConstraints(
                      minWidth: 36,
                      minHeight: 36,
                    ),
                    padding: EdgeInsets.zero,
                    icon: Icon(
                      Icons.edit_outlined,
                      size: 20,
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: isUniversityView
                    ? Row(
                        children: <Widget>[
                          _MetricReadout(
                            label: '평균 학점',
                            valueKey: const Key('tt_gpa_avg_value'),
                            value: uniSummary.overallGpa != null
                                ? uniSummary.overallGpa!.toStringAsFixed(2)
                                : '--.--',
                            denominator:
                                '/ ${universityGpa.scale.maxPoint.toStringAsFixed(1)}',
                            accentColor: _everytimeAccent,
                          ),
                          const SizedBox(width: 24),
                          _MetricReadout(
                            label: '취득 학점',
                            valueKey: const Key('tt_gpa_credits_value'),
                            value: '${uniSummary.earnedCredits}',
                            denominator:
                                '/ ${universityGpa.targetGraduationCredits}',
                            accentColor: _everytimeAccent,
                          ),
                        ],
                      )
                    : Row(
                        children: <Widget>[
                          _MetricReadout(
                            label: '평균 내신',
                            valueKey: const Key('tt_hs_avg_value'),
                            value: hsSummary.weightedAverageGrade != null
                                ? hsSummary.weightedAverageGrade!
                                    .toStringAsFixed(2)
                                : '--.--',
                            denominator: '/ 5.0',
                            accentColor: _everytimeAccent,
                          ),
                          const SizedBox(width: 24),
                          _MetricReadout(
                            label: '반영 학점',
                            valueKey: const Key('tt_hs_credits_value'),
                            value: '${hsSummary.totalCalculatedCredits}',
                            denominator: '학점',
                            accentColor: _everytimeAccent,
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModeMicroChip extends StatelessWidget {
  const _ModeMicroChip({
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          child: Text(
            label,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.primary : palette.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricReadout extends StatelessWidget {
  const _MetricReadout({
    required this.label,
    required this.valueKey,
    required this.value,
    required this.denominator,
    required this.accentColor,
  });

  final String label;
  final Key valueKey;
  final String value;
  final String denominator;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: <Widget>[
        Text(
          label,
          style: AppTextStyles.body(context).copyWith(
            fontSize: 14,
            color: palette.textBody,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          value,
          key: valueKey,
          style: AppTextStyles.tabular(
            AppTextStyles.title(context).copyWith(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: accentColor,
            ),
          ),
        ),
        const SizedBox(width: 3),
        Text(
          denominator,
          style: AppTextStyles.tabular(
            AppTextStyles.caption(context).copyWith(
              fontSize: 13,
              color: palette.textSecondary,
            ),
          ),
        ),
      ],
    );
  }
}

class _TimetableListSheet extends StatefulWidget {
  const _TimetableListSheet({
    required this.initialStore,
    required this.onSelectStore,
    required this.onRequestCopySeason,
    required this.onRequestAddBlock,
  });

  final WeeklyTimetableStore initialStore;
  final ValueChanged<WeeklyTimetableStore> onSelectStore;
  final Future<void> Function() onRequestCopySeason;
  final Future<void> Function() onRequestAddBlock;

  @override
  State<_TimetableListSheet> createState() => _TimetableListSheetState();
}

class _TimetableListSheetState extends State<_TimetableListSheet> {
  static const Color _everytimeBadgeBg = Color(0x28E25547);
  static const Color _everytimeBadgeText = Color(0xFFE25547);

  late WeeklyTimetableStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.initialStore;
  }

  void _updateScope({
    TimetableSchoolLevel? level,
    int? year,
    TimetableTerm? term,
    bool popAfter = false,
  }) {
    HapticFeedback.lightImpact();
    final next = _store.selectScope(level: level, year: year, term: term);
    setState(() => _store = next);
    widget.onSelectStore(next);
    if (popAfter && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final years = _store.activeLevel.years;

    return ConstrainedBox(
      key: const Key('tt_list_sheet'),
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 10, 8, 6),
              child: Row(
                children: <Widget>[
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.chevron_left, size: 26),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '시간표 목록',
                        style: AppTextStyles.title(context).copyWith(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onRequestAddBlock();
                    },
                    tooltip: '수업 추가',
                    icon: const Icon(Icons.add_rounded, size: 25),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentedPillBar<TimetableSchoolLevel>(
                items: const <({
                  Key? key,
                  String label,
                  TimetableSchoolLevel value,
                })>[
                  (
                    key: Key('tt_level_high_school'),
                    label: '고등 (1~3)',
                    value: TimetableSchoolLevel.highSchool,
                  ),
                  (
                    key: Key('tt_level_university'),
                    label: '대학 (1~4)',
                    value: TimetableSchoolLevel.university,
                  ),
                  (
                    key: Key('tt_level_examinee'),
                    label: '수험·공시생',
                    value: TimetableSchoolLevel.examinee,
                  ),
                ],
                selectedValue: _store.activeLevel,
                onChanged: (level) => _updateScope(level: level),
              ),
            ),
            if (_store.activeLevel.hasMultipleYears) ...<Widget>[
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < years.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _ScopePillButton(
                          key: Key('tt_year_${years[i]}'),
                          label: '${years[i]}학년',
                          selected: _store.activeYear == years[i],
                          onTap: () => _updateScope(year: years[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                children: <Widget>[
                  for (final term in TimetableTerm.values) ...<Widget>[
                    Builder(
                      builder: (context) {
                        final keyStr = WeeklyTimetableStore.keyFor(
                          _store.activeLevel,
                          _store.activeYear,
                          term,
                        );
                        final termPage = _store.pages[keyStr];
                        final isSelected = _store.activeTerm == term;
                        final blockCount = termPage?.blocks.length ?? 0;
                        final customTitle = termPage?.title.trim() ?? '';
                        final headerLabel = _store.activeLevel ==
                                TimetableSchoolLevel.examinee
                            ? termLabelFor(_store.activeLevel, term)
                            : '${_store.activeYear}학년 ${termLabelFor(_store.activeLevel, term)}';

                        return InkWell(
                          key: Key('tt_term_${term.name}'),
                          onTap: () => _updateScope(term: term, popAfter: true),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              border: Border(
                                bottom: BorderSide(
                                  color: palette.border.withValues(alpha: 0.7),
                                  width: 1,
                                ),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  headerLabel,
                                  style: AppTextStyles.title(context).copyWith(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: <Widget>[
                                    if (isSelected) ...<Widget>[
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: _everytimeBadgeBg,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                        ),
                                        child: Text(
                                          '기본',
                                          style: AppTextStyles.caption(context)
                                              .copyWith(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: _everytimeBadgeText,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Expanded(
                                      child: Text(
                                        customTitle.isNotEmpty
                                            ? customTitle
                                            : '시간표',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTextStyles.body(context)
                                            .copyWith(
                                          color: isSelected
                                              ? palette.textPrimary
                                              : palette.textSecondary,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$blockCount개 수업',
                                      style: AppTextStyles.caption(context)
                                          .copyWith(
                                        color: palette.textMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onRequestCopySeason();
                    },
                    icon: const Icon(Icons.content_copy_outlined, size: 17),
                    label: const Text('다른 시즌에서 시간표 복사'),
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

class _TimetableSettingsSheet extends StatefulWidget {
  const _TimetableSettingsSheet({
    required this.initialStore,
    required this.initialStampSubject,
    required this.onShiftStartHour,
    required this.onShiftEndHour,
    required this.onOpenBellSettings,
    required this.onOpenBatchPhoto,
    required this.onEditTitle,
    required this.onSelectStampSubject,
  });

  final WeeklyTimetableStore initialStore;
  final String? initialStampSubject;
  final ValueChanged<int> onShiftStartHour;
  final ValueChanged<int> onShiftEndHour;
  final Future<void> Function() onOpenBellSettings;
  final Future<void> Function() onOpenBatchPhoto;
  final Future<void> Function() onEditTitle;
  final ValueChanged<String?> onSelectStampSubject;

  @override
  State<_TimetableSettingsSheet> createState() =>
      _TimetableSettingsSheetState();
}

class _TimetableSettingsSheetState extends State<_TimetableSettingsSheet> {
  late int _startHour;
  late int _endHour;
  String? _stampSubject;

  @override
  void initState() {
    super.initState();
    final settings = widget.initialStore.activePage.settings;
    _startHour = settings.startHour;
    _endHour = settings.endHour;
    _stampSubject = widget.initialStampSubject;
  }

  void _shiftStart(int delta) {
    final next = (_startHour + delta).clamp(0, _endHour - 2);
    if (next == _startHour) return;
    setState(() => _startHour = next);
    widget.onShiftStartHour(delta);
  }

  void _shiftEnd(int delta) {
    final next = (_endHour + delta).clamp(_startHour + 2, 24);
    if (next == _endHour) return;
    setState(() => _endHour = next);
    widget.onShiftEndHour(delta);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final subjectNames = widget.initialStore.activePage.distinctSubjectNames;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('시간표 설정 · 꾸미기', style: AppTextStyles.title(context)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '표시 시간 범위',
                            style: AppTextStyles.bodySemiBold(context)
                                .copyWith(fontSize: 13),
                          ),
                        ),
                        Text(
                          '${formatMinuteOfDayAmPm(_startHour * 60)} ~ ${formatMinuteOfDayAmPm(_endHour * 60)}',
                          key: const Key('tt_time_range_text'),
                          style: AppTextStyles.tabular(
                            AppTextStyles.caption(context).copyWith(
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _HourStepGroup(
                            label: '시작',
                            minusKey: const Key('tt_start_earlier'),
                            plusKey: const Key('tt_start_later'),
                            onMinus: () => _shiftStart(-1),
                            onPlus: () => _shiftStart(1),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HourStepGroup(
                            label: '종료',
                            minusKey: const Key('tt_end_earlier'),
                            plusKey: const Key('tt_end_later'),
                            onMinus: () => _shiftEnd(-1),
                            onPlus: () => _shiftEnd(1),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('tt_bell_settings_button'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenBellSettings();
                      },
                      icon: const Icon(Icons.tune_outlined, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('교시·점심 설정'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('tt_batch_photo_button'),
                      onPressed: () {
                        Navigator.of(context).pop();
                        widget.onOpenBatchPhoto();
                      },
                      icon: const Icon(Icons.photo_library_outlined, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('사진 꾸미기'),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('tt_edit_title_button'),
                onPressed: () {
                  Navigator.of(context).pop();
                  widget.onEditTitle();
                },
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('시간표 제목 편집'),
              ),
              if (subjectNames.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Text(
                  '과목 도장 찍기 (선택 후 빈 칸 터치로 1초 배치)',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    _MiniChoiceChip(
                      key: const Key('tt_stamp_sheet_off'),
                      label: '도장 끄기',
                      selected: _stampSubject == null,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _stampSubject = null);
                        widget.onSelectStampSubject(null);
                      },
                    ),
                    for (final name in subjectNames)
                      _MiniChoiceChip(
                        key: Key('tt_stamp_subject_$name'),
                        label: name,
                        selected: _stampSubject != null &&
                            WeeklyTimetablePage.normalizeSubjectKey(
                                  _stampSubject!,
                                ) ==
                                WeeklyTimetablePage.normalizeSubjectKey(name),
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() => _stampSubject = name);
                          widget.onSelectStampSubject(name);
                          Navigator.of(context).pop();
                        },
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ScopePillButton extends StatelessWidget {
  const _ScopePillButton({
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
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: SizedBox(
          height: 32,
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  label,
                  maxLines: 1,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? palette.primary : palette.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HourStepGroup extends StatelessWidget {
  const _HourStepGroup({
    required this.label,
    required this.minusKey,
    required this.plusKey,
    required this.onMinus,
    required this.onPlus,
  });

  final String label;
  final Key minusKey;
  final Key plusKey;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Text(
          label,
          style: AppTextStyles.caption(context).copyWith(fontSize: 11),
        ),
        const Spacer(),
        _MiniStepChip(key: minusKey, label: '-1h', onTap: onMinus),
        const SizedBox(width: 4),
        _MiniStepChip(key: plusKey, label: '+1h', onTap: onPlus),
      ],
    );
  }
}

class _MiniStepChip extends StatelessWidget {
  const _MiniStepChip({
    super.key,
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surface,
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: palette.border, width: 1),
          ),
          child: Text(
            label,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeeklyTimetableGrid extends StatelessWidget {
  const _WeeklyTimetableGrid({
    required this.page,
    required this.onTapEmptySlot,
    required this.onTapBlock,
    this.compact = false,
  });

  static const double _hourHeight = 52;
  static const List<String> _dayLabels = <String>[
    '월',
    '화',
    '수',
    '목',
    '금',
    '토',
    '일',
  ];

  final WeeklyTimetablePage page;
  final void Function(int dayOfWeek, int startMinute) onTapEmptySlot;
  final ValueChanged<WeeklyTimetableBlock> onTapBlock;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final settings = page.settings;
    final dayCount = settings.showWeekend ? 7 : 5;
    final hoursCount = settings.endHour - settings.startHour;
    final double timeColWidth = compact ? 38.0 : 40.0;
    final double headerHeight = compact ? 24.0 : 28.0;
    final media = MediaQuery.of(context);
    final usableHeight =
        media.size.height - media.padding.top - media.padding.bottom;
    final targetGridBodyHeight = math.max(200.0, usableHeight - 280.0);
    final double hourHeight = compact
        ? (targetGridBodyHeight / math.max(1, hoursCount)).clamp(16.0, 34.0)
        : _hourHeight;
    final totalHeight = hoursCount * hourHeight;
    final visibleStartMin = settings.visibleStartMinute;
    final visibleEndMin = settings.visibleEndMinute;
    final lunchRange = settings.lunchRange;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridWidth =
            math.max(120.0, constraints.maxWidth - timeColWidth);
        final dayWidth = gridWidth / dayCount;

        return Column(
          children: <Widget>[
            Container(
              height: headerHeight,
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                border: Border(
                  bottom: BorderSide(color: palette.border, width: 1),
                ),
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(width: timeColWidth),
                  for (var d = 0; d < dayCount; d++)
                    Container(
                      width: dayWidth,
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: palette.border, width: 1),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _dayLabels[d],
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: compact ? 10.5 : 11.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              key: const Key('tt_grid_body_box'),
              height: totalHeight,
              child: Stack(
                children: <Widget>[
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _TimetableGridLinesPainter(
                          timeColumnWidth: timeColWidth,
                          dayCount: dayCount,
                          hoursCount: hoursCount,
                          hourHeight: hourHeight,
                          borderColor: palette.border,
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: timeColWidth,
                    child: IgnorePointer(
                      child: Column(
                        children: <Widget>[
                          for (var h = settings.startHour;
                              h < settings.endHour;
                              h++)
                            SizedBox(
                              height: hourHeight,
                              child: Align(
                                alignment: Alignment.topRight,
                                child: Padding(
                                  padding: compact
                                      ? const EdgeInsets.only(
                                          top: 1.5,
                                          right: 3,
                                          left: 2,
                                        )
                                      : const EdgeInsets.only(
                                          top: 3,
                                          right: 4,
                                          left: 2,
                                        ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.topRight,
                                    child: Text(
                                      formatHourAmPm(h),
                                      key: Key('tt_hour_label_$h'),
                                      maxLines: 1,
                                      style: AppTextStyles.tabular(
                                        AppTextStyles.caption(context).copyWith(
                                          fontSize: compact ? 8.5 : 9.5,
                                          fontWeight: FontWeight.w600,
                                          letterSpacing: -0.3,
                                          color: h < 12
                                              ? palette.textMuted
                                              : palette.textSecondary,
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
                  ),
                  Positioned(
                    left: timeColWidth,
                    right: 0,
                    top: 0,
                    bottom: 0,
                    child: GestureDetector(
                      key: const Key('tt_grid_tap_surface'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) {
                        final day = ((details.localPosition.dx / dayWidth)
                                    .floor() +
                                1)
                            .clamp(1, dayCount);
                        final hour = (settings.startHour +
                                (details.localPosition.dy / hourHeight).floor())
                            .clamp(settings.startHour, settings.endHour - 1);
                        onTapEmptySlot(day, hour * 60);
                      },
                      child: const SizedBox.expand(),
                    ),
                  ),
                  if (lunchRange != null &&
                      lunchRange.endMinute > visibleStartMin &&
                      lunchRange.startMinute < visibleEndMin)
                    Builder(
                      builder: (context) {
                        final clampedStart =
                            math.max(lunchRange.startMinute, visibleStartMin);
                        final clampedEnd =
                            math.min(lunchRange.endMinute, visibleEndMin);
                        final top = ((clampedStart - visibleStartMin) / 60.0) *
                            hourHeight;
                        final height = ((clampedEnd - clampedStart) / 60.0) *
                            hourHeight;
                        final showLunchLabel = !compact || height >= 13;
                        return Positioned(
                          left: timeColWidth,
                          right: 0,
                          top: top,
                          height: height,
                          child: IgnorePointer(
                            child: Container(
                              color: palette.primaryTint.withValues(alpha: 0.25),
                              alignment: Alignment.center,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 4),
                              child: showLunchLabel
                                  ? Text(
                                      compact
                                          ? '점심 ${formatMinuteOfDayAmPm(lunchRange.startMinute)}~${formatMinuteOfDayAmPm(lunchRange.endMinute)}'
                                          : '점심시간 (${formatMinuteOfDayAmPm(lunchRange.startMinute)}~${formatMinuteOfDayAmPm(lunchRange.endMinute)})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.caption(context)
                                          .copyWith(
                                        fontSize: compact ? 8.5 : 10,
                                        fontWeight: FontWeight.w600,
                                        color: palette.textSecondary,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  for (final block in page.blocks)
                    if (block.dayOfWeek <= dayCount &&
                        block.endMinute > visibleStartMin &&
                        block.startMinute < visibleEndMin)
                      _buildPositionedBlock(
                        context: context,
                        block: block,
                        dayWidth: dayWidth,
                        hourHeight: hourHeight,
                        timeColWidth: timeColWidth,
                        visibleStartMin: visibleStartMin,
                        visibleEndMin: visibleEndMin,
                      ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildPositionedBlock({
    required BuildContext context,
    required WeeklyTimetableBlock block,
    required double dayWidth,
    required double hourHeight,
    required double timeColWidth,
    required int visibleStartMin,
    required int visibleEndMin,
  }) {
    final clampedStart = math.max(block.startMinute, visibleStartMin);
    final clampedEnd = math.min(block.endMinute, visibleEndMin);
    final top = ((clampedStart - visibleStartMin) / 60.0) * hourHeight;
    final height = math.max(
      compact ? 14.0 : 22.0,
      ((clampedEnd - clampedStart) / 60.0) * hourHeight,
    );
    final left = timeColWidth + (block.dayOfWeek - 1) * dayWidth + 0.5;
    final width = math.max(12.0, dayWidth - 1.0);

    final image = page.resolveImageForBlock(block);
    final hasCover = image != null && image.hasImage;
    final isOverride = page.hasCustomOverride(block);
    final subjectColor = AppSubjectColors.at(block.colorIndex);
    final palette = AppPalette.of(context);

    return Positioned(
      left: left,
      top: top + 0.5,
      width: width,
      height: math.max(12.0, height - 1),
      child: Material(
        color: hasCover ? palette.surfaceElevated : subjectColor,
        borderRadius: BorderRadius.circular(2),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('tt_block_${block.id}'),
          onTap: () => onTapBlock(block),
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              if (image?.base64Data != null)
                _Base64CoverImage(
                  base64Data: image!.base64Data!,
                  fallbackColor: subjectColor,
                )
              else if (image?.presetId != null)
                _TimetablePresetArt(presetId: image!.presetId!),
              if (hasCover)
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          Color(0x18000000),
                          Color(0xC80B1220),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: compact
                    ? const EdgeInsets.symmetric(
                        horizontal: 2.5,
                        vertical: 1.5,
                      )
                    : const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 4,
                      ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: hasCover
                      ? MainAxisAlignment.end
                      : MainAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      block.subjectName,
                      maxLines: compact ? (height >= 24 ? 2 : 1) : 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: compact ? 9.0 : 10.5,
                        fontWeight: FontWeight.w700,
                        height: 1.15,
                        color: const Color(0xFFFFFFFF),
                      ),
                    ),
                    if (!compact &&
                        height >= 40 &&
                        block.location.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 1),
                      Text(
                        block.location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 9.5,
                          height: 1.2,
                          color: const Color(0xE6FFFFFF),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (hasCover && (!compact || height >= 20))
                Positioned(
                  top: 2,
                  right: 2,
                  child: Container(
                    key: Key(
                      isOverride
                          ? 'tt_block_override_badge_${block.id}'
                          : 'tt_block_shared_badge_${block.id}',
                    ),
                    padding: compact
                        ? const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 0.5,
                          )
                        : const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                    decoration: BoxDecoration(
                      color: isOverride
                          ? palette.primary
                          : const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      isOverride ? '개별' : '공통',
                      style: TextStyle(
                        fontSize: compact ? 7.5 : 8.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFFFFFFF),
                        height: 1.2,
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

class _TimetableGridLinesPainter extends CustomPainter {
  const _TimetableGridLinesPainter({
    required this.timeColumnWidth,
    required this.dayCount,
    required this.hoursCount,
    required this.hourHeight,
    required this.borderColor,
  });

  final double timeColumnWidth;
  final int dayCount;
  final int hoursCount;
  final double hourHeight;
  final Color borderColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = borderColor
      ..strokeWidth = 0.8;

    final gridWidth = math.max(120.0, size.width - timeColumnWidth);
    final dayWidth = gridWidth / dayCount;

    for (var d = 0; d < dayCount; d++) {
      final x = timeColumnWidth + d * dayWidth;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }

    for (var h = 1; h <= hoursCount; h++) {
      final y = h * hourHeight;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TimetableGridLinesPainter oldDelegate) {
    return timeColumnWidth != oldDelegate.timeColumnWidth ||
        dayCount != oldDelegate.dayCount ||
        hoursCount != oldDelegate.hoursCount ||
        hourHeight != oldDelegate.hourHeight ||
        borderColor != oldDelegate.borderColor;
  }
}

class _Base64CoverImage extends StatefulWidget {
  const _Base64CoverImage({
    required this.base64Data,
    required this.fallbackColor,
  });

  final String base64Data;
  final Color fallbackColor;

  @override
  State<_Base64CoverImage> createState() => _Base64CoverImageState();
}

class _Base64CoverImageState extends State<_Base64CoverImage> {
  Uint8List? _bytes;

  @override
  void initState() {
    super.initState();
    _decode();
  }

  @override
  void didUpdateWidget(covariant _Base64CoverImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.base64Data != oldWidget.base64Data) {
      _decode();
    }
  }

  void _decode() {
    try {
      _bytes = base64Decode(widget.base64Data);
    } catch (_) {
      _bytes = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bytes = _bytes;
    if (bytes == null) {
      return Container(color: widget.fallbackColor);
    }
    return Image.memory(
      bytes,
      fit: BoxFit.cover,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => Container(color: widget.fallbackColor),
    );
  }
}

class _PresetStyle {
  const _PresetStyle({
    required this.id,
    required this.label,
    required this.topColor,
    required this.bottomColor,
    required this.icon,
    required this.accentColor,
  });

  final String id;
  final String label;
  final Color topColor;
  final Color bottomColor;
  final IconData icon;
  final Color accentColor;
}

const List<_PresetStyle> _kTimetablePresets = <_PresetStyle>[
  _PresetStyle(
    id: 'study_desk',
    label: '열공 책상',
    topColor: Color(0xFF1E3A5F),
    bottomColor: Color(0xFF0F172A),
    icon: Icons.menu_book_rounded,
    accentColor: Color(0xFF60A5FA),
  ),
  _PresetStyle(
    id: 'library',
    label: '도서관',
    topColor: Color(0xFF3F2E21),
    bottomColor: Color(0xFF1C1917),
    icon: Icons.local_library_rounded,
    accentColor: Color(0xFFFBBF24),
  ),
  _PresetStyle(
    id: 'cat_rest',
    label: '휴식 타임',
    topColor: Color(0xFF4A3525),
    bottomColor: Color(0xFF292524),
    icon: Icons.pets_rounded,
    accentColor: Color(0xFFFCA5A5),
  ),
  _PresetStyle(
    id: 'night_focus',
    label: '심야 집중',
    topColor: Color(0xFF1E1B4B),
    bottomColor: Color(0xFF090D16),
    icon: Icons.nights_stay_rounded,
    accentColor: Color(0xFFA78BFA),
  ),
  _PresetStyle(
    id: 'coffee_break',
    label: '카페 공강',
    topColor: Color(0xFF134E4A),
    bottomColor: Color(0xFF0F172A),
    icon: Icons.local_cafe_rounded,
    accentColor: Color(0xFF5EEAD4),
  ),
  _PresetStyle(
    id: 'exam_sprint',
    label: '시험 대비',
    topColor: Color(0xFF7F1D1D),
    bottomColor: Color(0xFF1E1B18),
    icon: Icons.bolt_rounded,
    accentColor: Color(0xFFFDE047),
  ),
];

_PresetStyle _findPreset(String presetId) {
  for (final item in _kTimetablePresets) {
    if (item.id == presetId) return item;
  }
  return _kTimetablePresets.first;
}

class _TimetablePresetArt extends StatelessWidget {
  const _TimetablePresetArt({required this.presetId});

  final String presetId;

  @override
  Widget build(BuildContext context) {
    final preset = _findPreset(presetId);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[preset.topColor, preset.bottomColor],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, -0.35),
        child: Icon(
          preset.icon,
          size: 24,
          color: preset.accentColor.withValues(alpha: 0.85),
        ),
      ),
    );
  }
}

class _BellSettingsSheet extends StatefulWidget {
  const _BellSettingsSheet({required this.initial});

  final TimetableBellSettings initial;

  @override
  State<_BellSettingsSheet> createState() => _BellSettingsSheetState();
}

class _BellSettingsSheetState extends State<_BellSettingsSheet> {
  late int _startHour;
  late int _endHour;
  late int _firstStartMinute;
  late TextEditingController _classController;
  late TextEditingController _breakController;
  late TextEditingController _lunchDurationController;
  late bool _hasLunchBreak;
  late int _lunchAfterPeriod;
  late bool _showWeekend;
  String? _selectedPresetId;

  @override
  void initState() {
    super.initState();
    _applySettings(widget.initial, isInit: true);
  }

  void _applySettings(TimetableBellSettings i, {bool isInit = false}) {
    _startHour = i.startHour;
    _endHour = i.endHour;
    _firstStartMinute = i.firstPeriodStartMinute;
    if (isInit) {
      _classController =
          TextEditingController(text: i.classDurationMinutes.toString());
      _breakController =
          TextEditingController(text: i.breakDurationMinutes.toString());
      _lunchDurationController =
          TextEditingController(text: i.lunchDurationMinutes.toString());
    } else {
      _classController.text = i.classDurationMinutes.toString();
      _breakController.text = i.breakDurationMinutes.toString();
      _lunchDurationController.text = i.lunchDurationMinutes.toString();
    }
    _hasLunchBreak = i.hasLunchBreak;
    _lunchAfterPeriod = i.lunchAfterPeriod;
    _showWeekend = i.showWeekend;
  }

  @override
  void dispose() {
    _classController.dispose();
    _breakController.dispose();
    _lunchDurationController.dispose();
    super.dispose();
  }

  TimetableBellSettings _buildPreviewSettings() {
    final classMin =
        int.tryParse(_classController.text.trim()) ??
            widget.initial.classDurationMinutes;
    final breakMin =
        int.tryParse(_breakController.text.trim()) ??
            widget.initial.breakDurationMinutes;
    final lunchMin =
        int.tryParse(_lunchDurationController.text.trim()) ??
            widget.initial.lunchDurationMinutes;
    return widget.initial.copyWith(
      startHour: _startHour,
      endHour: _endHour,
      firstPeriodStartMinute: _firstStartMinute,
      classDurationMinutes: classMin.clamp(10, 180),
      breakDurationMinutes: breakMin.clamp(0, 60),
      hasLunchBreak: _hasLunchBreak,
      lunchAfterPeriod: _lunchAfterPeriod,
      lunchDurationMinutes: lunchMin.clamp(15, 120),
      showWeekend: _showWeekend,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.9;
    final previewSettings = _buildPreviewSettings();
    final previewPeriods = previewSettings.generatePeriods(maxPeriods: 8);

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
                Text('교시 · 쉬는시간 · 점심 설정', style: AppTextStyles.title(context)),
                const SizedBox(height: AppSpacing.elementGap),
                Text(
                  '빠른 교시 프리셋 (1탭 자동 세팅)',
                  style: AppTextStyles.bodySemiBold(context),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final preset in allTimetableBellPresets)
                      _MiniChoiceChip(
                        key: Key('tt_bell_preset_${preset.id}'),
                        label: preset.label,
                        selected: _selectedPresetId == preset.id,
                        onTap: () {
                          HapticFeedback.lightImpact();
                          setState(() {
                            _selectedPresetId = preset.id;
                            _applySettings(preset.settings);
                          });
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '1교시 시작 시각',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemiBold(context),
                      ),
                    ),
                    IconButton(
                      key: const Key('tt_bell_start_minus'),
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: () {
                        setState(() {
                          _firstStartMinute =
                              (_firstStartMinute - 5).clamp(300, 900);
                        });
                      },
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                    Flexible(
                      flex: 0,
                      child: Text(
                        formatMinuteOfDayAmPm(_firstStartMinute),
                        maxLines: 1,
                        style: AppTextStyles.tabular(
                          AppTextStyles.bodySemiBold(context)
                              .copyWith(fontSize: 13.5),
                        ),
                      ),
                    ),
                    IconButton(
                      key: const Key('tt_bell_start_plus'),
                      padding: const EdgeInsets.all(6),
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      onPressed: () {
                        setState(() {
                          _firstStartMinute =
                              (_firstStartMinute + 5).clamp(300, 900);
                        });
                      },
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: const Key('tt_bell_class_field'),
                        controller: _classController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: '수업 시간(분)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        key: const Key('tt_bell_break_field'),
                        controller: _breakController,
                        keyboardType: TextInputType.number,
                        inputFormatters: <TextInputFormatter>[
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        decoration: const InputDecoration(
                          labelText: '쉬는 시간(분)',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                SwitchListTile.adaptive(
                  key: const Key('tt_bell_lunch_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text('점심시간 포함', style: AppTextStyles.body(context)),
                  value: _hasLunchBreak,
                  onChanged: (value) => setState(() => _hasLunchBreak = value),
                ),
                if (_hasLunchBreak) ...<Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (var p = 2; p <= 6; p++)
                              _MiniChoiceChip(
                                label: '$p교시 후',
                                selected: _lunchAfterPeriod == p,
                                onTap: () =>
                                    setState(() => _lunchAfterPeriod = p),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 96,
                        child: TextField(
                          key: const Key('tt_bell_lunch_minutes_field'),
                          controller: _lunchDurationController,
                          keyboardType: TextInputType.number,
                          inputFormatters: <TextInputFormatter>[
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          decoration: const InputDecoration(
                            labelText: '점심(분)',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 6),
                SwitchListTile.adaptive(
                  key: const Key('tt_bell_weekend_switch'),
                  contentPadding: EdgeInsets.zero,
                  title: Text('주말(토·일) 표시', style: AppTextStyles.body(context)),
                  value: _showWeekend,
                  onChanged: (value) => setState(() => _showWeekend = value),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    border: Border.all(color: palette.border, width: 1),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '교시 미리보기',
                        style: AppTextStyles.caption(context).copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: <Widget>[
                          for (final slot in previewPeriods.take(6))
                            Text(
                              '${slot.periodNumber}교시 ${slot.amPmRangeText}',
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context)
                                    .copyWith(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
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
                        key: const Key('tt_bell_save_button'),
                        onPressed: () {
                          HapticFeedback.lightImpact();
                          Navigator.of(context).pop(previewSettings);
                        },
                        child: const Text('저장'),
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

class _BatchSubjectPhotoSheet extends StatefulWidget {
  const _BatchSubjectPhotoSheet({
    required this.initialStore,
    required this.imagePicker,
    required this.onStoreChanged,
  });

  final WeeklyTimetableStore initialStore;
  final TimetableImagePicker imagePicker;
  final ValueChanged<WeeklyTimetableStore> onStoreChanged;

  @override
  State<_BatchSubjectPhotoSheet> createState() =>
      _BatchSubjectPhotoSheetState();
}

class _BatchSubjectPhotoSheetState extends State<_BatchSubjectPhotoSheet> {
  late WeeklyTimetableStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.initialStore;
  }

  void _commit(WeeklyTimetableStore next) {
    setState(() => _store = next);
    widget.onStoreChanged(next);
  }

  Future<void> _pickForSubject(String subjectName) async {
    final b64 = await widget.imagePicker.pickImageBase64();
    if (b64 == null || b64.isEmpty || !mounted) return;
    _commit(
      _store.setSubjectSharedImage(
        subjectName,
        TimetableCoverImage(base64Data: b64),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final page = _store.activePage;
    final subjects = page.distinctSubjectNames;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('과목별 사진 한 번에 꾸미기', style: AppTextStyles.title(context)),
              const SizedBox(height: 6),
              Text(
                '과목별로 1번만 사진·캐릭터를 고르면 같은 과목의 모든 시간표 칸에 자동 반영됩니다.',
                style: AppTextStyles.caption(context),
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              for (var i = 0; i < subjects.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: 10),
                Builder(
                  builder: (context) {
                    final name = subjects[i];
                    final key = WeeklyTimetablePage.normalizeSubjectKey(name);
                    final img = page.subjectImages[key];
                    final count = page.blocks
                        .where(
                          (b) =>
                              WeeklyTimetablePage.normalizeSubjectKey(
                                b.subjectName,
                              ) ==
                              key,
                        )
                        .length;
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: palette.background,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                        border: Border.all(color: palette.border, width: 1),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Container(
                                width: 38,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: palette.surfaceElevated,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: palette.border,
                                    width: 1,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: img?.base64Data != null
                                    ? _Base64CoverImage(
                                        base64Data: img!.base64Data!,
                                        fallbackColor: palette.primary,
                                      )
                                    : img?.presetId != null
                                        ? _TimetablePresetArt(
                                            presetId: img!.presetId!,
                                          )
                                        : Icon(
                                            Icons.image_outlined,
                                            size: 18,
                                            color: palette.textMuted,
                                          ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: AppTextStyles.bodySemiBold(context),
                                    ),
                                    Text(
                                      '주 $count칸 연동 중',
                                      style: AppTextStyles.caption(context)
                                          .copyWith(fontSize: 11),
                                    ),
                                  ],
                                ),
                              ),
                              OutlinedButton(
                                key: Key('tt_batch_pick_$name'),
                                onPressed: () => _pickForSubject(name),
                                child: const Text('사진 선택'),
                              ),
                              if (img != null && img.hasImage) ...<Widget>[
                                const SizedBox(width: 4),
                                TextButton(
                                  key: Key('tt_batch_clear_$name'),
                                  onPressed: () => _commit(
                                    _store.clearSubjectSharedImage(name),
                                  ),
                                  child: const Text('초기화'),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: <Widget>[
                              for (final preset in _kTimetablePresets)
                                _MiniChoiceChip(
                                  key: Key(
                                    'tt_batch_preset_${name}_${preset.id}',
                                  ),
                                  label: preset.label,
                                  selected: img?.presetId == preset.id,
                                  onTap: () => _commit(
                                    _store.setSubjectSharedImage(
                                      name,
                                      TimetableCoverImage(presetId: preset.id),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: AppSpacing.sectionGap),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('완료'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BlockEditorResult {
  const _BlockEditorResult({
    required this.blocks,
    this.deleted = false,
    this.updateSharedImage = false,
    this.sharedImage,
  });

  final List<WeeklyTimetableBlock> blocks;
  final bool deleted;
  final bool updateSharedImage;
  final TimetableCoverImage? sharedImage;
}

class _BlockEditorSheet extends StatefulWidget {
  const _BlockEditorSheet({
    required this.page,
    required this.initialDay,
    required this.initialStartMinute,
    required this.imagePicker,
    required this.idGenerator,
    this.existing,
  });

  final WeeklyTimetablePage page;
  final int initialDay;
  final int initialStartMinute;
  final TimetableImagePicker imagePicker;
  final String Function() idGenerator;
  final WeeklyTimetableBlock? existing;

  @override
  State<_BlockEditorSheet> createState() => _BlockEditorSheetState();
}

class _BlockEditorSheetState extends State<_BlockEditorSheet> {
  static const List<String> _dayLabels = <String>[
    '월',
    '화',
    '수',
    '목',
    '금',
    '토',
    '일',
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _subjectController;
  late final TextEditingController _locationController;

  late Set<int> _selectedDays;
  bool _multiDayMode = false;
  late bool _usePeriodMode;
  late int _selectedPeriod;
  late int _periodSpan;
  late int _customStartMinute;
  late int _customEndMinute;
  late int _colorIndex;

  TimetableCoverImage? _sharedImageDraft;
  bool _sharedImageDirty = false;
  TimetableCoverImage? _overrideImageDraft;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _subjectController = TextEditingController(text: e?.subjectName ?? '');
    _locationController = TextEditingController(text: e?.location ?? '');
    _selectedDays = <int>{e?.dayOfWeek ?? widget.initialDay};
    _colorIndex = e?.colorIndex ??
        (widget.page.blocks.length % AppSubjectColors.palette.length);
    _overrideImageDraft = e?.customImageOverride;

    final periods = widget.page.settings.generatePeriods(maxPeriods: 10);
    if (e != null && e.periodNumber != null && periods.isNotEmpty) {
      _usePeriodMode = true;
      _selectedPeriod = e.periodNumber!.clamp(1, periods.length);
      _periodSpan = 1;
      _customStartMinute = e.startMinute;
      _customEndMinute = e.endMinute;
    } else if (e != null) {
      _usePeriodMode = false;
      _selectedPeriod = 1;
      _periodSpan = 1;
      _customStartMinute = e.startMinute;
      _customEndMinute = e.endMinute;
    } else {
      _usePeriodMode = periods.isNotEmpty;
      var matchedPeriod = 1;
      for (final slot in periods) {
        if ((slot.startMinute - widget.initialStartMinute).abs() <= 30) {
          matchedPeriod = slot.periodNumber;
          break;
        }
      }
      _selectedPeriod = matchedPeriod;
      _periodSpan = 1;
      _customStartMinute = widget.initialStartMinute;
      _customEndMinute = (widget.initialStartMinute + 50).clamp(0, 24 * 60);
    }

    _syncSharedDraftFromSubjectName();
  }

  void _syncSharedDraftFromSubjectName() {
    if (_sharedImageDirty) return;
    final key =
        WeeklyTimetablePage.normalizeSubjectKey(_subjectController.text);
    _sharedImageDraft =
        key.isEmpty ? null : widget.page.subjectImages[key];
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  Future<void> _pickGalleryImage({required bool isOverride}) async {
    final b64 = await widget.imagePicker.pickImageBase64();
    if (b64 == null || b64.isEmpty || !mounted) return;
    final cover = TimetableCoverImage(base64Data: b64);
    setState(() {
      if (isOverride) {
        _overrideImageDraft = cover;
      } else {
        _sharedImageDraft = cover;
        _sharedImageDirty = true;
      }
    });
  }

  void _toggleDay(int day) {
    setState(() {
      if (widget.existing != null || !_multiDayMode) {
        _selectedDays = <int>{day};
        return;
      }
      if (_selectedDays.contains(day)) {
        if (_selectedDays.length > 1) {
          _selectedDays.remove(day);
        }
      } else {
        _selectedDays.add(day);
      }
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.lightImpact();

    final periods = widget.page.settings.generatePeriods(maxPeriods: 10);
    int startMin = _customStartMinute;
    int endMin = _customEndMinute;
    int? periodNum;

    if (_usePeriodMode && periods.isNotEmpty) {
      final startIdx = (_selectedPeriod - 1).clamp(0, periods.length - 1);
      final endIdx =
          (startIdx + _periodSpan - 1).clamp(startIdx, periods.length - 1);
      startMin = periods[startIdx].startMinute;
      endMin = periods[endIdx].endMinute;
      periodNum = periods[startIdx].periodNumber;
    }
    if (endMin <= startMin + 5) {
      endMin = (startMin + 50).clamp(startMin + 10, 24 * 60);
    }

    final sortedDays = _selectedDays.toList()..sort();
    final createdBlocks = <WeeklyTimetableBlock>[
      for (var i = 0; i < sortedDays.length; i++)
        WeeklyTimetableBlock(
          id: (i == 0 && widget.existing != null)
              ? widget.existing!.id
              : widget.idGenerator(),
          dayOfWeek: sortedDays[i],
          startMinute: startMin,
          endMinute: endMin,
          periodNumber: periodNum,
          subjectName: _subjectController.text.trim(),
          location: _locationController.text.trim(),
          colorIndex: _colorIndex,
          customImageOverride:
              (_overrideImageDraft != null && _overrideImageDraft!.hasImage)
                  ? _overrideImageDraft
                  : null,
        ),
    ];

    Navigator.of(context).pop(
      _BlockEditorResult(
        blocks: createdBlocks,
        updateSharedImage: _sharedImageDirty,
        sharedImage: _sharedImageDraft,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.92;
    final periods = widget.page.settings.generatePeriods(maxPeriods: 10);
    final maxDays = widget.page.settings.showWeekend ? 7 : 5;
    final existingSubjects = widget.page.distinctSubjectNames;
    final subjectTitle = _subjectController.text.trim().isEmpty
        ? '이 과목'
        : _subjectController.text.trim();

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          widget.existing != null ? '수업 · 이미지 수정' : '수업 추가',
                          style: AppTextStyles.title(context),
                        ),
                      ),
                      if (widget.existing != null)
                        TextButton(
                          onPressed: () {
                            HapticFeedback.lightImpact();
                            Navigator.of(context).pop(
                              _BlockEditorResult(
                                blocks: <WeeklyTimetableBlock>[widget.existing!],
                                deleted: true,
                              ),
                            );
                          },
                          child: const Text('삭제'),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.elementGap),
                  Text('과목 / 일정 이름', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: 6),
                  TextFormField(
                    key: const Key('tt_block_subject_field'),
                    controller: _subjectController,
                    decoration: const InputDecoration(hintText: '예: 수학, 미적분학'),
                    onChanged: (_) => setState(_syncSharedDraftFromSubjectName),
                    validator: (v) =>
                        (v == null || v.trim().isEmpty) ? '과목명을 입력해 주세요' : null,
                  ),
                  if (existingSubjects.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final name in existingSubjects)
                          _MiniChoiceChip(
                            key: Key('tt_suggest_subject_$name'),
                            label: name,
                            selected:
                                WeeklyTimetablePage.normalizeSubjectKey(name) ==
                                    WeeklyTimetablePage.normalizeSubjectKey(
                                      _subjectController.text,
                                    ),
                            onTap: () {
                              _subjectController.text = name;
                              setState(_syncSharedDraftFromSubjectName);
                            },
                          ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.elementGap),
                  TextFormField(
                    key: const Key('tt_block_location_field'),
                    controller: _locationController,
                    decoration: const InputDecoration(
                      labelText: '장소 / 메모 (선택)',
                      hintText: '예: 3-2반, 공학관 201',
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Row(
                    children: <Widget>[
                      Text('요일', style: AppTextStyles.bodySemiBold(context)),
                      const Spacer(),
                      if (widget.existing == null)
                        _MiniChoiceChip(
                          key: const Key('tt_multi_day_toggle'),
                          label: _multiDayMode ? '복수 요일 ON' : '복수 요일 선택',
                          selected: _multiDayMode,
                          onTap: () {
                            HapticFeedback.lightImpact();
                            setState(() {
                              _multiDayMode = !_multiDayMode;
                              if (!_multiDayMode && _selectedDays.length > 1) {
                                _selectedDays = <int>{_selectedDays.first};
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      for (var d = 1; d <= maxDays; d++) ...<Widget>[
                        if (d > 1) const SizedBox(width: 4),
                        Expanded(
                          child: _MiniChoiceChip(
                            key: Key('tt_block_day_$d'),
                            label: _dayLabels[d - 1],
                            selected: _selectedDays.contains(d),
                            horizontalPadding: maxDays >= 7 ? 4 : 10,
                            onTap: () => _toggleDay(d),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _MiniChoiceChip(
                          key: const Key('tt_time_mode_period'),
                          label: '교시로 선택',
                          selected: _usePeriodMode,
                          onTap: () => setState(() => _usePeriodMode = true),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _MiniChoiceChip(
                          key: const Key('tt_time_mode_custom'),
                          label: '직접 시간 입력',
                          selected: !_usePeriodMode,
                          onTap: () => setState(() => _usePeriodMode = false),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_usePeriodMode && periods.isNotEmpty) ...<Widget>[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: <Widget>[
                        for (final slot in periods)
                          _MiniChoiceChip(
                            key: Key('tt_pick_period_${slot.periodNumber}'),
                            label: '${slot.periodNumber}교시 (${slot.amPmRangeText})',
                            selected: _selectedPeriod == slot.periodNumber,
                            onTap: () => setState(
                              () => _selectedPeriod = slot.periodNumber,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Text('연강', style: AppTextStyles.caption(context)),
                        const SizedBox(width: 8),
                        for (var span = 1; span <= 3; span++) ...<Widget>[
                          if (span > 1) const SizedBox(width: 6),
                          _MiniChoiceChip(
                            label: '$span교시',
                            selected: _periodSpan == span,
                            onTap: () => setState(() => _periodSpan = span),
                          ),
                        ],
                      ],
                    ),
                  ] else ...<Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _MinuteStepperCard(
                            label: '시작',
                            minute: _customStartMinute,
                            onChanged: (next) {
                              setState(() {
                                _customStartMinute =
                                    next.clamp(0, 23 * 60 + 30);
                                if (_customEndMinute <= _customStartMinute) {
                                  _customEndMinute =
                                      (_customStartMinute + 50).clamp(0, 24 * 60);
                                }
                              });
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _MinuteStepperCard(
                            label: '종료',
                            minute: _customEndMinute,
                            onChanged: (next) {
                              setState(() {
                                _customEndMinute =
                                    next.clamp(_customStartMinute + 10, 24 * 60);
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: AppSpacing.sectionGap),
                  Text('블록 색상 (사진 없을 때)', style: AppTextStyles.caption(context)),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      for (var i = 0;
                          i < AppSubjectColors.palette.length;
                          i++) ...<Widget>[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => _colorIndex = i),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              height: 24,
                              decoration: BoxDecoration(
                                color: AppSubjectColors.at(i),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: _colorIndex == i
                                      ? palette.textPrimary
                                      : palette.border,
                                  width: _colorIndex == i ? 2.5 : 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sectionGap),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: palette.background,
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      border: Border.all(color: palette.border, width: 1),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '1) 과목 공통 사진/캐릭터 (모든 "$subjectTitle" 칸 연동)',
                          style: AppTextStyles.bodySemiBold(context)
                              .copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            OutlinedButton.icon(
                              key: const Key('tt_pick_shared_image_button'),
                              onPressed: () =>
                                  _pickGalleryImage(isOverride: false),
                              icon: const Icon(
                                Icons.photo_library_outlined,
                                size: 15,
                              ),
                              label: const Text('사진 선택 (공통)'),
                            ),
                            if (_sharedImageDraft != null &&
                                _sharedImageDraft!.hasImage)
                              TextButton(
                                key: const Key('tt_clear_shared_image_button'),
                                onPressed: () {
                                  setState(() {
                                    _sharedImageDraft = null;
                                    _sharedImageDirty = true;
                                  });
                                },
                                child: const Text('지우기'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final preset in _kTimetablePresets)
                              _MiniChoiceChip(
                                key: Key('tt_shared_preset_${preset.id}'),
                                label: preset.label,
                                selected:
                                    _sharedImageDraft?.presetId == preset.id,
                                onTap: () {
                                  setState(() {
                                    _sharedImageDraft =
                                        TimetableCoverImage(presetId: preset.id);
                                    _sharedImageDirty = true;
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Divider(height: 1, thickness: 1, color: palette.border),
                        const SizedBox(height: 10),
                        Text(
                          '2) 이 교시만 개별 사진/캐릭터 (다른 "$subjectTitle" 칸과 다르게)',
                          style: AppTextStyles.bodySemiBold(context)
                              .copyWith(fontSize: 12),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            OutlinedButton.icon(
                              key: const Key('tt_pick_override_image_button'),
                              onPressed: () =>
                                  _pickGalleryImage(isOverride: true),
                              icon: const Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 15,
                              ),
                              label: const Text('사진 선택 (이 칸만)'),
                            ),
                            if (_overrideImageDraft != null &&
                                _overrideImageDraft!.hasImage)
                              TextButton(
                                key: const Key('tt_clear_override_image_button'),
                                onPressed: () {
                                  setState(() => _overrideImageDraft = null);
                                },
                                child: const Text('공통 이미지로 되돌리기'),
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            for (final preset in _kTimetablePresets)
                              _MiniChoiceChip(
                                key: Key('tt_override_preset_${preset.id}'),
                                label: preset.label,
                                selected:
                                    _overrideImageDraft?.presetId == preset.id,
                                onTap: () {
                                  setState(() {
                                    _overrideImageDraft =
                                        TimetableCoverImage(presetId: preset.id);
                                  });
                                },
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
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
                          key: const Key('tt_block_save_button'),
                          onPressed: _submit,
                          child: const Text('저장'),
                        ),
                      ),
                    ],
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

class _MiniChoiceChip extends StatelessWidget {
  const _MiniChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.horizontalPadding = 10,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: selected ? palette.primaryTint : palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(
          color: selected ? palette.primary : palette.border,
          width: 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 7,
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontSize: 11,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? palette.primary : palette.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MinuteStepperCard extends StatelessWidget {
  const _MinuteStepperCard({
    required this.label,
    required this.minute,
    required this.onChanged,
  });

  final String label;
  final int minute;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Row(
        children: <Widget>[
          Text(label, style: AppTextStyles.caption(context)),
          const SizedBox(width: 4),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            onPressed: () => onChanged(minute - 10),
            icon: const Icon(Icons.remove, size: 16),
          ),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatMinuteOfDayAmPm(minute),
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: palette.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 24, minHeight: 24),
            onPressed: () => onChanged(minute + 10),
            icon: const Icon(Icons.add, size: 16),
          ),
        ],
      ),
    );
  }
}

class _TitleEditorDialog extends StatefulWidget {
  const _TitleEditorDialog({required this.initialTitle});

  final String initialTitle;

  @override
  State<_TitleEditorDialog> createState() => _TitleEditorDialogState();
}

class _TitleEditorDialogState extends State<_TitleEditorDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialTitle);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('시간표 한 줄 제목', style: AppTextStyles.title(context)),
      content: TextField(
        key: const Key('tt_title_input_field'),
        controller: _controller,
        decoration: const InputDecoration(
          hintText: '예: 지옥의 월요일과 꿈같은 금요일 휴재',
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('취소'),
        ),
        FilledButton(
          key: const Key('tt_title_save_button'),
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('저장'),
        ),
      ],
    );
  }
}
