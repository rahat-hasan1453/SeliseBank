# SeliseBank: handoff for Claude

Read this first. It sums up 5 earlier Claude Code sessions on this project
(Env Setup, Research, Navigation bar, Homepage, Figma UI update). Their
conversations, as text only, are in `docs/sessions/`. Look there for the
detail behind a decision.

## The project

- **Goal:** a generic, white-label fintech banking app that can be pitched to
  any bank. It's built on the existing **Prime NOW** Flutter app: keep the
  working features, redesign the UI/UX.
- **Flows in scope:** Dashboard, Navigation, Basic interaction + Menu, Transfer
  Fund, Bill Payment, Add Money, Recharge, Scan & Pay. Other Prime NOW features
  (Family, Wealth, Loan, SME…) stay in the code, hidden by feature flags.
- **App code:** `prime-now/prime-now-main/` (Flutter). Design system in
  `lib/design_system/`, brand in `lib/brand/` (`BrandConfig`, `FeatureFlags`).
- **Research:** `research/banking-app-trends-and-ai-2026.md` (in Bengali): fintech
  design trends, accessibility, where to put AI, Bangladesh context.

## Branches

- `main`: the original Prime NOW app. Don't touch.
- `selise-bank`: the working branch for the generic bank (BrandConfig, flags,
  nav versions, light moving backgrounds).
- `new-ui`: **latest work.** Branched from `selise-bank`; adds the new dark
  "frost" Home and its services nav. Continue here.

## Running it

- Mac with Xcode, CocoaPods and Flutter (installed with Homebrew). Simulator:
  **iPhone 17 Pro**.
- iOS simulator, from `prime-now/prime-now-main`:
  ```bash
  flutter build ios --simulator --debug
  ```
  then install `build/ios/iphonesimulator/Runner.app`, or use
  `flutter run -d "iPhone 17 Pro"` for hot reload. If CocoaPods complains about
  the locale, run `export LANG=en_US.UTF-8` first.
- Web: `flutter build web --release`, then serve `build/web`.
- Tests: `flutter test` (Home tests: `test/home_frost_test.dart`).
- `lib/main_demo.dart` is a demo build with a picker between Home versions.

## Figma

- **Selise Banking App** (file key `KWOWwnr7g2wo2UnqQRxsFW`). This is the main
  design source.
  - Homepage `270:28718`: the dark frost Home.
  - "Build" page `270:28717`. Nav closed: `270:29020`. Nav open (services
    panel): `270:29047`. Arc + nav group: `270:29823`.
  - Earlier Hybrid / wireframe work: `1:4265`, `17:567`.
- **Selise Bank** (`m2w4d1mdK38P4fvBMohKtL`, nav at `8:2`) and a FigJam board
  (`x1mgpyAqdUfyvyVTbfl3mC`, More wheel idea at `21:306`): from the earlier nav
  work.
- The Figma MCP server (official, remote) is how designs are read: start a
  session with `create_session`, then use `get_design_context`, `get_screenshot`
  and read-only `use_figma` scripts.

### Lessons from reading Figma

- **Blur:** a CSS `blur(N)` or SVG `stdDeviation` value maps 1:1 to Flutter
  sigma. Figma's UI blur radius is 2× the sigma.
- **SVG filters:** `flutter_svg` ignores filters (`feGaussianBlur`, noise), so
  draw blurred Figma vectors in code (`CustomPaint` with `MaskFilter.blur`). See
  `frost_decor.dart`.
- **Transparent icon exports:** `download_assets` bakes the background blur into
  the PNG, which leaves a dark square behind glass icons. Use
  `use_figma` → `node.exportAsync({format:'PNG'})` + `figma.base64Encode`, which
  stays transparent. Copying long base64 by hand can corrupt the file, so
  check every PNG after writing it.
- **Exact shapes:** when the user says "follow Figma", read the real
  vector paths, gradients (`gradientTransform`), dash patterns and layer order
  with `use_figma`, and copy them. Approximations got rejected.

## The new dark Home (`new-ui`)

Files in `prime-now/prime-now-main/lib/features/home/`:
- `home_frost.dart`: the screen.
- `frost_sections.dart`: the sheet's sections.
- `frost_decor.dart`: card art and frosted cards.
- `frost_nav.dart`: bottom nav, services panel, wheel and search.

Design tokens are in `lib/design_system/tokens/pn_frost.dart`, assets in
`assets/home_frost/`, and the hero shader is `shaders/ambient_hero.frag`.
`FeatureFlags.layout = AppLayout.frost` is the default.

Decisions the user made (keep them):
- **Dark only:** `themeMode` is locked to dark in `app.dart`. The Settings
  light/Colorful toggle is still visible but does nothing (to remove).
- **Font:** Urbanist (bundled, SIL OFL); ৳ falls back to Noto Sans Bengali.
- **Hero:** a shader (`PNAmbientStyle.hero`), not Figma's video. Under it, a 50%
  grey plate and a fade to `#040716`.
- **Scroll:** one scroll for the page. The sheet rises and **pins right under
  the status bar** (0pt). After that only its sections scroll, clipped **16pt**
  below its rim. Header and balance fade away, and the hero fades to dark.
- **Card pocket buttons:** glass circles with Figma's solid icons, raised 8pt
  (gap 14 under the card number).
- **Bottom nav:**
  - A floating pill whose bottom edge sits just above the home indicator.
  - A dark blur fades from the screen's bottom edge up to the **middle of the
    pill** (no higher).
- **More → services panel:**
  - The pill morphs into a 316×544 panel, and the page behind blurs and dims.
  - Home and Scan turn into round buttons; More turns blue and a Search bubble
    flows out of it (Figma "Fluid button surface" path, 8pt pinch).
  - The panel title stays fixed. Content below it scrolls inside the panel,
    **hard-clipped 16pt under the title** (no fade).
  - Search opens a full-screen search.
- **Service wheel:**
  - **Exactly 5 icons** are visible, sized **60 / 48 / 40**, and the colour
    glyph scales in proportion (28 in 60). It turns like a wheel when dragged or
    tapped, and can hold any number of services.
  - Icons past the outer slot **blur, darken and fade**, and never leave the
    panel.
  - Behind it: Figma's scalloped dome (`#0D0D0D` 70%, blurred) with a
    background blur, plus the dashed arc (the top of a 340×184 ellipse, dash
    3/5, white 16% fading out).

## Still to do

- **Panel content:** every service shows the Fund Transfer layout for now.
  The real per-service content and the final service list are "later" (user's
  words).
- **Demo data:** names, accounts, cards and offers are demo data. Favourites
  use initials instead of photos.
- **Other screens:** they're still the older look. Next is moving them to the
  frost skin (plan "Phase 5").
- **Settings:** remove the light/Colorful theme toggle.

## Working with this user

- Writes in Bengali / Banglish. **Reply in Bengali** (Bangla script) unless they
  write in English.
- When they ask "ki bujhla / explain koro age", **explain your understanding
  first and wait.** Ask the open questions before building.
- After a change, run it on the **iOS simulator** and compare with Figma before
  saying it's done. They review with annotated screenshots.
- Follow Figma exactly. Small visual mismatches get pointed out.
- **Commit and push only when asked.** Don't commit `test/failures/`,
  `builds/`, `.DS_Store` or `.claude/`.

## Full transcripts

The five sessions were exported as zips to `~/Downloads/session-export-*.zip`
on the original Mac (37–67 MB each, with images and tool output). The text-only
digests in `docs/sessions/` are what's in the repo:

1. `1-env-setup.md`: clone, Flutter + iOS setup, the generic-bank plan,
   `selise-bank` branch.
2. `2-research.md`: the fintech / AI research report.
3. `3-navigation-bar.md`: nav versions (tab bar + grid, wheel, rail), the
   skeleton Home.
4. `4-homepage-light-backgrounds.md`: light moving backgrounds, Hybrid Home,
   Figma wireframes.
5. `5-dark-frost-home-and-nav.md`: this redesign (dark Home, nav, wheel).
