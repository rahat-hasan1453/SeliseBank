# Bill Payment: adoption plan (frost UI)

Spec: `bill.html`, `bill.css`, `bill.js`, `biller-logos/` (from the prototype `#bill`).
Code: `lib/features/bills/frost/`. Reuses the Fund Transfer kit
(`FrostFlowShell`, `FrostTrailChip`, `FrostCta`, `showSendFromSheet`,
`showFrostVerifySheet`, `fmtTaka`, `takaInWords`, accounts, success.json).
Fund Transfer files are untouched.

| # | Milestone | Status |
|---|---|---|
| 0 | Logos in `assets/bill_frost/`, data (`frost_bill_data.dart`) | done |
| 1 | Biller step: categories, search, Saved bills, list | done |
| 2 | Details: pay from, period, customer, mobile, remarks, schedule + Information overview sheet | done |
| 3 | Amount (fetched bill, late fee, in words) | done |
| 4 | Review (+ View more details) | done |
| 5 | Verify (shared sheet: SMS, auto-fill, hold) + Done (Save this bill checkbox) | done |
| 6 | Hook: `Bill pay` / `Payments` in `home_frost.dart` `_open` | done |
| 7 | Simulator pass (Gas saved bill + Electricity: biller → details → info sheet → amount → review → OTP auto-fill → hold → done) | done; fixed info-sheet overflow |

## Placeholder / demo
- Biller list, saved bills, customer name/address, bill amount (derived from the customer number), 5% late fee for the earlier period.
- Non-logo billers show coloured initials.
- Schedule payment, Share, Download, "Save this bill": toast / local state only.
- Customer number "Where to find it" is a toast.
- Uses the old `bills/` logic: not reused (the prototype logic was self-contained).

## Untested / known
- Water, Internet \& TV, Search (typed), Schedule + Remarks chips, "View more details", Cards tab, insufficient-balance path, Sep period (surcharge), Face ID.
- Send-from sheet still says "Send from / money leaves" (shared with Fund Transfer; not changed).
- With 4 trail chips the dashed "Review" chip is clipped at the right edge (the list scrolls; same widget as Fund Transfer).
- Not compared pixel-by-pixel with a Figma frame (none exists for Bill pay; matched against the prototype CSS by eye).
