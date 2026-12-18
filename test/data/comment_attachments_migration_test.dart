import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:work_nexus/core/data/mappers/mappers.dart';
import 'package:work_nexus/core/database/database.dart';

/// v66 adds `comments.attachments_json`; the comments already stored stay.
void main() {
  late File file;

  setUp(() async {
    final dir = await Directory.systemTemp.createTemp('wn_comment_files');
    addTearDown(() => dir.delete(recursive: true));
    file = File('${dir.path}/worknexus.db');
    final db = AppDatabase(NativeDatabase(file));
    await db.customStatement(
      'INSERT INTO comments (id, ticket_id, author_name, body, created_at) '
      "VALUES ('c1', 'zt:bug:1', 'Nam', 'text', 0)",
    );
    await db.close();
  });

  Future<void> expectUpgraded() async {
    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    final comment = commentFromRow(await db.select(db.comments).getSingle());
    expect(comment.body, 'text');
    expect(comment.attachments, isEmpty);
  }

  test('a v65 database gains the column and keeps its comments', () async {
    sqlite3.open(file.path)
      ..execute('ALTER TABLE comments DROP COLUMN attachments_json')
      ..execute('PRAGMA user_version = 65')
      ..close();
    await expectUpgraded();
  });

  test('a v65 database that already has the column still opens', () async {
    sqlite3.open(file.path)
      ..execute('PRAGMA user_version = 65')
      ..close();
    await expectUpgraded();
  });
}
