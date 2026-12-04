/// Every word of the frost FD / DPS screens. One place, so the tone stays the
/// same (short, plain, no jargon) and a bank can reword it without touching
/// layout code. Amounts and dates are filled in by the screens.
abstract final class SvCopy {
  // ── Home: empty ──
  static const fdTitle = 'Fixed Deposit';
  static const dpsTitle = 'DPS';
  static const fdEmptyHead = 'Put your money to work';
  static const fdEmptySub = 'Lock in a lump sum and earn a steady, guaranteed rate.';
  static const dpsEmptyHead = 'Save a little every month';
  static const dpsEmptySub = 'Pick a goal. We work out the monthly amount and take it for you.';
  static const fdOpen = 'Open a Fixed Deposit';
  static const dpsOpen = 'Start a DPS';
  static const fdOpenAnother = 'Open another FD';
  static const dpsOpenAnother = 'Start another DPS';

  static const fdPerks = [
    ('Guaranteed rate', 'Your rate is fixed on the day you open it.'),
    ('Your choice of payout', 'Take interest every quarter, or let it grow to the end.'),
    ('Plan for your family', 'Add nominees so your savings reach the right people.'),
  ];
  static const dpsPerks = [
    ('Set once, then forget', 'The same amount leaves your account on the day you pick.'),
    ('Reach a goal', 'Tell us the target and when. We do the sums.'),
    ('Earn on every instalment', 'Each payment earns interest until the plan ends.'),
  ];

  // ── Home: list ──
  static const running = 'Running';
  static const finished = 'Matured & closed';
  static const noneRunning = 'Nothing running right now.';
  static const noneFinished = 'No matured or closed plans yet.';
  static const totalSaved = 'Saved so far';
  static const totalDeposited = 'Total deposited';
  static const expectedInterest = 'Expected interest';
  static const nextMaturity = 'Next maturity';
  static const rateTag = 'p.a.';

  // ── Open: FD ──
  static const fdAmountQ = 'How much do you want to deposit?';
  static const fdDurationQ = 'For how long?';
  static const fdChoicesQ = 'A few choices';
  static const payoutQ = 'When should we pay your interest?';
  static const payoutEnd = 'At the end';
  static const payoutEndSub = 'Interest grows with your deposit and is paid at maturity.';
  static const payoutQuarter = 'Every quarter';
  static const payoutQuarterSub = 'Interest is paid into your account each quarter.';
  static const renewTitle = 'Renew at maturity';
  static const renewSub = 'Your plan starts again for the same duration.';
  static const taxTitle = 'Tax return (optional)';
  static const taxSub = 'A tax return on file lowers the tax on your interest.';
  static const taxUpload = 'Attach a file';
  static const taxHint = 'PDF, JPG or PNG, up to 3 MB';
  static const taxFile = 'tax-return-2025.pdf';
  static const taxRemove = 'Remove';

  // ── Open: DPS ──
  static const dpsGoalQ = 'How much do you want to save?';
  static const dpsDurationQ = 'By when?';
  static const dpsGoalHint = 'The amount you will have at the end.';
  static const dpsFixedNote = 'Your instalment stays the same for the whole plan. A missed one adds a late fee.';
  static const dpsScheduleQ = 'When should we take it?';
  static const dpsDayQ = 'Pay on this date each month';
  static const dpsAutoTitle = 'Taken automatically';
  static const dpsAutoSub = 'From your account on that date.';

  // ── Open: nominees ──
  static const nomineesQ = 'Who should receive this if something happens to you?';
  static const nomineesSub = 'Choose up to 10 people. Their shares must add up to 100%.';
  static const nomineeAdd = 'Add a new nominee';
  static const nomineeSplit = 'Split equally';
  static const nomineeReset = 'Clear';
  static const nomineeNameHint = 'Full name';
  static const nomineeRelationQ = 'Relation';
  static const nomineeSave = 'Add nominee';
  static const nomineeNone = 'Choose at least one nominee to go on.';
  static String nomineeLeft(int left) => 'Give out the remaining $left% to go on.';
  static String nomineeOver(int over) => 'Shares are $over% over. Bring them down to 100%.';

  // ── Review ──
  static const reviewFd = 'Check your deposit';
  static const reviewDps = 'Check your DPS';
  static const terms = 'I agree to the terms and conditions';
  static const confirm = 'Confirm';
  static String confirmPay(String amt) => 'Confirm and pay $amt';
  static const payLater = 'Save now, pay later';
  static String payLaterNote(String date) => 'We will take your first instalment on $date.';
  static const lowBalance = 'Your account balance is too low. Pick another account or lower the amount.';

  // ── Done ──
  static const fdDone = 'Your Fixed Deposit is open';
  static const dpsDone = 'Your DPS is open';
  static String fdDoneSub(String amt, String rate) => '$amt is now earning $rate p.a.';
  static const dpsDoneSubPaid = 'Your first instalment is paid.';
  static const dpsDoneSubLater = 'Your first instalment will be taken on its due date.';
  static const share = 'Share receipt';
  static const shared = 'Receipt shared';
  static const viewPlan = 'View my plan';
  static const backHome = 'Back to Home';

  // ── Detail ──
  static const closeToday = 'If you close today';
  static const atMaturity = 'At maturity';
  static const interestEarned = 'Interest earned';
  static const edit = 'Change';
  static const closePlan = 'Close plan';
  static const payInstalment = 'Pay instalment';
  static const payNow = 'Pay now';
  static const upcoming = 'Next payment';
  static const history = 'Payments so far';
  static const noHistory = 'No payments yet.';
  static const maturedNote = 'This plan has ended. The money is already in your account.';
  static const closedNote = 'This plan was closed early.';
  static const dueNote = 'Your instalment is due soon. Pay now to keep your plan on track.';
  static const overdueNote = 'You missed an instalment. Pay now to avoid more late fees.';
  static String daysToGo(int d) => d == 1 ? '1 day to go' : '$d days to go';

  // ── Edit payout sheet ──
  static const editPayoutTitle = 'Change how interest is paid';
  static const editNow = 'At maturity now';
  static const editAfter = 'After this change';
  static const editNote = 'This can change the amount you receive when the plan ends.';
  static const editConfirm = 'Save change';
  static const editDone = 'Saved';

  // ── Close ──
  static const closeFdTitle = 'Close Fixed Deposit';
  static const closeDpsTitle = 'Close DPS';
  static String closeWarn(String give) => 'Closing early means you give up about $give of expected interest.';
  static const closeAgree = 'I understand and want to close this plan';
  static const closeConfirm = 'Close plan';
  static const closedTitle = 'Your plan is closed';
  static String closedSub(String amt, String acct) => '$amt is on its way to $acct.';
  static const backToPlans = 'Back to my plans';

  // ── Pay instalment ──
  static const payTitle = 'Pay your instalment';
  static String payLateFee(String fee) => 'Includes a $fee late fee.';
  static const payDone = 'Instalment paid';

  // ── Rates ──
  static const ratesTitle = 'Rates and limits';
  static const ratesSub = 'These rates are indicative. The bank confirms the final rate when you open a plan.';
}
