import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../tokens/pn_palette.dart';
import '../tokens/pn_tokens.dart';
import '../tokens/pn_typography.dart';
import 'pn_colors.dart';
import 'pn_skins.dart';

/// Prime NOW theme extension. Access via `context.pn`.
@immutable
class PNTheme extends ThemeExtension<PNTheme> {
  const PNTheme(this.colors);

  final PNColors colors;

  bool get isDark => colors.isDark;

  String get logo => 'assets/brand/logo_${colors.iconSet}.png';

  @override
  PNTheme copyWith({PNColors? colors}) => PNTheme(colors ?? this.colors);

  @override
  PNTheme lerp(PNTheme? other, double t) => other == null ? this : PNTheme(PNColors.lerp(colors, other.colors, t));

  static ThemeData light() => _build(PNColors.light);

  /// Light, with darker text: Home over its light, moving background, where
  /// text can sit on colour as well as on white glass.
  static ThemeData ambient() =>
      _build(PNColors.light.withText(primary: const Color(0xFF222222), secondary: const Color(0xFF474747)));

  /// Transparent, in [skin]'s background colours (Purple by default).
  static ThemeData dark({PNSkin skin = PNSkin.purple}) => _build(PNColors.dark.withSkin(skin));

  /// Colorful: Transparent with coloured app glyphs.
  static ThemeData colorful({PNSkin skin = PNSkin.purple}) => _build(PNColors.colorful.withSkin(skin));

  /// A look of its own, outside the skins (Business): Transparent, or
  /// Colorful's coloured app glyphs when [colorful].
  static ThemeData custom(PNSkinColors look, {bool colorful = false}) =>
      _build((colorful ? PNColors.colorful : PNColors.dark).withSkinColors(look));

  static ThemeData _build(PNColors colors) {
    // Every theme draws its glass in the chosen style (Clear or Tinted).
    final c = colors.withGlass(GlassLook.current);
    final scheme = ColorScheme(
      brightness: c.brightness,
      primary: c.isDark ? (c.primaryGradient as LinearGradient).colors.first : PNPalette.violet,
      onPrimary: PNPalette.white,
      secondary: PNPalette.lilac,
      onSecondary: PNPalette.ink,
      tertiary: PNPalette.neon,
      onTertiary: PNPalette.ink,
      error: c.danger,
      onError: PNPalette.white,
      surface: c.canvas,
      onSurface: c.textPrimary,
      onSurfaceVariant: c.textSecondary,
      outline: c.divider,
    );
    return ThemeData(
      useMaterial3: true,
      fontFamily: PNTypography.family,
      brightness: c.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: c.canvas,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      dividerColor: c.divider,
      textTheme: TextTheme(
        displaySmall: PNTypography.amountXL,
        headlineMedium: PNTypography.greeting,
        titleLarge: PNTypography.titleL,
        titleMedium: PNTypography.title,
        titleSmall: PNTypography.bodySemi,
        bodyLarge: PNTypography.body,
        bodyMedium: PNTypography.caption1,
        bodySmall: PNTypography.caption2,
        labelLarge: PNTypography.button,
        labelMedium: PNTypography.label,
        labelSmall: PNTypography.appLabel,
      ).apply(bodyColor: c.textPrimary, displayColor: c.textPrimary),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: c.textPrimary,
        systemOverlayStyle: SystemUiOverlayStyle.light,
      ),
      extensions: [PNTheme(c)],
    );
  }
}

extension PNThemeContext on BuildContext {
  PNTheme get pn => Theme.of(this).extension<PNTheme>()!;
}
