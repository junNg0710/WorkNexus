import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:work_nexus/core/database/database.dart';

Future<Set<String>> _tableNames(AppDatabase db) async {
  final rows = await db
      .customSelect("SELECT name FROM sqlite_master WHERE type = 'table'")
      .get();
  return {for (final r in rows) r.read<String>('name')};
}

/// A current-schema DB file, changed by [strip] and marked [version]: what
/// an older build, or the installed app sharing the file, leaves behind.
Future<File> _seed(int version, void Function(Database raw) strip) async {
  final dir = await Directory.systemTemp.createTemp('wn_ci_job_mig');
  addTearDown(() => dir.delete(recursive: true));
  final file = File('${dir.path}/worknexus.db');
  final seed = AppDatabase(NativeDatabase(file));
  await seed.customStatement('SELECT 1');
  await seed.close();
  final raw = sqlite3.open(file.path);
  strip(raw);
  raw.execute('PRAGMA user_version = $version;');
  raw.close();
  return file;
}

void main() {
  test('a v66 DB gets the CI job table, and it is usable', () async {
    final file = await _seed(66, (raw) {
      raw.execute('DROP TABLE cached_ci_jobs');
    });

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);

    expect(await _tableNames(db), contains('cached_ci_jobs'));
    await db.select(db.cachedCiJobs).get();
  });

  test('a DB already at the current version gets a missing table', () async {
    final file = await _seed(67, (raw) {
      raw.execute('DROP TABLE cached_ci_jobs');
    });

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);

    expect(await _tableNames(db), contains('cached_ci_jobs'));
  });

  test('a v66 DB that still has the table, and its jobs, opens', () async {
    final file = await _seed(66, (raw) {
      raw.execute(
        'INSERT INTO cached_ci_jobs (server, id, json, fetched_at) '
        "VALUES ('https://ci.example.com', 'j-1', '{}', 0)",
      );
    });

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);

    expect(await db.select(db.cachedCiJobs).get(), hasLength(1));
  });
}
