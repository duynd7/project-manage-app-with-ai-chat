import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:project_manage/providers/theme_controller.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('initial mode is ThemeMode.system', () {
    final ctrl = ThemeController();
    expect(ctrl.mode, ThemeMode.system);
  });

  test('cycle: system → light → dark → system', () async {
    final ctrl = ThemeController();
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.light);
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.dark);
    await ctrl.cycle();
    expect(ctrl.mode, ThemeMode.system);
  });

  test('load restores persisted mode', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 1}); // light = index 1
    final ctrl = ThemeController();
    await ctrl.load();
    expect(ctrl.mode, ThemeMode.light);
  });

  test('cycle persists selection', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    // New instance reads from prefs
    final ctrl2 = ThemeController();
    await ctrl2.load();
    expect(ctrl2.mode, ThemeMode.light);
  });

  test('icon is brightness_auto for system', () {
    final ctrl = ThemeController();
    expect(ctrl.icon, Icons.brightness_auto);
  });

  test('icon is brightness_5 for light', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    expect(ctrl.icon, Icons.brightness_5);
  });

  test('icon is brightness_2 for dark', () async {
    final ctrl = ThemeController();
    await ctrl.cycle(); // → light
    await ctrl.cycle(); // → dark
    expect(ctrl.icon, Icons.brightness_2);
  });

  test('tooltip matches mode', () async {
    final ctrl = ThemeController();
    expect(ctrl.tooltip, 'Theme: System');
    await ctrl.cycle();
    expect(ctrl.tooltip, 'Theme: Light');
    await ctrl.cycle();
    expect(ctrl.tooltip, 'Theme: Dark');
  });

  test('notifyListeners called on cycle', () async {
    final ctrl = ThemeController();
    var notified = false;
    ctrl.addListener(() => notified = true);
    await ctrl.cycle();
    expect(notified, isTrue);
  });
}
