import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/grade_summary.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 2번 탭 최상단 학점 가중 평균 등급 및 목표 등급 달성 요약 카드.
class GradeSummaryCard extends StatelessWidget {
  const GradeSummaryCard({
    super.key,
    required this.summary,
    this.cumulativeSummary,
    this.sessionCount = 1,
  });

  final GradeSummary summary;
  final GradeSummary? cumulativeSummary;
  final int sessionCount;

  Future<void> _showGradeCriteriaDialog(BuildContext context) {
    const rows = <({String grade, String range, String share})>[
      (grade: '1등급', range: '상위 10% 이하', share: '10%'),
      (grade: '2등급', range: '10% 초과 ~ 34% 이하', share: '24%'),
      (grade: '3등급', range: '34% 초과 ~ 66% 이하', share: '32%'),
      (grade: '4등급', range: '66% 초과 ~ 90% 이하', share: '24%'),
      (grade: '5등급', range: '90% 초과 ~ 100% 이하', share: '10%'),
    ];

    return showDialog<void>(
      context: context,
      builder: (context) {
        final palette = AppPalette.of(context);
        return AlertDialog(
          contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
          title: Text(
            '2022 개정 5등급제 기준',
            style: AppTextStyles.title(context),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var i = 0; i < rows.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AppSpacing.elementGap),
                Row(
                  children: <Widget>[
                    SizedBox(
                      width: 52,
                      child: Text(
                        rows[i].grade,
                        style: AppTextStyles.tabular(
                          AppTextStyles.bodySemiBold(context).copyWith(
                            color: palette.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.elementGap),
                    Expanded(
                      child: Text(
                        rows[i].range,
                        style: AppTextStyles.tabular(
                          AppTextStyles.body(context),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.elementGap),
                    Text(
                      rows[i].share,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: AppSpacing.sectionGap),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(AppRadius.control),
                ),
                child: Text(
                  '동석차 반영 공식: 중간석차 = 석차 + (동석차 수 - 1) ÷ 2 (본인 포함 인원 기준)',
                  style: AppTextStyles.tabular(
                    AppTextStyles.caption(context).copyWith(fontSize: 11.5),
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
                child: const Text('닫기'),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final avg = summary.weightedAverageGrade;
    final hasAverage = avg != null;
    final allAchieved = summary.totalSubjectCount > 0 &&
        summary.achievedTargetCount == summary.totalSubjectCount;
    final cum = cumulativeSummary;
    final cumAvg = cum?.weightedAverageGrade;

    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '예상 내신 요약',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title(context),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              OutlinedButton(
                key: const Key('grade_table_button'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  _showGradeCriteriaDialog(context);
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                child: const Text('5등급 기준'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '학점 가중 평균 등급',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context),
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          hasAverage ? avg.toStringAsFixed(2) : '--.--',
                          key: const Key('weighted_average_grade'),
                          style: AppTextStyles.displayNumeric(context).copyWith(
                            color: hasAverage
                                ? palette.primary
                                : palette.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: AppSpacing.elementGap),
                Container(width: 1, color: palette.border),
                const SizedBox(width: AppSpacing.elementGap),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '목표 등급 달성',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context),
                      ),
                      const SizedBox(height: AppSpacing.elementGap),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${summary.achievedTargetCount} / ${summary.totalSubjectCount}과목',
                          key: const Key('achieved_target_count'),
                          style: AppTextStyles.displayNumeric(context).copyWith(
                            color: allAchieved
                                ? palette.primary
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
          const SizedBox(height: AppSpacing.sectionGap),
          Text(
            summary.calculatedSubjectCount > 0
                ? '총 ${summary.totalCalculatedCredits}학점 반영 · ${summary.calculatedSubjectCount} / ${summary.totalSubjectCount}과목 산출'
                : '과목별 수강자 수와 내 석차를 입력하면 자동 계산됩니다',
            style: AppTextStyles.tabular(AppTextStyles.caption(context)),
          ),
          if (sessionCount > 1 && cum != null) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '전체 $sessionCount개 시험 누적 평균',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context).copyWith(
                          color: palette.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.elementGap),
                  Text(
                    cumAvg != null
                        ? '${cumAvg.toStringAsFixed(2)} 등급 (${cum.totalCalculatedCredits}학점)'
                        : '--.--',
                    key: const Key('cumulative_average_grade'),
                    style: AppTextStyles.tabular(
                      AppTextStyles.caption(context).copyWith(
                        fontWeight: FontWeight.w700,
                        color: cumAvg != null
                            ? palette.primary
                            : palette.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
