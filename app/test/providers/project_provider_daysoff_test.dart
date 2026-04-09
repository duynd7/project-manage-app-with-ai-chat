import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:project_manage/models/days_off.dart';

void main() {
  late Directory tmpDir;
  late Box<DaysOff> box;

  setUpAll(() async {
    tmpDir = await Directory.systemTemp.createTemp('hive_test_');
    Hive.init(tmpDir.path);
    if (!Hive.isAdapterRegistered(7)) {
      Hive.registerAdapter(DaysOffAdapter());
    }
    box = await Hive.openBox<DaysOff>('days_off_test');
  });

  tearDownAll(() async {
    await box.close();
    await tmpDir.delete(recursive: true);
  });

  setUp(() async {
    await box.clear();
  });

  test('clearing box before put removes stale entries from prior project', () async {
    // Simulate stale entry from kvtm project (res_3 = DungNLP)
    await box.put('res_3', DaysOff(
      resourceId: 'res_3',
      dates: [DateTime(2026, 3, 24)],
    ));
    expect(box.length, 1);

    // Now load cdm project — res_3 = DuyND7 with NO off days
    // Fix: clear box first, then put new entries (empty list)
    await box.clear();
    // daysOff list for cdm is empty — no puts happen
    expect(box.length, 0);
    expect(box.get('res_3'), isNull);
  });
}
