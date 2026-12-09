import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_log_entry.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';
import '../../../widgets/flat_card.dart';

/// 날짜별 누적 공부 기록 요약 및 히스토리 카드.
class StudyLogCard extends StatelessWidget {
  const StudyLogCard({
    super.key,
    required this.logs,
    required this.onAddLog,
    required this.onDeleteLog,
  });

  final List<StudyLogEntry> logs;
  final VoidCallback onAddLog;
  final Future<void> Function(String logId) onDeleteLog;

  String _formatTotalMinutes(int totalMinutes) {
    final hours = totalMinutes ~/ 60;
    final minutes = totalMinutes % 60;
    if (hours > 0 && minutes > 0) return '$hours시간 $minutes분';
    if (hours > 0) return '$hours시간';
    return '$minutes분';
  }

  Future<void> _openAllLogsSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _AllStudyLogsSheet(
        initialLogs: logs,
        onDeleteLog: onDeleteLog,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final stats = StudyLogStats.fromLogs(logs);
    final recentLogs = (List<StudyLogEntry>.from(logs)
          ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt)))
        .take(5)
        .toList(growable: false);
    final groupedRecent = groupStudyLogsByDate(recentLogs);

    return FlatCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  '누적 공부 기록',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.title(context),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              OutlinedButton(
                key: const Key('add_study_log_button'),
                onPressed: () {
                  HapticFeedback.lightImpact();
                  onAddLog();
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                ),
                child: const Text('+ 기록 추가'),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sectionGap),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: palette.background,
              borderRadius: BorderRadius.circular(AppRadius.control),
            ),
            child: IntrinsicHeight(
              child: Row(
                children: <Widget>[
                  _StatCell(
                    valueKey: const Key('total_log_count'),
                    label: '누적 기록',
                    value: '${stats.totalLogCount}건',
                  ),
                  const SizedBox(width: AppSpacing.elementGap),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: AppSpacing.elementGap),
                  _StatCell(
                    valueKey: const Key('total_study_days'),
                    label: '공부한 날',
                    value: '${stats.totalStudyDays}일',
                  ),
                  const SizedBox(width: AppSpacing.elementGap),
                  Container(width: 1, color: palette.border),
                  const SizedBox(width: AppSpacing.elementGap),
                  _StatCell(
                    valueKey: const Key('streak_days'),
                    label: '연속 공부',
                    value: '${stats.currentStreakDays}일',
                    highlight: stats.currentStreakDays > 0,
                  ),
                ],
              ),
            ),
          ),
          if (stats.totalStudyMinutes > 0) ...<Widget>[
            const SizedBox(height: AppSpacing.elementGap),
            Text(
              '누적 학습 시간 ${_formatTotalMinutes(stats.totalStudyMinutes)}',
              style: AppTextStyles.tabular(AppTextStyles.caption(context)),
            ),
          ],
          const SizedBox(height: AppSpacing.sectionGap),
          if (groupedRecent.isEmpty)
            Text(
              '회독 버튼을 체크하거나 + 기록 추가로 오늘의 공부를 남기면 날짜별로 계속 누적됩니다.',
              style: AppTextStyles.caption(context),
            )
          else ...<Widget>[
            for (var g = 0; g < groupedRecent.length; g++) ...<Widget>[
              if (g > 0) const SizedBox(height: AppSpacing.sectionGap),
              Text(
                groupedRecent[g].dateKey,
                style: AppTextStyles.tabular(
                  AppTextStyles.caption(context)
                      .copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: AppSpacing.elementGap),
              for (var i = 0; i < groupedRecent[g].entries.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: AppSpacing.elementGap),
                _LogRow(entry: groupedRecent[g].entries[i]),
              ],
            ],
            const SizedBox(height: AppSpacing.sectionGap),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                key: const Key('view_all_logs_button'),
                onPressed: () => _openAllLogsSheet(context),
                child: Text('전체 누적 기록 보기 (${logs.length}건)'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.valueKey,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final Key valueKey;
  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.caption(context),
          ),
          const SizedBox(height: AppSpacing.elementGap),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              style: AppTextStyles.tabular(
                AppTextStyles.title(context).copyWith(
                  color: highlight ? palette.primary : palette.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({
    required this.entry,
    this.onDelete,
  });

  final StudyLogEntry entry;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final details = <String>[
      entry.sessionTitle,
      if (entry.studyMinutes != null) '${entry.studyMinutes}분',
      if (entry.memo.trim().isNotEmpty) entry.memo.trim(),
    ];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '${entry.subjectName} · ${entry.actionLabel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySemiBold(context),
              ),
              const SizedBox(height: AppSpacing.elementGap),
              Text(
                details.join(' · '),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.tabular(AppTextStyles.caption(context)),
              ),
            ],
          ),
        ),
        const SizedBox(width: AppSpacing.elementGap),
        Text(
          entry.timeLabel,
          style: AppTextStyles.tabular(AppTextStyles.caption(context)),
        ),
        if (onDelete != null) ...<Widget>[
          const SizedBox(width: AppSpacing.elementGap),
          IconButton(
            onPressed: () {
              HapticFeedback.lightImpact();
              onDelete!();
            },
            tooltip: '기록 삭제',
            constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
            padding: EdgeInsets.zero,
            icon: Icon(
              Icons.delete_outline,
              size: 18,
              color: palette.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class _AllStudyLogsSheet extends StatefulWidget {
  const _AllStudyLogsSheet({
    required this.initialLogs,
    required this.onDeleteLog,
  });

  final List<StudyLogEntry> initialLogs;
  final Future<void> Function(String logId) onDeleteLog;

  @override
  State<_AllStudyLogsSheet> createState() => _AllStudyLogsSheetState();
}

class _AllStudyLogsSheetState extends State<_AllStudyLogsSheet> {
  late List<StudyLogEntry> _logs;

  @override
  void initState() {
    super.initState();
    _logs = List<StudyLogEntry>.from(widget.initialLogs);
  }

  Future<void> _remove(String logId) async {
    setState(() {
      _logs = _logs.where((item) => item.id != logId).toList(growable: false);
    });
    await widget.onDeleteLog(logId);
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final grouped = groupStudyLogsByDate(_logs);
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.cardPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      '전체 누적 공부 기록 (${_logs.length}건)',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.tabular(
                        AppTextStyles.title(context),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.elementGap),
                  OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: const Text('닫기'),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sectionGap),
              if (grouped.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    '저장된 공부 기록이 없습니다.',
                    style: AppTextStyles.body(context),
                  ),
                )
              else
                Flexible(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        for (var g = 0; g < grouped.length; g++) ...<Widget>[
                          if (g > 0)
                            const SizedBox(height: AppSpacing.sectionGap),
                          Text(
                            grouped[g].dateKey,
                            style: AppTextStyles.tabular(
                              AppTextStyles.caption(context).copyWith(
                                fontWeight: FontWeight.w700,
                                color: palette.primary,
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.elementGap),
                          for (var i = 0;
                              i < grouped[g].entries.length;
                              i++) ...<Widget>[
                            if (i > 0) ...<Widget>[
                              const SizedBox(height: AppSpacing.elementGap),
                              Divider(height: 1, color: palette.border),
                              const SizedBox(height: AppSpacing.elementGap),
                            ],
                            _LogRow(
                              entry: grouped[g].entries[i],
                              onDelete: () =>
                                  _remove(grouped[g].entries[i].id),
                            ),
                          ],
                        ],
                      ],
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
