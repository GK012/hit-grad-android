import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/sample_data.dart';
import '../icons/app_glyphs.dart';
import '../theme.dart';
import '../widgets/common.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final settings = SettingsScope.of(context);
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;

    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '我的',
        actions: [
          IconButton(
            tooltip: '通知横幅',
            onPressed: () {
              BannerHost.maybeOf(context)?.show(
                '工大研助手 · FlClash 交互原型已就绪',
                level: BannerLevel.success,
              );
            },
            icon: const GlyphIcon(AppGlyphs.sparkle),
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 132),
        children: [
          // 个人资料卡
          HitCard(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: ShapeDecoration(
                    color: colorScheme.primary,
                    shape: AppShape.all(24),
                  ),
                  child: SizedBox.square(
                    dimension: 56,
                    child: Center(
                      child: Text(
                        '研',
                        style: AppTextStyle.title2
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onPrimary),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '哈工大研究生',
                        style: AppTextStyle.title2
                            .of(context, emphasized: true)
                            .copyWith(color: colorScheme.onSurface),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '力学专业 · 硕士研究生',
                        style: AppTextStyle.footnote
                            .of(context)
                            .copyWith(color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const HitTag(label: '本地示例', color: hitTeal),
              ],
            ),
          ),

          const SectionHeader(
            title: '外观',
            subtitle: '纯色白天 / 夜间模式 + 液态玻璃与 FlClash 交互',
          ),
          HitCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.sun,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '主题模式',
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: SegmentedControl<ThemeMode>(
                    segments: const [
                      (ThemeMode.system, '跟随系统'),
                      (ThemeMode.light, '白天'),
                      (ThemeMode.dark, '夜间'),
                    ],
                    value: settings.themeMode,
                    onChanged: settings.setThemeMode,
                  ),
                ),
                const SizedBox(height: 16),
                HitDivider(
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.palette,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '色彩风格',
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Center(
                  child: SegmentedControl<ColorStyle>(
                    segments: const [
                      (ColorStyle.vivid, '鲜明'),
                      (ColorStyle.tinted, '淡彩'),
                      (ColorStyle.soft, '柔和'),
                      (ColorStyle.monochrome, '极简'),
                    ],
                    value: settings.colorStyle,
                    onChanged: settings.setColorStyle,
                  ),
                ),
                const SizedBox(height: 16),
                HitDivider(
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    GlyphIcon(
                      AppGlyphs.liquidGlass,
                      size: 19,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '液态玻璃',
                            style: AppTextStyle.subheadline
                                .of(context, emphasized: true)
                                .copyWith(color: colorScheme.onSurface),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'prism_ui 实时折射 shader、雾化与光晕',
                            style: AppTextStyle.footnote
                                .of(context)
                                .copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: settings.liquidGlass,
                      onChanged: settings.setLiquidGlass,
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SectionHeader(title: '交互实验室'),
          HitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SettingRow(
                  icon: AppGlyphs.sparkle,
                  title: '发送顶部液态玻璃横幅',
                  subtitle: 'prism_ui BannerHost · 弹簧滑入',
                  onTap: () {
                    BannerHost.maybeOf(context)?.show(
                      '液态玻璃横幅：操作成功',
                      level: BannerLevel.success,
                    );
                  },
                ),
                _SettingDivider(),
                _SettingRow(
                  icon: AppGlyphs.info,
                  title: '打开液态玻璃弹窗',
                  subtitle: 'showFloatingDialog · 弹性按压与光效',
                  onTap: () {
                    showFloatingDialog<void>(
                      context: context,
                      child: AlertDialog(
                        title: '液态玻璃弹窗',
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(context).maybePop(),
                            child: const Text('好的'),
                          ),
                        ],
                        child: const Text(
                          '这是 prism_ui 的原生玻璃弹窗：带背景模糊、边缘折射、弹性拖拽和触摸高光。',
                        ),
                      ),
                    );
                  },
                ),
                _SettingDivider(),
                _SettingRow(
                  icon: AppGlyphs.liquidGlass,
                  title: '打开底部停靠弹层',
                  subtitle: 'showSheet · 多档位停靠与甩动关闭',
                  onTap: () {
                    showSheet<void>(
                      context: context,
                      builder: (sheetContext) {
                        final cs = sheetContext.colorScheme;
                        return SafeArea(
                          top: false,
                          bottom: false,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 36,
                                  height: 5,
                                  decoration: ShapeDecoration(
                                    color: cs.onSurface.withValues(alpha: 0.18),
                                    shape: AppShape.all(999),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Text(
                                  '底部停靠弹层',
                                  style: AppTextStyle.title2
                                      .of(sheetContext, emphasized: true)
                                      .copyWith(color: cs.onSurface),
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '往下拖或点击空白处关闭，试试 iOS 27 风格的弹簧回弹。',
                                  textAlign: TextAlign.center,
                                  style: AppTextStyle.subheadline
                                      .of(sheetContext)
                                      .copyWith(color: cs.onSurfaceVariant),
                                ),
                                const SizedBox(height: 20),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(sheetContext).maybePop(),
                                  child: const Text('关闭'),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ],
            ),
          ),

          const SectionHeader(title: '关于'),
          HitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _SettingRow(
                  icon: AppGlyphs.info,
                  title: '关于工大研助手',
                  subtitle: 'Android 交互原型 v1.0.0',
                  onTap: () => showFloatingDialog<void>(
                    context: context,
                    child: AlertDialog(
                      title: '工大研助手 · Android 原型',
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text('知道了'),
                        ),
                      ],
                      child: const Text(
                        '基于 Flutter 与 FlClash 的 prism_ui 构建的交互原型，完整移植其液态玻璃与丝滑交互；页面数据为本地示例数据。',
                      ),
                    ),
                  ),
                ),
                _SettingDivider(),
                _SettingRow(
                  icon: AppGlyphs.star,
                  title: '开源组件',
                  subtitle: 'prism_ui · FlClash（GPL-3.0）',
                  onTap: () => showFloatingDialog<void>(
                    context: context,
                    child: AlertDialog(
                      title: '开源组件',
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.of(context).maybePop(),
                          child: const Text('关闭'),
                        ),
                      ],
                      child: const Text(
                        '界面与交互直接使用 chen08209 的 prism_ui 库（GPL-3.0），其源自 FlClash 的 UI 体系；字体与图标遵循各自许可。',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Text(
              '工大研助手 Android 原型 · Local Demo Data',
              style: AppTextStyle.caption1
                  .of(context)
                  .copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}

class _SettingDivider extends StatelessWidget {
  const _SettingDivider();

  @override
  Widget build(BuildContext context) {
    return const HitDivider(indent: 50);
  }
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Glyph icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(18),
      onPressed: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          DecoratedBox(
            decoration: ShapeDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              shape: AppShape.all(11),
            ),
            child: SizedBox.square(
              dimension: 32,
              child: Center(
                child: GlyphIcon(icon, size: 18, color: colorScheme.primary),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          GlyphIcon(
            AppGlyphs.chevronForward,
            size: 16,
            color: colorScheme.onSurfaceVariant,
          ),
        ],
      ),
    );
  }
}
