import 'package:shared_preferences/shared_preferences.dart';

import 'home_controller.dart';

/// Saves Home (layout, sizes, Dock, widget settings) on the device.
class PrefsHomeStore implements HomeStore {
  const PrefsHomeStore({this.key = personal});

  // v3: default Home is Transfer M, Payments + Money Flow S, Upcoming M.
  static const personal = 'home.v3';

  /// The business Home, saved apart from personal's.
  static const business = 'home.business.v1';

  /// The Demo sheet's Latest release Home, saved apart from Returning's.
  static const latest = 'home.latest.v1';

  final String key;

  @override
  Future<String?> read() async => (await SharedPreferences.getInstance()).getString(key);

  @override
  Future<void> write(String json) async => (await SharedPreferences.getInstance()).setString(key, json);
}
