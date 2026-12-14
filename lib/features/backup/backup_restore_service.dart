import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;

import '../../core/app_paths.dart';
import '../../core/database/app_database.dart';

class BackupVerification {
  const BackupVerification({
    required this.createdAt,
    required this.mediaFileCount,
    required this.integrity,
  });

  final DateTime createdAt;
  final int mediaFileCount;
  final String integrity;
}

class BackupRestoreService {
  const BackupRestoreService(this.paths, this.database);

  final AppPaths paths;
  final AppDatabase database;

  static const _manifestName = 'manifest.json';
  static const _databaseName = 'worshipdesk.db';
  static const _mediaDirectoryName = 'media';
  static const _manifestVersion = 1;
  static const _tableNames = [
    'app_settings',
    'songs',
    'song_sections',
    'song_slides',
    'schedules',
    'schedule_items',
    'scripture_cache',
    'scripture_entries',
    'scripture_verses',
  ];

  Future<Directory> createBackup(Directory destination) async {
    await paths.ensureCreated();
    await destination.create(recursive: true);
    final destinationPath = p.normalize(destination.absolute.path);
    final mediaPath = p.normalize(paths.media.absolute.path);
    if (p.equals(destinationPath, mediaPath) ||
        p.isWithin(mediaPath, destinationPath)) {
      throw StateError('Pilih folder tujuan di luar folder media WorshipDesk.');
    }
    final checkpoint =
        await database.customSelect('PRAGMA wal_checkpoint(FULL)').getSingle();
    if (checkpoint.data.values.first != 0) {
      throw StateError('Database sedang digunakan; backup belum dibuat.');
    }

    final timestamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .replaceAll('.', '-');
    final backup =
        Directory(p.join(destination.path, 'WorshipDesk-$timestamp'));
    await backup.create();
    try {
      await database.transaction(() async {
        final databaseCopy = await paths.databaseFile.copy(
          p.join(backup.path, _databaseName),
        );
        final mediaTarget = Directory(p.join(backup.path, _mediaDirectoryName));
        await mediaTarget.create();
        final mediaFiles = await _copyMedia(paths.media, mediaTarget);
        final manifest = {
          'format': 'worshipdesk-backup',
          'formatVersion': _manifestVersion,
          'schemaVersion': database.schemaVersion,
          'createdAt': DateTime.now().toUtc().toIso8601String(),
          'database': {
            'file': _databaseName,
            'bytes': await databaseCopy.length(),
            'sha256': await _fileSha256(databaseCopy),
          },
          'media': mediaFiles,
        };
        await File(p.join(backup.path, _manifestName)).writeAsString(
          const JsonEncoder.withIndent('  ').convert(manifest),
        );
      });
      await verifyBackup(backup);
      return backup;
    } catch (_) {
      if (await backup.exists()) await backup.delete(recursive: true);
      rethrow;
    }
  }

  Future<BackupVerification> verifyBackup(Directory backup) async {
    final manifestFile = File(p.join(backup.path, _manifestName));
    if (!await manifestFile.exists()) {
      throw const FormatException('Backup tidak memiliki manifest.json.');
    }
    final manifest = jsonDecode(await manifestFile.readAsString());
    if (manifest is! Map<String, dynamic> ||
        manifest['format'] != 'worshipdesk-backup' ||
        manifest['formatVersion'] != _manifestVersion ||
        manifest['schemaVersion'] != database.schemaVersion) {
      throw const FormatException(
          'Format atau versi database backup tidak didukung.');
    }
    final databaseInfo = manifest['database'];
    if (databaseInfo is! Map<String, dynamic> ||
        databaseInfo['file'] != _databaseName) {
      throw const FormatException('Informasi database backup tidak valid.');
    }
    final databaseFile = File(p.join(backup.path, _databaseName));
    if (!await databaseFile.exists() ||
        await databaseFile.length() != databaseInfo['bytes'] ||
        await _fileSha256(databaseFile) != databaseInfo['sha256']) {
      throw const FormatException('File database backup tidak lengkap.');
    }
    final manifestMedia = manifest['media'];
    if (manifestMedia is! List) {
      throw const FormatException('Daftar file media backup tidak valid.');
    }
    final expectedMediaPaths = <String>{};
    for (final entry in manifestMedia) {
      if (entry is! Map<String, dynamic> || entry['path'] is! String) {
        throw const FormatException('Manifest media berisi data tidak valid.');
      }
      final relative = entry['path'] as String;
      if (p.isAbsolute(relative) || p.split(relative).contains('..')) {
        throw const FormatException(
            'Manifest berisi path media yang tidak aman.');
      }
      expectedMediaPaths.add(p.normalize(relative));
      final file = File(p.join(backup.path, _mediaDirectoryName, relative));
      if (!await file.exists() ||
          await file.length() != entry['bytes'] ||
          await _fileSha256(file) != entry['sha256']) {
        throw FormatException('File media backup tidak lengkap: $relative');
      }
    }
    final mediaDirectory = Directory(p.join(backup.path, _mediaDirectoryName));
    if (!await mediaDirectory.exists()) {
      throw const FormatException('Folder media backup tidak ditemukan.');
    }
    final actualMediaPaths = <String>{};
    await for (final entity
        in mediaDirectory.list(recursive: true, followLinks: false)) {
      if (entity is File) {
        actualMediaPaths.add(
          p.normalize(p.relative(entity.path, from: mediaDirectory.path)),
        );
      }
    }
    if (actualMediaPaths.length != expectedMediaPaths.length ||
        !actualMediaPaths.containsAll(expectedMediaPaths)) {
      throw const FormatException(
          'Daftar file media berbeda dari manifest backup.');
    }

    final backupDb = AppDatabase(databaseFile);
    try {
      final integrityRow =
          await backupDb.customSelect('PRAGMA integrity_check').getSingle();
      final integrity = integrityRow.data.values.first.toString();
      if (integrity.toLowerCase() != 'ok') {
        throw FormatException('Integritas database backup: $integrity');
      }
      for (final table in _tableNames) {
        await backupDb.customSelect('SELECT * FROM "$table" LIMIT 0').get();
      }
      return BackupVerification(
        createdAt: DateTime.parse(manifest['createdAt'] as String),
        mediaFileCount: manifestMedia.length,
        integrity: integrity,
      );
    } finally {
      await backupDb.close();
    }
  }

  Future<void> restoreBackup(Directory backup) async {
    await verifyBackup(backup);

    final staging = Directory(p.join(paths.root.path, 'media_restore_staging'));
    final previous =
        Directory(p.join(paths.root.path, 'media_restore_previous'));
    if (await staging.exists()) await staging.delete(recursive: true);
    if (await previous.exists()) await previous.delete(recursive: true);
    await staging.create(recursive: true);
    await _copyMedia(
      Directory(p.join(backup.path, _mediaDirectoryName)),
      staging,
    );

    var movedPrevious = false;
    var movedStaging = false;
    var databaseRestored = false;
    try {
      if (await paths.media.exists()) {
        await paths.media.rename(previous.path);
        movedPrevious = true;
      }
      await staging.rename(paths.media.path);
      movedStaging = true;

      final backupDbPath = p.join(backup.path, _databaseName);
      await database
          .customStatement('ATTACH DATABASE ? AS restore_db', [backupDbPath]);
      try {
        await database.transaction(() async {
          for (final table in [
            'schedule_items',
            'schedules',
            'song_slides',
            'song_sections',
            'songs',
            'scripture_verses',
            'scripture_entries',
            'scripture_cache',
            'app_settings',
          ]) {
            await database.customStatement('DELETE FROM main."$table"');
          }
          for (final table in _tableNames) {
            await database.customStatement(
              'INSERT INTO main."$table" SELECT * FROM restore_db."$table"',
            );
          }
          final integrityRow =
              await database.customSelect('PRAGMA integrity_check').getSingle();
          if (integrityRow.data.values.first.toString().toLowerCase() != 'ok') {
            throw const FormatException(
                'Integritas database tidak valid setelah restore.');
          }
        });
        databaseRestored = true;
      } finally {
        await database.customStatement('DETACH DATABASE restore_db');
      }
      if (movedPrevious && await previous.exists()) {
        try {
          await previous.delete(recursive: true);
        } on FileSystemException {
          // Restore succeeded; retaining the previous media is safer than
          // rolling media back after the database transaction has committed.
        }
      }
    } catch (_) {
      if (!databaseRestored) {
        if (movedStaging && await paths.media.exists()) {
          await paths.media.delete(recursive: true);
        }
        if (movedPrevious && await previous.exists()) {
          await previous.rename(paths.media.path);
        }
      }
      rethrow;
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  }

  Future<List<Map<String, Object>>> _copyMedia(
    Directory source,
    Directory destination,
  ) async {
    final files = <Map<String, Object>>[];
    if (!await source.exists()) return files;
    await for (final entity
        in source.list(recursive: true, followLinks: false)) {
      if (entity is! File) continue;
      final relative = p.relative(entity.path, from: source.path);
      final output = File(p.join(destination.path, relative));
      await output.parent.create(recursive: true);
      await entity.copy(output.path);
      files.add({
        'path': p.posix.joinAll(p.split(relative)),
        'bytes': await output.length(),
        'sha256': await _fileSha256(output),
      });
    }
    return files;
  }

  Future<String> _fileSha256(File file) async =>
      (await sha256.bind(file.openRead()).first).toString();
}
