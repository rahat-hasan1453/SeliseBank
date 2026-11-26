import 'package:flutter/painting.dart';

/// Someone the user has sent money to. Comes from transfer history; mocked for now.
class Recipient {
  const Recipient({required this.name, required this.account, required this.color, required this.lastAmount});

  final String name;
  final String account;

  /// Pastel avatar fill.
  final Color color;

  /// The last amount sent to them, shown under the name on the Transfer widget.
  final double lastAmount;

  /// Stable key for widget settings (pinned people).
  String get id => account;
  String get firstName => name.split(' ').first;
  String get initials => name.split(' ').take(2).map((p) => p[0]).join().toUpperCase();
}

/// Most recent first. Replace with the transfer-history API.
const mockRecentRecipients = [
  Recipient(name: 'Rafi Hasan', account: '01711-000111', color: Color(0xFFB9A7FF), lastAmount: 500),
  Recipient(name: 'Mitu Akter', account: '01811-000222', color: Color(0xFFFFB3C7), lastAmount: 1200),
  Recipient(name: 'Sohel Rana', account: '01911-000333', color: Color(0xFF9EE6C4), lastAmount: 250),
  Recipient(name: 'Nadia Islam', account: '01611-000444', color: Color(0xFFFFD59E), lastAmount: 3000),
  Recipient(name: 'Arif Khan', account: '01511-000555', color: Color(0xFF9ED8FF), lastAmount: 800),
  Recipient(name: 'Tania Sultana', account: '01311-000666', color: Color(0xFFF5B0F0), lastAmount: 1500),
  Recipient(name: 'Karim Uddin', account: '01411-000777', color: Color(0xFFC8E6A0), lastAmount: 2000),
  Recipient(name: 'Joy Das', account: '01711-000888', color: Color(0xFFB0C4FF), lastAmount: 650),
];
