import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:work_nexus/core/data/mappers/mappers.dart';
import 'package:work_nexus/core/database/database.dart';
import 'package:work_nexus/core/settings/app_settings.dart';
import 'package:work_nexus/core/settings/link_preview_mode.dart';

/// A current-schema DB file without the Link previews column, marked
/// [version]: what an older build, or the installed app sharing the file,
/// leaves behind.
Future<File> _seed(int version, {bool drop = true}) async {
  final dir = await Directory.systemTemp.createTemp('wn_link_previews');
  addTearDown(() => dir.delete(recursive: true));
  final file = File('${dir.path}/worknexus.db');
  final seed = AppDatabase(NativeDatabase(file));
  await seed
      .into(seed.settings)
      .insert(
        appSettingsToCompanion(
          const AppSettings(chatLinkPreviews: LinkPreviewMode.minimal),
        ),
      );
  await seed.close();
  final raw = sqlite3.open(file.path);
  if (drop) raw.execute('ALTER TABLE settings DROP COLUMN chat_link_previews');
  raw.execute('PRAGMA user_version = $version;');
  raw.close();
  return file;
}

void main() {
  test('Full unless chosen; a choice is kept and read back', () async {
    expect(const AppSettings().chatLinkPreviews, LinkPreviewMode.full);
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    for (final mode in LinkPreviewMode.values) {
      await db
          .into(db.settings)
          .insertOnConflictUpdate(
            appSettingsToCompanion(AppSettings(chatLinkPreviews: mode)),
          );
      final row = await db.select(db.settings).getSingle();
      expect(appSettingsFromRow(row).chatLinkPreviews, mode);
    }
  });

  test('a v67 DB gets the column, at Full', () async {
    final db = AppDatabase(NativeDatabase(await _seed(67)));
    addTearDown(db.close);
    final row = await db.select(db.settings).getSingle();
    expect(appSettingsFromRow(row).chatLinkPreviews, LinkPreviewMode.full);
  });

  test('a v67 DB that still has the column keeps the choice', () async {
    final db = AppDatabase(NativeDatabase(await _seed(67, drop: false)));
    addTearDown(db.close);
    final row = await db.select(db.settings).getSingle();
    expect(appSettingsFromRow(row).chatLinkPreviews, LinkPreviewMode.minimal);
  });

  test('an unknown stored value reads as Full', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.settings)
        .insert(appSettingsToCompanion(const AppSettings()));
    await db.customStatement(
      "UPDATE settings SET chat_link_previews = 'compact'",
    );
    final row = await db.select(db.settings).getSingle();
    expect(appSettingsFromRow(row).chatLinkPreviews, LinkPreviewMode.full);
  });
}
