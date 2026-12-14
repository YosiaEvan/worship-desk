import 'dart:io';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';

part 'app_database.g.dart';

/// Pengaturan aplikasi (key-value). Entitas `app_settings` pada PRD bagian 7.
class AppSettings extends Table {
  TextColumn get key => text()();
  TextColumn get value => text()();

  @override
  Set<Column> get primaryKey => {key};
}

/// Song catalog. Lyrics stay local and are not required for a song title-only entry.
class Songs extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  TextColumn get author => text().nullable()();
  TextColumn get copyright => text().nullable()();
  TextColumn get ccliNumber => text().nullable()();
  TextColumn get lyrics => text().withDefault(const Constant(''))();
  TextColumn get groupName => text().nullable()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

class SongSections extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get songId =>
      integer().references(Songs, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()();
  TextColumn get title => text()();
  IntColumn get orderIndex => integer()();
  IntColumn get repeatCount => integer().withDefault(const Constant(1))();
}

class SongSlides extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get sectionId =>
      integer().references(SongSections, #id, onDelete: KeyAction.cascade)();
  IntColumn get orderIndex => integer()();
  TextColumn get content => text()();
}

class Schedules extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
}

class ScheduleItems extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get scheduleId =>
      integer().references(Schedules, #id, onDelete: KeyAction.cascade)();
  TextColumn get type => text()();
  TextColumn get title => text()();
  TextColumn get data => text().withDefault(const Constant('{}'))();
  IntColumn get orderIndex => integer()();
}

@DriftDatabase(
  tables: [
    AppSettings,
    Songs,
    SongSections,
    SongSlides,
    Schedules,
    ScheduleItems
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(File file) : super(_open(file));

  /// Untuk pengujian: database in-memory.
  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 7;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _createScriptureCache(m);
          await _createScriptureEntries(m);
          await _createScriptureVerses(m);
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) await m.createTable(songs);
          if (from < 3) {
            await m.createTable(songSections);
            await m.createTable(songSlides);
          }
          if (from < 4) {
            await m.createTable(schedules);
            await m.createTable(scheduleItems);
          }
          if (from < 5) await _createScriptureCache(m);
          if (from < 6) await _createScriptureEntries(m);
          if (from < 7) await _createScriptureVerses(m);
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );

  Future<void> _createScriptureCache(Migrator m) =>
      m.database.customStatement('''
    CREATE TABLE IF NOT EXISTS scripture_cache (
      cache_key TEXT NOT NULL PRIMARY KEY,
      bible_id TEXT NOT NULL,
      passage_id TEXT NOT NULL,
      response_json TEXT NOT NULL,
      cached_at TEXT NOT NULL
    )
  ''');

  Future<void> _createScriptureEntries(Migrator m) =>
      m.database.customStatement('''
    CREATE TABLE IF NOT EXISTS scripture_entries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      book_code TEXT NOT NULL,
      book_name TEXT NOT NULL,
      chapter INTEGER NOT NULL,
      title TEXT NOT NULL DEFAULT '',
      reference TEXT NOT NULL,
      content TEXT NOT NULL,
      created_at TEXT NOT NULL
    )
  ''');

  Future<void> _createScriptureVerses(Migrator m) =>
      m.database.customStatement('''
    CREATE TABLE IF NOT EXISTS scripture_verses (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      scripture_entry_id INTEGER NOT NULL
        REFERENCES scripture_entries(id) ON DELETE CASCADE,
      chapter INTEGER NOT NULL,
      verse INTEGER NOT NULL,
      text TEXT NOT NULL
    )
  ''');

  Future<List<ScriptureEntry>> getScriptureEntries() => customSelect(
        'SELECT id, book_code, book_name, chapter, title, reference, content, created_at '
        'FROM scripture_entries ORDER BY book_code, chapter, id',
      ).map(ScriptureEntry.fromRow).get();

  Future<int> saveScriptureEntry({
    required String bookCode,
    required String bookName,
    required int chapter,
    required String title,
    required String reference,
    required String content,
    required List<ScriptureVerseDraft> verses,
  }) async =>
      transaction(() async {
        final entryId = await customInsert(
          'INSERT INTO scripture_entries '
          '(book_code, book_name, chapter, title, reference, content, created_at) '
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
          variables: [
            Variable.withString(bookCode),
            Variable.withString(bookName),
            Variable.withInt(chapter),
            Variable.withString(title),
            Variable.withString(reference),
            Variable.withString(content),
            Variable.withString(DateTime.now().toUtc().toIso8601String()),
          ],
        );
        for (final verse in verses) {
          await customInsert(
            'INSERT INTO scripture_verses '
            '(scripture_entry_id, chapter, verse, text) VALUES (?, ?, ?, ?)',
            variables: [
              Variable.withInt(entryId),
              Variable.withInt(verse.chapter),
              Variable.withInt(verse.verse),
              Variable.withString(verse.text),
            ],
          );
        }
        return entryId;
      });

  Future<List<ScriptureVerse>> getScriptureVerses(int entryId) => customSelect(
        'SELECT chapter, verse, text FROM scripture_verses '
        'WHERE scripture_entry_id = ? ORDER BY chapter, verse',
        variables: [Variable.withInt(entryId)],
      ).map(ScriptureVerse.fromRow).get();

  Future<int> deleteScriptureEntry(int id) => customUpdate(
        'DELETE FROM scripture_entries WHERE id = ?',
        variables: [Variable.withInt(id)],
        updates: {},
      );

  Future<int> deleteScriptureEntriesForChapter({
    required String bookCode,
    required int chapter,
  }) =>
      customUpdate(
        'DELETE FROM scripture_entries WHERE book_code = ? AND chapter = ?',
        variables: [Variable.withString(bookCode), Variable.withInt(chapter)],
        updates: {},
      );

  Future<ScriptureCacheEntry?> getScriptureCache({
    required String bibleId,
    required String passageId,
  }) async {
    final key = _scriptureCacheKey(bibleId, passageId);
    var row = await _scriptureCacheRow(key);
    if (row == null) {
      // Full-TB imports are stored one chapter per row. Let a verse lookup
      // reuse its chapter instead of making another network request.
      final verse = RegExp(r'^([A-Z0-9]{3}\.\d+)\.\d+(?:-\d+)?$')
          .firstMatch(passageId.trim().toUpperCase());
      if (verse != null) {
        row = await _scriptureCacheRow(
            _scriptureCacheKey(bibleId, verse.group(1)!));
      }
    }
    if (row == null) return null;
    return ScriptureCacheEntry(
      bibleId: row.read<String>('bible_id'),
      passageId: row.read<String>('passage_id'),
      responseJson: row.read<String>('response_json'),
      cachedAt: DateTime.parse(row.read<String>('cached_at')),
    );
  }

  Future<QueryRow?> _scriptureCacheRow(String key) => customSelect(
        'SELECT bible_id, passage_id, response_json, cached_at '
        'FROM scripture_cache WHERE cache_key = ?',
        variables: [Variable.withString(key)],
      ).getSingleOrNull();

  Future<void> saveScriptureCache({
    required String bibleId,
    required String passageId,
    required String responseJson,
  }) async {
    final key = _scriptureCacheKey(bibleId, passageId);
    await customStatement(
      'INSERT INTO scripture_cache '
      '(cache_key, bible_id, passage_id, response_json, cached_at) '
      'VALUES (?, ?, ?, ?, ?) ON CONFLICT(cache_key) DO UPDATE SET '
      'response_json = excluded.response_json, cached_at = excluded.cached_at',
      [
        key,
        bibleId,
        passageId,
        responseJson,
        DateTime.now().toUtc().toIso8601String()
      ],
    );
  }

  String _scriptureCacheKey(String bibleId, String passageId) =>
      '${bibleId.trim()}:${passageId.trim().toUpperCase()}';

  Future<String?> getSetting(String key) async {
    final row = await (select(appSettings)..where((t) => t.key.equals(key)))
        .getSingleOrNull();
    return row?.value;
  }

  Future<void> setSetting(String key, String value) {
    return into(appSettings).insertOnConflictUpdate(
      AppSettingsCompanion.insert(key: key, value: value),
    );
  }

  Stream<List<Song>> watchAllSongs() =>
      (select(songs)..orderBy([(song) => OrderingTerm(expression: song.title)]))
          .watch();

  Future<int> saveSong(SongsCompanion song, {int? id}) async {
    final now = DateTime.now();
    final values = song.copyWith(updatedAt: Value(now));
    if (id == null) {
      return into(songs).insert(values.copyWith(createdAt: Value(now)));
    }
    await (update(songs)..where((row) => row.id.equals(id))).write(values);
    return id;
  }

  Future<int> deleteSong(int id) =>
      (delete(songs)..where((row) => row.id.equals(id))).go();

  Future<void> importSongs(List<SongsCompanion> imported) async {
    await transaction(() async {
      for (final song in imported) {
        await into(songs).insertOnConflictUpdate(song);
      }
    });
  }

  Future<List<SongSectionDraft>> getSongStructure(int songId) async {
    final sections = await (select(songSections)
          ..where((row) => row.songId.equals(songId))
          ..orderBy([(row) => OrderingTerm(expression: row.orderIndex)]))
        .get();
    final result = <SongSectionDraft>[];
    for (final section in sections) {
      final slides = await (select(songSlides)
            ..where((row) => row.sectionId.equals(section.id))
            ..orderBy([(row) => OrderingTerm(expression: row.orderIndex)]))
          .get();
      result.add(SongSectionDraft(
        type: section.type,
        title: section.title,
        repeatCount: section.repeatCount,
        slides: slides.map((slide) => slide.content).toList(),
      ));
    }
    return result;
  }

  Future<List<String>> getExpandedSongSlides(int songId) async {
    final structure = await getSongStructure(songId);
    return [
      for (final section in structure)
        for (var repeat = 0; repeat < section.repeatCount; repeat++)
          ...section.slides,
    ];
  }

  Future<void> saveSongStructure(
      int songId, List<SongSectionDraft> structure) async {
    await transaction(() async {
      await (delete(songSections)..where((row) => row.songId.equals(songId)))
          .go();
      for (var sectionIndex = 0;
          sectionIndex < structure.length;
          sectionIndex++) {
        final section = structure[sectionIndex];
        final sectionId = await into(songSections).insert(
          SongSectionsCompanion.insert(
            songId: songId,
            type: section.type,
            title: section.title,
            orderIndex: sectionIndex,
            repeatCount: Value(section.repeatCount),
          ),
        );
        for (var slideIndex = 0;
            slideIndex < section.slides.length;
            slideIndex++) {
          await into(songSlides).insert(SongSlidesCompanion.insert(
            sectionId: sectionId,
            orderIndex: slideIndex,
            content: section.slides[slideIndex],
          ));
        }
      }
    });
  }

  Future<List<Schedule>> getAllSchedules() =>
      (select(schedules)..orderBy([(row) => OrderingTerm.desc(row.updatedAt)]))
          .get();

  Future<List<ScheduleItemDraft>> getScheduleItems(int scheduleId) async {
    final items = await (select(scheduleItems)
          ..where((row) => row.scheduleId.equals(scheduleId))
          ..orderBy([(row) => OrderingTerm(expression: row.orderIndex)]))
        .get();
    return items.map((item) {
      final data = jsonDecode(item.data) as Map<String, dynamic>;
      final slides =
          (data['slides'] as List?)?.whereType<String>().toList() ?? <String>[];
      final references =
          (data['references'] as List?)?.whereType<String>().toList() ??
              <String>[];
      final lineStyles = (data['lineStyles'] as List?)
              ?.map((slideStyles) => (slideStyles as List? ?? [])
                  .map((style) => Map<String, dynamic>.from(style as Map))
                  .toList())
              .toList() ??
          <List<Map<String, dynamic>>>[];
      return ScheduleItemDraft(
        type: item.type,
        title: item.title,
        slides: slides.isEmpty ? [item.title] : slides,
        references: references,
        lineStyles: lineStyles,
        fontSize: (data['fontSize'] as num?)?.toDouble(),
      );
    }).toList();
  }

  Future<int> saveScheduleRecord({
    int? id,
    required String title,
    required List<ScheduleItemDraft> items,
  }) async {
    final now = DateTime.now();
    return transaction(() async {
      final scheduleId = id == null
          ? await into(schedules).insert(SchedulesCompanion.insert(
              title: title,
              createdAt: now,
              updatedAt: now,
            ))
          : id;
      if (id != null) {
        await (update(schedules)..where((row) => row.id.equals(id))).write(
          SchedulesCompanion(title: Value(title), updatedAt: Value(now)),
        );
        await (delete(scheduleItems)..where((row) => row.scheduleId.equals(id)))
            .go();
      }
      for (var index = 0; index < items.length; index++) {
        final item = items[index];
        await into(scheduleItems).insert(ScheduleItemsCompanion.insert(
          scheduleId: scheduleId,
          type: item.type,
          title: item.title,
          data: Value(jsonEncode({
            'slides': item.slides,
            'references': item.references,
            'lineStyles': item.lineStyles,
            'fontSize': item.fontSize,
          })),
          orderIndex: index,
        ));
      }
      return scheduleId;
    });
  }

  Future<int> deleteScheduleRecord(int id) async =>
      (delete(schedules)..where((row) => row.id.equals(id))).go();
}

class SongSectionDraft {
  const SongSectionDraft({
    required this.type,
    required this.title,
    required this.repeatCount,
    required this.slides,
  });

  final String type;
  final String title;
  final int repeatCount;
  final List<String> slides;
}

class ScheduleItemDraft {
  const ScheduleItemDraft({
    required this.type,
    required this.title,
    required this.slides,
    this.references = const [],
    this.lineStyles = const [],
    this.fontSize,
  });

  final String type;
  final String title;
  final List<String> slides;
  final List<String> references;
  final List<List<Map<String, dynamic>>> lineStyles;
  final double? fontSize;
}

class ScriptureCacheEntry {
  const ScriptureCacheEntry({
    required this.bibleId,
    required this.passageId,
    required this.responseJson,
    required this.cachedAt,
  });

  final String bibleId;
  final String passageId;
  final String responseJson;
  final DateTime cachedAt;
}

class ScriptureEntry {
  const ScriptureEntry({
    required this.id,
    required this.bookCode,
    required this.bookName,
    required this.chapter,
    required this.title,
    required this.reference,
    required this.content,
    required this.createdAt,
  });

  final int id;
  final String bookCode;
  final String bookName;
  final int chapter;
  final String title;
  final String reference;
  final String content;
  final DateTime createdAt;

  factory ScriptureEntry.fromRow(QueryRow row) => ScriptureEntry(
        id: row.read<int>('id'),
        bookCode: row.read<String>('book_code'),
        bookName: row.read<String>('book_name'),
        chapter: row.read<int>('chapter'),
        title: row.read<String>('title'),
        reference: row.read<String>('reference'),
        content: row.read<String>('content'),
        createdAt: DateTime.parse(row.read<String>('created_at')),
      );
}

class ScriptureVerseDraft {
  const ScriptureVerseDraft({
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final int chapter;
  final int verse;
  final String text;
}

class ScriptureVerse {
  const ScriptureVerse({
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final int chapter;
  final int verse;
  final String text;

  factory ScriptureVerse.fromRow(QueryRow row) => ScriptureVerse(
        chapter: row.read<int>('chapter'),
        verse: row.read<int>('verse'),
        text: row.read<String>('text'),
      );
}

LazyDatabase _open(File file) {
  return LazyDatabase(() async => NativeDatabase.createInBackground(file));
}
