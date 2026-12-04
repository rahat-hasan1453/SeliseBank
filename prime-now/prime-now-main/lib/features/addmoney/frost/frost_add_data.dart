import 'package:flutter/material.dart';

/// A saved card the money is added from (demo data until the cards API).
class FrostSavedCard {
  const FrostSavedCard({
    required this.brand,
    required this.no,
    required this.type,
    required this.from,
    required this.to,
    this.holder,
  });

  /// Whose account or card it is (as entered when it was added).
  final String? holder;

  /// 'visa', 'mastercard' or 'account' (a bank account added by number).
  final String brand;
  final String no;
  final String type;
  final Color from;
  final Color to;

  bool get isAccount => brand == 'account';

  String get brandName => switch (brand) {
    'visa' => 'VISA',
    'account' => 'A/C',
    _ => 'Mastercard',
  };

  /// "VISA ••8080".
  String get label => '$brandName ••$no';

  /// The short form on the panel's option: "Master ••3456".
  String get shortLabel => '${brand == 'mastercard' ? 'Master' : brandName} ••$no';
}

const frostSavedCards = [
  FrostSavedCard(brand: 'visa', no: '8080', type: 'Credit card', from: Color(0xFF2B4FD8), to: Color(0xFF14287A)),
  FrostSavedCard(brand: 'mastercard', no: '3456', type: 'Debit card', from: Color(0xFF3A3D48), to: Color(0xFF16171C)),
];

/// The customer's accounts to add money from (demo data until the accounts API).
const frostSavedAccounts = [
  FrostSavedCard(brand: 'account', no: '6021', type: 'Savings account', from: Color(0xFF3A3D48), to: Color(0xFF16171C)),
  FrostSavedCard(brand: 'account', no: '1187', type: 'Current account', from: Color(0xFF2B4FD8), to: Color(0xFF14287A)),
];

/// Demo card holder, until the profile API.
const frostCardHolder = 'Mariah Khatun';

/// A flat per-top-up limit (demo); real limits come from the card issuer.
const frostTopUpMax = 100000;

/// From another bank: the payment gateway's limits per top-up (demo).
const frostGatewayMin = 100;
const frostGatewayMax = 10000;

/// Quick amounts on the amount step.
const frostTopUpQuick = [1000, 10000, 20000, 50000];

/// Quick amounts in the services panel.
const frostPanelQuick = [500, 1000, 2000, 5000, 10000];
