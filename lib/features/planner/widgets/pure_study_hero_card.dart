import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/exam_info.dart';
import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/pressable_scale.dart';
import '../../../widgets/progress_bar.dart';

/// 열품타(YPT) 스타일의 대형 순공시간 · 목표 달성률 · 최근 7일 · 연속 일수 히어로 카드.
class PureStudyHeroCard extends StatelessWidget {
  const PureStudyHeroCard({
    super.key,
    required this.selectedDateFocusSeconds,
    this.selectedDateSelfStudySeconds = 0,
    this.selectedDateExamSeconds = 0,
    required this.dailyGoalMinutes,
    required this.dailyFocusSeconds,
    this.includeExamInFocus = true,
    this.onToggleIncludeExamInFocus,
    required this.selectedDate,
    required this.today,
    required this.isSelectedDateToday,
    required this.examInfo,
    required this.subjects,
    required this.onJumpToday,
    required this.onEditDailyGoal,
    required this.onQuickStartFocus,
    this.onOpenShareCard,
    this.onOpenFullCapture,
  });

  final int selectedDateFocusSeconds;
  final int selectedDateSelfStudySeconds;
  final int selectedDateExamSeconds;
  final int dailyGoalMinutes;
  final Map<String, int> dailyFocusSeconds;
  final bool includeExamInFocus;
  final ValueChanged<bool>? onToggleIncludeExamInFocus;
  final DateTime selectedDate;
  final DateTime today;
  final bool isSelectedDateToday;
  final ExamInfo examInfo;
  final List<StudySubject> subjects;
  final VoidCallback onJumpToday;
  final VoidCallback onEditDailyGoal;
  final VoidCallback onQuickStartFocus;
  final VoidCallback? onOpenShareCard;
  final VoidCallback? onOpenFullCapture;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final hasExamTitle = examInfo.title.trim().isNotEmpty;
    final hasExamDate = examInfo.examDate != null;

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

    final String quickCtaLabel;
    if (subjects.isEmpty) {
      quickCtaLabel = '지금 바로 순공 시작하기';
    } else if (subjects.length == 1) {
      quickCtaLabel = '${subjects.first.name} 순공 바로 시작';
    } else {
      quickCtaLabel = '과목 선택 · 바로 순공 시작';
    }

    return FlatCard(
      key: const Key('pure_study_hero_card'),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: palette.primary,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  isSelectedDateToday
                      ? '오늘의 순공시간'
                      : '${selectedDate.month}/${selectedDate.day} 순공시간',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.caption(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: palette.textBody,
                  ),
                ),
              ),
              if (onOpenFullCapture != null) ...<Widget>[
                const SizedBox(width: 6),
                Material(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  clipBehavior: Clip.hardEdge,
                  child: InkWell(
                    key: const Key('open_full_capture_button'),
                    onTap: () {
                      HapticFeedback.lightImpact();
                      onOpenFullCapture!();
                    },
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        border: Border.all(
                          color: palette.border,
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.screenshot_rounded,
                            size: 11,
                            color: palette.textBody,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            '전체 캡처',
                            style: AppTextStyles.caption(context).copyWith(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: palette.textBody,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Material(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                clipBehavior: Clip.hardEdge,
                child: InkWell(
                  key: const Key('edit_daily_goal_button'),
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onEditDailyGoal();
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          '목표 ${formatFocusCompactDuration(goalSeconds)}',
                          style: AppTextStyles.tabular(
                            AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Icon(
                          Icons.edit_outlined,
                          size: 11,
                          color: palette.primary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatFocusHms(selectedDateFocusSeconds),
                key: const Key('today_focus_time'),
                style: AppTextStyles.displayNumeric(context).copyWith(
                  fontSize: 44,
                  height: 1.08,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1.0,
                  color: palette.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 2,
            children: <Widget>[
              Text(
                hasExamTitle ? examInfo.title.trim() : '시험 일정을 설정해 주세요',
                style: AppTextStyles.caption(context).copyWith(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: hasExamTitle
                      ? palette.textBody
                      : palette.textSecondary,
                ),
              ),
              if (hasExamDate)
                Text(
                  '시험일 ${examInfo.formattedDate}',
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(fontSize: 11.5),
                  ),
                ),
            ],
          ),
          if (onToggleIncludeExamInFocus != null) ...<Widget>[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: palette.border.withValues(alpha: 0.75),
                  width: 1,
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      includeExamInFocus
                          ? (selectedDateExamSeconds > 0
                              ? '자습 ${formatFocusCompactDuration(selectedDateSelfStudySeconds)} + 시험 ${formatFocusCompactDuration(selectedDateExamSeconds)} 통합'
                              : '시험 응시 시간도 순공에 통합 표기')
                          : '시험 분리 · 시험 ${formatFocusHms(selectedDateExamSeconds)}',
                      key: includeExamInFocus
                          ? null
                          : const Key('hero_separate_exam_time'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w600,
                          color: palette.textBody,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: includeExamInFocus
                        ? palette.primary
                        : palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    clipBehavior: Clip.hardEdge,
                    child: InkWell(
                      key: const Key('hero_toggle_exam_in_focus'),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onToggleIncludeExamInFocus!(!includeExamInFocus);
                      },
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(
                            color: includeExamInFocus
                                ? palette.primary
                                : palette.border,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          includeExamInFocus ? '시험 포함 ON' : '시험 분리',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: includeExamInFocus
                                ? palette.onPrimary
                                : palette.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (!isSelectedDateToday) ...<Widget>[
            const SizedBox(height: 4),
            Center(
              child: Material(
                color: palette.primaryTint,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                child: InkWell(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onJumpToday();
                  },
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    child: Text(
                      '오늘로 돌아가기',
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
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                '목표 달성률 $goalPercent%',
                key: const Key('hero_goal_percent_text'),
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: remainingSeconds <= 0
                        ? palette.primary
                        : palette.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  remainingSeconds <= 0
                      ? '목표 초과 +${formatFocusCompactDuration(-remainingSeconds)}'
                      : '목표까지 ${formatFocusCompactDuration(remainingSeconds)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 11.5,
                      color: remainingSeconds <= 0
                          ? palette.primary
                          : palette.textSecondary,
                      fontWeight: remainingSeconds <= 0
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          StudyProgressBar(progress: goalRatio, height: 6),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 6),
            decoration: BoxDecoration(
              color: palette.surfaceElevated,
              borderRadius: BorderRadius.circular(AppRadius.control),
              border: Border.all(
                color: palette.border.withValues(alpha: 0.65),
                width: 1,
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: _TelemetryCell(
                    label: '최근 7일',
                    value: formatFocusCompactDuration(recent7Seconds),
                    valueKey: const Key('hero_week_focus_text'),
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: palette.border.withValues(alpha: 0.7),
                ),
                Expanded(
                  child: _TelemetryCell(
                    label: '연속 순공',
                    value: '$streakDays일째',
                    valueKey: const Key('hero_streak_days_text'),
                    highlight: streakDays > 0,
                  ),
                ),
                Container(
                  width: 1,
                  height: 22,
                  color: palette.border.withValues(alpha: 0.7),
                ),
                Expanded(
                  child: _TelemetryCell(
                    label: '7일 평균',
                    value: formatFocusCompactDuration(avgDailySeconds),
                    valueKey: const Key('hero_daily_avg_text'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.cardPadding),
          if (onOpenShareCard != null)
            Row(
              children: <Widget>[
                Expanded(
                  child: PressableScale(
                    pressedScale: 0.96,
                    child: FilledButton.icon(
                      key: const Key('hero_quick_focus_button'),
                      onPressed: () {
                        HapticFeedback.lightImpact();
                        onQuickStartFocus();
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, AppSpacing.buttonMinHeight),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.cardPadding,
                          vertical: AppSpacing.innerGap,
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 19),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(quickCtaLabel),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.buttonGap),
                PressableScale(
                  pressedScale: 0.96,
                  child: OutlinedButton.icon(
                    key: const Key('hero_share_card_button'),
                    onPressed: () {
                      HapticFeedback.lightImpact();
                      onOpenShareCard!();
                    },
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, AppSpacing.buttonMinHeight),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpacing.cardPadding,
                        vertical: AppSpacing.innerGap,
                      ),
                    ),
                    icon: const Icon(Icons.ios_share_rounded, size: 15),
                    label: const Text('인증 공유'),
                  ),
                ),
              ],
            )
          else
            SizedBox(
              width: double.infinity,
              child: PressableScale(
                pressedScale: 0.96,
                child: FilledButton.icon(
                  key: const Key('hero_quick_focus_button'),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    onQuickStartFocus();
                  },
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(AppSpacing.buttonMinHeight),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.cardPadding,
                      vertical: AppSpacing.innerGap,
                    ),
                  ),
                  icon: const Icon(Icons.play_arrow_rounded, size: 20),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(quickCtaLabel),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TelemetryCell extends StatelessWidget {
  const _TelemetryCell({
    required this.label,
    required this.value,
    required this.valueKey,
    this.highlight = false,
  });

  final String label;
  final String value;
  final Key valueKey;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.caption(context).copyWith(fontSize: 11),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            key: valueKey,
            maxLines: 1,
            style: AppTextStyles.tabular(
              AppTextStyles.bodySemiBold(context).copyWith(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: highlight ? palette.primary : palette.textPrimary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 하루 목표 순공시간 설정 바텀시트를 열고 선택된 분(30~960분)을 반환한다.
Future<int?> showDailyGoalSheet(
  BuildContext context, {
  required int currentMinutes,
}) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _DailyGoalSheet(currentMinutes: currentMinutes),
  );
}

class _DailyGoalSheet extends StatefulWidget {
  const _DailyGoalSheet({required this.currentMinutes});

  final int currentMinutes;

  @override
  State<_DailyGoalSheet> createState() => _DailyGoalSheetState();
}

class _DailyGoalSheetState extends State<_DailyGoalSheet> {
  static const List<int> _presetHours = <int>[4, 6, 8, 10, 12, 14];

  late final TextEditingController _hoursController;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initialHours = (widget.currentMinutes / 60).round().clamp(1, 16);
    _hoursController = TextEditingController(text: initialHours.toString());
  }

  @override
  void dispose() {
    _hoursController.dispose();
    super.dispose();
  }

  void _selectPreset(int hours) {
    HapticFeedback.lightImpact();
    setState(() {
      _hoursController.text = hours.toString();
      _error = null;
    });
  }

  void _submit() {
    final parsed = int.tryParse(_hoursController.text.trim());
    if (parsed == null || parsed < 1 || parsed > 16) {
      setState(() => _error = '1시간 이상 16시간 이하로 입력해 주세요');
      return;
    }
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(parsed * 60);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;
    final currentParsed = int.tryParse(_hoursController.text.trim());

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
                  '하루 목표 순공시간 설정',
                  style: AppTextStyles.title(context),
                ),
                const SizedBox(height: 4),
                Text(
                  '고3 · N수 · 공시 목표에 맞게 하루 목표 순공시간을 설정하세요.',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final h in _presetHours)
                      Material(
                        color: currentParsed == h
                            ? palette.primaryTint
                            : palette.surfaceElevated,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                        clipBehavior: Clip.hardEdge,
                        child: InkWell(
                          key: Key('goal_preset_$h'),
                          onTap: () => _selectPreset(h),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            child: Text(
                              '$h시간',
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontWeight: currentParsed == h
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                  color: currentParsed == h
                                      ? palette.primary
                                      : palette.textBody,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.elementGap),
                TextField(
                  key: const Key('goal_hours_field'),
                  controller: _hoursController,
                  style: AppTextStyles.tabular(AppTextStyles.body(context)),
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  decoration: const InputDecoration(
                    hintText: '직접 입력 (1~16시간)',
                    suffixText: '시간',
                  ),
                  onChanged: (_) => setState(() => _error = null),
                ),
                if (_error != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.elementGap),
                  Text(
                    _error!,
                    style: AppTextStyles.caption(context).copyWith(
                      color: palette.primary,
                      fontWeight: FontWeight.w600,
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
                        key: const Key('save_daily_goal_button'),
                        onPressed: _submit,
                        child: const Text('목표 저장'),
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
