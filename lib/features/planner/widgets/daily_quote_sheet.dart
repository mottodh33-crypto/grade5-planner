import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../theme/app_colors.dart';
import '../../../theme/app_text_styles.dart';
import '../../../theme/app_tokens.dart';

/// 일간 플래너 상단의 '오늘의 다짐' 한 줄 문구를 편집하는 바텀시트.
Future<String?> showDailyQuoteSheet(
  BuildContext context, {
  required String initialQuote,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => _DailyQuoteSheet(initialQuote: initialQuote),
  );
}

class _DailyQuoteSheet extends StatefulWidget {
  const _DailyQuoteSheet({required this.initialQuote});

  final String initialQuote;

  @override
  State<_DailyQuoteSheet> createState() => _DailyQuoteSheetState();
}

class _DailyQuoteSheetState extends State<_DailyQuoteSheet> {
  static const List<String> _presets = <String>[
    '공부할 때의 고통은 잠깐이지만 못 배운 고통은 평생이다',
    '미루지 말고 지금 30분 블록부터 채우자',
    '채점과 오답 정리까지 끝내야 진짜 1회독이다',
  ];

  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialQuote);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applyPreset(String preset) {
    HapticFeedback.lightImpact();
    setState(() {
      _controller.text = preset;
    });
  }

  void _submit() {
    HapticFeedback.lightImpact();
    Navigator.of(context).pop(_controller.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.85;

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
                Text('오늘의 다짐', style: AppTextStyles.title(context)),
                const SizedBox(height: 6),
                Text(
                  '오늘 플래너 맨 위에 적어둘 짧은 목표나 다짐을 입력하세요.',
                  style: AppTextStyles.caption(context),
                ),
                const SizedBox(height: AppSpacing.sectionGap),
                TextField(
                  key: const Key('daily_quote_field'),
                  controller: _controller,
                  autofocus: true,
                  style: AppTextStyles.body(context),
                  scrollPadding: const EdgeInsets.only(bottom: 120),
                  minLines: 2,
                  maxLines: 3,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    hintText: '예: 오늘 배울 분량은 오늘 안으로 1회독 완료하기',
                  ),
                ),
                const SizedBox(height: AppSpacing.elementGap),
                Text('추천 문구', style: AppTextStyles.caption(context)),
                const SizedBox(height: AppSpacing.elementGap),
                for (final preset in _presets) ...<Widget>[
                  Material(
                    color: palette.background,
                    borderRadius: BorderRadius.circular(AppRadius.control),
                    child: InkWell(
                      onTap: () => _applyPreset(preset),
                      borderRadius: BorderRadius.circular(AppRadius.control),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(AppRadius.control),
                          border: Border.all(color: palette.border, width: 1),
                        ),
                        child: Text(
                          preset,
                          style: AppTextStyles.caption(context),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.elementGap),
                ],
                const SizedBox(height: AppSpacing.elementGap),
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
                        key: const Key('save_daily_quote_button'),
                        onPressed: _submit,
                        child: const Text('저장'),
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
