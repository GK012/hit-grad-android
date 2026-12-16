import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../theme.dart';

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
  return PreferredSize(
    preferredSize: const Size.fromHeight(pageToolbarHeight),
    child: glass ? TonalButtonTheme(glass: true, child: bar) : bar,
  );
}

Widget hitBackButton(BuildContext context) {
  return IconButton(
    tooltip: '返回',
    onPressed: () => Navigator.of(context).maybePop(),
    icon: const GlyphIcon(AppGlyphs.chevronBack),
  );
}

/// 列表分节标题，右侧可带操作按钮。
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
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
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

/// 细小的状态标签。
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

/// 浅色玻璃胶囊（放在卡片/页面上，跟随触摸的高光）。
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

/// 卡片容器（压感高光 + 像素级超椭圆圆角）。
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

/// 顶部大号日期/问候语。
String weekdayName(int weekday) {
  const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  return names[(weekday - 1).clamp(0, 6)];
}

/// 带缩进的分隔线（prism_ui 的 Divider 不带 indent/color）。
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
