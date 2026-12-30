import 'package:flutter/widgets.dart';
import 'package:prism_ui/prism_ui.dart';

import 'services/storage.dart';

const hitBlue = Color(0xFF2F6BFF);
const hitTeal = Color(0xFF0F9E95);
const hitCyan = Color(0xFF0891B2);
const hitGreen = Color(0xFF16A34A);
const hitAmber = Color(0xFFD97706);
const hitRose = Color(0xFFD6456B);
const hitViolet = Color(0xFF7C3AED);
const hitIndigo = Color(0xFF5B5BD6);

const coursePalette = <Color>[
  Color(0xFF2563EB),
  Color(0xFF0F766E),
  Color(0xFF7C3AED),
  Color(0xFFC2410C),
  Color(0xFF0369A1),
  Color(0xFFBE185D),
  Color(0xFF4338CA),
  Color(0xFF15803D),
  Color(0xFFB45309),
  Color(0xFF0E7490),
];

class CapsuleColorStyle {
  const CapsuleColorStyle(
    this.bgTop,
    this.bgBottom,
    this.accent,
    this.titleColor,
    this.subColor,
  );

  final Color bgTop;
  final Color bgBottom;
  final Color accent;
  final Color titleColor;
  final Color subColor;
}

const capsulePalette = <CapsuleColorStyle>[
  CapsuleColorStyle(Color(0xFFD8D9FF), Color(0xFFE6DBFF), Color(0xFFA5B4FC), Color(0xFF1E2A6B), Color(0xFF4B558E)),
  CapsuleColorStyle(Color(0xFFCCE9FF), Color(0xFFDCF4FF), Color(0xFF93C5FD), Color(0xFF0C3B6E), Color(0xFF3B6691)),
  CapsuleColorStyle(Color(0xFFEED6FF), Color(0xFFF9DEFF), Color(0xFFD8B4FE), Color(0xFF4A1D6B), Color(0xFF734B91)),
  CapsuleColorStyle(Color(0xFFCCF5E7), Color(0xFFDEF9F0), Color(0xFF6EE7B7), Color(0xFF064E3B), Color(0xFF2E725E)),
  CapsuleColorStyle(Color(0xFFFFE2CC), Color(0xFFFFEEE0), Color(0xFFFDBA74), Color(0xFF7C2D12), Color(0xFF9A5438)),
  CapsuleColorStyle(Color(0xFFFFD6E7), Color(0xFFFFE5F0), Color(0xFFF9A8D4), Color(0xFF831843), Color(0xFF9D466A)),
  CapsuleColorStyle(Color(0xFFDCF4C6), Color(0xFFECFAD9), Color(0xFFA3E635), Color(0xFF365314), Color(0xFF567332)),
  CapsuleColorStyle(Color(0xFFCCEBF0), Color(0xFFDFF5F8), Color(0xFF67E8F9), Color(0xFF164E63), Color(0xFF3D7184)),
  CapsuleColorStyle(Color(0xFFFEF0C3), Color(0xFFFFF6D8), Color(0xFFFCD34D), Color(0xFF78350F), Color(0xFF965A2B)),
  CapsuleColorStyle(Color(0xFFE2E8F8), Color(0xFFEEF2FF), Color(0xFF94A3B8), Color(0xFF1E293B), Color(0xFF475569)),
];

int colorIndexFor(String courseName, [int explicitIndex = -1, int seed = 0]) {
  final len = coursePalette.length;
  final safeSeed = seed < 0 ? 0 : seed;
  if (explicitIndex >= 0 && explicitIndex < len) {
    return (explicitIndex + safeSeed) % len;
  }
  var hash = 0;
  for (var i = 0; i < courseName.length; i++) {
    hash = (hash * 31 + courseName.codeUnitAt(i)) & 0x7fffffff;
  }
  return (hash + safeSeed) % len;
}

Color courseColorOf(String courseName, [int colorIndex = -1, int seed = 0]) =>
    coursePalette[colorIndexFor(courseName, colorIndex, seed)];

CapsuleColorStyle capsuleStyleOf(String courseName, [int colorIndex = -1, int seed = 0]) =>
    capsulePalette[colorIndexFor(courseName, colorIndex, seed) % capsulePalette.length];

class AppSettings extends ChangeNotifier {
  AppSettings(this.store) {
    _themeMode = store.appearance.themeMode == 'dark' ? ThemeMode.dark : ThemeMode.light;
    _liquidGlass = store.appearance.liquidGlass;
    store.addListener(_onStoreChanged);
  }

  final AppStore store;
  late ThemeMode _themeMode;
  ColorStyle _colorStyle = ColorStyle.tinted;
  late bool _liquidGlass;

  ThemeMode get themeMode => _themeMode;
  ColorStyle get colorStyle => _colorStyle;
  bool get liquidGlass => _liquidGlass;

  void _onStoreChanged() {
    final mode = store.appearance.themeMode == 'dark' ? ThemeMode.dark : ThemeMode.light;
    final glass = store.appearance.liquidGlass;
    var changed = false;
    if (mode != _themeMode) {
      _themeMode = mode;
      changed = true;
    }
    if (glass != _liquidGlass) {
      _liquidGlass = glass;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void setThemeMode(ThemeMode value) {
    final dark = value == ThemeMode.dark;
    final mode = dark ? ThemeMode.dark : ThemeMode.light;
    if (_themeMode != mode) {
      _themeMode = mode;
      notifyListeners();
    }
    final next = store.appearance.copyWith(themeMode: dark ? 'dark' : 'light');
    store.saveAppearance(next);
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
    store.saveAppearance(store.appearance.copyWith(liquidGlass: value));
  }

  @override
  void dispose() {
    store.removeListener(_onStoreChanged);
    super.dispose();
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
