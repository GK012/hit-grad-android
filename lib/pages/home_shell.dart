import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import '../data/research_models.dart';
import '../icons/app_glyphs.dart';
import '../services/storage.dart';
import '../services/weather_service.dart';
import '../widgets/common.dart';
import 'campus_page.dart';
import 'privacy_policy_page.dart';
import 'profile_page.dart';
import 'today_page.dart';
import 'timetable_page.dart';
import 'workbench_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _select(int index) {
    if (index == _index) return;
    HapticFeedback.selectionClick();
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final store = AppStore.instance;
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) {
        final pages = <Widget>[
          TodayPage(onOpenTab: _select),
          const TimetablePage(),
          const CampusPage(),
          WorkbenchPage(onOpenTab: _select),
          const ProfilePage(),
        ];

        return Surface(
          color: SurfaceLevel.page.colorOf(colorScheme),
          child: Stack(
            children: [
              Positioned.fill(
                child: IndexedStack(index: _index, children: pages),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: NavigationDock(
                  selectedIndex: _index,
                  onSelected: _select,
                  destinations: const [
                    NavigationDockDestination(glyph: AppGlyphs.dashboard, label: '今日'),
                    NavigationDockDestination(glyph: AppGlyphs.clock, label: '课表'),
                    NavigationDockDestination(glyph: AppGlyphs.proxies, label: '校内'),
                    NavigationDockDestination(glyph: AppGlyphs.target, label: '工作台'),
                    NavigationDockDestination(glyph: AppGlyphs.profiles, label: '我的'),
                  ],
                ),
              ),
              if (!store.privacyAccepted)
                Positioned.fill(child: _PrivacyConsentOverlay(onAccepted: () => setState(() {}))),
            ],
          ),
        );
      },
    );
  }
}

class _PrivacyConsentOverlay extends StatelessWidget {
  const _PrivacyConsentOverlay({required this.onAccepted});

  final VoidCallback onAccepted;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final summary = '欢迎使用「工大研助手」。本应用为非官方校园效率工具，与哈尔滨工业大学官方无隶属关系。\n\n'
        '我们高度重视您的个人信息与隐私安全：\n'
        '1. 本应用不设立任何第三方开发者服务器，不接入广告、统计或推送 SDK。\n'
        '2. 您的课表、成绩缓存、科研待办、考试安排及教务会话仅存储在您的设备本地。\n'
        '3. 网络权限仅在您主动登录教务、同步课表/成绩或浏览校内通知时直连学校官网。\n'
        '4. 系统日历读写权限仅在您主动点击“同步到手机系统日历”时向您申请。';
    return ColoredBox(
      color: const Color(0x99000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Surface(
            color: SurfaceLevel.floatingOf(colorScheme).colorOf(colorScheme),
            shape: AppShape.all(22),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 520),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '隐私保护与用户协议提示',
                      style: AppTextStyle.title3
                          .of(context, emphasized: true)
                          .copyWith(color: colorScheme.onSurface),
                    ),
                    const SizedBox(height: 12),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Text(
                          summary,
                          style: AppTextStyle.footnote
                              .of(context)
                              .copyWith(color: colorScheme.onSurfaceVariant, height: 1.6),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        _link(context, '阅读《隐私政策》', 0),
                        const SizedBox(width: 16),
                        _link(context, '阅读《用户协议》', 1),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          await AppStore.instance.setPrivacyAccepted(true);
                          final cityKey = ResearchHubHelper.effectiveWeatherCityKey(AppStore.instance.profile);
                          HitWeatherService.fetchCityWeather(
                            cityKey,
                            demoMode: AppStore.instance.session?.demoMode == true,
                          );
                          onAccepted();
                        },
                        child: const Text('同意并继续'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () {
                          if (Platform.isIOS) {
                            showHitToast(
                              context,
                              '不同意隐私政策将无法继续使用，请上滑关闭应用',
                              level: BannerLevel.warning,
                            );
                          } else {
                            SystemNavigator.pop();
                          }
                        },
                        child: Text(Platform.isIOS ? '暂不同意' : '不同意并退出'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _link(BuildContext context, String text, int tab) {
    final colorScheme = context.colorScheme;
    return GestureDetector(
      onTap: () => pushHitPage<void>(context, PrivacyPolicyPage(initialTab: tab)),
      child: Text(
        text,
        style: AppTextStyle.footnote
            .of(context, emphasized: true)
            .copyWith(color: colorScheme.primary),
      ),
    );
  }
}
