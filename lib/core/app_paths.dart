import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lokasi penyimpanan lokal aplikasi (offline-first).
///
/// Semua data berada di folder application support milik pengguna Windows:
/// `%APPDATA%\<company>\WorshipDesk\` (database, media, backup, log).
class AppPaths {
  AppPaths(this.root);

  final Directory root;

  Directory get media => Directory(p.join(root.path, 'media'));
  Directory get backups => Directory(p.join(root.path, 'backups'));
  Directory get logs => Directory(p.join(root.path, 'logs'));
  File get databaseFile => File(p.join(root.path, 'worshipdesk.db'));

  /// Membuat seluruh folder yang dibutuhkan jika belum ada.
  Future<void> ensureCreated() async {
    for (final dir in [root, media, backups, logs]) {
      await dir.create(recursive: true);
    }
  }

  static Future<AppPaths> init() async {
    final support = await getApplicationSupportDirectory();
    final paths = AppPaths(support);
    await paths.ensureCreated();
    return paths;
  }
}
