# SeliseBank: status report (29 Nov 2026)

Branch to use: **`new-ui`** (build and install from here, not `main`).
App: `prime-now/prime-now-main/` (Flutter). Simulator: iPhone 17 Pro.

## What's in `new-ui`

A dark "frost" redesign of the Prime NOW app, built for a white-label bank.

| Area | Status | Where |
|---|---|---|
| Home (dark frost, tilted My Cards, balance pager) | Done | `lib/features/home/` |
| Bottom nav + services panel (arc, search, grabber) | Done (Shams' version is final) | `home/frost_nav.dart`, `frost_nav_glyphs.dart` |
| Fund Transfer (Who → Amount → Review → Verify → Done) | Done | `lib/features/transfer/frost/` |
| Bill Payment (Pick → Details → Amount/Review → Done) | Done | `lib/features/bills/frost/` |
| Add Money (cards, amount, review, done) | Done | `lib/features/addmoney/frost/` |
| Scan & Pay (Scan QR, My QR, pay sheet, history) | Done | `lib/features/scan/frost/` |
| White action buttons app-wide | Done | design system |
| Recharge and the other services (Cards, FDR, DPS, Loan, Statements, Cheque) | Panel only, "coming soon" | `home/frost_nav.dart` |
| Other screens (Settings, Profile…) | Still the old look | — |

All data is demo data. No real backend.

## Who did what

- **Rahat:** Home, Fund Transfer, Bill Payment, Add Money, Scan & Pay, white buttons.
- **Shams (alfichy21):** the new bottom nav built from the HTML spec, the tilted My Cards style with the "Change widget view" sheet, and tap-outside to close overlays.
- Shams' Nav, My Cards and overlay behaviour are **final**. They were merged into `new-ui` (commit `04a7741`).

## How the pieces connect

- Home cards (Fund Transfer, Payments, Top up, Card payment, More) open the services panel on their service.
- Panel options start the flows: My Bank Accounts → Transfer, Electricity/Gas/Water/Internet → Bill, VISA/Master/quick amounts → Add Money.
- The Scan tab shows the Scan & Pay page, and the nav's active pill follows it. The Home tab switches back.
- Routing lives in `home/home_frost.dart` (`_onCard`, `_open`).

## Checked on 29 Nov 2026

- `flutter analyze`: 0 errors, 0 warnings.
- `flutter test`: 986 passed, 13 failed. The same 13 fail on `new-ui` before the merge, so none came from it. They are mostly golden images in `first_time_home_test`, plus `feedback_test`, `savings_flow_test` and `dashboard_test`.
- iPhone 17 Pro simulator, walked through: Home → Fund Transfer → My Bank Accounts → Sonia → ৳10,000 → Review → OTP → hold to send → Done. Also Home → Payments → Electricity → DPDC Postpaid (as far as Bill details), the Scan tab and back, and More → Add Money → VISA ··8080.
- Not walked end to end after the merge: Bill to the final step, Add Money to Done, and the Scan pay flow.

## Known gaps

1. 13 failing tests (above) need fixing or re-baselining.
2. "Top up" on Home opens **Recharge**, not Add Money (Shams' design). Add Money is reached via More.
3. Recharge has no flow yet, and the other services say "coming soon".
4. Settings still shows the old light/Colorful theme toggle (the app is dark only).
5. Other screens are not yet moved to the frost look.
6. `CLAUDE.md` is older than this work. It does not yet describe Transfer, Bill, Add Money, Scan & Pay or the new nav.

## How the two of you work on it

- `new-ui` is the shared branch. Pull before you start (`git pull --rebase origin new-ui`).
- Work on your own feature branch and merge into `new-ui` through a pull request.
- If two people changed the same feature, the Figma file decides. Shams' Nav, My Cards and overlays win over older versions.
- Don't commit `test/failures/`, `builds/`, `.DS_Store` or `.claude/`.
- When `pubspec.lock` conflicts, fix `pubspec.yaml`, then run `flutter pub get`.

## Run it

```bash
cd prime-now/prime-now-main
flutter pub get
flutter run -d "iPhone 17 Pro"
```

Figma: *Selise Banking App* (`KWOWwnr7g2wo2UnqQRxsFW`). Flow specs: `docs/fund-transfer-spec/`, `docs/bill-payment-spec/`, `docs/add-money-spec/`, `docs/scan-pay-spec/`.
