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

const hitSeedColor = Color(0xFF0A4DA2);

bool isDarkContext(BuildContext context) =>
    context.colorScheme.brightness == Brightness.dark;

/// WCAG AA 填充主色：浅色 #0A4DA2，深色 #2563EB（白字对比度 ≥ 4.93:1）
Color hitPrimaryFill(BuildContext context) =>
    isDarkContext(context) ? const Color(0xFF2563EB) : const Color(0xFF0A4DA2);

/// 浅/深色自适应主文字/图标色
Color hitPrimaryText(BuildContext context) =>
    isDarkContext(context) ? const Color(0xFF60A5FA) : const Color(0xFF0A4DA2);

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
    this.border,
    this.titleColor,
    this.subColor,
    this.accent,
  );

  final Color bgTop;
  final Color bgBottom;
  final Color border;
  final Color titleColor;
  final Color subColor;
  final Color accent;
}

/// 浅色模式高对比度课程胶囊色板（标题对比度 ≥ 7:1）
const capsulePalette = <CapsuleColorStyle>[
  CapsuleColorStyle(Color(0xFFE0E7FF), Color(0xFFEDE9FE), Color(0xFFA5B4FC), Color(0xFF1E2A6B), Color(0xFF3F4B85), Color(0xFF4F46E5)),
  CapsuleColorStyle(Color(0xFFD6EEFF), Color(0xFFE3F5FF), Color(0xFF7DD3FC), Color(0xFF0C3B6E), Color(0xFF2B5985), Color(0xFF0284C7)),
  CapsuleColorStyle(Color(0xFFF3E2FF), Color(0xFFFAE8FF), Color(0xFFD8B4FE), Color(0xFF4A1D6B), Color(0xFF6B3F8B), Color(0xFF9333EA)),
  CapsuleColorStyle(Color(0xFFD1FAE5), Color(0xFFE2FCEF), Color(0xFF6EE7B7), Color(0xFF064E3B), Color(0xFF1F6A54), Color(0xFF059669)),
  CapsuleColorStyle(Color(0xFFFFE7D1), Color(0xFFFFF1E3), Color(0xFFFDBA74), Color(0xFF7C2D12), Color(0xFF924426), Color(0xFFEA580C)),
  CapsuleColorStyle(Color(0xFFFFDCEB), Color(0xFFFFEAF3), Color(0xFFF9A8D4), Color(0xFF831843), Color(0xFF96385E), Color(0xFFDB2777)),
  CapsuleColorStyle(Color(0xFFE2F7CE), Color(0xFFEEFBE1), Color(0xFF86EFAC), Color(0xFF274A13), Color(0xFF426728), Color(0xFF16A34A)),
  CapsuleColorStyle(Color(0xFFD2F1F6), Color(0xFFE3F7FA), Color(0xFF67E8F9), Color(0xFF134E5E), Color(0xFF2E6A7C), Color(0xFF0891B2)),
  CapsuleColorStyle(Color(0xFFFEF3C7), Color(0xFFFFF8DB), Color(0xFFFCD34D), Color(0xFF713F12), Color(0xFF8A5422), Color(0xFFD97706)),
  CapsuleColorStyle(Color(0xFFE6ECF7), Color(0xFFF1F5FD), Color(0xFF94A3B8), Color(0xFF1E293B), Color(0xFF3E4C63), Color(0xFF475569)),
];

/// 深色模式专属宝石深色调课程色板（标题 #F8FAFC 对比度 ≥ 11:1，小字 #CBD5E1 对比度 ≥ 7.5:1）
const capsulePaletteDark = <CapsuleColorStyle>[
  CapsuleColorStyle(Color(0xFF1E2A4A), Color(0xFF19233E), Color(0xFF4F6BD9), Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF818CF8)),
  CapsuleColorStyle(Color(0xFF16324A), Color(0xFF12293D), Color(0xFF3898D8), Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF38BDF8)),
  CapsuleColorStyle(Color(0xFF33204A), Color(0xFF2A193E), Color(0xFFA06AE6), Color(0xFFF8FAFC), Color(0xFFDDD6FE), Color(0xFFC084FC)),
  CapsuleColorStyle(Color(0xFF133A33), Color(0xFF0F302A), Color(0xFF2FA885), Color(0xFFF8FAFC), Color(0xFFA7F3D0), Color(0xFF34D399)),
  CapsuleColorStyle(Color(0xFF452516), Color(0xFF3A1E12), Color(0xFFD97742), Color(0xFFF8FAFC), Color(0xFFFED7AA), Color(0xFFFB923C)),
  CapsuleColorStyle(Color(0xFF461D34), Color(0xFF3A172B), Color(0xFFD95F9C), Color(0xFFF8FAFC), Color(0xFFFBCFE8), Color(0xFFF472B6)),
  CapsuleColorStyle(Color(0xFF1F381E), Color(0xFF182E18), Color(0xFF5FB85C), Color(0xFFF8FAFC), Color(0xFFBBF7D0), Color(0xFF4ADE80)),
  CapsuleColorStyle(Color(0xFF143840), Color(0xFF102E35), Color(0xFF36A9BF), Color(0xFFF8FAFC), Color(0xFFA5F3FC), Color(0xFF22D3EE)),
  CapsuleColorStyle(Color(0xFF423015), Color(0xFF362610), Color(0xFFD49A38), Color(0xFFF8FAFC), Color(0xFFFDE68A), Color(0xFFFBBF24)),
  CapsuleColorStyle(Color(0xFF253042), Color(0xFF1E2736), Color(0xFF64748B), Color(0xFFF8FAFC), Color(0xFFCBD5E1), Color(0xFF94A3B8)),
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

CapsuleColorStyle capsuleStyleOf(
  String courseName, [
  int colorIndex = -1,
  int seed = 0,
  bool isDark = false,
]) {
  final palette = isDark ? capsulePaletteDark : capsulePalette;
  return palette[colorIndexFor(courseName, colorIndex, seed) % palette.length];
}

ThemeMode _parseThemeMode(String raw) {
  if (raw == 'dark') return ThemeMode.dark;
  if (raw == 'light') return ThemeMode.light;
  return ThemeMode.system;
}

String _encodeThemeMode(ThemeMode mode) {
  if (mode == ThemeMode.dark) return 'dark';
  if (mode == ThemeMode.light) return 'light';
  return 'system';
}

ColorStyle _parseColorStyle(String raw) {
  if (raw == 'soft') return ColorStyle.soft;
  if (raw == 'monochrome') return ColorStyle.monochrome;
  if (raw == 'vivid') return ColorStyle.vivid;
  return ColorStyle.tinted;
}

String _encodeColorStyle(ColorStyle style) {
  if (style == ColorStyle.soft) return 'soft';
  if (style == ColorStyle.monochrome) return 'monochrome';
  if (style == ColorStyle.vivid) return 'vivid';
  return 'tinted';
}

class AppSettings extends ChangeNotifier {
  AppSettings(this.store) {
    _themeMode = _parseThemeMode(store.appearance.themeMode);
    _colorStyle = _parseColorStyle(store.appearance.colorStyle);
    _liquidGlass = store.appearance.liquidGlass;
    store.addListener(_onStoreChanged);
  }

  final AppStore store;
  late ThemeMode _themeMode;
  late ColorStyle _colorStyle;
  late bool _liquidGlass;

  ThemeMode get themeMode => _themeMode;
  ColorStyle get colorStyle => _colorStyle;
  bool get liquidGlass => _liquidGlass;

  void _onStoreChanged() {
    final mode = _parseThemeMode(store.appearance.themeMode);
    final style = _parseColorStyle(store.appearance.colorStyle);
    final glass = store.appearance.liquidGlass;
    var changed = false;
    if (mode != _themeMode) {
      _themeMode = mode;
      changed = true;
    }
    if (style != _colorStyle) {
      _colorStyle = style;
      changed = true;
    }
    if (glass != _liquidGlass) {
      _liquidGlass = glass;
      changed = true;
    }
    if (changed) notifyListeners();
  }

  void setThemeMode(ThemeMode value) {
    if (_themeMode != value) {
      _themeMode = value;
      notifyListeners();
    }
    final next = store.appearance.copyWith(themeMode: _encodeThemeMode(value));
    store.saveAppearance(next);
  }

  void setColorStyle(ColorStyle value) {
    if (_colorStyle == value) return;
    _colorStyle = value;
    notifyListeners();
    store.saveAppearance(
      store.appearance.copyWith(colorStyle: _encodeColorStyle(value)),
    );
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

ThemeData hitTheme(Brightness brightness, ColorStyle style) {
  return ThemeData(
    colorScheme: seededColorScheme(
      seedColor: hitSeedColor,
      brightness: brightness,
      style: style,
    ),
    fontFamilyFallback: const [
      'PingFang SC',
      'Hiragino Sans GB',
      'MiSans',
      'HarmonyOS Sans SC',
      'Noto Sans SC',
      'Noto Sans CJK SC',
      'DroidSansFallback',
    ],
  );
}
