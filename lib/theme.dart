import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

class AppSettings extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;
  ColorStyle _colorStyle = ColorStyle.tinted;
  bool _liquidGlass = true;

  ThemeMode get themeMode => _themeMode;
  ColorStyle get colorStyle => _colorStyle;
  bool get liquidGlass => _liquidGlass;

  void setThemeMode(ThemeMode value) {
    if (_themeMode == value) return;
    _themeMode = value;
    notifyListeners();
  }

  void setColorStyle(ColorStyle value) {
    if (_colorStyle == value) return;
    _colorStyle = value;
    notifyListeners();
  }

  void setLiquidGlass(bool value) {
    if (_liquidGlass == value) return;
    _liquidGlass = value;
    notifyListeners();
  }
}

class SettingsScope extends InheritedNotifier<AppSettings> {
  const SettingsScope({
    super.key,
    required AppSettings settings,
    required super.child,
  }) : super(notifier: settings);

  static AppSettings of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<SettingsScope>();
    assert(scope != null, 'SettingsScope missing');
    return scope!.notifier!;
  }
}

const hitSeedColor = Color(0xFF0A4DA2);

ThemeData hitTheme(Brightness brightness, ColorStyle style) {
  return ThemeData(
    colorScheme: seededColorScheme(
      seedColor: hitSeedColor,
      brightness: brightness,
      style: style,
    ),
    fontFamilyFallback: const [
      'MiSans',
      'HarmonyOS Sans SC',
      'Noto Sans SC',
      'Noto Sans CJK SC',
      'DroidSansFallback',
    ],
  );
}
