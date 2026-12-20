import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import 'pressable_scale.dart';

/// 슬라이딩 스프링 인디케이터 + Press Feedback을 갖춘 토스/열품타 스타일 세그먼트 바.
class SegmentedPillBar<T> extends StatelessWidget {
  const SegmentedPillBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.height = 44,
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
    final count = items.length;
    if (count == 0) return const SizedBox.shrink();

    var selectedIndex = 0;
    for (var i = 0; i < count; i++) {
      if (items[i].value == selectedValue) {
        selectedIndex = i;
        break;
      }
    }

    final pillColor = tonalSelection ? palette.surface : palette.primary;

    return Container(
      height: height,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / count;
          return Stack(
            children: <Widget>[
              AnimatedPositioned(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutBack,
                left: selectedIndex * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: pillColor,
                    borderRadius: BorderRadius.circular(11),
                  ),
                ),
              ),
              Row(
                children: List<Widget>.generate(count, (index) {
                  final item = items[index];
                  final selected = index == selectedIndex;
                  final textColor = !selected
                      ? palette.textSecondary
                      : (tonalSelection
                          ? palette.textPrimary
                          : palette.onPrimary);

                  return Expanded(
                    child: PressableScale(
                      pressedScale: 0.95,
                      child: Material(
                        type: MaterialType.transparency,
                        child: InkWell(
                          key: item.key,
                          onTap: () {
                            if (!selected) {
                              HapticFeedback.lightImpact();
                            }
                            onChanged(item.value);
                          },
                          borderRadius: BorderRadius.circular(11),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 200),
                                  style:
                                      AppTextStyles.caption(context).copyWith(
                                    fontSize: 12,
                                    fontWeight: selected
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: textColor,
                                  ),
                                  child: Text(
                                    item.label,
                                    maxLines: 1,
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
            ],
          );
        },
      ),
    );
  }
}
