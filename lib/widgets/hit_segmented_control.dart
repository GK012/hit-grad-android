import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class HitSegment<T> {
  const HitSegment({required this.value, required this.label});

  final T value;
  final String label;
}

/// 统一封装 PrismUI 的 iOS 27 GLSL 液态玻璃折射分段控制器（带弹簧透镜滑移、按压抬升与拖拽擦选）。
/// 上下预留安全垂直空间以完整展示抬升折射透镜，避免被父级裁剪。
class HitSegmentedControl<T> extends StatelessWidget {
  const HitSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<HitSegment<T>> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SegmentedControl<T>(
        segments: [for (final s in segments) (s.value, s.label)],
        value: value,
        onChanged: (next) {
          if (next != value) {
            HapticFeedback.selectionClick();
            onChanged(next);
          }
        },
      ),
    );
  }
}
