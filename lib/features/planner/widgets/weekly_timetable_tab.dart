import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/weekly_timetable.dart';
import '../../../services/timetable_image_picker.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 5번째 서브탭: 고등(1~3학년)/대학(1~4학년) 학기·여름·겨울방학 주간 시간표 + 커스텀 교시·시간·과목/개별 사진 연동.
class WeeklyTimetableTab extends StatefulWidget {
  const WeeklyTimetableTab({
    super.key,
    required this.store,
    required this.onChanged,
    this.imagePicker,
  });

  final WeeklyTimetableStore store;
  final ValueChanged<WeeklyTimetableStore> onChanged;
  final TimetableImagePicker? imagePicker;

  @override
  State<WeeklyTimetableTab> createState() => _WeeklyTimetableTabState();
}

class _WeeklyTimetableTabState extends State<WeeklyTimetableTab> {
  static int _blockSeq = 0;

  TimetableImagePicker get _picker =>
      widget.imagePicker ?? GalleryTimetableImagePicker();

  String _nextBlockId() {
    _blockSeq++;
    return 'tt_${DateTime.now().microsecondsSinceEpoch}_$_blockSeq';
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
      widget.onChanged(widget.store.deleteBlock(result.block.id));
      return;
    }

    var nextStore = widget.store.upsertBlock(result.block);
    if (result.updateSharedImage) {
      final shared = result.sharedImage;
      if (shared != null && shared.hasImage) {
        nextStore = nextStore.setSubjectSharedImage(
          result.block.subjectName,
          shared,
        );
      } else {
        nextStore = nextStore.clearSubjectSharedImage(result.block.subjectName);
      }
    }
    widget.onChanged(nextStore);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final store = widget.store;
    final page = store.activePage;
    final settings = page.settings;
    final years = store.activeLevel.years;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        FlatCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: _ScopePillButton(
                      key: const Key('tt_level_high_school'),
                      label: '고등학생 (1~3)',
                      selected:
                          store.activeLevel == TimetableSchoolLevel.highSchool,
                      primaryStyle: true,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onChanged(
                          store.selectScope(
                            level: TimetableSchoolLevel.highSchool,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ScopePillButton(
                      key: const Key('tt_level_university'),
                      label: '대학생 (1~4)',
                      selected:
                          store.activeLevel == TimetableSchoolLevel.university,
                      primaryStyle: true,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onChanged(
                          store.selectScope(
                            level: TimetableSchoolLevel.university,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (var i = 0; i < years.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _ScopePillButton(
                        key: Key('tt_year_${years[i]}'),
                        label: '${years[i]}학년',
                        selected: store.activeYear == years[i],
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onChanged(
                            store.selectScope(year: years[i]),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  for (var i = 0;
                      i < TimetableTerm.values.length;
                      i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _ScopePillButton(
                        key: Key('tt_term_${TimetableTerm.values[i].name}'),
                        label: TimetableTerm.values[i].label,
                        selected:
                            store.activeTerm == TimetableTerm.values[i],
                        onTap: () {
                          HapticFeedback.lightImpact();
                          widget.onChanged(
                            store.selectScope(term: TimetableTerm.values[i]),
                          );
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.elementGap),
        FlatCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '${store.activeLevel.label} ${store.activeYear}학년 · ${store.activeTerm.label}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemiBold(context),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${formatMinuteOfDay(settings.startHour * 60)} ~ ${formatMinuteOfDay(settings.endHour * 60)}',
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
              const SizedBox(height: 8),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _HourStepGroup(
                      label: '시작',
                      minusKey: const Key('tt_start_earlier'),
                      plusKey: const Key('tt_start_later'),
                      onMinus: () => _shiftStartHour(-1),
                      onPlus: () => _shiftStartHour(1),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _HourStepGroup(
                      label: '종료',
                      minusKey: const Key('tt_end_earlier'),
                      plusKey: const Key('tt_end_later'),
                      onMinus: () => _shiftEndHour(-1),
                      onPlus: () => _shiftEndHour(1),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      key: const Key('tt_bell_settings_button'),
                      onPressed: _openBellSettings,
                      icon: const Icon(Icons.tune_outlined, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('교시·점심 설정'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('tt_add_block_button'),
                      onPressed: () => _openBlockEditor(),
                      icon: const Icon(Icons.add, size: 16),
                      label: const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text('수업 추가'),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.elementGap),
        FlatCard(
          key: const Key('weekly_timetable_grid'),
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: _WeeklyTimetableGrid(
              page: page,
              onTapEmptySlot: (day, startMinute) => _openBlockEditor(
                initialDay: day,
                initialStartMinute: startMinute,
              ),
              onTapBlock: (block) => _openBlockEditor(existing: block),
            ),
          ),
        ),
      ],
    );
  }
}

class _ScopePillButton extends StatelessWidget {
  const _ScopePillButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.primaryStyle = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool primaryStyle;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final Color bgColor;
    final Color fgColor;
    final Color borderColor;
    if (primaryStyle) {
      bgColor = selected ? palette.primary : palette.background;
      fgColor = selected ? palette.onPrimary : palette.textSecondary;
      borderColor = selected ? palette.primary : palette.border;
    } else {
      bgColor = selected ? palette.primaryTint : palette.background;
      fgColor = selected ? palette.primary : palette.textSecondary;
      borderColor = selected ? palette.primary : palette.border;
    }

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: BorderSide(color: borderColor, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 34,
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
                    color: fgColor,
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
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: palette.border, width: 1),
      ),
      child: Row(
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
      ),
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
  });

  static const double _timeColumnWidth = 36;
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

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final settings = page.settings;
    final dayCount = settings.showWeekend ? 7 : 5;
    final hoursCount = settings.endHour - settings.startHour;
    final totalHeight = hoursCount * _hourHeight;
    final visibleStartMin = settings.visibleStartMinute;
    final visibleEndMin = settings.visibleEndMinute;
    final lunchRange = settings.lunchRange;

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridWidth =
            math.max(120.0, constraints.maxWidth - _timeColumnWidth);
        final dayWidth = gridWidth / dayCount;

        return Column(
          children: <Widget>[
            Container(
              height: 30,
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                border: Border(
                  bottom: BorderSide(color: palette.border, width: 1),
                ),
              ),
              child: Row(
                children: <Widget>[
                  SizedBox(
                    width: _timeColumnWidth,
                    child: Center(
                      child: Text(
                        '교시',
                        style: AppTextStyles.caption(context)
                            .copyWith(fontSize: 10),
                      ),
                    ),
                  ),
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
                          fontWeight: FontWeight.w700,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              height: totalHeight,
              child: Stack(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      SizedBox(
                        width: _timeColumnWidth,
                        child: Column(
                          children: <Widget>[
                            for (var h = settings.startHour;
                                h < settings.endHour;
                                h++)
                              Container(
                                height: _hourHeight,
                                alignment: Alignment.topCenter,
                                padding: const EdgeInsets.only(top: 3),
                                decoration: BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(
                                      color: palette.border,
                                      width: 0.7,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  '$h',
                                  style: AppTextStyles.tabular(
                                    AppTextStyles.caption(context).copyWith(
                                      fontSize: 10,
                                      color: palette.textMuted,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      for (var d = 1; d <= dayCount; d++)
                        Container(
                          width: dayWidth,
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: palette.border, width: 1),
                            ),
                          ),
                          child: Column(
                            children: <Widget>[
                              for (var h = settings.startHour;
                                  h < settings.endHour;
                                  h++)
                                GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTap: () => onTapEmptySlot(d, h * 60),
                                  child: Container(
                                    height: _hourHeight,
                                    decoration: BoxDecoration(
                                      border: Border(
                                        bottom: BorderSide(
                                          color: palette.border,
                                          width: 0.7,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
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
                            _hourHeight;
                        final height = ((clampedEnd - clampedStart) / 60.0) *
                            _hourHeight;
                        return Positioned(
                          left: _timeColumnWidth,
                          right: 0,
                          top: top,
                          height: height,
                          child: IgnorePointer(
                            child: Container(
                              color: palette.primaryTint.withValues(alpha: 0.35),
                              alignment: Alignment.center,
                              child: Text(
                                '점심시간 (${formatMinuteOfDay(lunchRange.startMinute)}~${formatMinuteOfDay(lunchRange.endMinute)})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppTextStyles.caption(context).copyWith(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                ),
                              ),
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
    required int visibleStartMin,
    required int visibleEndMin,
  }) {
    final palette = AppPalette.of(context);
    final clampedStart = math.max(block.startMinute, visibleStartMin);
    final clampedEnd = math.min(block.endMinute, visibleEndMin);
    final top = ((clampedStart - visibleStartMin) / 60.0) * _hourHeight;
    final height = math.max(
      22.0,
      ((clampedEnd - clampedStart) / 60.0) * _hourHeight,
    );
    final left = _timeColumnWidth + (block.dayOfWeek - 1) * dayWidth + 1.5;
    final width = math.max(12.0, dayWidth - 3.0);

    final image = page.resolveImageForBlock(block);
    final hasCover = image != null && image.hasImage;
    final isOverride = page.hasCustomOverride(block);
    final subjectColor = AppSubjectColors.at(block.colorIndex);

    return Positioned(
      left: left,
      top: top + 1,
      width: width,
      height: height - 2,
      child: Material(
        color: hasCover
            ? palette.surfaceElevated
            : subjectColor.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('tt_block_${block.id}'),
          onTap: () => onTapBlock(block),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: hasCover ? palette.border : subjectColor,
                width: 1,
              ),
            ),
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
                  const Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    top: 0,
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
                  padding: const EdgeInsets.symmetric(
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
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          height: 1.15,
                          color: hasCover
                              ? const Color(0xFFFFFFFF)
                              : palette.textPrimary,
                        ),
                      ),
                      if (height >= 40 && block.location.isNotEmpty)
                        Text(
                          block.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 9,
                            height: 1.15,
                            color: hasCover
                                ? const Color(0xFFE2E8F0)
                                : palette.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (hasCover)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: Container(
                      key: Key(
                        isOverride
                            ? 'tt_block_override_badge_${block.id}'
                            : 'tt_block_shared_badge_${block.id}',
                      ),
                      padding: const EdgeInsets.symmetric(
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
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFFFFFFF),
                          height: 1.2,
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

class _Base64CoverImage extends StatelessWidget {
  const _Base64CoverImage({
    required this.base64Data,
    required this.fallbackColor,
  });

  final String base64Data;
  final Color fallbackColor;

  @override
  Widget build(BuildContext context) {
    try {
      final bytes = base64Decode(base64Data);
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => Container(
          color: fallbackColor.withValues(alpha: 0.24),
        ),
      );
    } catch (_) {
      return Container(color: fallbackColor.withValues(alpha: 0.24));
    }
  }
}

/// 앱 내 기본 캐릭터/분위기 일러스트 프리셋 메타데이터 & 렌더링.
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
  late int _firstStartMinute;
  late TextEditingController _classController;
  late TextEditingController _breakController;
  late TextEditingController _lunchDurationController;
  late bool _hasLunchBreak;
  late int _lunchAfterPeriod;
  late bool _showWeekend;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    _firstStartMinute = i.firstPeriodStartMinute;
    _classController = TextEditingController(
      text: i.classDurationMinutes.toString(),
    );
    _breakController = TextEditingController(
      text: i.breakDurationMinutes.toString(),
    );
    _lunchDurationController = TextEditingController(
      text: i.lunchDurationMinutes.toString(),
    );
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
                const SizedBox(height: AppSpacing.sectionGap),
                Row(
                  children: <Widget>[
                    Text(
                      '1교시 시작 시각',
                      style: AppTextStyles.bodySemiBold(context),
                    ),
                    const Spacer(),
                    IconButton(
                      key: const Key('tt_bell_start_minus'),
                      onPressed: () {
                        setState(() {
                          _firstStartMinute =
                              (_firstStartMinute - 5).clamp(300, 900);
                        });
                      },
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                    Text(
                      formatMinuteOfDay(_firstStartMinute),
                      style: AppTextStyles.tabular(
                        AppTextStyles.bodySemiBold(context),
                      ),
                    ),
                    IconButton(
                      key: const Key('tt_bell_start_plus'),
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
                              '${slot.periodNumber}교시 ${slot.rangeText}',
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

class _BlockEditorResult {
  const _BlockEditorResult({
    required this.block,
    this.deleted = false,
    this.updateSharedImage = false,
    this.sharedImage,
  });

  final WeeklyTimetableBlock block;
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

  late int _dayOfWeek;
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
    _dayOfWeek = e?.dayOfWeek ?? widget.initialDay;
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

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.lightImpact();

    final periods = widget.page.settings.generatePeriods(maxPeriods: 10);
    int startMin = _customStartMinute;
    int endMin = _customEndMinute;
    int? periodNum;

    if (_usePeriodMode && periods.isNotEmpty) {
      final startIdx = (_selectedPeriod - 1).clamp(0, periods.length - 1);
      final endIdx = (startIdx + _periodSpan - 1).clamp(startIdx, periods.length - 1);
      startMin = periods[startIdx].startMinute;
      endMin = periods[endIdx].endMinute;
      periodNum = periods[startIdx].periodNumber;
    }
    if (endMin <= startMin + 5) {
      endMin = (startMin + 50).clamp(startMin + 10, 24 * 60);
    }

    final block = WeeklyTimetableBlock(
      id: widget.existing?.id ?? widget.idGenerator(),
      dayOfWeek: _dayOfWeek,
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
    );

    Navigator.of(context).pop(
      _BlockEditorResult(
        block: block,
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
                                block: widget.existing!,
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
                  Text('요일', style: AppTextStyles.bodySemiBold(context)),
                  const SizedBox(height: 6),
                  Row(
                    children: <Widget>[
                      for (var d = 1; d <= maxDays; d++) ...<Widget>[
                        if (d > 1) const SizedBox(width: 4),
                        Expanded(
                          child: _MiniChoiceChip(
                            key: Key('tt_block_day_$d'),
                            label: _dayLabels[d - 1],
                            selected: _dayOfWeek == d,
                            onTap: () => setState(() => _dayOfWeek = d),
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
                            label: '${slot.periodNumber}교시 (${slot.rangeText})',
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
                                _customStartMinute = next.clamp(0, 23 * 60 + 30);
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
                              icon: const Icon(Icons.photo_library_outlined, size: 15),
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
                              icon: const Icon(Icons.add_photo_alternate_outlined, size: 15),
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
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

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
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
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
          const Spacer(),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => onChanged(minute - 10),
            icon: const Icon(Icons.remove, size: 16),
          ),
          Text(
            formatMinuteOfDay(minute),
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(
                fontWeight: FontWeight.w700,
                color: palette.textPrimary,
              ),
            ),
          ),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => onChanged(minute + 10),
            icon: const Icon(Icons.add, size: 16),
          ),
        ],
      ),
    );
  }
}
