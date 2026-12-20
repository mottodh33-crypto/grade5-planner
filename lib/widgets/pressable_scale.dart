import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// 터치 즉시 0.95배로 살짝 눌렸다가 부드럽게 복귀하는 Press Feedback 래퍼.
/// GestureDetector 대신 Listener를 사용해 내부 InkWell/FilledButton의 탭과 리플을 방해하지 않는다.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.95,
    this.duration = const Duration(milliseconds: 170),
    this.enabled = true,
    this.haptic = false,
  });

  final Widget child;
  final double pressedScale;
  final Duration duration;
  final bool enabled;
  final bool haptic;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool next) {
    if (!widget.enabled || _pressed == next) return;
    if (next && widget.haptic) {
      HapticFeedback.lightImpact();
    }
    setState(() => _pressed = next);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: _pressed ? const Duration(milliseconds: 80) : widget.duration,
        curve: _pressed ? Curves.easeOut : Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}
