import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'privacy_policy_page.dart';
import 'web_browser_page.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  static String get _appVersion => '1.5.0 (${Platform.isIOS ? 'iOS' : 'Android'})';
  static const _bundleName = 'com.gongz.hitgrad';
  static const _repoUrl = 'https://github.com/GK012/hit-grad-android';
  static const _contactEmail = '272921321+GK012@users.noreply.github.com';

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '关于工大研助手',
        leading: hitBackButton(context),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          HitCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              children: [
                Container(
                  width: 76,
                  height: 76,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: hitPrimaryFill(context),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const GlyphIcon(AppGlyphs.sparkle, size: 38, color: Color(0xFFFFFFFF)),
                ),
                const SizedBox(height: 10),
                Text(
                  '工大研助手',
                  style: AppTextStyle.title2
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  '版本 $_appVersion · $_bundleName',
                  style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
                const SizedBox(height: 8),
                Text(
                  '专为哈尔滨工业大学（本部）研究生定制的课表与校园助手',
                  textAlign: TextAlign.center,
                  style: AppTextStyle.footnote.of(context).copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HitCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '非官方应用声明',
                  style: AppTextStyle.subheadline
                      .of(context, emphasized: true)
                      .copyWith(color: hitAmber),
                ),
                const SizedBox(height: 6),
                Text(
                  '本应用为个人开发维护的第三方校园效率工具，并非哈尔滨工业大学官方发布，与哈尔滨工业大学及其研究生院、教务处无任何官方隶属关系。所有数据仅保存在您的设备本地，不经过任何第三方服务器。',
                  style: AppTextStyle.footnote
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.6),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HitCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                _InfoRow(
                  label: '隐私政策',
                  value: '查看个人信息保护说明与撤回同意',
                  onTap: () => pushHitPage<void>(context, const PrivacyPolicyPage(initialTab: 0)),
                ),
                const HitDivider(indent: 14),
                _InfoRow(
                  label: '用户协议',
                  value: '查看应用使用条款与免责说明',
                  onTap: () => pushHitPage<void>(context, const PrivacyPolicyPage(initialTab: 1)),
                ),
                const HitDivider(indent: 14),
                _InfoRow(
                  label: '开发者',
                  value: '个人开发者（GK012）',
                  onTap: null,
                ),
                const HitDivider(indent: 14),
                _InfoRow(
                  label: '联系邮箱',
                  value: _contactEmail,
                  onTap: () {
                    Clipboard.setData(const ClipboardData(text: _contactEmail));
                    showHitToast(context, '已复制联系邮箱到剪贴板', level: BannerLevel.success);
                  },
                ),
                const HitDivider(indent: 14),
                _InfoRow(
                  label: '项目主页',
                  value: _repoUrl,
                  onTap: () => openInAppBrowser(context, 'GitHub 项目主页', _repoUrl),
                ),
                const HitDivider(indent: 14),
                _InfoRow(
                  label: 'ICP 备案号',
                  value: '已提交工信部 App 备案审核（hitgrad.online）',
                  onTap: () => openInAppBrowser(context, '工信部政务服务平台', 'https://beian.miit.gov.cn/'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          HitCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '开源组件',
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 4),
                Text(
                  '界面与交互使用 chen08209 的 prism_ui 库（GPL-3.0，源自 FlClash UI 体系）；'
                  '同时使用 Flutter、http、html、webview_flutter、url_launcher、path_provider 等开源组件，遵循各自许可。',
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.55),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTextStyle.footnote
                      .of(context, emphasized: true)
                      .copyWith(color: colorScheme.onSurface),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
                ),
              ],
            ),
          ),
          if (onTap != null)
            GlyphIcon(AppGlyphs.chevronForward, size: 15, color: colorScheme.onSurfaceVariant),
        ],
      ),
    );
    if (onTap == null) return row;
    return PressSurface(
      fill: const Color(0x00000000),
      shape: AppShape.all(16),
      onPressed: onTap,
      child: row,
    );
  }
}
