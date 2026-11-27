import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'brand/brand_config.dart';
import 'design_system/theme/pn_skins.dart';
import 'design_system/tokens/pn_tokens.dart';

/// The two Prime NOW looks. Transparent: clear glass on the dark hero (the
/// default). Colorful: a purple hero over a light canvas, white glass and
/// colour app tiles.
enum AppTheme {
  transparent('Transparent', ThemeMode.dark),
  colorful('Colorful', ThemeMode.light);

  const AppTheme(this.label, this.mode);
  final String label;
  final ThemeMode mode;
}

/// App-wide settings that screens can change: the theme, saved on the device.
class AppSettings extends ChangeNotifier {
  AppSettings({ThemeMode themeMode = ThemeMode.dark}) : _themeMode = themeMode; // ignore: prefer_initializing_formals

  static const _key = 'appearance';
  static const _skinKey = 'skin';
  static const _glassKey = 'glass';
  static const _motionKey = 'motion';
  static const _brandKey = 'brand';

  /// Glass style, as released: Tinted. Every theme draws its glass in it.
  GlassLook _glass = GlassLook.tinted;
  GlassLook get glass => _glass;

  set glass(GlassLook g) {
    if (g == _glass) return;
    _glass = GlassLook.current = g;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString(_glassKey, g.name));
  }

  /// Animations, as released: Medium (page and sheet transitions only).
  MotionLevel _motion = MotionLevel.medium;
  MotionLevel get motion => _motion;

  set motion(MotionLevel m) {
    if (m == _motion) return;
    _motion = PNMotion.level = m;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString(_motionKey, m.name));
  }

  /// Puts this app's glass style and motion into effect (one app at a time).
  void apply() {
    GlassLook.current = _glass;
    PNMotion.level = _motion;
  }

  /// The bank this app is dressed as. Picking one also switches to its
  /// colour family.
  BrandConfig get brand => Brand.current;

  set brand(BrandConfig b) {
    if (b == Brand.current) return;
    Brand.current = b;
    skin = b.skin;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString(_brandKey, b.id));
  }

  /// The background colour family, separate from the theme. The brand's first.
  PNSkin _skin = Brand.current.skin;
  PNSkin get skin => _skin;

  set skin(PNSkin s) {
    if (s == _skin) return;
    _skin = s;
    notifyListeners();
    SharedPreferences.getInstance().then((p) => p.setString(_skinKey, s.name));
  }

  ThemeMode _themeMode;
  ThemeMode get themeMode => _themeMode;

  set themeMode(ThemeMode m) {
    if (m == _themeMode) return;
    _themeMode = m;
    notifyListeners();
  }

  /// Colorful is the light theme; anything else shows Transparent.
  AppTheme get appTheme => _themeMode == ThemeMode.light ? AppTheme.colorful : AppTheme.transparent;

  set appTheme(AppTheme t) {
    themeMode = t.mode;
    SharedPreferences.getInstance().then((p) => p.setString(_key, t.name));
  }

  /// Restores the saved theme and skin (Transparent, Purple when none).
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final b = prefs.getString(_brandKey);
    if (b != null && b != Brand.current.id) {
      Brand.current = BrandConfig.byId(b);
      notifyListeners();
    }
    final t = AppTheme.values.asNameMap()[prefs.getString(_key)];
    if (t != null) themeMode = t.mode;
    final g = GlassLook.values.asNameMap()[prefs.getString(_glassKey)];
    final m = MotionLevel.values.asNameMap()[prefs.getString(_motionKey)];
    if ((g != null && g != _glass) || (m != null && m != _motion)) {
      _glass = g ?? _glass;
      _motion = m ?? _motion;
      apply();
      notifyListeners();
    }
    final s = PNSkin.values.asNameMap()[prefs.getString(_skinKey)];
    if (s != null && s != _skin) {
      _skin = s;
      notifyListeners();
    }
  }
}

class AppScope extends InheritedNotifier<AppSettings> {
  const AppScope({super.key, required AppSettings settings, required super.child}) : super(notifier: settings);

  static AppSettings of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  static AppSettings? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()?.notifier;
}
