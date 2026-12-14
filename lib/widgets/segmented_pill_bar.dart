import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

/// 테두리 겹침 없이 깔끔한 토스/열품타 스타일 세그먼트 바.
class SegmentedPillBar<T> extends StatelessWidget {
  const SegmentedPillBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.height = 40,
    this.tonalSelection = false,
  });

  final List<({Key? key, String label, T value})> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final double height;
  final bool tonalSelection;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: List<Widget>.generate(items.length, (index) {
          final item = items[index];
          final selected = item.value == selectedValue;
          final Color pillColor;
          final Color textColor;
          if (!selected) {
            pillColor = Colors.transparent;
            textColor = palette.textSecondary;
          } else if (tonalSelection) {
            pillColor = palette.surface;
            textColor = palette.textPrimary;
          } else {
            pillColor = palette.primary;
            textColor = palette.onPrimary;
          }

          return Expanded(
            child: Material(
              color: pillColor,
              borderRadius: BorderRadius.circular(11),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                key: item.key,
                onTap: () {
                  if (!selected) {
                    HapticFeedback.lightImpact();
                  }
                  onChanged(item.value);
                },
                borderRadius: BorderRadius.circular(11),
                child: SizedBox(
                  height: height - 6,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                          item.label,
                          maxLines: 1,
                          style: AppTextStyles.caption(context).copyWith(
                            fontSize: 12,
                            fontWeight:
                                selected ? FontWeight.w700 : FontWeight.w500,
                            color: textColor,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
