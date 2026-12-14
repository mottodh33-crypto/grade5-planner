import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/exam_session.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// 여러 시험(중간·기말·학기별)을 전환하거나 새 시험을 추가하는 가로 선택 바.
class ExamSessionBar extends StatelessWidget {
  const ExamSessionBar({
    super.key,
    required this.sessions,
    required this.activeSessionId,
    required this.onSelectSession,
    required this.onCreateSession,
  });

  final List<ExamSession> sessions;
  final String activeSessionId;
  final ValueChanged<String> onSelectSession;
  final VoidCallback onCreateSession;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: <Widget>[
          for (var i = 0; i < sessions.length; i++) ...<Widget>[
            if (i > 0) const SizedBox(width: AppSpacing.elementGap),
            _SessionChip(
              key: Key('session_chip_${sessions[i].id}'),
              label: sessions[i].displayTitle,
              selected: sessions[i].id == activeSessionId,
              onTap: () => onSelectSession(sessions[i].id),
            ),
          ],
          const SizedBox(width: AppSpacing.elementGap),
          Material(
            color: palette.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              side: BorderSide(color: palette.border, width: 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: const Key('add_session_button'),
              onTap: () {
                HapticFeedback.lightImpact();
                onCreateSession();
              },
              child: Container(
                height: 34,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                child: Text(
                  '+ 새 시험',
                  style: AppTextStyles.caption(context).copyWith(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionChip extends StatelessWidget {
  const _SessionChip({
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
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? palette.primaryTint : palette.surfaceElevated,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.pill),
          side: BorderSide(
            color: selected
                ? palette.primary.withValues(alpha: 0.45)
                : palette.border,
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
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppTextStyles.tabular(
                AppTextStyles.caption(context).copyWith(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? palette.primary : palette.textBody,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
