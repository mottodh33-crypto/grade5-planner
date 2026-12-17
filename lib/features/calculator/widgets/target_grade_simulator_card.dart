import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/grade_summary.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 현재 누적 내신을 바탕으로 남은 학기에 받아야 할 목표 평균 등급을 역산하는 시뮬레이터 카드.
class TargetGradeSimulatorCard extends StatefulWidget {
  const TargetGradeSimulatorCard({
    super.key,
    required this.summary,
    this.scopeLabel = '전체 누적',
  });

  final GradeSummary summary;
  final String scopeLabel;

  @override
  State<TargetGradeSimulatorCard> createState() =>
      _TargetGradeSimulatorCardState();
}

class _TargetGradeSimulatorCardState extends State<TargetGradeSimulatorCard> {
  static const List<({String id, double value})> _targetPresets =
      <({String id, double value})>[
    (id: '12', value: 1.2),
    (id: '15', value: 1.5),
    (id: '20', value: 2.0),
    (id: '25', value: 2.5),
    (id: '30', value: 3.0),
  ];

  static const List<int> _semesterOptions = <int>[1, 2, 3, 4, 5];
  static const List<int> _creditOptions = <int>[16, 20, 24];

  double _targetAverage = 1.5;
  int _remainingSemesters = 2;
  int _creditsPerSemester = 20;

  void _shiftTarget(double delta) {
    HapticFeedback.selectionClick();
    setState(() {
      final raw = (_targetAverage + delta).clamp(1.0, 5.0);
      _targetAverage = (raw * 10).round() / 10.0;
    });
  }

  void _selectPreset(double value) {
    HapticFeedback.selectionClick();
    setState(() {
      _targetAverage = value;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final sim = TargetGradeSimulation.calculate(
      summary: widget.summary,
      targetAverage: _targetAverage,
      remainingSemesters: _remainingSemesters,
      creditsPerSemester: _creditsPerSemester,
    );

    final baselineText = sim.currentAverage != null
        ? '현재 ${sim.currentAverage!.toStringAsFixed(2)}등급 · ${sim.currentCredits}학점'
        : '성적 입력 전';

    return FlatCard(
      key: const Key('target_grade_simulator_card'),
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
                      '남은 학기 목표 등급 시뮬레이터',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.title(context),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.scopeLabel} 기준 역산',
                      style: AppTextStyles.caption(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: Text(
                  baselineText,
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: sim.currentAverage != null
                          ? palette.textPrimary
                          : palette.textSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Row(
            children: <Widget>[
              Text(
                '최종 목표',
                style: AppTextStyles.bodySemiBold(context).copyWith(fontSize: 13),
              ),
              const Spacer(),
              _StepButton(
                buttonKey: const Key('sim_target_minus'),
                icon: Icons.remove,
                onTap: _targetAverage <= 1.0 ? null : () => _shiftTarget(-0.1),
              ),
              const SizedBox(width: 10),
              Text(
                '${_targetAverage.toStringAsFixed(2)}등급',
                key: const Key('sim_target_value'),
                style: AppTextStyles.tabular(
                  AppTextStyles.bodySemiBold(context).copyWith(
                    fontSize: 16,
                    color: palette.primary,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              _StepButton(
                buttonKey: const Key('sim_target_plus'),
                icon: Icons.add,
                onTap: _targetAverage >= 5.0 ? null : () => _shiftTarget(0.1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              for (var i = 0; i < _targetPresets.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: _SimPillButton(
                    buttonKey: Key('sim_preset_${_targetPresets[i].id}'),
                    label: '${_targetPresets[i].value.toStringAsFixed(1)}등급',
                    selected:
                        (_targetAverage - _targetPresets[i].value).abs() < 0.01,
                    onTap: () => _selectPreset(_targetPresets[i].value),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Text(
                '남은 학기',
                style: AppTextStyles.caption(context).copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < _semesterOptions.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: _SimPillButton(
                          buttonKey: Key('sim_semester_${_semesterOptions[i]}'),
                          label: '${_semesterOptions[i]}학기',
                          selected: _remainingSemesters == _semesterOptions[i],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _remainingSemesters = _semesterOptions[i],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '학기당 학점',
                    style: AppTextStyles.caption(context).copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '총 ${sim.remainingCredits}학점',
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(fontSize: 10.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Row(
                  children: <Widget>[
                    for (var i = 0; i < _creditOptions.length; i++) ...<Widget>[
                      if (i > 0) const SizedBox(width: 6),
                      Expanded(
                        child: _SimPillButton(
                          buttonKey: Key('sim_credits_${_creditOptions[i]}'),
                          label: '${_creditOptions[i]}학점',
                          selected: _creditsPerSemester == _creditOptions[i],
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _creditsPerSemester = _creditOptions[i],
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          _SimulationResultBox(sim: sim),
        ],
      ),
    );
  }
}

class _SimulationResultBox extends StatelessWidget {
  const _SimulationResultBox({required this.sim});

  final TargetGradeSimulation sim;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);

    if (sim.status == TargetGradeStatus.noBaseline) {
      return Container(
        key: const Key('sim_result_box'),
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(AppRadius.control),
          border: Border.all(color: palette.border, width: 1),
        ),
        child: Text(
          '과목별 수강자 수와 내 석차를 입력하면 남은 학기 필요 평균 등급이 자동 계산됩니다.',
          style: AppTextStyles.caption(context),
        ),
      );
    }

    final String headline;
    final String detail;
    final Color headlineColor;

    switch (sim.status) {
      case TargetGradeStatus.noBaseline:
        headline = '';
        detail = '';
        headlineColor = palette.textPrimary;
      case TargetGradeStatus.achievable:
        headline = '평균 ${sim.requiredAverage!.toStringAsFixed(2)}등급 이하';
        detail =
            '남은 ${sim.remainingSemesters}학기(${sim.remainingCredits}학점) 기준 · 전 과목 1등급 시 최고 ${sim.bestPossibleAverage!.toStringAsFixed(2)}등급';
        headlineColor = palette.primary;
      case TargetGradeStatus.comfortable:
        headline = '여유 달성';
        detail = '남은 ${sim.remainingCredits}학점 5.00등급이어도 목표 달성';
        headlineColor = palette.primary;
      case TargetGradeStatus.impossible:
        headline = '달성 불가';
        detail =
            '남은 ${sim.remainingCredits}학점 전 과목 1등급 시 최고 ${sim.bestPossibleAverage!.toStringAsFixed(2)}등급까지 상승 가능';
        headlineColor = palette.textPrimary;
    }

    return Container(
      key: const Key('sim_result_box'),
      width: double.infinity,
      padding: const EdgeInsets.all(12),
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
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    headline,
                    key: const Key('sim_required_grade'),
                    style: AppTextStyles.tabular(
                      AppTextStyles.title(context).copyWith(
                        fontSize: 19,
                        color: headlineColor,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: sim.status == TargetGradeStatus.impossible
                      ? palette.surfaceElevated
                      : palette.primaryTint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(
                    color: sim.status == TargetGradeStatus.impossible
                        ? palette.border
                        : palette.primary.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  sim.difficultyLabel,
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: sim.status == TargetGradeStatus.impossible
                        ? palette.textPrimary
                        : palette.primary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            style: AppTextStyles.tabular(
              AppTextStyles.caption(context).copyWith(fontSize: 11.5),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.buttonKey,
    required this.icon,
    required this.onTap,
  });

  final Key buttonKey;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Material(
      color: palette.surfaceElevated,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: palette.border, width: 1),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 16,
            color: onTap == null ? palette.textMuted : palette.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _SimPillButton extends StatelessWidget {
  const _SimPillButton({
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
      color: selected ? palette.primary : palette.surfaceElevated,
      borderRadius: BorderRadius.circular(10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: buttonKey,
        onTap: onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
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
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: selected ? palette.onPrimary : palette.textBody,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
