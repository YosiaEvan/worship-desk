import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:worshipdesk/core/database/app_database.dart';

void main() {
  test('pengaturan tersimpan dan dapat dibaca kembali dari database lokal',
      () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);

    expect(await db.getSetting('launch_count'), isNull);
    await db.setSetting('launch_count', '1');
    await db.setSetting('launch_count', '2');
    expect(await db.getSetting('launch_count'), '2');
  });
}
