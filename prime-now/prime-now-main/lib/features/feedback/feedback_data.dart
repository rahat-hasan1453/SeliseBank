import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../brand/brand_config.dart';

/// Feedback & Support: the customer submits feedback or a complaint, then
/// sees what they submitted. No thread: the bank doesn't reply in the app.
/// Mocked until the support API.

/// Lost card or fraud: the 24/7 line (to come from the bank).
const fraudHotline = '$kBrandHotline';

/// What can be attached: one image, up to 5 MB (the live app's rules).
const attachTypes = ['jpg', 'jpeg', 'jpe', 'png', 'heic', 'heif', 'webp', 'gif', 'bmp', 'tif', 'tiff', 'avif'];
const attachMaxMb = 5;

/// What the customer describes: 5 to 255 characters.
const describeMin = 5;
const describeMax = 255;

/// A file the customer picked.
typedef Attachment = ({String name, double mb});

/// Why [a] can't be attached, or null when it can. The types aren't listed
/// in the UI; a file that fails says why.
String? attachmentError(Attachment a) {
  final dot = a.name.lastIndexOf('.');
  final ext = dot < 0 ? '' : a.name.substring(dot + 1).toLowerCase();
  if (!attachTypes.contains(ext)) return 'That file isn’t an image. Pick a photo or a screenshot.';
  if (a.mb > attachMaxMb) return 'That image is over $attachMaxMb MB. Pick a smaller one.';
  return null;
}

/// "1.2 MB".
String sizeLine(double mb) => '${mb.toStringAsFixed(1)} MB';

enum SubmissionKind {
  complaint('Complaint', 'CM', 'Raise a complaint', 'A formal complaint, tracked'),
  feedback('Feedback', 'FB', 'Share feedback', 'An idea or an opinion');

  const SubmissionKind(this.label, this.prefix, this.action, this.line);
  final String label;

  /// The ID's prefix: CM…, FB….
  final String prefix;

  /// The hub row's title and line.
  final String action;
  final String line;

  /// MOCK until the bank sends the real lists.
  List<String> get categories => switch (this) {
    complaint => complaintTree.keys.toList(),
    feedback => feedbackCategories,
  };

  String get describeQuestion => this == complaint ? 'Tell us what happened' : 'Tell us more';
}

/// MOCK: complaint categories → sub-categories → reasons, until the bank
/// sends the real tree.
const complaintTree = <String, Map<String, List<String>>>{
  'FD or DPS': {
    'Fixed deposit': ['Interest not added', 'Wrong maturity amount', 'Couldn’t close early', 'Something else'],
    'DPS': ['Instalment not deducted', 'Deducted twice', 'Wrong interest rate', 'Something else'],
    'Certificate': ['Not received', 'Details are wrong', 'Something else'],
  },
  'Payment or Bill Issues': {
    'Electricity bill': [
      'Money deducted, bill not paid',
      'Paid twice',
      'Wrong amount charged',
      'Token not received (prepaid)',
      'Something else',
    ],
    'Gas bill': ['Money deducted, bill not paid', 'Paid twice', 'Wrong amount charged', 'Something else'],
    'Internet': ['Money deducted, bill not paid', 'Paid twice', 'Wrong amount charged', 'Something else'],
    'Mobile top up': ['Money deducted, no top up', 'Wrong number topped up', 'Wrong amount', 'Something else'],
  },
  'Add Money (From MFS)': {
    'bKash': ['Debited, balance not added', 'Added twice', 'Wrong amount added', 'Something else'],
    'Nagad': ['Debited, balance not added', 'Added twice', 'Wrong amount added', 'Something else'],
    'Rocket': ['Debited, balance not added', 'Wrong amount added', 'Something else'],
  },
  'Fund Transfer': {
    'To a bank account': ['Debited, not received', 'Sent to the wrong account', 'Delayed', 'Something else'],
    'To bKash or Nagad': ['Debited, not received', 'Sent to the wrong number', 'Something else'],
    'Within $kBrandBank': ['Debited, not received', 'Sent to the wrong account', 'Something else'],
  },
  'Card': {
    'Debit card': ['Card blocked', 'Charged twice', 'Transaction declined', 'Card not received', 'Something else'],
    'Card PIN': ['PIN not working', 'Didn’t get the PIN', 'Something else'],
  },
  'Account': {
    'Statement': ['Statement is wrong', 'Couldn’t download it', 'Something else'],
    'Charges and fees': ['Charged a fee I didn’t expect', 'Charged twice', 'Something else'],
    'Account details': ['Name or details are wrong', 'Couldn’t update them', 'Something else'],
  },
  'Other': {
    'Branch or service': ['Long wait', 'Staff behaviour', 'Something else'],
    'Something else': ['Something else'],
  },
};

/// MOCK until the bank sends the real list.
const feedbackCategories = [
  'FD or DPS',
  'Payment or Bill Issues',
  'Add Money',
  'Fund Transfer',
  'App experience',
  'Other',
];

/// One feedback or complaint, as submitted. The status is the bank's own
/// string, shown as is (today always "Submitted").
class Submission {
  const Submission({
    required this.id,
    required this.kind,
    required this.category,
    required this.text,
    required this.created,
    this.sub,
    this.reason,
    this.attachment,
    this.status = 'Submitted',
  });

  final String id;
  final SubmissionKind kind;
  final String category;

  /// Complaints only.
  final String? sub;
  final String? reason;
  final String text;
  final Attachment? attachment;
  final DateTime created;
  final String status;
}

/// "d MMM": "13 Oct".
String dayMonthShort(DateTime d) {
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${d.day} ${m[d.month - 1]}';
}

/// "20 Aug, 13:21".
String submittedLine(DateTime d) =>
    '${dayMonthShort(d)}, ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// What the Medium widget shows: the first that applies (see
/// [FeedbackBook.card]).
enum FeedbackCard { afterFlow, latest, empty }

/// The flows that can ask "Just used …?", and where each lands: Share
/// feedback's category, and a complaint's category (and sub-category).
const flowCategories = <String, ({String feedback, String complaint, String? sub})>{
  'Transfer': (feedback: 'Fund Transfer', complaint: 'Fund Transfer', sub: null),
  'Add Money': (feedback: 'Add Money', complaint: 'Add Money (From MFS)', sub: null),
  'Bill pay': (feedback: 'Payment or Bill Issues', complaint: 'Payment or Bill Issues', sub: null),
  'Top up': (feedback: 'Payment or Bill Issues', complaint: 'Payment or Bill Issues', sub: 'Mobile top up'),
  'Open savings': (feedback: 'FD or DPS', complaint: 'FD or DPS', sub: null),
};

/// The customer's submissions (mock, in memory).
class FeedbackBook extends ChangeNotifier {
  FeedbackBook({bool demo = true, this.clock}) {
    if (demo) submissions.addAll(mockSubmissions);
  }

  /// Now, for new IDs and the widget's windows (tests fix it).
  final DateTime Function()? clock;
  DateTime get now => clock?.call() ?? DateTime.now();
  final submissions = <Submission>[];

  /// One kind, newest first.
  List<Submission> of(SubmissionKind kind) =>
      submissions.where((s) => s.kind == kind).toList()..sort((a, b) => b.created.compareTo(a.created));

  /// Every submission, newest first.
  List<Submission> get ordered => [...submissions]..sort((a, b) => b.created.compareTo(a.created));

  Submission? byId(String id) => submissions.where((s) => s.id == id).firstOrNull;

  var _seq = 0;

  /// 12 digits after the prefix, like the live app's (mock).
  String _newId(SubmissionKind kind) {
    final r = Random(now.microsecondsSinceEpoch + _seq++);
    return '${kind.prefix}${List.generate(12, (i) => r.nextInt(10)).join()}';
  }

  Submission submit({
    required SubmissionKind kind,
    required String category,
    required String text,
    String? sub,
    String? reason,
    Attachment? attachment,
  }) {
    final s = Submission(
      id: _newId(kind),
      kind: kind,
      category: category,
      sub: sub,
      reason: reason,
      text: text.trim(),
      attachment: attachment,
      created: now,
    );
    submissions.add(s);
    notifyListeners();
    return s;
  }

  // ── The widget: the after-a-flow card, which card ──

  bool _within(DateTime d, Duration window) {
    final gap = now.difference(d);
    return !gap.isNegative && gap < window;
  }

  /// The last flow finished (from its success screen).
  ({String feature, DateTime at})? lastCompleted;

  /// When each feature's card was last answered or dismissed.
  final _handled = <String, DateTime>{};

  /// A flow's success screen calls this ("Transfer").
  void noteCompleted(String feature) {
    lastCompleted = (feature: feature, at: now);
    notifyListeners();
  }

  /// The card's ×, or either of its buttons: not again for this feature for
  /// 30 days.
  void dismissCheck() {
    if (lastCompleted case final c?) _handled[c.feature] = now;
    lastCompleted = null;
    notifyListeners();
  }

  /// "Just used Transfer?": within 30 minutes of finishing it, once per
  /// feature per 30 days.
  String? get justUsed {
    final c = lastCompleted;
    if (c == null || !flowCategories.containsKey(c.feature) || !_within(c.at, const Duration(minutes: 30))) {
      return null;
    }
    if (_handled[c.feature] case final d? when _within(d, const Duration(days: 30))) return null;
    return c.feature;
  }

  /// Dev (Profile): show this state whatever applies. Empty also hides the
  /// submissions on S and L.
  FeedbackCard? forced;
  void force(FeedbackCard? c) {
    forced = c;
    notifyListeners();
  }

  /// What the widget lists: newest first (none when forced empty).
  List<Submission> get shown => forced == FeedbackCard.empty ? const [] : ordered;

  /// The Medium widget's card: just after a flow, then the latest
  /// submission, then the default.
  FeedbackCard get card {
    if (forced case final f?) return f == FeedbackCard.latest && submissions.isEmpty ? FeedbackCard.empty : f;
    if (justUsed != null) return FeedbackCard.afterFlow;
    return submissions.isEmpty ? FeedbackCard.empty : FeedbackCard.latest;
  }
}

/// The app's submissions (mock, in memory).
final feedbackBook = FeedbackBook();

/// The live app's examples (mock), all Submitted.
final mockSubmissions = <Submission>[
  Submission(
    id: 'CM739142718493',
    kind: SubmissionKind.complaint,
    category: 'FD or DPS',
    sub: 'Fixed deposit',
    reason: 'Interest not added',
    text: 'My FD matured on 18 Aug but the interest wasn’t added to my account.',
    created: DateTime(2026, 8, 20, 13, 21),
  ),
  Submission(
    id: 'CM387081497916',
    kind: SubmissionKind.complaint,
    category: 'Payment or Bill Issues',
    sub: 'Electricity bill',
    reason: 'Money deducted, bill not paid',
    text: 'Paid my DPDC bill of ৳2,410 and the money was deducted, but the bill still shows as due.',
    attachment: (name: 'Screenshot.png', mb: 1.2),
    created: DateTime(2026, 8, 13, 6, 38),
  ),
  Submission(
    id: 'CM027543581446',
    kind: SubmissionKind.complaint,
    category: 'Payment or Bill Issues',
    sub: 'Internet',
    reason: 'Paid twice',
    text: 'My internet bill was paid twice this month. Please refund the extra payment.',
    created: DateTime(2026, 8, 12, 12, 3),
  ),
  Submission(
    id: 'CM116524817890',
    kind: SubmissionKind.complaint,
    category: 'Add Money (From MFS)',
    sub: 'bKash',
    reason: 'Debited, balance not added',
    text: 'Added ৳5,000 from bKash. bKash was debited but my balance didn’t go up.',
    created: DateTime(2026, 7, 11, 8, 32),
  ),
  Submission(
    id: 'FB241921438706',
    kind: SubmissionKind.feedback,
    category: 'FD or DPS',
    text: 'It would help to see my FD’s maturity date on Home.',
    created: DateTime(2026, 8, 20, 13, 20),
  ),
];
