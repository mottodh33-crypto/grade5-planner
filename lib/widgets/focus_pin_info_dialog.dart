import 'package:material_ui/material_ui.dart';

import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';

/// 웹·iOS·비지원 기기에서 '앱 잠금' 안내와 집중 강제 수단을 설명하는 공용 다이얼로그.
Future<void> showFocusAppPinInfoDialog(
  BuildContext context, {
  required bool strictMode,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        key: const Key('focus_app_pin_info_dialog'),
        contentPadding: const EdgeInsets.all(AppSpacing.cardPadding),
        title: Text(
          '앱 화면 고정(잠금) 안내',
          style: AppTextStyles.title(dialogContext),
        ),
        content: Text(
          'Android 앱에서는 특수 권한 없이도 [앱 잠금]으로 화면을 고정해 유튜브·SNS 등 다른 앱으로의 이탈을 차단할 수 있어요.\n\n'
          '현재 환경(웹·iOS)에서는 OS 정책상 타 앱 강제 차단이 지원되지 않으며, 대신 ${strictMode ? "엄격 집중 모드(앱 이탈 시 즉시 자동 정지 + 이탈 횟수 기록)" : "방해금지·절전 시계"}가 집중을 지켜줍니다.\n\n'
          'iPhone 사용자는 제어 센터의 [사용 시간 제한]이나 [손쉬운 사용 > 사용법 유도]를 함께 쓰시면 완전히 잠글 수 있어요.',
          style: AppTextStyles.body(dialogContext),
        ),
        actions: <Widget>[
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('확인'),
            ),
          ),
        ],
      );
    },
  );
}
