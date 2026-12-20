import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_tokens.dart';
import 'pressable_scale.dart';

/// 하단 내비게이션 탭 항목 데이터.
class AnimatedNavBarItem {
  const AnimatedNavBarItem({
    this.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
  });

  final Key? key;
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// 5종 마이크로 인터랙션이 적용된 하단 독 내비게이션 바:
/// 01 Sliding Indicator · 02 Glow Accent (RadialGradient) · 03 Icon Morph
/// 04 Label Reveal · 05 Press Feedback (0.95x).
class AnimatedBottomNavBar extends StatelessWidget {
  const AnimatedBottomNavBar({
    super.key,
    required this.currentIndex,
    required this.items,
    required this.onTap,
  });

  final int currentIndex;
  final List<AnimatedNavBarItem> items;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final palette = AppPalette.of(context);
    final safeIndex = currentIndex.clamp(0, items.length - 1);

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          top: BorderSide(color: palette.border, width: 1),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1.0,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.screenHorizontal,
                vertical: AppSpacing.innerGap,
              ),
              child: Container(
                height: 52,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: palette.surfaceElevated,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  border: Border.all(color: palette.border, width: 1),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final count = items.length;
                    if (count == 0) return const SizedBox.shrink();
                    final inactiveWidth = constraints.maxWidth * 0.21;
                    final activeWidth =
                        constraints.maxWidth - inactiveWidth * (count - 1);
                    final indicatorLeft = safeIndex * inactiveWidth;

                    return Stack(
                      clipBehavior: Clip.none,
                      children: <Widget>[
                        // 02 Glow Accent (그림자 없이 RadialGradient로 은은한 빛 번짐)
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutCubic,
                          left: indicatorLeft - 10,
                          top: -6,
                          bottom: -6,
                          width: activeWidth + 20,
                          child: IgnorePointer(
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: RadialGradient(
                                  radius: 0.85,
                                  colors: <Color>[
                                    palette.primary.withValues(alpha: 0.24),
                                    palette.primary.withValues(alpha: 0.0),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                        // 01 Sliding Indicator (스프링처럼 부드럽게 이동)
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 320),
                          curve: Curves.easeOutBack,
                          left: indicatorLeft,
                          top: 0,
                          bottom: 0,
                          width: activeWidth,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.primary,
                              borderRadius:
                                  BorderRadius.circular(AppRadius.pill),
                            ),
                          ),
                        ),
                        // 03 Icon Morph + 04 Label Reveal + 05 Press Feedback
                        Row(
                          children: List<Widget>.generate(count, (index) {
                            final item = items[index];
                            final selected = index == safeIndex;
                            return AnimatedContainer(
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOutCubic,
                              width: selected ? activeWidth : inactiveWidth,
                              height: double.infinity,
                              child: PressableScale(
                                pressedScale: 0.95,
                                child: Tooltip(
                                  message: item.label,
                                  child: Semantics(
                                    label: item.label,
                                    button: true,
                                    selected: selected,
                                    child: Material(
                                      type: MaterialType.transparency,
                                      child: InkWell(
                                        key: item.key,
                                        borderRadius: BorderRadius.circular(
                                          AppRadius.pill,
                                        ),
                                        onTap: () {
                                          HapticFeedback.lightImpact();
                                          onTap(index);
                                        },
                                        child: Center(
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: <Widget>[
                                              AnimatedScale(
                                                scale: selected ? 1.12 : 1.0,
                                                duration: const Duration(
                                                  milliseconds: 200,
                                                ),
                                                curve: Curves.easeOutBack,
                                                child: AnimatedSwitcher(
                                                  duration: const Duration(
                                                    milliseconds: 200,
                                                  ),
                                                  child: Icon(
                                                    selected
                                                        ? item.activeIcon
                                                        : item.icon,
                                                    key: ValueKey<bool>(
                                                      selected,
                                                    ),
                                                    size: 20,
                                                    color: selected
                                                        ? palette.onPrimary
                                                        : palette.textSecondary,
                                                  ),
                                                ),
                                              ),
                                              AnimatedSize(
                                                duration: const Duration(
                                                  milliseconds: 280,
                                                ),
                                                curve: Curves.easeOutCubic,
                                                child: selected
                                                    ? Padding(
                                                        padding:
                                                            const EdgeInsets
                                                                .only(left: 6),
                                                        child: Text(
                                                          item.label,
                                                          maxLines: 1,
                                                          overflow:
                                                              TextOverflow.fade,
                                                          softWrap: false,
                                                          style: AppTextStyles
                                                                  .caption(
                                                                      context)
                                                              .copyWith(
                                                            fontSize: 12.5,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: palette
                                                                .onPrimary,
                                                          ),
                                                        ),
                                                      )
                                                    : const SizedBox.shrink(),
                                              ),
                                            ],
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}
