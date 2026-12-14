import 'package:flutter/material.dart';

import '../../core/app_paths.dart';
import '../../core/database/app_database.dart';

class LocalDatabaseDialog extends StatefulWidget {
  const LocalDatabaseDialog({
    super.key,
    required this.paths,
    required this.database,
  });

  final AppPaths paths;
  final AppDatabase database;

  @override
  State<LocalDatabaseDialog> createState() => _LocalDatabaseDialogState();
}

class _LocalDatabaseDialogState extends State<LocalDatabaseDialog> {
  late Future<_DatabaseStatus> _status = _readStatus();

  Future<_DatabaseStatus> _readStatus() async {
    final tables = <String, int>{};
    for (final table in [
      'app_settings',
      'songs',
      'song_sections',
      'song_slides',
      'schedules',
      'schedule_items',
      'scripture_entries',
      'scripture_verses',
      'scripture_cache',
    ]) {
      final row = await widget.database
          .customSelect('SELECT COUNT(*) AS total FROM "$table"')
          .getSingle();
      tables[table] = row.read<int>('total');
    }
    final result = await widget.database
        .customSelect('PRAGMA integrity_check')
        .getSingle();
    return _DatabaseStatus(
      tables: tables,
      integrity: result.data.values.first.toString(),
    );
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Database lokal'),
        content: SizedBox(
          width: 500,
          child: FutureBuilder<_DatabaseStatus>(
            future: _status,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                if (snapshot.hasError) {
                  return Text('Gagal membaca database: ${snapshot.error}');
                }
                return const SizedBox(
                  height: 100,
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final status = snapshot.data!;
              return SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Lokasi file SQLite'),
                    SelectableText(widget.paths.databaseFile.path),
                    const SizedBox(height: 16),
                    Text('Pemeriksaan integritas: ${status.integrity}'),
                    const SizedBox(height: 12),
                    const Text('Jumlah data lokal'),
                    for (final entry in status.tables.entries)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(entry.key),
                        trailing: Text('${entry.value}'),
                      ),
                    const Text(
                      'Data disimpan di perangkat dan tetap tersedia tanpa internet.',
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: () => setState(() => _status = _readStatus()),
            icon: const Icon(Icons.refresh),
            label: const Text('Periksa lagi'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      );
}

class _DatabaseStatus {
  const _DatabaseStatus({required this.tables, required this.integrity});

  final Map<String, int> tables;
  final String integrity;
}
