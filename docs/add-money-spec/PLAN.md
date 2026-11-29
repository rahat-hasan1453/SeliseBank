# Add Money: adoption plan (frost UI)

Goal: build the **Add Money** flow in the Flutter app in the dark frost look,
the same way Fund Transfer and Bill Payment were built. New code goes in
`lib/features/addmoney/frost/`.

## Sources

- Prototype: `alfichy21/Bank` repo, `mtb-neo-home-v22.html`. Add Money is
  service index 2 in the panel list; the flow is screens `m1`–`m5`.
  Extract its CSS/HTML/JS into this folder (like `flow.*`, `bill.*`) before
  coding: `add.css`, `add.html`, `add.js`.
- Figma "Selise Banking App" has no Add Money frames yet (only the "Add Money"
  label inside the Fund transfer section). If the user adds frames, Figma wins.
- Panel design: Figma "more menu" section (`360:8641`).

## Flow (from the prototype)

1. **Saved cards** (`m1`): hero ("Add money"), list of saved cards (VISA/Mastercard
   art, last 4, holder, ⋯ menu with Edit / Delete), empty state, bottom buttons
   **Add card** and **History** (toasts for now). Tap a card to continue.
2. **Amount** (`m2`): "Adding money from" card summary; "Add money to" account
   picker (sheet, 2 demo accounts); big amount with words ("One thousand … taka only");
   quick amounts 1,000 / 10,000 / 20,000 / 50,000; keypad; error
   "Card limit is ৳1,00,000 per top-up" (demo flat limit); **Review** disabled until valid.
3. **Review** (`m3`): from card → to account, total, "Added fees: No charge",
   **Confirm & verify**.
4. **Verify**: dummy SMS banner, OTP auto-fills, hold-to-add ring (Face ID alternative).
5. **Done** (`m5`): Lottie success check.

Trail chips at the top (`VISA ••8080 ✓ · ৳5,000 ✓ · Review`), same as other flows.

## Panel (Add money service)

Options as in the prototype: **VISA ••8080**, **Master ••3456**, **Saved cards**,
**Add card**, plus a "Quick amounts" row (৳500 … ৳10,000). Choosing a card or
quick amount opens the flow (quick amount pre-fills the amount step).
Home "Top up" card opens the panel on Add money; it never opens the flow directly.
Only panel content changes: no change to the tab bar, wheel or panel frame.

## Reuse (do not rebuild)

`FrostFlowShell`, `FrostTrailChip`, `FrostCta`; `frost_amount_step.dart` (keypad);
`frost_review_step.dart`; `frost_verify_sheet.dart`; `frost_done_step.dart`;
`frost_send_from_sheet.dart` (for the "Add money to" picker); money helpers in
`frost_transfer_money.dart` (lakh format, words). Generalise where it helps
without changing Fund Transfer or Bill Payment behaviour.

## Decisions to keep

OTP: dummy SMS banner, code auto-fills, hold to send. Primary button `#9DB8FF`,
ink `#0A1440`. Checkboxes in the same blue. Dark only. Urbanist. Bank name from
`Brand.bank`. Demo data clearly demo. Bundled Lottie for success.

## Milestones

| # | Milestone | Status |
|---|---|---|
| 0 | Plan saved; prototype read straight from the repo (no extract needed) | done |
| 1 | Panel content for Add money + routing in `home_frost.dart` `_open` | done |
| 2 | Saved cards step (card badge, ⋯ menu, empty state) | done |
| 3 | Amount step ("Add money to" sheet, quick amounts, limit error) | done |
| 4 | Review | done |
| 5 | Verify (shared sheet) + Done (Lottie) | done |
| 6 | Simulator pass (iPhone 17 Pro): panel → Saved cards → VISA → Smart Savers → ৳10,000 → Review → OTP + hold → Done | done; side-by-side with Figma not possible (no frames) |

Not exercised on the simulator: ⋯ Edit/Delete menu, empty state, over-limit error,
panel quick-amount / Master chips, back-navigation between steps.

## Later / cut for now

Add card form, History, Edit card (toasts); real card limits; widget tests.

## Open questions

- Is there a Figma design for Add Money? (None found.)
- Home's "Top up" card still opens the Top up service; Add money is reached through the wheel (service "Add money").
- **Card payment** (Pay card bill / Freeze card / Set limits) is a separate service
  with no flow in the prototype; still undecided.
