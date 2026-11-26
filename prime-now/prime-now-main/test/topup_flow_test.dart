import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/features/topup/topup_data.dart';
import 'package:prime_now/features/topup/topup_flow.dart';

TopUpFlow _flow({Map<String, KnownNumber>? memory}) =>
    TopUpFlow(memory: memory ?? {}, favorites: [...mockTopUpFavorites]);

void main() {
  group('numbers', () {
    test('+880, 880, spaces and dashes normalise to 01XXXXXXXXX', () {
      for (final n in ['+880 1845-223190', '8801845223190', '01845 223190', '1845223190', '+8801845223190']) {
        expect(normalizeMobile(n), '01845223190', reason: n);
      }
      expect(formatMobile('01845223190'), '01845 223190');
    });

    test('prefix → operator', () {
      expect(detectOperator('01712345678'), Operator.gp);
      expect(detectOperator('01312345678'), Operator.gp);
      expect(detectOperator('01812345678'), Operator.robi);
      expect(detectOperator('01412345678'), Operator.banglalink);
      expect(detectOperator('01912345678'), Operator.banglalink);
      expect(detectOperator('01612345678'), Operator.airtel);
      expect(detectOperator('01512345678'), Operator.teletalk);
    });

    test('an invalid prefix or length is not a Bangladeshi mobile number', () {
      expect(detectOperator('01212345678'), isNull);
      expect(detectOperator('0181234567'), isNull); // 10 digits
      expect(detectOperator('018123456789'), isNull); // 12
    });

    test('digits match people by number; letters by name', () {
      expect(matchPeople(mockTopUpRecent, '1911').map((p) => p.name), ['Shuvo Ahmed']);
      expect(matchPeople(mockTopUpRecent, 'nasrin').map((p) => p.name), ['Nasrin Sultana']);
    });
  });

  group('operator and type', () {
    test('a typed number: operator detected; type asked', () {
      final f = _flow()..enterNumber('+8801845223190');
      expect(f.number, '01845223190');
      expect(f.operator, Operator.robi);
      expect(f.detected, isTrue);
      expect(f.step, TopUpSteps.type);
    });

    test('type is asked once: remembered after a top-up, skipped next time', () {
      final memory = <String, KnownNumber>{};
      _flow(memory: memory)
        ..enterNumber('01845223190')
        ..setType(ConnType.prepaid)
        ..setDraft(100)
        ..confirmAmount()
        ..markPaid();
      expect(memory['01845223190'], (operator: Operator.robi, type: ConnType.prepaid, lastAmount: 100));
      final again = _flow(memory: memory)..enterNumber('01845223190');
      expect(again.step, TopUpSteps.what);
      expect(again.detected, isFalse);
      expect(again.lastAmount, 100);
    });

    test('Skitto only for Grameenphone; switching away from GP asks the type again', () {
      final f = _flow()..enterNumber('01712345678');
      expect(f.types, contains(ConnType.skitto));
      f.setType(ConnType.skitto);
      f
        ..editOperator()
        ..setOperator(Operator.robi);
      expect(f.types, isNot(contains(ConnType.skitto)));
      expect(f.type, isNull);
      expect(f.detected, isFalse);
      f.doneOperator();
      expect(f.step, TopUpSteps.type);
    });

    test('a saved person brings their operator and type', () {
      final f = _flow()..pickPerson(mockTopUpFavorites.first);
      expect(f.operator, Operator.gp);
      expect(f.type, ConnType.prepaid);
      expect(f.step, TopUpSteps.what);
    });
  });

  group('what to add', () {
    test('postpaid: only Amount', () {
      final f = _flow()..pickPerson(mockTopUpRecent.firstWhere((p) => p.type == ConnType.postpaid));
      expect(f.tabEnabled(PackKind.amount), isTrue);
      expect(f.tabEnabled(PackKind.internet), isFalse);
      f.setTab(PackKind.internet);
      expect(f.tab, PackKind.amount);
    });

    test('amount range: ৳20 to ৳1,000', () {
      final f = _flow()..pickPerson(myNumber);
      f.setDraft(1001);
      expect(f.draftIssue, 'Max ৳1,000');
      expect(f.canContinue, isFalse);
      f.setDraft(10);
      expect(f.draftIssue, 'Min ৳20');
      f.setDraft(1000);
      expect(f.canContinue, isTrue);
      f.confirmAmount();
      expect(f.amount, 1000);
      expect(f.step, TopUpSteps.review);
    });

    test('the last amount for the number is known ("Last" tag)', () {
      expect((_flow()..pickPerson(myNumber)).lastAmount, 200);
      expect((_flow()..enterNumber('01845223190')).lastAmount, isNull); // "Popular" instead
    });

    test('a pack replaces the amount; tapping its card reopens the tab', () async {
      final packs = await const MockTopUpDirectory(delay: Duration.zero).packs(Operator.gp);
      final ten = packs.firstWhere((p) => p.title == '10 GB');
      final f = _flow()..pickPerson(myNumber);
      f.choosePack(ten);
      expect(f.total, ten.price);
      expect(f.step, TopUpSteps.review);
      f.editWhat();
      expect(f.step, TopUpSteps.what);
      expect(f.tab, PackKind.internet);
    });

    test('validity filters: All, then each validity once, ascending', () async {
      final packs = await const MockTopUpDirectory(delay: Duration.zero).packs(Operator.robi);
      final internet = packs.where((p) => p.kind == PackKind.internet).toList();
      expect(validityFilters(internet), [null, 1, 3, 7, 30]);
    });
  });

  group('done', () {
    test('Save to favorites only for numbers not saved yet (never your own)', () {
      expect((_flow()..pickPerson(myNumber)).canSave, isFalse);
      expect((_flow()..pickPerson(mockTopUpFavorites.first)).canSave, isFalse);
      expect((_flow()..enterNumber('01845223190')).canSave, isTrue);
    });

    test('Top up again keeps the number, back to what to add', () {
      final f = _flow()
        ..pickPerson(myNumber)
        ..setDraft(100)
        ..confirmAmount()
        ..markPaid();
      expect(f.step, TopUpSteps.done);
      f.topUpAgain();
      expect(f.number, myNumber.number);
      expect(f.step, TopUpSteps.what);
    });

    test('OTP from the shared bill threshold', () {
      final f = _flow()
        ..pickPerson(myNumber)
        ..setDraft(1000)
        ..confirmAmount();
      expect(f.otpRequired, isFalse); // ৳1,000 < ৳5,000
    });
  });
}
