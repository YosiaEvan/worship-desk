import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app_paths.dart';
import 'database/app_database.dart';

/// Di-override di `main()` setelah inisialisasi.
final appPathsProvider = Provider<AppPaths>(
  (ref) => throw UnimplementedError('appPathsProvider belum di-override'),
);

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase(ref.watch(appPathsProvider).databaseFile);
  ref.onDispose(db.close);
  return db;
});
