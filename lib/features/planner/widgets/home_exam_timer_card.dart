import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/csat_schedule.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/segmented_pill_bar.dart';

enum _HomeExamMode {
  auto,
  manual,
}

/// 홈 '타이머' 탭 상단에서 26종 시험(수능·공무원·경찰·소방 등) 1~마지막교시 자동 타이머 및 수동 타이머를 바로 실행하는 카드.
class HomeExamTimerCard extends StatefulWidget {
  const HomeExamTimerCard({
    super.key,
    required this.csatSettings,
    required this.now,
    required this.onSelectPreset,
    required this.onOpenPresetPicker,
    required this.onStartFullExam,
    required this.onStartSinglePeriod,
    required this.onStartQuickManual,
    required this.onStartManualSequence,
    required this.onOpenFullSettings,
    required this.onOpenManualSettings,
  });

  final CsatSettings csatSettings;
  final DateTime now;
  final ValueChanged<String> onSelectPreset;
  final VoidCallback onOpenPresetPicker;
  final VoidCallback onStartFullExam;
  final ValueChanged<CsatPeriod> onStartSinglePeriod;
  final void Function({
    required String subjectName,
    required int minutes,
    required int warningMinutes,
  }) onStartQuickManual;
  final VoidCallback onStartManualSequence;
  final VoidCallback onOpenFullSettings;
  final VoidCallback onOpenManualSettings;

  @override
  State<HomeExamTimerCard> createState() => _HomeExamTimerCardState();
}

class _HomeExamTimerCardState extends State<HomeExamTimerCard> {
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

  static const List<int> _quickMinutes = <int>[25, 50, 60, 80, 100, 120];
  static const List<int> _warningOptions = <int>[0, 5, 10];

  _HomeExamMode _mode = _HomeExamMode.auto;
  bool _showAllPeriods = false;

  final TextEditingController _manualSubjectController = TextEditingController();
  final TextEditingController _manualMinutesController =
      TextEditingController(text: '50');
  int _manualWarningMinutes = 5;

  @override
  void didUpdateWidget(covariant HomeExamTimerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.csatSettings.selectedPresetId !=
        widget.csatSettings.selectedPresetId) {
      _showAllPeriods = false;
    }
  }

  @override
  void dispose() {
    _manualSubjectController.dispose();
    _manualMinutesController.dispose();
    super.dispose();
  }

  List<ExamPreset> get _quickPresets {
    final activeId = widget.csatSettings.activePreset.id;
    final ids = <String>[
      if (!_quickPresetIds.contains(activeId)) activeId,
      ..._quickPresetIds,
    ];
    return ids.map(examPresetById).toList(growable: false);
  }

  void _triggerQuickManual() {
    final parsed = int.tryParse(_manualMinutesController.text.trim());
    final minutes = (parsed ?? 50).clamp(1, 300);
    final subjectName = _manualSubjectController.text.trim().isEmpty
        ? '수동 집중'
        : _manualSubjectController.text.trim();
    HapticFeedback.lightImpact();
    widget.onStartQuickManual(
      subjectName: subjectName,
      minutes: minutes,
      warningMinutes: _manualWarningMinutes,
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final settings = widget.csatSettings;
    final activePreset = settings.activePreset;
    final allPeriods = settings.periodsForPreset(activePreset);
    final totalMinutes = settings.totalDurationMinutesFor(allPeriods);
    final todayKey = focusDateKey(widget.now);
    final visiblePeriods = (_showAllPeriods || allPeriods.length <= 4)
        ? allPeriods
        : allPeriods.take(4).toList(growable: false);
    final currentManualMin = int.tryParse(_manualMinutesController.text.trim());
    final manualPeriods = settings.manualPeriods;

    return FlatCard(
      key: const Key('home_exam_timer_card'),
      padding: const EdgeInsets.all(16),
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
                      '실전 시험 타이머',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '26종 자동 · 수동 (오늘 순공시간 자동 합산)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.caption(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: const Key('home_exam_open_detail_button'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    widget.onOpenFullSettings();
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(
                        color: palette.border.withValues(alpha: 0.7),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.tune_rounded,
                          size: 15,
                          color: palette.textSecondary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '상세 설정',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textBody,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedPillBar<_HomeExamMode>(
            items: const <({Key? key, String label, _HomeExamMode value})>[
              (
                key: Key('home_exam_mode_auto'),
                label: '26종 시험 자동',
                value: _HomeExamMode.auto,
              ),
              (
                key: Key('home_exam_mode_manual'),
                label: '수동 타이머',
                value: _HomeExamMode.manual,
              ),
            ],
            selectedValue: _mode,
            onChanged: (next) => setState(() => _mode = next),
          ),
          const SizedBox(height: 12),
          if (_mode == _HomeExamMode.auto) ...<Widget>[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: <Widget>[
                  for (var i = 0; i < _quickPresets.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    _HomePresetChip(
                      key: Key('home_exam_chip_${_quickPresets[i].id}'),
                      label: _quickPresets[i].name,
                      selected: _quickPresets[i].id == activePreset.id,
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onSelectPreset(_quickPresets[i].id);
                      },
                    ),
                  ],
                  const SizedBox(width: 6),
                  _HomePresetChip(
                    key: const Key('home_exam_all_chip'),
                    label: '전체 26종 +',
                    selected: false,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      widget.onOpenPresetPicker();
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        activePreset.fullTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.bodySemiBold(context).copyWith(
                          fontSize: 14.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        activePreset.category.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  key: const Key('home_exam_summary_badge'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: palette.primaryTint,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                  child: Text(
                    '${allPeriods.length}교시 · 총 $totalMinutes분',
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
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(AppRadius.control),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.7),
                  width: 1,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: <Widget>[
                  for (var i = 0; i < visiblePeriods.length; i++) ...<Widget>[
                    if (i > 0)
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: palette.border.withValues(alpha: 0.6),
                      ),
                    _PeriodQuickRow(
                      period: visiblePeriods[i],
                      effectiveMinutes:
                          settings.durationMinutesFor(visiblePeriods[i]),
                      completedToday: settings.isCompletedOn(
                        todayKey,
                        visiblePeriods[i].id,
                      ),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        widget.onStartSinglePeriod(visiblePeriods[i]);
                      },
                    ),
                  ],
                  if (allPeriods.length > 4) ...<Widget>[
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: palette.border.withValues(alpha: 0.6),
                    ),
                    InkWell(
                      key: const Key('home_exam_toggle_periods_button'),
                      onTap: () {
                        HapticFeedback.lightImpact();
                        setState(() => _showAllPeriods = !_showAllPeriods);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Text(
                              _showAllPeriods
                                  ? '교시 목록 접기'
                                  : '나머지 ${allPeriods.length - 4}개 교시 모두 보기',
                              style: AppTextStyles.caption(context).copyWith(
                                fontWeight: FontWeight.w600,
                                color: palette.textBody,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              _showAllPeriods
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              size: 18,
                              color: palette.textSecondary,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('home_exam_start_sequence_button'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  widget.onStartFullExam();
                },
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    allPeriods.length > 1
                        ? '${activePreset.name} 1~${allPeriods.length}교시 자동 연속 시작 (총 $totalMinutes분)'
                        : '${activePreset.name} 실전 타이머 시작 ($totalMinutes분)',
                  ),
                ),
              ),
            ),
          ] else ...<Widget>[
            TextField(
              key: const Key('home_manual_subject_field'),
              controller: _manualSubjectController,
              style: AppTextStyles.body(context),
              decoration: const InputDecoration(
                hintText: '과목명 (선택 · 예: 모의고사 1회, 기출 하프)',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final m in _quickMinutes)
                  _HomeOptionChip(
                    key: Key('home_manual_min_$m'),
                    label: '$m분',
                    selected: currentManualMin == m,
                    onTap: () {
                      HapticFeedback.lightImpact();
                      setState(() {
                        _manualMinutesController.text = m.toString();
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: <Widget>[
                SizedBox(
                  width: 96,
                  child: TextField(
                    key: const Key('home_manual_minutes_field'),
                    controller: _manualMinutesController,
                    style: AppTextStyles.tabular(AppTextStyles.body(context)),
                    keyboardType: TextInputType.number,
                    inputFormatters: <TextInputFormatter>[
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: const InputDecoration(
                      suffixText: '분',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: <Widget>[
                        for (var i = 0; i < _warningOptions.length; i++) ...<Widget>[
                          if (i > 0) const SizedBox(width: 6),
                          _HomeOptionChip(
                            label: _warningOptions[i] == 0
                                ? '예비령 없음'
                                : '${_warningOptions[i]}분 전',
                            selected:
                                _manualWarningMinutes == _warningOptions[i],
                            onTap: () {
                              HapticFeedback.lightImpact();
                              setState(
                                () => _manualWarningMinutes = _warningOptions[i],
                              );
                            },
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const Key('home_manual_start_button'),
                onPressed: _triggerQuickManual,
                icon: const Icon(Icons.play_arrow_rounded, size: 20),
                label: const Text('수동 타이머 바로 시작'),
              ),
            ),
            if (manualPeriods.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  key: const Key('home_manual_start_sequence_button'),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    widget.onStartManualSequence();
                  },
                  icon: const Icon(Icons.playlist_play_rounded, size: 20),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text('내 수동 1~${manualPeriods.length}교시 자동 시작'),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Align(
              alignment: Alignment.centerRight,
              child: InkWell(
                key: const Key('home_manual_manage_button'),
                onTap: () {
                  HapticFeedback.lightImpact();
                  widget.onOpenManualSettings();
                },
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    '내 수동 다중 교시 시간표 관리 (${manualPeriods.length}개) >',
                    style: AppTextStyles.caption(context).copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w600,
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

class _HomePresetChip extends StatelessWidget {
  const _HomePresetChip({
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
      color: selected ? palette.primary : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.center,
          child: Text(
            label,
            maxLines: 1,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.onPrimary : palette.textBody,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeOptionChip extends StatelessWidget {
  const _HomeOptionChip({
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
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            maxLines: 1,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 12,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? palette.primary : palette.textBody,
            ),
          ),
        ),
      ),
    );
  }
}

class _PeriodQuickRow extends StatelessWidget {
  const _PeriodQuickRow({
    required this.period,
    required this.effectiveMinutes,
    required this.completedToday,
    required this.onTap,
  });

  final CsatPeriod period;
  final int effectiveMinutes;
  final bool completedToday;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return InkWell(
      key: Key('home_exam_period_${period.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
              child: Text(
                period.periodLabel,
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: palette.primary,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    period.subjectName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.bodySemiBold(context).copyWith(
                      fontSize: 13.5,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    completedToday
                        ? '${period.timeRangeLabel} · 완료'
                        : period.timeRangeLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontSize: 11,
                        color: completedToday
                            ? palette.primary
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$effectiveMinutes분',
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: palette.textBody,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: palette.primaryTint,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Icon(
                Icons.play_arrow_rounded,
                size: 17,
                color: palette.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
