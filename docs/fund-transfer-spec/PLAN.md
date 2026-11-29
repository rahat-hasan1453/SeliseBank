# Fund Transfer: adoption plan (frost UI)

Goal: finish the **Fund Transfer · My bank accounts** flow in the Flutter app,
in the new dark frost look, with the least rework.

## Sources (use these, don't re-read Figma or the 257 KB HTML)

- Figma: *Selise Banking App*, section **Fund transfer**, node `336:5449`
  (11 screens, `07` Who → `17` Done). Overview image:
  `figma-fund-transfer-all.png` in this folder.
- Prototype (extracted from `alfichy21/Bank`, `mtb-neo-home-v22.html`):
  - `flow.css`: exact sizes, colours, radii and timings for the flow
  - `flow.html`: the markup of every step
  - `flow.js`: the step logic, demo data, OTP, hold ring
- Use the HTML for **measurements and logic**. If it disagrees with Figma, Figma wins.

## Rules

- **Reuse the existing logic** in `lib/features/transfer/` (`TransferFlow`,
  lookup, `transfer_data.dart`, the keypad). Add a new frost UI layer on top;
  do not rewrite the old screens.
- Our extra steps stay: Which bank? / Name / Speed (only on the **Other banks**
  path). No Figma frames exist for them; design them in the frost style later.
- Amount, Send from, note and schedule live on **one** screen (no separate Note step).
- Verify: a dummy SMS banner appears ~1.5 s after the sheet opens, the 6 OTP
  boxes fill by themselves, then the ring unlocks → hold ~1 s to send.
  Face ID (`local_auth`) is the alternative.
- Trail chips at the top (`Sonia ✓ · ৳10,000 ✓ · Review`); tapping one goes back.

## Milestones (each leaves the app working)

| # | Milestone | Status |
|---|---|---|
| 0 | Save plan and spec (this folder) | done |
| 1 | Flow shell (app bar, trail chips, background) + nav hook (Fund Transfer opens it) | done |
| 2 | Who + Account found | done |
| 3 | How much? (amount, keypad, Send from sheet, note, schedule) | done (Schedule = toast) |
| 4 | Review | done |
| 5 | Verify (dummy SMS, auto-fill, hold ring) + Done | done |
| 6 | One simulator pass through the whole flow, then fixes | first pass done; compare with Figma side by side still open |

## Later / cut for now

- Other banks path restyle (bank list, name, speed)
- Schedule transfer, Download, Share: toast only
- Cards tab in *Send from*: demo data
- Widget tests

## Order for other flows (after Fund Transfer)

Bill Payment → Add Money + Recharge → Scan & Pay (same shared kit).
