import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../models/study_subject.dart';
import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 보조 원색 없이 무채색으로 처리하는 과목 삭제 확인 다이얼로그.
Future<bool> showDeleteConfirmDialog(
  BuildContext context, {
  required StudySubject subject,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (context) {
      final palette = AppPalette.of(context);
      return AlertDialog(
        contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
        title: Text('과목을 삭제할까요?', style: AppTextStyles.title(context)),
        content: Text(
          "'${subject.name}' 과목과 체크된 회독 기록이 기기에서 삭제됩니다.",
          style: AppTextStyles.body(context),
        ),
        actions: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: AppSpacing.elementGap),
              Expanded(
                child: FilledButton(
                  key: const Key('confirm_delete_button'),
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.of(context).pop(true);
                  },
                  style: FilledButton.styleFrom(
                    backgroundColor: palette.textPrimary,
                    foregroundColor: palette.surface,
                  ),
                  child: const Text('삭제'),
                ),
              ),
            ],
          ),
        ],
      );
    },
  );
  return result ?? false;
}
