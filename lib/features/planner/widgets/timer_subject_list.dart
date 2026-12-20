import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../utils/focus_time_formatter.dart';
import '../../../widgets/flat_card.dart';
import '../../../widgets/pressable_scale.dart';

/// 열품타(YPT) 타이머 서브탭의 과목별 원형 시작 버튼 · 누적 시간 리스트.
class TimerSubjectList extends StatelessWidget {
  const TimerSubjectList({
    super.key,
    required this.subjects,
    required this.onAddSubject,
    required this.onStartFocus,
    required this.onEditSubject,
    required this.onDeleteSubject,
    this.onQuickAddSubject,
  });

  static const List<String> _quickSubjectNames = <String>[
    '국어',
    '수학',
    '영어',
    '한국사',
    '탐구',
    '전공',
  ];

  final List<StudySubject> subjects;
  final VoidCallback onAddSubject;
  final ValueChanged<StudySubject> onStartFocus;
  final ValueChanged<StudySubject> onEditSubject;
  final ValueChanged<StudySubject> onDeleteSubject;
  final ValueChanged<String>? onQuickAddSubject;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final totalFocusSeconds =
        subjects.fold<int>(0, (sum, item) => sum + item.focusSeconds);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (subjects.isEmpty)
          FlatCard(
            padding: const EdgeInsets.all(AppSpacing.cardPadding),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: palette.primaryTint,
                        borderRadius: BorderRadius.circular(AppRadius.control),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        Icons.play_circle_outline,
                        size: 21,
                        color: palette.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '등록된 시험 과목이 없어요',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.title(context).copyWith(
                          fontSize: 15.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '자주 공부하는 과목을 1초 만에 추가하거나 직접 등록해 과목별 순공시간을 쌓아보세요.',
                  style: AppTextStyles.caption(context),
                ),
                if (onQuickAddSubject != null) ...<Widget>[
                  const SizedBox(height: AppSpacing.innerGap),
                  Wrap(
                    spacing: AppSpacing.innerGap,
                    runSpacing: AppSpacing.innerGap,
                    children: <Widget>[
                      for (final name in _quickSubjectNames)
                        PressableScale(
                          pressedScale: 0.94,
                          child: Material(
                            color: palette.surfaceElevated,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              key: Key('quick_add_subject_$name'),
                              onTap: () {
                                HapticFeedback.lightImpact();
                                onQuickAddSubject!(name);
                              },
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: AppSpacing.innerGap,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.pill),
                                  border: Border.all(
                                    color:
                                        palette.border.withValues(alpha: 0.7),
                                    width: 1,
                                  ),
                                ),
                                child: Text(
                                  '+ $name',
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: palette.textBody,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: AppSpacing.cardPadding),
                SizedBox(
                  width: double.infinity,
                  child: PressableScale(
                    pressedScale: 0.96,
                    child: FilledButton(
                      key: const Key('empty_add_subject_button'),
                      onPressed: onAddSubject,
                      child: const Text('+ 첫 과목 추가하기'),
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          FlatCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: <Widget>[
                for (var i = 0; i < subjects.length; i++) ...<Widget>[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: palette.border,
                    ),
                  _TimerSubjectRow(
                    subject: subjects[i],
                    totalFocusSeconds: totalFocusSeconds,
                    onStartFocus: () => onStartFocus(subjects[i]),
                    onEdit: () => onEditSubject(subjects[i]),
                    onDelete: () => onDeleteSubject(subjects[i]),
                  ),
                ],
              ],
            ),
          ),
        const SizedBox(height: AppSpacing.innerGap),
        PressableScale(
          pressedScale: 0.96,
          child: OutlinedButton.icon(
            key: const Key('add_subject_button'),
            onPressed: () {
              HapticFeedback.lightImpact();
              onAddSubject();
            },
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, AppSpacing.buttonMinHeight),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.cardPadding,
                vertical: AppSpacing.innerGap,
              ),
              shape: const StadiumBorder(),
            ),
            icon: Icon(
              Icons.edit_outlined,
              size: 16,
              color: palette.textSecondary,
            ),
            label: Text(
              '과목 추가',
              style: AppTextStyles.caption(context).copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: palette.textBody,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _TimerSubjectRow extends StatelessWidget {
  const _TimerSubjectRow({
    required this.subject,
    required this.totalFocusSeconds,
    required this.onStartFocus,
    required this.onEdit,
    required this.onDelete,
  });

  final StudySubject subject;
  final int totalFocusSeconds;
  final VoidCallback onStartFocus;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final accent = AppHighlighterPalette.colorAt(subject.colorIndex);
    final hasMemo = subject.scopeMemo.trim().isNotEmpty;
    final shareRatio = totalFocusSeconds <= 0
        ? 0.0
        : (subject.focusSeconds / totalFocusSeconds).clamp(0.0, 1.0);
    final sharePercent = totalFocusSeconds <= 0
        ? 0
        : ((subject.focusSeconds * 100) / totalFocusSeconds).round();

    return Padding(
      key: Key('timer_subject_row_${subject.id}'),
      padding: const EdgeInsets.all(AppSpacing.cardPadding),
      child: Row(
        children: <Widget>[
          Material(
            color: accent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: Key('start_focus_${subject.id}'),
              onTap: () {
                HapticFeedback.lightImpact();
                onStartFocus();
              },
              child: const SizedBox(
                width: 44,
                height: 44,
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 26,
                  color: AppHighlighterPalette.inkColor,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.innerGap),
          Expanded(
            child: InkWell(
              onTap: onEdit,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      subject.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySemiBold(context)
                          .copyWith(fontSize: 15),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${subject.credits}학점 · 목표 ${subject.targetGrade}등급',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.caption(context),
                      ),
                    ),
                    if (hasMemo) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subject.scopeMemo.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.caption(context).copyWith(
                          color: palette.textMuted,
                        ),
                      ),
                    ],
                    if (totalFocusSeconds > 0) ...<Widget>[
                      const SizedBox(height: 6),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Container(
                              height: 4,
                              decoration: BoxDecoration(
                                color: palette.border.withValues(alpha: 0.65),
                                borderRadius:
                                    BorderRadius.circular(AppRadius.pill),
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: FractionallySizedBox(
                                  widthFactor: shareRatio,
                                  heightFactor: 1,
                                  child: Container(color: accent),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            flex: 0,
                            child: Text(
                              '$sharePercent%',
                              maxLines: 1,
                              style: AppTextStyles.tabular(
                                AppTextStyles.caption(context).copyWith(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatFocusHms(subject.focusSeconds),
            key: Key('subject_focus_time_${subject.id}'),
            style: AppTextStyles.tabular(
              AppTextStyles.bodySemiBold(context).copyWith(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: subject.focusSeconds > 0
                    ? palette.textPrimary
                    : palette.textSecondary,
              ),
            ),
          ),
          PopupMenuButton<String>(
            key: Key('subject_menu_${subject.id}'),
            tooltip: '과목 메뉴',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            icon: Icon(
              Icons.more_vert,
              size: 18,
              color: palette.textSecondary,
            ),
            onSelected: (value) {
              HapticFeedback.lightImpact();
              if (value == 'edit') {
                onEdit();
              } else if (value == 'delete') {
                onDelete();
              }
            },
            itemBuilder: (context) => const <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'edit',
                child: Text('과목 수정'),
              ),
              PopupMenuItem<String>(
                value: 'delete',
                child: Text('과목 삭제'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
