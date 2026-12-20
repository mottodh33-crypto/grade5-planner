import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../models/csat_schedule.dart';
import '../../models/user_study_profile.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/flat_card.dart';

/// 온보딩 2단계 완료 시 앱 초기/트랙 세팅에 적용되는 결과값.
class OnboardingResult {
  const OnboardingResult({
    required this.track,
    required this.goalExamPresetId,
    required this.dailyGoalMinutes,
    required this.createStarterSubjects,
  });

  final StudyUserTrack track;
  final String goalExamPresetId;
  final int dailyGoalMinutes;
  final bool createStarterSubjects;
}

/// 첫 실행 10초 안에 목표 시험·트랙·일일 목표·기본 과목을 자동 세팅하는 2단계 온보딩 화면.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.initialProfile,
    required this.existingHasSubjects,
    required this.onComplete,
    required this.onSkip,
  });

  final UserStudyProfile initialProfile;
  final bool existingHasSubjects;
  final Future<void> Function(OnboardingResult result) onComplete;
  final Future<void> Function() onSkip;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const List<int> _goalMinuteOptions = <int>[180, 300, 480, 600];

  int _stepIndex = 0;
  late StudyUserTrack _selectedTrack;
  late String _selectedPresetId;
  late int _selectedGoalMinutes;
  late bool _createStarterSubjects;
  bool _showAllPresets = false;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _selectedTrack = widget.initialProfile.track;
    _selectedPresetId = widget.initialProfile.goalExamPresetId;
    _selectedGoalMinutes = _selectedTrack.defaultDailyGoalMinutes;
    _createStarterSubjects = !widget.existingHasSubjects;
  }

  void _selectTrack(StudyUserTrack track) {
    HapticFeedback.selectionClick();
    setState(() {
      _selectedTrack = track;
      _selectedPresetId = track.defaultPresetId;
      _selectedGoalMinutes = track.defaultDailyGoalMinutes;
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    HapticFeedback.lightImpact();
    setState(() => _isSubmitting = true);
    try {
      await widget.onComplete(
        OnboardingResult(
          track: _selectedTrack,
          goalExamPresetId: _selectedPresetId,
          dailyGoalMinutes: _selectedGoalMinutes,
          createStarterSubjects: _createStarterSubjects,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  List<ExamPreset> _visiblePresets() {
    if (_showAllPresets) {
      return allExamPresets;
    }
    final recommendedIds = _selectedTrack.recommendedPresetIds;
    final list = <ExamPreset>[];
    for (final id in recommendedIds) {
      list.add(examPresetById(id));
    }
    if (!list.any((p) => p.id == _selectedPresetId)) {
      list.insert(0, examPresetById(_selectedPresetId));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    return Scaffold(
      key: const Key('onboarding_screen'),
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
                    12,
                    AppSpacing.screenHorizontal,
                    4,
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: palette.surfaceElevated,
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          border: Border.all(color: palette.border, width: 1),
                        ),
                        child: Text(
                          '${_stepIndex + 1} / 2 단계',
                          style: AppTextStyles.tabular(
                            AppTextStyles.caption(context).copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: palette.primary,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        key: const Key('onboarding_skip_button'),
                        onPressed: _isSubmitting ? null : widget.onSkip,
                        child: Text(
                          '건너뛰기',
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.screenHorizontal,
                      6,
                      AppSpacing.screenHorizontal,
                      16,
                    ),
                    child: _stepIndex == 0
                        ? _buildStep1Track(context, palette)
                        : _buildStep2Goal(context, palette),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.screenHorizontal,
                    8,
                    AppSpacing.screenHorizontal,
                    16,
                  ),
                  child: _stepIndex == 0
                      ? SizedBox(
                          height: 50,
                          child: FilledButton(
                            key: const Key('onboarding_next_button'),
                            onPressed: () {
                              HapticFeedback.lightImpact();
                              setState(() => _stepIndex = 1);
                            },
                            child: const Text('다음 · 목표 세팅하기'),
                          ),
                        )
                      : Row(
                          children: <Widget>[
                            Expanded(
                              flex: 2,
                              child: OutlinedButton(
                                key: const Key('onboarding_back_button'),
                                onPressed: _isSubmitting
                                    ? null
                                    : () {
                                        HapticFeedback.selectionClick();
                                        setState(() => _stepIndex = 0);
                                      },
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(0, 50),
                                ),
                                child: const Text('이전'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              flex: 5,
                              child: FilledButton(
                                key: const Key('onboarding_complete_button'),
                                onPressed: _isSubmitting ? null : _submit,
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 50),
                                ),
                                child: const FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text('맞춤 세팅으로 시작하기'),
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
    );
  }

  Widget _buildStep1Track(BuildContext context, AppPalette palette) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: palette.primaryTint,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Text(
            '모두의 시험 · 목표와 순공의 기록',
            textAlign: TextAlign.center,
            style: AppTextStyles.caption(context).copyWith(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: palette.primary,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          '어떤 공부를 준비하고 계신가요?',
          style: AppTextStyles.title(context).copyWith(fontSize: 20),
        ),
        const SizedBox(height: 6),
        Text(
          '계획(Daily)과 조작 불가 순공(Focus) 사선 비교, 26종 실전 타이머를 내 시험에 맞게 바로 세팅해 드려요.',
          style: AppTextStyles.body(context).copyWith(
            fontSize: 13.5,
            color: palette.textSecondary,
          ),
        ),
        const SizedBox(height: 16),
        for (final track in StudyUserTrack.values) ...<Widget>[
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: track == _selectedTrack
                  ? palette.surface
                  : palette.surface.withValues(alpha: 0.72),
              borderRadius: BorderRadius.circular(AppRadius.card),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: Key('onboarding_track_${track.name}'),
                onTap: () => _selectTrack(track),
                borderRadius: BorderRadius.circular(AppRadius.card),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    border: Border.all(
                      color: track == _selectedTrack
                          ? palette.primary
                          : palette.border,
                      width: track == _selectedTrack ? 1.8 : 1,
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        track == _selectedTrack
                            ? Icons.check_circle_rounded
                            : Icons.radio_button_unchecked_rounded,
                        size: 20,
                        color: track == _selectedTrack
                            ? palette.primary
                            : palette.textMuted,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              track.label,
                              style: AppTextStyles.bodySemiBold(context),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              track.tagline,
                              style: AppTextStyles.caption(context).copyWith(
                                fontSize: 12,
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
        ],
      ],
    );
  }

  Widget _buildStep2Goal(BuildContext context, AppPalette palette) {
    final presets = _visiblePresets();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          '목표 시험과 하루 순공 목표',
          style: AppTextStyles.title(context).copyWith(fontSize: 20),
        ),
        const SizedBox(height: 6),
        Text(
          '선택한 목표 시험 시간표와 일일 목표 시간이 자동으로 적용됩니다.',
          style: AppTextStyles.caption(context).copyWith(fontSize: 12.5),
        ),
        const SizedBox(height: AppSpacing.cardPadding),
        FlatCard(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '목표 시험 시간표 (시험 탭 연동)',
                      style: AppTextStyles.bodySemiBold(context).copyWith(
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  TextButton(
                    key: const Key('onboarding_expand_presets_button'),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      setState(() => _showAllPresets = !_showAllPresets);
                    },
                    child: Text(
                      _showAllPresets ? '추천만 보기' : '전체 26종 보기',
                      style: AppTextStyles.caption(context).copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: palette.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final preset in presets)
                    _ChoiceChipPill(
                      chipKey: Key('onboarding_preset_${preset.id}'),
                      label: preset.name,
                      selected: preset.id == _selectedPresetId,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedPresetId = preset.id);
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sectionGap),
        FlatCard(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '하루 순공 목표 시간',
                style: AppTextStyles.bodySemiBold(context).copyWith(
                  fontSize: 13.5,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (var i = 0; i < _goalMinuteOptions.length; i++) ...<Widget>[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _ChoiceChipPill(
                        chipKey: Key(
                          'onboarding_goal_${_goalMinuteOptions[i]}',
                        ),
                        label: '${_goalMinuteOptions[i] ~/ 60}시간',
                        selected:
                            _goalMinuteOptions[i] == _selectedGoalMinutes,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(
                            () => _selectedGoalMinutes = _goalMinuteOptions[i],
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
        if (!widget.existingHasSubjects) ...<Widget>[
          const SizedBox(height: AppSpacing.sectionGap),
          FlatCard(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile(
                key: const Key('onboarding_starter_subjects_switch'),
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '추천 기본 과목 자동 추가',
                  style: AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 13.5,
                  ),
                ),
                subtitle: Text(
                  _selectedTrack.starterSubjectNames.join(' · '),
                  style: AppTextStyles.caption(context).copyWith(fontSize: 12),
                ),
                value: _createStarterSubjects,
                onChanged: (value) =>
                    setState(() => _createStarterSubjects = value),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ChoiceChipPill extends StatelessWidget {
  const _ChoiceChipPill({
    required this.chipKey,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final Key chipKey;
  final String label;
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
        key: chipKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(
              color: selected ? palette.primary : palette.border,
              width: 1,
            ),
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: selected ? palette.onPrimary : palette.textBody,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
