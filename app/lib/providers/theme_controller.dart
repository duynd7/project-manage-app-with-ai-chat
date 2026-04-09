import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeController extends ChangeNotifier {
  static const _key = 'theme_mode';

  ThemeMode _mode = ThemeMode.system;
  ThemeMode get mode => _mode;

  /// Call once at startup to restore the user's saved preference.
  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final index = (prefs.getInt(_key) ?? 0).clamp(0, ThemeMode.values.length - 1);
    _mode = ThemeMode.values[index];
    notifyListeners();
  }

  /// Cycles: system → light → dark → system. Saves and notifies.
  Future<void> cycle() async {
    _mode = ThemeMode.values[(_mode.index + 1) % ThemeMode.values.length];
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, _mode.index);
    notifyListeners();
  }

  IconData get icon {
    switch (_mode) {
      case ThemeMode.system:
        return Icons.brightness_auto;
      case ThemeMode.light:
        return Icons.brightness_5;
      case ThemeMode.dark:
        return Icons.brightness_2;
    }
  }

  String get tooltip {
    switch (_mode) {
      case ThemeMode.system:
        return 'Theme: System';
      case ThemeMode.light:
        return 'Theme: Light';
      case ThemeMode.dark:
        return 'Theme: Dark';
    }
  }
}
