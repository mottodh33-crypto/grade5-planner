import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/progress_bar.dart';

/// 개별 과목 정보, 4개 회독 체크 버튼, 과목별 누적 순공시간 및 순공 시작 버튼을 표시하는 카드.
class SubjectCard extends StatelessWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleRound1,
    required this.onToggleRound2,
    required this.onToggleRound3,
    required this.onToggleWrongNote,
    required this.onStartFocus,
  });

  final StudySubject subject;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onToggleRound1;
  final VoidCallback onToggleRound2;
  final VoidCallback onToggleRound3;
  final VoidCallback onToggleWrongNote;
  final VoidCallback onStartFocus;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final subjectColor = AppHighlighterPalette.colorAt(subject.colorIndex);
    final hasMemo = subject.scopeMemo.trim().isNotEmpty;
    final isComplete = subject.completedCount == StudySubject.totalSteps;

    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: subjectColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  subject.name,
                  style: AppTextStyles.title(context),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              IconButton(
                key: Key('edit_subject_${subject.id}'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onEdit();
                },
                tooltip: '수정',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              IconButton(
                key: Key('delete_subject_${subject.id}'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onDelete();
                },
                tooltip: '삭제',
                constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                padding: EdgeInsets.zero,
                icon: Icon(
                  Icons.delete_outline,
                  size: 20,
                  color: palette.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Flexible(
                child: Text(
                  '${subject.credits}학점 · 목표 ${subject.targetGrade}등급',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(AppTextStyles.caption(context)),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Text(
                '${subject.completedCount} / ${StudySubject.totalSteps} 완료 · ${subject.progressPercent}%',
                key: Key('subject_progress_${subject.id}'),
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context).copyWith(
                    fontWeight: FontWeight.w700,
                    color: isComplete ? palette.primary : palette.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          if (hasMemo) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: palette.background,
                borderRadius: BorderRadius.circular(AppRadius.control),
              ),
              child: Text(
                subject.scopeMemo.trim(),
                style: AppTextStyles.body(context),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.elementGap),
          StudyProgressBar(progress: subject.progress),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            children: <Widget>[
              Icon(
                Icons.timer_outlined,
                size: 16,
                color: palette.textSecondary,
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: Text(
                  '누적 순공 ${formatFocusHms(subject.focusSeconds)}',
                  key: Key('subject_focus_time_${subject.id}'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.tabular(AppTextStyles.caption(context)),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Row(
            children: <Widget>[
              Expanded(
                child: _StepCheckButton(
                  key: Key('check_${subject.id}_round1'),
                  label: '1회독',
                  isDone: subject.round1Done,
                  onTap: onToggleRound1,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: _StepCheckButton(
                  key: Key('check_${subject.id}_round2'),
                  label: '2회독',
                  isDone: subject.round2Done,
                  onTap: onToggleRound2,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Row(
            children: <Widget>[
              Expanded(
                child: _StepCheckButton(
                  key: Key('check_${subject.id}_round3'),
                  label: '3회독',
                  isDone: subject.round3Done,
                  onTap: onToggleRound3,
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: _StepCheckButton(
                  key: Key('check_${subject.id}_wrong'),
                  label: '오답정리',
                  isDone: subject.wrongNoteDone,
                  onTap: onToggleWrongNote,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.elementGap),
          Material(
            color: palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.control),
              side: BorderSide(color: palette.primary, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('start_focus_${subject.id}'),
              onTap: () {
                HapticFeedback.lightImpact();
                onStartFocus();
              },
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.play_arrow_rounded,
                      size: 20,
                      color: palette.primary,
                    ),
                    const SizedBox(width: AppSpacing.elementGap),
                    Text(
                      '순공 시작',
                      style: AppTextStyles.bodySemiBold(context).copyWith(
                        color: palette.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StepCheckButton extends StatelessWidget {
  const _StepCheckButton({
    super.key,
    required this.label,
    required this.isDone,
    required this.onTap,
  });

  final String label;
  final bool isDone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Semantics(
      checked: isDone,
      button: true,
      label: label,
      child: Material(
        color: isDone ? palette.primary : palette.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          side: BorderSide(
            color: isDone ? palette.primary : palette.border,
            width: 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.lightImpact();
            onTap();
          },
          child: Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  isDone
                      ? Icons.check_circle_outline
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: isDone ? palette.onPrimary : palette.textMuted,
                ),
                const SizedBox(width: AppSpacing.elementGap),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.tabular(
                      AppTextStyles.body(context).copyWith(
                        fontWeight: isDone ? FontWeight.w600 : FontWeight.w400,
                        color: isDone ? palette.onPrimary : palette.textBody,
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
