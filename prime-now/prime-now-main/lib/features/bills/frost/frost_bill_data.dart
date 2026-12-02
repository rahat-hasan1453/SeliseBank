import 'package:flutter/material.dart';

/// One biller. [logo] is an asset in assets/bill_frost; without one an
/// initials badge in [color] stands in (demo, until real brand assets).
class FrostBiller {
  const FrostBiller(this.name, this.initials, this.color, {this.logo});

  final String name;
  final String initials;
  final Color color;
  final String? logo;

  bool get nonMetered => name.contains('Non-metered');
}

class FrostBillCat {
  const FrostBillCat(this.name, this.icon, this.type, this.billers);

  final String name;
  final IconData icon;
  final String type;
  final List<FrostBiller> billers;
}

/// Demo billers (from the prototype's CATS).
const frostBillCats = [
  FrostBillCat('Electricity', Icons.bolt_rounded, 'Electricity bill', [
    FrostBiller('DPDC Postpaid', 'DP', Color(0xFF1F6FD1)),
    FrostBiller('DPDC Prepaid', 'DP', Color(0xFF1F6FD1)),
    FrostBiller('DESCO Prepaid', 'DE', Color(0xFF0E8F7E)),
    FrostBiller('BREB (Palli Bidyut) Prepaid', 'BR', Color(0xFF2F8F3A)),
    FrostBiller('BPDB Postpaid', 'BP', Color(0xFFB8452F)),
    FrostBiller('NESCO Prepaid', 'NE', Color(0xFF6A4FC9)),
  ]),
  FrostBillCat('Gas', Icons.local_fire_department_rounded, 'Gas bill', [
    FrostBiller('Titas Gas Postpaid (Non-metered)', 'TG', Color(0xFFC33B3B), logo: 'titas'),
    FrostBiller('Titas Gas Postpaid (Metered)', 'TG', Color(0xFFA3302F), logo: 'titas'),
    FrostBiller('Karnaphuli Gas', 'KG', Color(0xFF2468B8), logo: 'karnaphuli'),
    FrostBiller('Jalalabaad Gas', 'JG', Color(0xFFB43C52), logo: 'jalalabaad'),
  ]),
  FrostBillCat('Water', Icons.water_drop_rounded, 'Water bill', [
    FrostBiller('Dhaka WASA', 'DW', Color(0xFF1D8FC9)),
    FrostBiller('Chattogram WASA', 'CW', Color(0xFF1C7AA8)),
    FrostBiller('Khulna WASA', 'KW', Color(0xFF2A6EA0)),
  ]),
  FrostBillCat('Internet & TV', Icons.tv_rounded, 'Internet & TV bill', [
    FrostBiller('Link3 Broadband', 'L3', Color(0xFFE0582A)),
    FrostBiller('InfoLink', 'IL', Color(0xFF3A8FB7)),
    FrostBiller('Carnival Internet', 'CI', Color(0xFF7A3FC2)),
    FrostBiller('Akash DTH', 'AK', Color(0xFF2E5BD6)),
  ]),
  FrostBillCat('Phone', Icons.call_rounded, 'Phone bill', [
    FrostBiller('BTCL Postpaid', 'BT', Color(0xFF1B6E5A)),
  ]),
  FrostBillCat('Education', Icons.school_rounded, 'School fees', [
    FrostBiller('Tiny Tots & Summerfield International', 'TS', Color(0xFFD08A1E)),
    FrostBiller('Summerfield International School', 'SI', Color(0xFF8A5A2B)),
  ]),
  FrostBillCat('Insurance', Icons.shield_outlined, 'Insurance premium', [
    FrostBiller('LIC', 'LI', Color(0xFF2B5DA8)),
  ]),
  FrostBillCat('Credit card', Icons.credit_card_rounded, 'Credit card bill', [
    FrostBiller('Credit Card Bill Payment', 'CC', Color(0xFF4B4F9C)),
  ]),
];

class FrostSavedBill {
  const FrostSavedBill(this.name, this.cat, this.biller, this.customer);

  final String name;
  final int cat;
  final int biller;
  final String customer;
}

const frostSavedBills = [
  FrostSavedBill('Home gas', 1, 0, '1277640'),
  FrostSavedBill('Home electricity', 0, 0, '20418836'),
];

const frostBillPeriods = ['Sep 2026', 'Oct 2026', 'Nov 2026'];

/// Demo: the bill amount is derived from biller + customer number. A real app
/// fetches it from the biller's API.
int frostBillAmount(FrostBiller b, String customer) {
  if (b.nonMetered) return 1080;
  final h = [...(b.name + customer).codeUnits].fold<int>(7, (a, c) => (a * 31 + c) & 0x7fffffff);
  return 600 + h % 2400;
}

/// 5% late fee when paying an earlier period than the current one.
int frostBillSurcharge(int amount, int period) => period < 1 ? (amount * .05).round() : 0;
