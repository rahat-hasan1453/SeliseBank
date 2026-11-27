import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/transfer/bank_data.dart';
import 'package:prime_now/features/transfer/transfer_data.dart';
import 'package:prime_now/features/transfer/transfer_flow.dart';
import 'package:prime_now/brand/brand_config.dart';

void main() {
  group('flow order', () {
    test('favourite: straight to amount, no speed for ${Brand.bank} (same bank), then note and review', () {
      final f = TransferFlow();
      expect(f.step, TransferStep.who);
      f.pickFavorite(mockFavorites.first); // Rafi, ${Brand.bank}
      expect(f.step, TransferStep.amount);
      f.setAmount(500);
      expect(f.step, TransferStep.note);
      f.setNote('');
      expect(f.step, TransferStep.review);
      expect(f.total, 500);
    });

    test('account number at another bank: bank, the name typed (no lookup), amount, note', () async {
      final f = TransferFlow();
      f.enterAccount('1501009988223', source: ToSource.typed);
      expect(f.step, TransferStep.bank);
      f.pickBank('BRAC Bank');
      expect(f.step, TransferStep.name);
      await f.lookup();
      expect(f.candidateName, isNull); // names are only looked up inside ${Brand.bank}
      f.setName('Rafiqul Hasan');
      expect(f.payee!.name, 'RAFIQUL HASAN');
      expect(f.payee!.verified, isFalse);
      expect(f.step, TransferStep.amount);
      f.setAmount(1000);
      // Other bank: Instant (NPSB) by default, no question.
      expect(f.speed, TransferSpeed.instant);
      expect(f.step, TransferStep.note);
      expect(f.total, 1010);
      f.setNote('Rent');
      expect(f.step, TransferStep.review);
    });

    test('same bank from a routing number: ${Brand.bank} keeps the branch and skips speed', () async {
      final f = TransferFlow()..enterAccount('1501009988223', source: ToSource.typed);
      final br = const StubRoutingDirectory().lookup('170272689')!;
      f.pickBank(br.bank, branch: br.branch);
      expect(f.payee!.bank, ownBank);
      expect(f.payee!.branch, 'Gulshan');
      expect(f.step, TransferStep.verify); // same bank: the name is looked up
      await f.lookup();
      expect(f.candidateName, isNotNull);
      f.confirmName();
      expect(f.payee!.verified, isTrue);
      f.setAmount(1000);
      expect(f.speed, isNull);
      expect(f.fee, 0);
      expect(f.step, TransferStep.note);
    });

    test('${Brand.app} picked on "Which bank?": looked up like ${Brand.bank}, no speed, no fee', () async {
      final f = TransferFlow()..enterAccount('290122304455', source: ToSource.typed);
      f.pickBank(primeNow);
      expect(f.payee!.bank, primeNow);
      expect(f.step, TransferStep.verify);
      await f.lookup();
      expect(f.candidateName, isNotNull);
      f.confirmName();
      f.setAmount(1000);
      expect(f.speed, isNull);
      expect(f.fee, 0);
      expect(f.step, TransferStep.note);
    });

    test('bKash number: no bank, no name question, no speed; the name is looked up onto the To card', () async {
      final f = TransferFlow()..enterAccount('01689998769', source: ToSource.typed, bank: bkash);
      expect(f.step, TransferStep.amount); // straight to How much?
      expect(f.payee!.name, isNull);
      final lookup = f.lookup();
      expect(f.findingName, isTrue);
      await lookup;
      expect(f.payee!.name, isNotNull);
      expect(f.payee!.verified, isTrue);
      f.setAmount(500);
      expect(f.speed, isNull); // no NPSB / BEFTN for wallets
      expect(f.fee, 0);
      expect(f.step, TransferStep.note);
      // Wallet card → Nagad: same number, the name looked up again.
      f.edit(TransferStep.bank);
      f.pickBank(nagad);
      expect(f.payee!.account, '01689998769');
      expect(f.payee!.name, isNull);
      expect(f.amount, 500);
      expect(f.step, TransferStep.note);
    });

    test('mobile numbers and how wallet numbers show', () {
      expect(isMobileNumber('01689998769'), isTrue);
      expect(isMobileNumber('0168999876'), isFalse); // 10 digits
      expect(isMobileNumber('02689998769'), isFalse);
      expect(accountDisplay('01911334455', bkash), '01911 334455');
      expect(accountDisplay('290122309621', ownBank), '2901 2230 9621');
    });

    test('pasted ${Brand.app} details fill the bank and skip the bank question', () {
      final f = TransferFlow()..enterAccount('290122309621', source: ToSource.paste, bank: ownBank);
      expect(f.step, TransferStep.verify);
    });

    test('a ${Brand.app} QR pins a verified recipient and its amount', () {
      final q = parseQr('primenow://pay?ac=290122309621&name=Mariah&bank=Prime%20NOW&amt=750')!;
      final f = TransferFlow()..scanned(q);
      expect(f.payee!.verified, isTrue);
      expect(f.amount, 750);
      expect(f.step, TransferStep.note);
    });

    test('"No, edit number" goes back to Q1 with the number kept', () async {
      final f = TransferFlow()
        ..enterAccount('1501009988223', source: ToSource.typed)
        ..pickBank('City Bank');
      await f.lookup();
      f.rejectName();
      expect(f.step, TransferStep.who);
      expect(f.draft, '1501 0099 8822 3');
    });
  });

  group('rewinding clears only what depends on it', () {
    TransferFlow ready() {
      final f = TransferFlow()
        ..enterAccount('1501009988223', source: ToSource.typed)
        ..pickBank('BRAC Bank')
        ..candidateName = 'MD. RAFIQUL HASAN'
        ..confirmName()
        ..setAmount(1000)
        ..setSpeed(TransferSpeed.nextDay)
        ..setNote('Rent');
      expect(f.step, TransferStep.review);
      return f;
    }

    test('changing the amount keeps the speed and note', () {
      final f = ready()..edit(TransferStep.amount);
      expect(f.step, TransferStep.amount);
      f.setAmount(2000);
      expect(f.speed, TransferSpeed.nextDay);
      expect(f.note, 'Rent');
      expect(f.step, TransferStep.review);
    });

    test('changing the recipient clears bank, name check and speed; keeps amount and note', () {
      final f = ready()..edit(TransferStep.who);
      expect(f.step, TransferStep.who);
      expect(f.payee, isNull);
      expect(f.speed, isNull);
      expect(f.amount, 1000);
      expect(f.note, 'Rent');
      f.pickFavorite(mockFavorites[1]); // Mitu, BRAC Bank: back to the Instant default
      expect(f.speed, TransferSpeed.instant);
      expect(f.step, TransferStep.review);
    });

    test('send again keeps the recipient and asks the amount', () {
      final f = ready()
        ..markSent()
        ..sendAgain();
      expect(f.payee!.name, 'MD. RAFIQUL HASAN');
      expect(f.step, TransferStep.amount);
    });
  });

  test('the speed defaults to Instant; editing it changes only the speed', () {
    final f = TransferFlow()
      ..pickFavorite(mockFavorites[1]) // BRAC Bank
      ..setAmount(500)
      ..setNote('');
    expect(f.fee, instantFee);
    f.edit(TransferStep.speed);
    expect(f.step, TransferStep.speed);
    f.setSpeed(TransferSpeed.nextDay);
    expect(f.step, TransferStep.review);
    expect(f.fee, 0);
    expect(TransferFlow(to: mockFavorites.first).speed, isNull); // ${Brand.bank}: no speed
    expect(TransferFlow(to: mockFavorites.firstWhere((f) => f.bank == bkash)).speed, isNull); // wallet: no speed
  });

  group('limits', () {
    test('over the Simplified daily limit or the balance', () {
      final f = TransferFlow();
      expect(f.amountProblem(50000), isNull);
      expect(f.amountProblem(50001), 'limit');
      expect(TransferFlow(dailyLimit: 200000).amountProblem(90000), 'balance');
    });
  });

  group('Q1 field: what the text means', () {
    test('digit boundaries: 1–4 last4, 5–9 partial, 10–16 account, 17+ too long', () {
      expect(classifyQuery(''), QueryKind.empty);
      expect(classifyQuery('9'), QueryKind.last4);
      expect(classifyQuery('9621'), QueryKind.last4);
      expect(classifyQuery('96213'), QueryKind.partial);
      expect(classifyQuery('210344179'), QueryKind.partial);
      expect(classifyQuery('2103441796'), QueryKind.account);
      expect(classifyQuery('2103 4417 9621 4455'), QueryKind.account); // 16
      expect(classifyQuery('21034417962144551'), QueryKind.tooLong); // 17
      expect(classifyQuery('mitu'), QueryKind.name);
      expect(classifyQuery('City 7'), QueryKind.name);
    });

    test('spaces and dashes are ignored: a pasted "2103-4417-9621" is an account', () {
      expect(classifyQuery('2103-4417-9621'), QueryKind.account);
      // Mobile numbers: 013–019, with or without the country code.
      expect(classifyQuery('01912'), QueryKind.mobilePartial);
      expect(classifyQuery('0191234567'), QueryKind.mobilePartial); // 10: not an account
      expect(classifyQuery('01912345678'), QueryKind.mobile);
      expect(classifyQuery('+880 1912-345678'), QueryKind.mobile);
      expect(classifyQuery('8801912345678'), QueryKind.mobile);
      expect(classifyQuery('+88'), QueryKind.empty); // still typing the code
      expect(classifyQuery('019123456789'), QueryKind.account); // 12: too long for a mobile
      expect(classifyQuery('0121234567'), QueryKind.account); // 012 isn't a mobile prefix
      // Account numbers are never rewritten.
      expect(numberDigits('+880 1912-345678'), '01912345678');
      expect(numberDigits('8801912345678'), '01912345678');
      expect(numberDigits('8802103441796'), '8802103441796'); // 880 then not 1[3-9]
      expect(numberDigits('1912345678'), '1912345678'); // no zero added
      expect(digitsOf('2103-4417-9621'), '210344179621');
    });

    test('letters match name or bank, case-insensitive', () {
      expect(matchPeople(mockFavorites, 'MITU').map((p) => p.firstName), ['Mitu']);
      expect(matchPeople(mockFavorites, 'city').map((p) => p.firstName), ['Nabila']);
      expect(matchPeople(mockFavorites, 'zzz'), isEmpty);
    });

    test('digits match the last 4; a full number matches by its last 4', () {
      expect(matchPeople(mockFavorites, '4410').map((p) => p.firstName), ['Rafi']);
      expect(matchPeople(mockRecent, '2103 4417 9621').map((p) => p.firstName), ['Karim']);
    });
  });

  group('parsing', () {
    test('${Brand.app} shared details', () {
      const shared =
          'Account name: Mariah\nAccount number: 2901 2230 9621\nBank & branch: $kBrandApp · Gulshan\nRouting number: 170 261 724';
      expect(parseSharedDetails(shared), (account: '290122309621', bank: ownBank));
      expect(parseSharedDetails('2901-2230-9621'), isNull);
    });

    test('digits and grouping', () {
      expect(digitsOf('2901-2230 96 21'), '290122309621');
      expect(group4('290122309621'), '2901 2230 9621');
    });

    test('Bangla QR (EMVCo) reads the name and account, unverified', () {
      String tlv(String tag, String v) => '$tag${v.length.toString().padLeft(2, '0')}$v';
      final raw = '000201${tlv('26', tlv('00', 'bd.bangla') + tlv('01', '1501009988223'))}${tlv('59', 'RAHIM STORE')}';
      final q = parseQr(raw)!;
      expect(q.account, '1501009988223');
      expect(q.name, 'RAHIM STORE');
      expect(q.verified, isFalse);
    });

    test('anything else is not a payment QR', () {
      expect(parseQr('https://example.com'), isNull);
    });
  });
}
