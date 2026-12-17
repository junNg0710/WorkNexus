import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:work_nexus/core/data/mappers/mappers.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/settings/app_settings.dart';

/// A test build briefly stored the ticket layout as 'auto' under schema 67.
/// This version, back on 66, still opens that database and reads the layout
/// as two panes, the default.
void main() {
  test('a v67 database holding the auto layout opens as two panes', () async {
    final dir = await Directory.systemTemp.createTemp('wn_layout_back');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/worknexus.db');
    final first = AppDatabase(NativeDatabase(file));
    await first.saveSettings(
      const SettingsCompanion(detailLayout: Value('auto')),
    );
    await first.close();
    sqlite3.open(file.path)
      ..execute('PRAGMA user_version = 67')
      ..close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final row = await db.getSettings();
    expect(row, isNotNull);
    if (row == null) return;
    expect(appSettingsFromRow(row).detailLayout, DetailLayout.twoPane);
  });
}
