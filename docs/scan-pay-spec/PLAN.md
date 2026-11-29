# Scan & Pay: adoption plan (frost UI)

Goal: build the **Scan & Pay** flow in the Flutter app in the dark frost look,
the same way Fund Transfer, Bill Payment and Add Money were built. New code goes
in `lib/features/scan/frost/`.

## Sources

- Prototype: `alfichy21/Bank`, `mtb-neo-home-v22.html` (markup `#qr` line ~1573,
  `#scanv` ~1596, `#paydone` ~1625; JS ~2174–2260; CSS ~432, 508–562, 579–614).
  Read straight from the repo, like Add Money (no extract needed).
- **Figma "Selise Banking App" has NO Scan & Pay frames.** Checked the whole
  "Build" page (`270:28717`): only the nav's "Button - Scan and pay" (48×52)
  repeated inside nav frames. No My QR, camera, amount, review, OTP or done
  frames. The prototype is the only source. If frames are added later, Figma wins.
- Existing app code: `lib/features/transfer/qr_scanner.dart` (old light-theme
  scanner with `mobile_scanner`, a "no camera" fallback, `sampleQr`), packages
  `mobile_scanner ^7.4.2`, `qr_flutter ^4.1.0`, `lottie` already in `pubspec.yaml`,
  `NSCameraUsageDescription` already in `ios/Runner/Info.plist`.

## How the prototype opens it (important)

- The nav **Scan** button (`#scanb`) does NOT open a flow directly. It makes the
  tab active and shows the **QR page** (`#qr`, "Scan & Pay") as a full tab page
  (class `qrpage`), with the tab bar still visible. It also says "Opens Scan & Pay".
- The QR page has a segmented control **My QR | Scan QR**. Tapping **Scan QR**
  slides the pill, waits 260 ms, then opens the full-screen scanner (`#scanv`).
- So the real flow is: Scan button → **My QR page** → Scan QR → camera → pay.
- In the Flutter app today `frost_nav.dart` calls `onTap('Scan & Pay')` and
  `home_frost.dart` `_open` shows a toast. We replace that.

## Flow (from the prototype), screen by screen

### 1. My QR page (`#qr`, "Scan & Pay")
Header "Scan & Pay" + subtitle "Swipe to receive into another account", history
button (top right). Segment **My QR / Scan QR**. A horizontal carousel of the
user's **3 accounts' QR codes** (Smart Savers 1209 4400 4135, NCC Savers
1209 4400 0009, Current Account 1209 4400 7720; each with its own gradient
`#6A63D6→#2C2A78`, `#A8445F→#4D1222`, `#C0904F→#5E3F1A`), centre card full size,
sides scaled 72% and faded (spacing 214, card 258 wide), arrows, dots, drag with
inertia (420 ms cubic ease, rubber band 0.3 at ends). Under it the account name
and "NCC · A/C 1209 …". Actions: **Copy link, Share, Save** (toasts: "Link
copied", "Share sheet opens", "QR saved to Photos"), and a row **Generate QR
with amount** ("Ask for a fixed amount, like a bill split", toast "Opens QR with
amount"). The QR is a seeded pseudo QR (circles, 25×25, 3 finder squares) with
the user's initials badge ("MA") in the middle.
**History** sheet: list of events, e.g. "Salman Desh added as a beneficiary",
"Fund transferred to Salman Desh − ৳ 500.00"; new payments are prepended.

### 2. Scanner (`#scanv`, "Scan QR")
Black camera area (fake gradient in the prototype), dark shade, status bar,
top bar: close (X), title "Scan QR", help. Square frame 250×250 radius 28 with
4 corner brackets in `#9DB8FF`, a scan line moving up/down, outside the frame
dimmed 45%. Tip "Point at a Bangla QR or merchant code". Bottom tools:
**Flash** (toggle, white when on), **Gallery**, **My QR** (closes scanner back to
the QR page). Demo: a fake Starbucks QR sits in the frame; after **2.4 s** it
"detects": corners turn green `#6EE7A8`, line fades, tip "Code found"; after
380 ms the pay sheet rises. **Gallery** triggers detection at once. Close (X)
or My QR → back to the QR page (segment returns to My QR).

### 3. Pay merchant sheet (`#paysh`, bottom sheet over the camera)
Merchant: logo circle (cup icon, green `#00704A`, verified tick), **Starbucks**,
"Gulshan 2, Dhaka". "Enter amount" with ৳ prefix and a text input (digits and one
dot, max 9 chars, keyboard opens at once). Quick chips **250 / 500 / 1,000 / 2,000**
fill the amount. A **Pay from** pill (account icon, name, ••last4, chevron),
default = the account that was showing in My QR. Button **Pay** (disabled, grey)
→ **Pay ৳ 1,500.00** once the amount > 0. X cancels and closes the whole scanner.

### 4. Pay from sheet (`sAccTabs`, `sAccList`)
Title "Pay from"; hint "Choose which account pays Starbucks." (with amount:
"Paying ৳X to Starbucks."). Segment **Accounts / Cards**; rows: icon, name,
••last4 · type, balance; the selected row has the blue edge. If amount > balance
the row says "Low balance" in red (`#FF9A9A`) (still selectable in the prototype).
Cards tab footnote "*Card payments may have additional fees." (no fee is
calculated). Tapping a row picks it and closes after 220 ms. Dim tap closes.
Demo sources: 3 accounts with balances ৳20,00,000 / ৳3,45,000 / ৳1,28,500
(Savings, Savings, Current) + Prepaid VISA ••8080 ৳12,400 + Master Card ••3456
৳69,800.

### 5. OTP sheet (`sotp`, `stmr`, `sfid`, `ssug`)
"Confirm it's you"; hint "Enter the code sent to 018••••••26 to pay ৳X to
Starbucks."; 6 boxes; "Expires in 01:59" counting down (loops back to 01:59, no
real expiry); **Resend** (toast "Code resent", timer reset); **Use Face ID
instead** (toast "Verified with Face ID", pays after 300 ms); a "From Messages
461084" suggestion that types the code (70 ms per digit), turns the boxes green,
pays after 450 ms. The prototype is the same as Fund Transfer's old OTP.
**User decision overrides:** use the app's shared verify sheet instead: dummy SMS
banner, code fills by itself, then hold-to-send ring (Face ID alternative).

### 6. Done (`#paydone`)
"Payment successful", big "৳ 1,500.00", "to Starbucks · Gulshan 2", rows
**From** (account ••last4), **Reference** ("QR" + last 8 digits of unix time),
**Date** ("29 Nov 2026, 03:40 PM"), buttons **Share receipt** (toast) and **Done**.
Done closes it, adds "Paid Starbucks · Just now · <account> · − ৳ X, QR payment"
to the QR page's history, toast "Payment added to history".
**User decision overrides:** success animation = the bundled Lottie (reuse
`FrostDoneStep`).

### Limits, validations, edge cases noted
- No per-transaction limit, no fee, no balance block in the prototype
  (only the red "Low balance" label). Amount is decimal (paisa) with `fmt` =
  Indian grouping, 2 decimals; the rest of the frost kit uses whole taka.
- One merchant only (Starbucks). No QR parsing in the prototype; the "parse"
  step is the fake detect. No "invalid QR", "unsupported QR", camera-denied,
  expired-QR or static-vs-dynamic (amount in QR) cases exist.
- Scanner close during OTP/pay sheet closes everything and resets (amount,
  sheets, timers).

## Entry point (strictly as the HTML)

The nav's **Scan** button. As in the prototype it is a **tab page**: tapping Scan
makes Scan the active tab and shows the My QR page in place of Home, with the
tab bar still visible (More opens over it as usual; Home returns). The scanner
and everything after it are full-screen over it. A Home quick-action card never
opens a flow directly. Tab bar, wheel and panel frame are not changed: only the
page behind the bar swaps (`home_frost.dart`).

## Reuse (do not rebuild)

`FrostFlowShell`, `FrostCta` (blue `#9DB8FF`, ink `#0A1440`), `FrostTrailChip`;
`showFrostVerifySheet` (SMS banner, auto-fill, hold ring, Face ID);
`FrostDoneStep` (Lottie; From/Reference/Date rows, Share + Done);
`showSendFromSheet` / `FrostAccount` for "Pay from" (accounts + cards tabs,
low-balance); `fmtTaka`, `takaInWords`; the Add Money page as the template for
a flow page with `open()` transition. Old `qr_scanner.dart` is the template for
the `mobile_scanner` controller, error → "no camera" fallback and `sampleQr`;
do not change it (Prime NOW screens use it).
Generalise only where needed, and never change Fund Transfer, Bill Payment or
Add Money behaviour.

## Build new (files under `lib/features/scan/frost/`)

- `frost_scan_page.dart`: `FrostScanPage.open`, step state (qr → scanner → pay → verify → done).
- `frost_scan_qr_step.dart`: My QR page: header, segment, carousel, tools, history button.
- `frost_scan_carousel.dart` (+ `frost_scan_qr_art.dart`): the QR carousel and the
  seeded QR painter (`qr_flutter` can draw a real QR; the prototype look is dotted).
- `frost_scan_camera_step.dart`: camera + frame, corners, scan line, tools, tip;
  real camera (`mobile_scanner`) with fake-detect fallback.
- `frost_scan_pay_sheet.dart`: merchant, amount input/keypad, chips, Pay from pill, Pay button.
- `frost_scan_history_sheet.dart`: history list (+ new payment).
- `frost_scan_data.dart`: demo accounts (reuse), merchant (Starbucks, Gulshan 2),
  quick chips, history seed. Marked demo.
- Maybe `frost_scan_parse.dart`: QR payload → merchant (Bangla QR / sample).
Edit only `home_frost.dart` (`_open`) for routing.

## Decisions to keep

OTP: dummy SMS banner, code auto-fills, hold to send. Primary button `#9DB8FF`,
ink `#0A1440`. Checkboxes (if any) not switches, same blue. Dark only. Urbanist.
Bank name from `Brand.bank` (no "NCC" literal in "NCC · A/C …"; use the brand).
Demo data clearly demo. Bundled Lottie for success. Tab bar, wheel and panel
frame unchanged.

## Milestones

| # | Milestone | Status |
|---|---|---|
| 0 | Plan saved; prototype read; Figma checked (no frames) | done |
| 1 | Scan tab swaps Home for a My QR page with header only (tab bar stays, Home returns) | done, simulator-checked, pill moves |
| 2 | My QR page: header, segment, 3-account carousel (drag, arrows, dots), actions as toasts | done, simulator-checked (swipe works; arrows, toasts, History sheet, edge/rubber-band not exercised) |
| 3 | Scanner screen with fake camera and demo QR: frame, corners, scan line, tools, auto-detect after 2.4 s, close / My QR | done, simulator-checked (scan line, detect to green, X close; Flash, Gallery, My QR tool not tapped) |
| 4 | Pay sheet: Starbucks, amount (keypad or field), chips, Pay button states | done, simulator-checked (sheet rises on detect, chip fills amount, Pay-from pill opens the shared sheet); typing on the system keyboard, X, and the Pay button label with an amount not seen |
| 5 | Pay-from sheet (reuse), Low balance label, cards footnote | done, simulator-checked (title, hint, Cards tab and footnote); Low balance row and picking a row not exercised |
| 6 | Verify (shared sheet) + Done (Lottie) + history entry | done, simulator-checked end to end (Pay → SMS banner + code → hold → Done → History shows "Paid Starbucks") |
| 7 | Real camera via `mobile_scanner` (confirmed wanted); permission-denied / no-camera falls back to the fake scanner and Gallery | built; simulator (no camera) falls back to the demo and finds the code; real camera NOT tested (needs a device) |
| 8 | Simulator pass (iPhone 17 Pro): Scan → Scan QR → detect → 1,000 → Pay from → Verify → Done → History | done in pieces during M1–M7 (full run Scan → detect → ৳1,000 → Verify → Done → History seen); not run: arrows, toasts, Flash, Gallery, My QR tool, picking a Pay-from row, low balance, back-navigation, keyboard typing |

Each milestone leaves the app working (Scan shows a toast until M1 lands).

## Later / cut for now

Generate QR with amount, Copy link / Share / Save (toasts), Share receipt,
Help, Flash on a real device, Gallery image decode, real QR parsing for Bangla QR
(EMVCo) and multiple merchants, real limits, receipts, widget tests.

## Decisions from the user (answer: "strictly follow the HTML flow")

- Presentation: My QR is a tab page with the tab bar visible; Scan is the active tab.
- Scan button → My QR page → **Scan QR** segment → scanner. No shortcut to the camera.
- Amount: text field with the system keyboard, digits + one dot, max 9 chars,
  decimals (paisa) shown as `৳ 1,500.00`; chips 250 / 500 / 1,000 / 2,000.
- One demo merchant: Starbucks, Gulshan 2. No limit, no fee; "Low balance" is only a
  red label. No invalid-QR / denied screens beyond what the HTML has.
- Scanner on the simulator: the HTML's fake camera with the demo QR, auto-detect
  after 2.4 s, Gallery detects at once. (Real `mobile_scanner` is optional, later.)
- Still kept from earlier user decisions: shared verify sheet (SMS banner, auto-fill,
  hold-to-send), Lottie done, `#9DB8FF` / `#0A1440`, `Brand.bank` instead of "NCC".

## Answered (later)

- Real camera via `mobile_scanner` on devices (M7): **yes, build it**. The fake
  scanner stays as the simulator / no-camera fallback.
- "NCC · A/C …" under the QR becomes `Brand.bank`: **yes**.

## Open questions

None left.

## Note after M1

The nav's blue active pill now moves to Scan (label "Scan", ink icon) and back to
Home, animated 320 ms (`FrostNav.scanActive`). Closed pill width is unchanged;
the open panel (More) is untouched.

## Note after M2

Files: `frost_scan_page.dart`, `frost_scan_carousel.dart`, `frost_scan_qr_art.dart`
(port of the prototype's seeded QR), `frost_scan_data.dart`. Not copied from the
HTML: the moving "silk" glow behind the header, and the glass tile's real
backdrop blur / inset shadows (approximated with gradients). "Scan QR" segment
slides the pill, then toasts "Scanner opens here" until M3. Account 2's name is
"{bank} Savers" (from `Brand.bank`).

## Note after M3

`frost_scan_camera_step.dart`: full-screen route (covers the nav), opened 260 ms
after the Scan QR pill lands; closing returns the pill to My QR. `onFound` is
called 380 ms after the corners turn green and does nothing yet (M4 opens the pay
sheet there). Not exact vs HTML: the fake camera's blur is a Flutter blur of
gradients; the QR's 0.4px blur is skipped.

## Note after M4

`frost_scan_pay_sheet.dart`, wired in `frost_scan_camera_step.dart`: the sheet
slides up (450 ms, cubic .3/1.15/.5/1) as the code is found and the keyboard
opens 300 ms later. "Pay from" already opens the shared `showSendFromSheet`, but
that sheet still says "Send from" / "Sending ৳X including fee": M5 must give it
a Scan & Pay wording ("Pay from", "Choose which account pays Starbucks." /
"Paying ৳X to Starbucks.", Cards footnote "*Card payments may have additional
fees.") without changing Fund Transfer. The shared accounts are 2 (Smart Savers,
{bank} Kotipoti), not the HTML's 3 + 2 cards; the Pay-from pill swatch is a
fixed gradient. Pay shows a toast until M6.

## Note after M5

`showSendFromSheet` got three optional parameters (`title`, `hint`, `cardsNote`);
the defaults are Fund Transfer's wording, so Fund Transfer and Bill Payment are
unchanged. Scan & Pay passes "Pay from" / "Paying ৳1,000.00 to Starbucks." (or
"Choose which account pays Starbucks.") / "*Card payments may have additional
fees.". Differences kept from the shared sheet: 2 accounts + 2 cards, whole-taka
balances, the "short" (low balance) marking is the shared sheet's own style, and
the pill swatch does not take the chosen account's colour.

## Note after M6

Pay → `showFrostVerifySheet` (shared) → the scanner pops with a `FrostScanReceipt`
→ `FrostScanDoneStep` (Lottie, From / Reference / Date, Share receipt toast,
Done) → on Done the payment is added to the History sheet
(`frost_scan_history_sheet.dart`) and a toast says "Payment added to history".
History is in memory only (resets on app restart). Differences from the HTML:
the done screen is a separate full-screen route (the HTML overlays it); the
amount is double (paisa) while Add Money and Transfer use whole taka.

## Note after M7

`MobileScanner` (QR only) sits over the fake camera; any readable QR counts as
"found" and opens the same Starbucks pay sheet (no payload parsing: the HTML has
none). While the real camera runs, the 2.4 s auto-detect and the demo QR card are
off. Flash toggles the torch on a device. Gallery still just "finds" the demo
code (no image decode). Info.plist's camera text still says "Prime NOW" (not
changed; it is brand text for the user to decide).

## Note: nav taps from the open More panel

With the services panel open, Home and Scan now switch the tab and close the
panel in one tap (`frost_nav.dart`: both buttons call `onTap` then `_close()`).
Closed-panel behaviour is unchanged. Checked on the simulator: More → Scan shows
My QR, More → Home (from Scan) shows Home, pill follows.

## Note: Scan QR is the default tab (user request)

The segment order is now **Scan QR | My QR**. Tapping the nav's Scan opens the
scanner straight away (Scan QR is the default); closing it (X or the "My QR" tool)
lands on the My QR page with the pill on My QR; tapping Scan QR there opens the
scanner again. This replaces the HTML's My QR-first order, on the user's request.

## Note: scanner bottom buttons redesigned (user sketch)

No tabs inside the scanner (the bottom My QR button does that job). The bottom
tools sit in a centred block 2/3 of the screen wide: Flash and Gallery as two
glass pills (icon + label, 52 tall) side by side, My QR as one full-width pill
under them, 10pt gaps. Flash turns white with dark ink when on.

## Note: action buttons are white app-wide (user request)

Replaces the earlier "primary button blue #9DB8FF" decision. `FrostCta` is always
the white pill now (its `blue` flag is kept but ignored), and the Done buttons
(Fund Transfer, Bill Payment, Add Money, Scan & Pay) and the Scan & Pay "Pay"
button use the same white (`PNFrost.text`, ink `#0B1230`). Blue stays for the tab
bar pill, segments, checkboxes and selection highlights.

## Note: scanner layout (latest, user request)

Supersedes the two notes above about the scanner. The scanner shows the glass
Scan QR | My QR tabs under its header (My QR goes back to the My QR page). At the
bottom: Flash as a glass circle with its label on the left (48pt in), Gallery the
same on the right. No My QR button at the bottom. The tabs are frosted glass with
a soft, low-white pill (`frost_scan_segment.dart`).
