import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../theme.dart';

void showHitToast(BuildContext context, String message,
    {BannerLevel level = BannerLevel.info}) {
  BannerHost.maybeOf(context)?.show(message, level: level);
}

Future<T?> pushHitPage<T>(BuildContext context, Widget page) {
  return Navigator.of(context).push<T>(
    CardPageRoute<T>(builder: (_) => page),
  );
}

/// 安全的 Unicode 字符首字提取，避免 emoji / 代理对被截断导致崩溃。
String firstGrapheme(String text, {String fallback = '研'}) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return fallback;
  final it = trimmed.runes.iterator;
  if (!it.moveNext()) return fallback;
  return String.fromCharCode(it.current);
}

/// 在弹窗关闭动画结束后延迟释放 TextEditingController，避免 500ms 退场动画内崩溃。
void disposeControllersAfterSheet(List<TextEditingController> controllers) {
  Future<void>.delayed(const Duration(milliseconds: 650), () {
    for (final c in controllers) {
      try {
        c.dispose();
      } catch (_) {}
    }
  });
}

Future<bool> showHitConfirm(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = '确定',
  String cancelText = '取消',
  bool destructive = false,
}) async {
  final result = await showFloatingDialog<bool>(
    context: context,
    child: Builder(
      builder: (dialogContext) => AlertDialog(
        title: title,
        destructive: destructive,
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(cancelText),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(confirmText),
          ),
        ],
        child: Text(message),
      ),
    ),
  );
  return result ?? false;
}

/// 统一的应用栏：72dp 高度，玻璃图标按钮，跟随 prism_ui 排版。
PreferredSizeWidget hitAppBar(
  BuildContext context, {
  required String title,
  Widget? leading,
  List<Widget> actions = const [],
  Widget? titleWidget,
}) {
  final glass = SettingsScope.of(context).liquidGlass;
  final colorScheme = context.colorScheme;
  final bar = AppBar(
    leading: leading,
    title:
        titleWidget ??
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyle.pageTitle
              .of(context, emphasized: true)
              .copyWith(color: colorScheme.onSurface),
        ),
    titleTextStyle: AppTextStyle.pageTitle
        .of(context, emphasized: true)
        .copyWith(color: colorScheme.onSurface),
    actions: actions,
  );
  final wrapped = glass ? TonalButtonTheme(glass: true, child: bar) : bar;
  return PreferredSize(
    preferredSize: const Size.fromHeight(pageToolbarHeight),
    child: FloatingHeader(
      backgroundColor: SurfaceLevel.page.colorOf(colorScheme),
      fadeStart: 0.55,
      overhang: 10,
      child: wrapped,
    ),
  );
}

Widget hitBackButton(BuildContext context) {
  return IconButton(
    tooltip: '返回',
    onPressed: () => Navigator.of(context).maybePop(),
    icon: const GlyphIcon(AppGlyphs.chevronBack),
  );
}

/// 轻量原生旋转指示器（零外部依赖，适配亮/暗主题，供各页加载态统一使用）。
class HitSpinner extends StatefulWidget {
  const HitSpinner({super.key, this.size = 20, this.color, this.strokeWidth = 2.2});

  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  State<HitSpinner> createState() => _HitSpinnerState();
}

class _HitSpinnerState extends State<HitSpinner> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.color ?? context.colorScheme.primary;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => Transform.rotate(
          angle: _ctrl.value * 6.2831853,
          child: CustomPaint(
            painter: _SpinnerArcPainter(color: c, strokeWidth: widget.strokeWidth),
          ),
        ),
      ),
    );
  }
}

class _SpinnerArcPainter extends CustomPainter {
  const _SpinnerArcPainter({required this.color, required this.strokeWidth});

  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final inset = strokeWidth / 2;
    final arcRect = rect.deflate(inset);
    final bgPaint = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(arcRect, bgPaint);
    canvas.drawArc(arcRect, -1.5707963, 4.1, false, fgPaint);
  }

  @override
  bool shouldRepaint(_SpinnerArcPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.strokeWidth != strokeWidth;
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.title3
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class HitTag extends StatelessWidget {
  const HitTag({
    super.key,
    required this.label,
    this.color,
    this.icon,
  });

  final String label;
  final Color? color;
  final Glyph? icon;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final tone = color ?? colorScheme.primary;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: tone.withValues(alpha: 0.14),
        shape: AppShape.all(10),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              GlyphIcon(icon!, size: 14, color: tone),
              const SizedBox(width: 3),
            ],
            Text(
              label,
              style: AppTextStyle.caption1
                  .of(context, emphasized: true)
                  .copyWith(color: tone),
            ),
          ],
        ),
      ),
    );
  }
}

class GlassPill extends StatelessWidget {
  const GlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final glass = SettingsScope.of(context).liquidGlass;
    final colorScheme = context.colorScheme;
    final content = Padding(padding: padding, child: child);
    if (!glass) {
      return DecoratedBox(
        decoration: ShapeDecoration(
          color: colorScheme.surfaceContainerHighest,
          shape: AppShape.all(999),
        ),
        child: content,
      );
    }
    return LiquidGlass(
      style: LiquidGlassStyle.pill(colorScheme),
      borderRadius: AppRadius.full,
      child: content,
    );
  }
}

class HitCard extends StatelessWidget {
  const HitCard({
    super.key,
    required this.child,
    this.onPressed,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.fill,
    this.color,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final EdgeInsets padding;
  final double radius;
  final Color? fill;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final bg = color ?? fill ?? SurfaceLevel.card.colorOf(colorScheme);
    if (onPressed != null) {
      return Card(
        onPressed: onPressed,
        radius: radius,
        fill: bg,
        padding: padding,
        child: child,
      );
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: bg,
        shape: AppShape.all(radius),
      ),
      child: Padding(padding: padding, child: child),
    );
  }
}

class HitDivider extends StatelessWidget {
  const HitDivider({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(left: indent),
      child: Container(
        height: 0.7,
        color: context.colorScheme.outlineVariant.withValues(alpha: 0.5),
      ),
    );
  }
}

class HitSheetGrabber extends StatelessWidget {
  const HitSheetGrabber({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Center(
      child: Container(
        width: 36,
        height: 5,
        decoration: ShapeDecoration(
          color: colorScheme.onSurface.withValues(alpha: 0.18),
          shape: AppShape.all(999),
        ),
      ),
    );
  }
}

/// prism_ui 玻璃质感输入框。
class HitTextField extends StatelessWidget {
  const HitTextField({
    super.key,
    required this.controller,
    this.hintText,
    this.maxLines = 1,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.obscureText = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final String? hintText;
  final int maxLines;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final bool obscureText;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return TextField(
      controller: controller,
      maxLines: maxLines,
      obscureText: obscureText,
      autofocus: autofocus,
      keyboardType: keyboardType,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      style: AppTextStyle.subheadline.of(context).copyWith(color: colorScheme.onSurface),
      decoration: InputDecoration(
        hintText: hintText,
        hintMaxLines: maxLines > 1 ? maxLines : 1,
        filled: true,
        fillColor: SurfaceLevel.card.colorOf(colorScheme),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}

String weekdayName(int weekday) {
  const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return names[(weekday - 1).clamp(0, 6)];
}

String greetingHeadline(String studentName, DateTime now) {
  final h = now.hour;
  final name = studentName.isNotEmpty ? '$studentName，' : '';
  if (h < 11) return '${name}早安，开启高效科研';
  if (h < 14) return '${name}中午好，今天吃什么？';
  if (h < 18) return '${name}下午好，进度条推进中';
  return '${name}晚上好，注意休息保暖';
}

class HitEmptyState extends StatelessWidget {
  const HitEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.action,
  });

  final Glyph icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
      child: Column(
        children: [
          GlyphIcon(icon, size: 36, color: colorScheme.onSurfaceVariant.withValues(alpha: 0.6)),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: AppTextStyle.headline.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 6),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: 14),
            action!,
          ],
        ],
      ),
    );
  }
}
