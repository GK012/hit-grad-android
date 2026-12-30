import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/icons.dart';
import 'package:prism_ui/prism_ui.dart';

import '../icons/app_glyphs.dart';
import '../services/campus_map.dart';
import '../services/storage.dart';
import '../widgets/common.dart';

const _consentSummary = '欢迎使用「工大研助手」。本应用为非官方校园效率工具，与哈尔滨工业大学官方无隶属关系。\n\n'
    '我们高度重视您的个人信息与隐私安全：\n'
    '1. 本应用不设立任何第三方开发者服务器，不接入广告、统计或推送 SDK。\n'
    '2. 您的课表、成绩缓存、科研待办、考试安排及教务会话仅存储在您的设备本地。\n'
    '3. 网络权限仅在您主动登录教务、同步课表/成绩或浏览校内通知时直连学校官网。\n'
    '4. 系统日历读写权限仅在您主动点击“同步到手机系统日历”时向您申请。';

const _privacySections = <(String, String)>[
  (
    '一、引言与非官方声明',
    '「工大研助手」（以下简称“本应用”）是由个人开发者维护的校园课表与学习效率工具，专门面向哈尔滨工业大学（本部）研究生。本应用并非哈尔滨工业大学官方发布的应用，与学校及教务部门不存在隶属或授权关系。'
  ),
  (
    '二、我们如何收集与使用信息',
    '本应用遵循“最小必要、本地优先”原则，不向任何开发者自建服务器上传您的个人数据：\n'
        '• 教务认证会话：当您主动在应用内网页完成哈尔滨工业大学统一身份认证时，本应用仅在设备本地保存学校系统签发的 Cookie 与基本学号/姓名展示信息，用于后续直接向学校教务系统查询您本人的课表与已公布成绩。本应用不会读取、记录或上传您的统一认证密码。\n'
        '• 本地学习数据：您导入或手动创建的课表、科研待办、考试安排及离线成绩缓存均保存在设备本地存储中，仅归您本人掌控。\n'
        '• 演示体验模式：若您选择“本地演示数据体验”，全部数据均由本地合成，不产生任何网络请求，也不收集任何个人信息。'
  ),
  (
    '三、系统权限调用说明',
    '• 网络访问：仅在您主动触发教务登录、课表导入、成绩刷新或校内通知浏览时，用于直接访问学校官方站点。\n'
        '• 系统日历读写：非默认开启，仅在您主动点击“同步当前课表到手机系统日历”并授权后调用，用于写入课程日程并避免重复创建。拒绝该权限不影响课表查看等核心功能。'
  ),
  (
    '四、第三方 SDK 与数据共享',
    '本应用不集成任何第三方统计、广告、推送或商业分析 SDK，不会向任何第三方出售、共享或披露您的个人信息。'
  ),
  (
    '五、您的权利（查询、删除与撤回同意）',
    '您随时可以在应用内：\n'
        '• 在「我的」页面退出当前教务登录并清除本地会话；\n'
        '• 在「我的 → 隐私政策与用户协议」点击「清除全部本地数据并撤回同意」，一键删除本应用在设备本地保存的全部课表、待办、考试、成绩缓存与会话记录；\n'
        '• 卸载本应用将由 Android 系统彻底清除全部本地沙箱数据。'
  ),
  (
    '六、联系开发者',
    '如您对本隐私政策或数据安全有任何疑问、建议或投诉，请通过开发者邮箱联系：272921321+GK012@users.noreply.github.com，或访问项目主页：https://github.com/GK012/hit-grad 。我们将在收到反馈后 15 个工作日内回复处理。'
  ),
];

const _agreementSections = <(String, String)>[
  (
    '一、服务内容与使用范围',
    '本应用为用户提供研究生课表展示、教务课表/成绩辅助同步、科研待办与考试管理、系统日历导出及校园常用网站快捷浏览功能。'
  ),
  (
    '二、数据准确性声明',
    '课表、成绩及校内通知均来源于哈尔滨工业大学相关公开或授权网页。如因学校系统调整、网络波动或临时调停课导致展示差异，请务必以学校官方教务系统与学院正式通知为准。'
  ),
  (
    '三、合规使用义务',
    '请您妥善保管个人校园账号与设备安全，仅使用本应用查询和管理您本人合法授权的个人学业数据，不得利用本应用进行高频抓取或其他干扰学校信息系统正常运行的行为。'
  ),
];

class PrivacyPolicyPage extends StatefulWidget {
  const PrivacyPolicyPage({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<PrivacyPolicyPage> createState() => _PrivacyPolicyPageState();
}

class _PrivacyPolicyPageState extends State<PrivacyPolicyPage> {
  late int _activeTab = widget.initialTab;

  Future<void> _clearAll() async {
    final ok = await showHitConfirm(
      context,
      title: '清除全部本地数据',
      message: '将删除本应用在设备本地保存的全部课表、待办、考试、成绩缓存、会话与设置，并撤回隐私同意。此操作不可恢复，确定继续吗？',
      confirmText: '确认清除',
      destructive: true,
    );
    if (!ok) return;
    await AppStore.instance.clearAllLocalData();
    await NativeBridge.clearAllCookies();
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final topInset = MediaQuery.paddingOf(context).top + pageToolbarHeight;
    final sections = _activeTab == 0 ? _privacySections : _agreementSections;
    return PrismScaffold(
      bar: hitAppBar(
        context,
        title: '隐私政策与用户协议',
        leading: hitBackButton(context),
      ),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, topInset + 4, 16, 60),
        children: [
          Row(
            children: [
              Expanded(
                child: _SegTab(
                  label: '隐私政策',
                  active: _activeTab == 0,
                  onTap: () => setState(() => _activeTab = 0),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _SegTab(
                  label: '用户协议',
                  active: _activeTab == 1,
                  onTap: () => setState(() => _activeTab = 1),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            '更新日期：2026-12-16 · 生效日期：2026-12-16',
            style: AppTextStyle.caption1.of(context).copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          if (_activeTab == 0) ...[
            HitCard(
              padding: const EdgeInsets.all(16),
              child: Text(
                _consentSummary,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colorScheme.onSurface, height: 1.65),
              ),
            ),
            const SizedBox(height: 12),
          ],
          for (final sec in sections) ...[
            HitCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sec.$1,
                    style: AppTextStyle.subheadline
                        .of(context, emphasized: true)
                        .copyWith(color: colorScheme.onSurface),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    sec.$2,
                    style: AppTextStyle.footnote
                        .of(context)
                        .copyWith(color: colorScheme.onSurfaceVariant, height: 1.65),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
          ],
          const SizedBox(height: 8),
          HitCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GlyphIcon(AppGlyphs.warning, size: 18, color: colorScheme.error),
                    const SizedBox(width: 8),
                    Text(
                      '隐私权利管理',
                      style: AppTextStyle.subheadline
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.error),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  '如您不再同意本隐私政策，可随时撤回同意并一键清空设备本地全部数据。',
                  style: AppTextStyle.caption1
                      .of(context)
                      .copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: _clearAll,
                    child: const Text('清除全部本地数据并撤回同意'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SegTab extends StatelessWidget {
  const _SegTab({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 36,
        alignment: Alignment.center,
        decoration: ShapeDecoration(
          color: active ? colorScheme.primary : SurfaceLevel.card.colorOf(colorScheme),
          shape: AppShape.all(14),
        ),
        child: Text(
          label,
          style: AppTextStyle.footnote
              .of(context, emphasized: active)
              .copyWith(color: active ? colorScheme.onPrimary : colorScheme.onSurfaceVariant),
        ),
      ),
    );
  }
}
