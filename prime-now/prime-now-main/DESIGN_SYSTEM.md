# Prime NOW Design System — Liquid Glass 2

The design system is built from these sources:
- Figma file `[INTERNAL] PrimeNOW`, node `19227:127521` "Final Dashboard" (PN20V variables, text styles)
- Prototypes: *Light Home Liquid Glass 2*, *Dark. Home Liquid Glass 2* (7 screens each). LG1 is kept only as reference.

Code: `lib/design_system/` (import `design_system/design_system.dart`). Live gallery: `lib/gallery/` (run the app).

## Architecture

```
tokens/   pn_palette.dart      raw colours (PN20V) + PNAccent category gradients
          pn_tokens.dart       PNSpace · PNRadius · PNSize · PNMotion · PNBlur
          pn_typography.dart   Poppins scale (Figma names), Noto Sans Bengali fallback
theme/    pn_colors.dart       semantic colours + materials, PNColors.light / .dark
          pn_theme.dart        ThemeData builders + `context.pn` extension
components/                    widgets (below)
```

Rule: screens read **semantic** values from `context.pn.colors`, never `PNPalette`, so light and dark stay in sync.

## Foundations

| Token | Light | Dark |
|---|---|---|
| Canvas | `#FFFFFF` | `#05030B` |
| Text primary / secondary | `#181818` / `#595959` | `#FFFFFF` / white 86% |
| Accent word (title second word) | `#2F9C43` | `#B4EC98` |
| Link / secondary text | `#4100F5` | `#B399FB` / `#D9CCFF` |
| Primary CTA | `#4100F5 → #8D66F9` (3.1°) | `#5521E6 → #8D66F9` |
| Danger | `#D92127` | `#FF6B6F` |
| Hero | `#381F99 → #5D1C6F → white @344px` | `#8057FF → #4E2E5E → #060807` + 68% black |
| Glass | white 92%→78%, `#EDEDED` hairline, violet 10% shadow | white 7% over plum 22%, white rim 32% |

**Type:** Poppins. amountXL 38/600 · greeting 28/700 (dark: Outfit 30/700) · titleL 18/600 · title 16/600 · bodySemi 14/600 · body 14/400 · label 12/500 +2% · caption2 11/400 · appLabel 11/600 · caption3 10 · chip 11/600 italic · button 14/600.

**Radius:** 4 · 12 · 16 (debit card) · 20 (lists, QR) · 24 (menu, alert, dock) · 30 (widgets, sheets) · 52 (buttons) · app icon 21.3 on a 64 tile.

**Spacing:** 4-pt scale. Content gutter 12, header/sheet edge 16, grid gaps 12 (column) and 14 (row).

**Motion:** press `Cubic(.23,1,.32,1)` 160ms with scale .96 (icons .9). Sheet `Cubic(.32,.72,0,1)` 380ms. Icon spring `Cubic(.34,1.56,.64,1)`. Toasts and alerts 220ms. Respects reduce-motion.

**Blur:** CSS `blur(Npx)` and SVG `stdDeviation` are already standard deviations, so they map 1:1 to Flutter's sigma (`PNBlur`). Figma's UI blur value is 2× that.

**Frosted widget card** (Figma Dashboard dark): blur 32, `rgba(34,35,38,.4) → rgba(47,45,62,.4)`, `#7A7A7A` 1px border, r30, shadow `0 4 10 rgba(0,0,0,.25)`. Use `PNCard(style: PNCardStyle.frosted)`.

**Liquid Glass recipe:** backdrop blur, translucent fill, a specular radial highlight from the top-left, a lensing rim (bright top-left fading to a hairline), and shadow painted only outside the shape. All of these live in `PNGlass`.

## Components

| Widget | Source in prototype |
|---|---|
| `PNGlass`, `PNRimPainter`, `PNOuterShadowPainter` | `.card`, `.ftray`, `.menu`, `.alert` |
| `PNNativeGlass` | floating controls (header capsule, avatar ring, Dock, Account sheet). On iOS it uses a SwiftUI `.glassEffect()` platform view (`ios/Runner/AppDelegate.swift`, iOS 26+, `.ultraThinMaterial` before 26); other platforms fall back to in-house glass. Keep it out of scrolling lists. |
| `PNPressable` | every `:active` scale |
| `PNButton` (primary / secondary / danger / ghost; sm / md / lg) | ButtonsNow `.abtn.p/.s`, `.abtns`, `.upg` |
| `PNIconButton` (tinted or `glass`), `PNHeaderGlass` | `.ibtn`, `.lbtn` |
| `PNAppTile`, `PNAppIcon`, `PNApp` enum (15 apps), `PNGlassIcon`, `PNGlyphMark`, `pnAppGlyphs` | iOS Clear icons: a frosted glass tile with a white-gradient line glyph from the `.gy` sprite |
| `PNCard` (liquid / frosted), `PNAccentTitle`, `PNKeyValue`, `PNBreakdownBar`, `PNGoArrow` | `.widget`, `.tt em`, `.kv`, `.bar`, `.go2` |
| `PNChip` (status / tag / badge / pill) | `.act`, Transfer tag, `.acct`, `.favs` |
| `PNAmount`, `pnTaka()` (Lakh grouping) | `.acs-amt` |
| `PNHeroBackground`, `PNBodySheet`, `PNBottomFade`, `PNBrandShape` | `.bg`, `.content`, `.fade` |
| `PNAvatar`, `PNTakaButton`, `PNGreeting`, `PNDebitCard` | `.avatar`, `.tbtn`, `.hello`, `.pcard` |
| `PNDock` | `.dock` (Search · AI, plus up to 2 apps) |
| `showPNSheet`, `PNSheetHeader` | `.sheet`, `.acs-head` |
| `showPNAlert` | `.alert` |
| `PNMenu`, `PNMenuRow` | `.menu`, `.mrow` |
| `showPNToast` | `.toast` |
| `PNListGroup`, `PNListRow` | `.acs-list`, `.acs-row` |
| `PNTextField`, `PNSegmented` | not in the prototypes (new, for flows) / `.sizes` |
| `PNIcon`, `PNGlyph` | inline Lucide SVGs |

## Assets
- App icons are drawn in code from line glyphs (`pn_app_glyphs.dart`). There are no icon bitmaps.
- `assets/brand/logo_{light,dark}.png`: Prime NOW mark.
- `assets/illustrations/upcoming_{light,dark}.png`
- `assets/fonts/`: Poppins, Noto Sans Bengali and Outfit, bundled under the SIL OFL. Nothing is fetched at runtime. Tests load these fonts too (`test/flutter_test_config.dart`).

## Open items
- `PNTextField` and the amount entry have no prototype or Figma source yet. They will be checked against Figma when the Transfer, Pay Bill and Add Money flows are built.
- The Figma file exposes only the "Cover" page at the top level. Flow screens will need node links from you.
