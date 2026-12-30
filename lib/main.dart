import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:prism_ui/prism_ui.dart';

import 'l10n.dart';
import 'pages/home_shell.dart';
import 'services/storage.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0x00000000),
      systemNavigationBarColor: Color(0x00000000),
      systemNavigationBarDividerColor: Color(0x00000000),
      systemNavigationBarContrastEnforced: false,
    ),
  );
  await AppStore.instance.init();
  runApp(const HitGradApp());
}

class HitGradApp extends StatefulWidget {
  const HitGradApp({super.key});

  @override
  State<HitGradApp> createState() => _HitGradAppState();
}

class _HitGradAppState extends State<HitGradApp> {
  late final AppSettings _settings = AppSettings(AppStore.instance);

  @override
  void dispose() {
    _settings.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SettingsScope(
      settings: _settings,
      child: ListenableBuilder(
        listenable: _settings,
        builder: (context, _) {
          return PrismApp(
            debugShowCheckedModeBanner: false,
            title: '工大研助手',
            theme: hitTheme(Brightness.light, _settings.colorStyle),
            darkTheme: hitTheme(Brightness.dark, _settings.colorStyle),
            themeMode: _settings.themeMode,
            locale: const Locale('zh', 'CN'),
            supportedLocales: const [Locale('zh', 'CN'), Locale('en', 'US')],
            localizationsDelegates: const [
              HitUiLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
            ],
            liquidGlass: _settings.liquidGlass ? LiquidGlassQuality.ultra : null,
            builder: (context, child) => _ViewScopeHost(
              child: child ?? const SizedBox.shrink(),
            ),
            home: const HomeShell(),
          );
        },
      ),
    );
  }
}

/// prism_ui 的移动端布局（手机 / 平板宽度判断）依赖 ViewScope，必须位于 Navigator 之上，
/// 否则所有通过 Navigator.push 打开的二级页面（登录/成绩/导入/浏览器等）的 AppBar 会因缺少 ViewScope 而渲染异常。
class _ViewScopeHost extends StatelessWidget {
  const _ViewScopeHost({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return ViewScope(
          size: size,
          isMobile: size.width < 600,
          child: child,
        );
      },
    );
  }
}
