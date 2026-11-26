import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prime_now/design_system/design_system.dart';
import 'package:prime_now/features/onboarding/onboarding_ui.dart';
import 'package:prime_now/features/settings/change_cards.dart';
import 'package:prime_now/features/settings/profile_screen.dart';
import 'package:prime_now/features/settings/settings_data.dart';
import 'package:prime_now/features/upgrade/upgrade_data.dart';

/// Settings → My Profile: the rows at each stage, and the four changes made
/// from it (photo, name, email, communication address).

late SettingsState _s;

Future<void> _pump(WidgetTester t, {SettingsProfile profile = const SettingsProfile(), ImageProvider? picked}) async {
  t.view.physicalSize = const Size(390, 844);
  t.view.devicePixelRatio = 1;
  t.view.padding = const FakeViewPadding(top: 59, bottom: 34);
  addTearDown(t.view.reset);
  _s = SettingsState(profile);
  await t.pumpWidget(
    MaterialApp(
      theme: PNTheme.dark(),
      home: ObPage(
        child: MyProfilePage(
          settings: _s,
          pickPhoto: (_) async => picked,
          pickProof: (_) async => const ProofFile(name: 'Utility_bill_Sep_2026.pdf', bytes: 1258291),
        ),
      ),
    ),
  );
  await _settle(t);
}

Future<void> _settle(WidgetTester t, [int n = 12]) async {
  for (var i = 0; i < n; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

Finder _all(String label) => find.byWidgetPredicate((w) => w is PNPressable && w.semanticLabel == label);
Finder _control(String label) => _all(label).last;
Finder _startsWith(String label) =>
    find.byWidgetPredicate((w) => w is PNPressable && (w.semanticLabel ?? '').startsWith(label));

bool _enabled(WidgetTester t, String label) => t.widget<PNPressable>(_control(label)).onTap != null;

Future<void> _tap(WidgetTester t, Finder f) async {
  await t.ensureVisible(f.last);
  await t.pump();
  await t.tap(f.last);
  await _settle(t);
}

Future<void> _type(WidgetTester t, String key, String text) async {
  await t.enterText(find.byKey(ValueKey(key)), text);
  await t.pump();
}

/// Onboarding's picker, to House 12, Road 5, Mirpur, Dhaka 1216.
Future<void> _pickMirpur(WidgetTester t) async {
  await _tap(t, _control('Dhaka'));
  await _tap(t, _control('Dhaka'));
  await _tap(t, _control('Mirpur'));
  await _tap(t, _control('Pallabi · 1216'));
  await t.enterText(find.byType(TextField).last, 'Road 5');
  await t.pump();
  await _tap(t, _control('Continue'));
  await t.enterText(find.byType(TextField).last, 'House 12');
  await t.pump();
  await _tap(t, _control('Save address'));
}

/// Upload a utility bill through the iOS options (the fake picker).
/// The type, once chosen, stays when the file goes.
Future<void> _upload(WidgetTester t) async {
  if (_all('Utility bill').evaluate().isNotEmpty) await _tap(t, _control('Utility bill'));
  await _tap(t, _control('Upload utility bill'));
  await t.tap(find.text('Photo Library'));
  await _settle(t, 4);
}

void main() {
  testWidgets('account open: hero, three groups, one end column; DOB eye; copy customer ID', (t) async {
    await _pump(t);
    expect(find.textContaining('Profile', findRichText: true), findsWidgets);
    expect(_all('Back'), findsOneWidget);
    expect(_all('Close'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is ProfileAvatar && w.photo != null), findsOneWidget);
    expect(find.text('Mariah Khatun'), findsNWidgets(2));
    for (final label in ['PERSONAL DETAILS', 'CONTACT DETAILS', 'ADDRESSES']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(_all('Name, Mariah Khatun, Update'), findsOneWidget);
    expect(_all('Email, ma••••••@gmail.com, Update'), findsOneWidget);
    expect(find.text('TFN number'), findsOneWidget);
    expect(find.text('Not available'), findsOneWidget);
    expect(find.text('Married'), findsOneWidget);
    expect(find.text('+880 17•• ••• 902'), findsOneWidget);
    expect(find.text('House 20/3, Road 03, Block E, Dhanmondi, Dhaka 1209'), findsOneWidget);
    expect(_startsWith('Communication address, Flat 5B'), findsOneWidget);
    // Read-only rows aren't buttons; there are no chevrons.
    expect(_startsWith('Mobile number'), findsNothing);
    expect(_startsWith('Permanent address'), findsNothing);
    expect(find.byWidgetPredicate((w) => w is PNIcon && w.glyph == PNGlyph.chevronRight), findsNothing);

    String? copied;
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String;
      return null;
    });
    addTearDown(() => t.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await _tap(t, _control('Copy customer ID'));
    expect(copied, '2605710');
    expect(find.text('Customer ID copied'), findsOneWidget);

    // Date of birth: masked, the eye shows it and hides it again.
    expect(find.text('20 •• ••••'), findsOneWidget);
    await _tap(t, _control('Show date of birth'));
    expect(find.text('20 Nov 1990'), findsOneWidget);
    await _tap(t, _control('Hide date of birth'));
    expect(find.text('20 •• ••••'), findsOneWidget);
    await _settle(t, 25);
  });

  testWidgets('stage 0: call name, no account card, no NID rows; Email + when none', (t) async {
    await _pump(t, profile: const SettingsProfile(stage: SettingsStage.noAccount, email: null, photo: null));
    expect(find.text('M'), findsOneWidget);
    expect(find.text('No account yet'), findsOneWidget);
    expect(_all('Copy customer ID'), findsNothing);
    expect(_all('Name, Mariah, Update'), findsOneWidget);
    expect(_all('Email, not added yet, Add'), findsOneWidget);
    expect(find.text('Not added yet'), findsOneWidget);
    for (final gone in ['Date of birth', 'Marital status', 'TFN number', 'ADDRESSES']) {
      expect(find.text(gone), findsNothing);
    }
    expect(_startsWith('Open your account'), findsOneWidget);
    expect(find.text('About 5 minutes · keep your NID card handy'), findsOneWidget);
    expect(find.textContaining('come from your NID'), findsOneWidget);
  });

  testWidgets('stage 0.x: Finish opening your account, with its progress', (t) async {
    await _pump(
      t,
      profile: const SettingsProfile(stage: SettingsStage.opening, openingDone: 3, openingNext: 'A few more details'),
    );
    expect(_startsWith('Finish opening your account'), findsOneWidget);
    expect(find.text('3 of 6 done · Next: A few more details'), findsOneWidget);
    expect(find.text('ADDRESSES'), findsNothing);
  });

  testWidgets('photo: remove straight away; add through the preview', (t) async {
    await _pump(t, picked: sampleProfilePhoto);
    await _tap(t, _control('Change your profile photo'));
    expect(find.text('Take Photo'), findsOneWidget);
    expect(find.text('Choose from Library'), findsOneWidget);
    await t.tap(find.text('Remove Photo'));
    await _settle(t);
    expect(find.text('Photo removed'), findsOneWidget);
    expect(_s.photo, isNull);
    expect(find.text('MK'), findsOneWidget);
    await _settle(t, 25);

    // No photo: no Remove Photo.
    await _tap(t, _control('Add a profile photo'));
    expect(find.text('Remove Photo'), findsNothing);
    await t.tap(find.text('Choose from Library'));
    await _settle(t);
    expect(find.text('Your new photo'), findsOneWidget);
    await _tap(t, _control('Use photo'));
    expect(find.text('Photo added'), findsOneWidget);
    expect(_s.photo, sampleProfilePhoto);
    await _settle(t, 25);
  });

  testWidgets('name: Save only for a valid, different name; the change lands with a toast', (t) async {
    await _pump(t);
    await _tap(t, _control('Name, Mariah Khatun, Update'));
    expect(find.text('Update your name'), findsOneWidget);
    expect(find.byType(CurrentValueCard), findsOneWidget);
    // The same name: Save off, no hint.
    expect(_enabled(t, 'Save'), isFalse);
    expect(find.text('Your first and last name'), findsNothing);
    // Digits are filtered as typed; one word isn't a full name.
    await _type(t, 'name-field', 'Mariah2');
    expect(find.text('Mariah'), findsWidgets);
    expect(find.text('Your first and last name'), findsOneWidget);
    expect(_enabled(t, 'Save'), isFalse);
    await _type(t, 'name-field', 'Mariah Khatun Roy');
    expect(find.text('Your first and last name'), findsNothing);
    expect(_enabled(t, 'Save'), isTrue);
    await _tap(t, _control('Save'));
    await _settle(t, 4);
    expect(find.text('Update your name'), findsNothing);
    expect(find.text('Name updated'), findsOneWidget);
    expect(_s.name, 'Mariah Khatun Roy');
    expect(_all('Name, Mariah Khatun Roy, Update'), findsOneWidget);
    await _settle(t, 25);
  });

  testWidgets('email update: same blocked, typo help, incomplete, then the code to the new one', (t) async {
    await _pump(t);
    await _tap(t, _control('Email, ma••••••@gmail.com, Update'));
    expect(find.text('Update your email'), findsOneWidget);
    expect(find.byType(CurrentValueCard), findsOneWidget);
    expect(find.text('mariah391@gmail.com'), findsOneWidget);

    await _type(t, 'email-field', 'mariah391@gmail.com');
    expect(find.text('That’s already your email.'), findsOneWidget);
    expect(_enabled(t, 'Send code'), isFalse);

    // Spaces are stripped; a known slip offers the fix.
    await _type(t, 'email-field', 'mariah @gmil.com');
    expect(find.textContaining('Did you mean', findRichText: true), findsOneWidget);
    expect(_enabled(t, 'Send code'), isFalse);
    await _tap(t, _control('Did you mean mariah@gmail.com? Use it'));
    expect(find.text('mariah@gmail.com'), findsOneWidget);
    expect(_enabled(t, 'Send code'), isTrue);

    // Not on the first keystroke; after a pause, or once it ends like a domain.
    await _type(t, 'email-field', 'm');
    expect(find.textContaining('not a full email'), findsNothing);
    await _settle(t, 13);
    expect(find.textContaining('not a full email'), findsOneWidget);
    await _type(t, 'email-field', 'mariahyahoo.com');
    expect(find.textContaining('not a full email'), findsOneWidget);

    await _type(t, 'email-field', 'mariah@yahoo.com');
    await _tap(t, _control('Send code'));
    await _settle(t, 4);
    expect(find.text('Enter the code'), findsOneWidget);
    expect(find.text('We sent it to mariah@yahoo.com'), findsOneWidget);
    // The app's own code sheet: no cards in it.
    expect(find.byType(CurrentValueCard), findsNothing);
    expect(find.text('Not there? Check spam.'), findsOneWidget);

    // Change email goes back to the sheet, with what was typed.
    await _tap(t, _control('Change email'));
    await _settle(t, 4);
    expect(find.text('Update your email'), findsOneWidget);
    expect(find.text('mariah@yahoo.com'), findsOneWidget);
    await _tap(t, _control('Send code'));
    await _settle(t, 4);
    await _type(t, 'otp-field', '123456');
    await _settle(t, 8);
    expect(find.text('Enter the code'), findsNothing);
    expect(find.text('Email updated'), findsOneWidget);
    expect(_s.email, 'mariah@yahoo.com');
    await _settle(t, 25);
  });

  testWidgets('email add: no current card; the code sheet shows only the new one', (t) async {
    await _pump(t, profile: const SettingsProfile(email: null));
    await _tap(t, _control('Email, not added yet, Add'));
    expect(find.text('Add your email'), findsOneWidget);
    expect(find.byType(CurrentValueCard), findsNothing);
    await _type(t, 'email-field', 'mariah@yahoo.com');
    await _tap(t, _control('Send code'));
    await _settle(t, 4);
    expect(find.text('We sent it to mariah@yahoo.com'), findsOneWidget);
    await _type(t, 'otp-field', '123456');
    await _settle(t, 8);
    expect(find.text('Email added'), findsOneWidget);
    await _settle(t, 25);
  });

  testWidgets('address: the picker rises by itself; proof is checked before Update', (t) async {
    await _pump(t);
    await _tap(t, _startsWith('Communication address'));
    expect(find.textContaining('Communication', findRichText: true), findsWidgets);
    // ✕ only: a stacking flow.
    expect(_all('Close'), findsOneWidget);
    expect(find.text('New communication address'), findsOneWidget);
    await _pickMirpur(t);
    expect(find.text('New communication address'), findsNothing);
    expect(_all('New address: House 12, Road 5, Mirpur, Dhaka 1216, Change'), findsOneWidget);
    expect(find.text('Add proof of your new address'), findsOneWidget);
    expect(find.text('Choose the document type above'), findsOneWidget);
    expect(_enabled(t, 'Update address'), isFalse);

    await _upload(t);
    expect(find.text('Checking the document…'), findsOneWidget);
    expect(_enabled(t, 'Update address'), isFalse);
    await _settle(t, 12);
    expect(find.textContaining('Checked', findRichText: true), findsOneWidget);
    expect(_enabled(t, 'Update address'), isTrue);

    // A different address clears the proof.
    await _tap(t, _control('New address: House 12, Road 5, Mirpur, Dhaka 1216, Change'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Mirpur'));
    await _tap(t, _control('Pallabi · 1216'));
    await t.enterText(find.byType(TextField).last, 'Road 6');
    await t.pump();
    await _tap(t, _control('Continue'));
    await t.enterText(find.byType(TextField).last, 'House 12');
    await t.pump();
    await _tap(t, _control('Save address'));
    expect(find.textContaining('Checked', findRichText: true), findsNothing);
    expect(_enabled(t, 'Update address'), isFalse);

    await _upload(t);
    await _settle(t, 12);
    await _tap(t, _control('Update address'));
    expect(find.text('Updating your address…'), findsOneWidget);
    // ~0.9s, then the flow slides away and the change lands.
    await _settle(t, 4);
    expect(find.byType(AddressChangeFlow), findsNothing);
    expect(find.text('Communication address updated'), findsOneWidget);
    expect(_s.address, 'House 12, Road 6, Mirpur, Dhaka 1216');
    expect(find.text('House 12, Road 6, Mirpur, Dhaka 1216'), findsOneWidget);
    await _settle(t, 25);
  });

  testWidgets('address: the same one is refused; a failed check alerts; ✕ asks once picked', (t) async {
    await _pump(t, profile: const SettingsProfile(address: 'House 12, Road 5, Mirpur, Dhaka 1216'));
    _s.setFailProof(true);
    await _tap(t, _startsWith('Communication address'));
    await _pickMirpur(t);
    expect(find.text('That’s already your communication address.'), findsOneWidget);
    expect(find.text('New communication address'), findsOneWidget);
    // Closing the picker leaves nothing picked; ✕ then leaves straight away.
    await t.tapAt(const Offset(195, 40));
    await _settle(t);
    expect(find.text('Choose the new address'), findsOneWidget);
    await _tap(t, _control('Choose the new address'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Dhaka'));
    await _tap(t, _control('Mirpur'));
    await _tap(t, _control('Pallabi · 1216'));
    await t.enterText(find.byType(TextField).last, 'Road 9');
    await t.pump();
    await _tap(t, _control('Continue'));
    await t.enterText(find.byType(TextField).last, 'House 1');
    await t.pump();
    await _tap(t, _control('Save address'));

    // Demo: the next upload isn't verified, once.
    await _upload(t);
    await _settle(t, 12);
    expect(find.text('Document not verified'), findsOneWidget);
    expect(_s.failProof, isFalse);
    await _tap(t, _control('Try again'));
    expect(find.text('Upload utility bill'), findsOneWidget);

    await _tap(t, _control('Close'));
    expect(find.text('Stop updating your address?'), findsOneWidget);
    await _tap(t, _control('Keep going'));
    expect(find.byType(AddressChangeFlow), findsOneWidget);
    await _tap(t, _control('Close'));
    await _tap(t, _control('Leave'));
    await _settle(t, 8);
    expect(find.byType(AddressChangeFlow), findsNothing);
    expect(_s.address, 'House 12, Road 5, Mirpur, Dhaka 1216');
  });

  test('a change is reported, so the next Home keeps it', () {
    final seen = <String>[];
    final s = SettingsState(const SettingsProfile(), onProfile: (s) => seen.add(s.name));
    s.setName('Mariah Khatun Roy');
    s.setAddress('House 1, Road 2, Mirpur, Dhaka 1216');
    expect(seen, ['Mariah Khatun Roy', 'Mariah Khatun Roy']);
  });

  testWidgets('demo: hold the title for what’s on file and the next failed upload', (t) async {
    await _pump(t);
    await t.longPress(find.textContaining('Profile', findRichText: true).first);
    await _settle(t);
    expect(find.text('Demo only'), findsOneWidget);
    expect(find.text('Next upload fails verification'), findsOneWidget);
    // Email added off: the row offers + instead.
    await t.tap(find.byType(CupertinoSwitch).first);
    await _settle(t);
    expect(_s.email, isNull);
    expect(_all('Email, not added yet, Add'), findsOneWidget);
  });
}
