import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/database/app_database.dart';
import 'sonnylab_bible_api.dart';

class ManualScriptureDialog extends StatefulWidget {
  const ManualScriptureDialog({
    super.key,
    required this.database,
    required this.onAddToSchedule,
  });

  final AppDatabase database;
  final Future<void> Function(
      ScriptureEntry entry, List<ScriptureVerse> verses) onAddToSchedule;

  @override
  State<ManualScriptureDialog> createState() => _ManualScriptureDialogState();
}

class _ManualScriptureDialogState extends State<ManualScriptureDialog> {
  final _chapter = TextEditingController(text: '1');
  final _api = SonnyLabBibleApi();
  late Future<List<ScriptureEntry>> _entriesFuture;
  String _bookCode = 'GEN';
  bool _importing = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _entriesFuture = widget.database.getScriptureEntries();
  }

  @override
  void dispose() {
    _chapter.dispose();
    super.dispose();
  }

  Future<void> _importChapter() async {
    final chapter = int.tryParse(_chapter.text.trim());
    if (chapter == null || chapter < 1) {
      setState(() => _message = 'Isi nomor pasal yang valid.');
      return;
    }
    final book = _books.firstWhere((item) => item.code == _bookCode);
    final existing = await widget.database.getScriptureEntries();
    setState(() {
      _importing = true;
      _message = null;
    });
    try {
      final passageId = '${book.code}.$chapter';
      final cached = await widget.database.getScriptureCache(
        bibleId: 'sonnylab-tb',
        passageId: passageId,
      );
      if (cached != null &&
          existing.any((entry) =>
              entry.bookCode == book.code && entry.chapter == chapter)) {
        setState(() =>
            _message = '${book.name} $chapter TB sudah ada di database lokal.');
        return;
      }
      late final List<ApiBibleVerse> verses;
      if (cached != null) {
        final rows = (jsonDecode(cached.responseJson) as List<dynamic>);
        verses = rows
            .map((row) => ApiBibleVerse(
                  verse: row['verse'] as int,
                  type: row['type'] as String,
                  content: row['content'] as String,
                ))
            .toList();
      } else {
        final apiBook = switch (book.code) {
          'ACT' => 'Kisah',
          'SNG' => 'KidungAgung',
          _ => book.name.replaceFirstMapped(
                RegExp(r'^([1-3])\s+'),
                (match) => match.group(1)!,
              ),
        };
        verses = await _api.getChapter(book: apiBook, chapter: chapter);
        await widget.database.saveScriptureCache(
          bibleId: 'sonnylab-tb',
          passageId: passageId,
          responseJson: jsonEncode(verses
              .map((verse) => {
                    'verse': verse.verse,
                    'type': verse.type,
                    'content': verse.content,
                  })
              .toList()),
        );
      }

      final sections = <({String title, List<ApiBibleVerse> verses})>[];
      var sectionTitle = '';
      var sectionVerses = <ApiBibleVerse>[];
      void finishSection() {
        if (sectionVerses.isNotEmpty) {
          sections.add((title: sectionTitle, verses: sectionVerses));
        }
        sectionVerses = <ApiBibleVerse>[];
      }

      for (final verse in verses) {
        if (verse.type == 'title') {
          finishSection();
          sectionTitle = verse.content;
        } else if (verse.verse > 0) {
          sectionVerses.add(verse);
        }
      }
      finishSection();
      if (sections.isEmpty) {
        throw const FormatException('Tidak ada teks ayat yang dapat disimpan.');
      }

      await widget.database.deleteScriptureEntriesForChapter(
        bookCode: book.code,
        chapter: chapter,
      );
      for (final section in sections) {
        final sectionVerses = section.verses;
        final firstVerse = sectionVerses.first.verse;
        final lastVerse = sectionVerses.last.verse;
        final reference = '$chapter:$firstVerse-$lastVerse';
        await widget.database.saveScriptureEntry(
          bookCode: book.code,
          bookName: book.name,
          chapter: chapter,
          title: section.title,
          reference: reference,
          content: sectionVerses.map((verse) => verse.content).join(' '),
          verses: sectionVerses
              .map((verse) => ScriptureVerseDraft(
                    chapter: chapter,
                    verse: verse.verse,
                    text: verse.content,
                  ))
              .toList(),
        );
      }
      if (!mounted) return;
      setState(() {
        _entriesFuture = widget.database.getScriptureEntries();
        _message = '${book.name} $chapter (TB) disimpan di database lokal.';
      });
    } catch (error) {
      if (mounted) setState(() => _message = 'Gagal mengambil ayat: $error');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  Future<void> _showEntry(ScriptureEntry entry) async {
    final selectedKeys = <String>{};
    final versesFuture = widget.database.getScriptureVerses(entry.id);
    var selectionInitialized = false;
    await showDialog<void>(
      context: context,
      builder: (detailContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(entry.title.isEmpty ? entry.bookName : entry.title),
          content: SizedBox(
            width: 620,
            height: 460,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${entry.bookName} ${entry.reference} · TB'),
                const SizedBox(height: 8),
                FutureBuilder<List<ScriptureVerse>>(
                  future: versesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return Text('Gagal membaca ayat: ${snapshot.error}');
                    }
                    final verses = snapshot.data ?? const <ScriptureVerse>[];
                    if (verses.isEmpty) {
                      return const Expanded(
                        child: Center(
                          child: Text('Data lama belum memiliki pecahan ayat.'),
                        ),
                      );
                    }
                    if (!selectionInitialized) {
                      selectedKeys.addAll(verses.map(_verseKey));
                      selectionInitialized = true;
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (detailContext.mounted) setDialogState(() {});
                      });
                    }
                    return Expanded(
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                  '${selectedKeys.length} dari ${verses.length} dipilih'),
                              const Spacer(),
                              TextButton(
                                onPressed: () => setDialogState(() {
                                  if (selectedKeys.length == verses.length) {
                                    selectedKeys.clear();
                                  } else {
                                    selectedKeys
                                      ..clear()
                                      ..addAll(verses.map(_verseKey));
                                  }
                                }),
                                child: Text(
                                    selectedKeys.length == verses.length
                                        ? 'Kosongkan'
                                        : 'Pilih semua'),
                              ),
                            ],
                          ),
                          const Divider(height: 1),
                          Expanded(
                            child: ListView.builder(
                              itemCount: verses.length,
                              itemBuilder: (context, index) {
                                final verse = verses[index];
                                final key = _verseKey(verse);
                                return CheckboxListTile(
                                  value: selectedKeys.contains(key),
                                  controlAffinity:
                                      ListTileControlAffinity.leading,
                                  contentPadding: EdgeInsets.zero,
                                  title: SelectableText.rich(TextSpan(children: [
                                    TextSpan(
                                      text: '${verse.chapter}:${verse.verse}  ',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    TextSpan(text: verse.text),
                                  ])),
                                  onChanged: (selected) => setDialogState(() {
                                    if (selected == true) {
                                      selectedKeys.add(key);
                                    } else {
                                      selectedKeys.remove(key);
                                    }
                                  }),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(detailContext),
                child: const Text('Tutup')),
            FilledButton.tonalIcon(
              onPressed: selectedKeys.isEmpty
                  ? null
                  : () async {
                      final verses = await widget.database
                          .getScriptureVerses(entry.id);
                      final selectedVerses = verses
                          .where((verse) =>
                              selectedKeys.contains(_verseKey(verse)))
                          .toList();
                      await widget.onAddToSchedule(entry, selectedVerses);
                      if (detailContext.mounted) Navigator.pop(detailContext);
                    },
              icon: const Icon(Icons.playlist_add),
              label: const Text('Tambah ayat terpilih ke jadwal'),
            ),
            TextButton.icon(
              onPressed: () async {
                await widget.database.deleteScriptureEntry(entry.id);
                if (detailContext.mounted) Navigator.pop(detailContext);
              },
              icon: const Icon(Icons.delete_outline),
              label: const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
    if (mounted) {
      setState(() => _entriesFuture = widget.database.getScriptureEntries());
    }
  }

  String _verseKey(ScriptureVerse verse) => '${verse.chapter}:${verse.verse}';

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Alkitab TB · API SonnyLab'),
        content: SizedBox(
          width: 980,
          height: 600,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 330,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Tersimpan',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Expanded(
                      child: FutureBuilder<List<ScriptureEntry>>(
                        future: _entriesFuture,
                        builder: (context, snapshot) {
                          final entries = snapshot.data ?? const [];
                          if (snapshot.hasError) {
                            return Text('Gagal membaca database: ${snapshot.error}');
                          }
                          if (entries.isEmpty) {
                            return const Center(
                                child: Text('Belum ada ayat yang disimpan.'));
                          }
                          final orderedEntries = [...entries]..sort((a, b) {
                              final aBookOrder = _books.indexWhere(
                                  (book) => book.code == a.bookCode);
                              final bBookOrder = _books.indexWhere(
                                  (book) => book.code == b.bookCode);
                              final bookOrder =
                                  aBookOrder.compareTo(bBookOrder);
                              if (bookOrder != 0) return bookOrder;
                              final chapterOrder =
                                  a.chapter.compareTo(b.chapter);
                              if (chapterOrder != 0) return chapterOrder;
                              return a.reference.compareTo(b.reference);
                            });
                          final grouped =
                              <String, Map<int, List<ScriptureEntry>>>{};
                          for (final entry in orderedEntries) {
                            grouped
                                .putIfAbsent(entry.bookCode, () => {})
                                .putIfAbsent(entry.chapter, () => [])
                                .add(entry);
                          }

                          return ListView(
                            children: grouped.entries.map((bookGroup) {
                              final bookEntries = bookGroup.value.values
                                  .expand((chapterEntries) => chapterEntries)
                                  .length;
                              return ExpansionTile(
                                key: PageStorageKey(
                                    'scripture-book-${bookGroup.key}'),
                                tilePadding: EdgeInsets.zero,
                                title: Text(bookGroup.value.values
                                    .expand((chapterEntries) => chapterEntries)
                                    .first
                                    .bookName),
                                subtitle: Text(
                                    '${bookGroup.value.length} pasal · $bookEntries perikop'),
                                children: bookGroup.value.entries.map((chapterGroup) {
                                  return ExpansionTile(
                                    key: PageStorageKey(
                                        'scripture-${bookGroup.key}-${chapterGroup.key}'),
                                    tilePadding:
                                        const EdgeInsets.only(left: 12),
                                    title: Text('Pasal ${chapterGroup.key}'),
                                    subtitle: Text(
                                        '${chapterGroup.value.length} perikop'),
                                    children: chapterGroup.value.map((entry) {
                                      return ListTile(
                                        contentPadding:
                                            const EdgeInsets.only(left: 24),
                                        title: Text(
                                          entry.title.isEmpty
                                              ? entry.reference
                                              : entry.title,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        subtitle: Text(entry.reference),
                                        onTap: () => _showEntry(entry),
                                      );
                                    }).toList(),
                                  );
                                }).toList(),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const VerticalDivider(width: 28),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Ambil ayat dari API',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            initialValue: _bookCode,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Kitab',
                              border: OutlineInputBorder(),
                            ),
                            items: _books
                                .map((book) => DropdownMenuItem(
                                      value: book.code,
                                      child: Text(book.name),
                                    ))
                                .toList(),
                            onChanged: (value) => setState(
                                () => _bookCode = value ?? _bookCode),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _chapter,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly
                            ],
                            decoration: const InputDecoration(
                              labelText: 'Pasal',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ]),
                      const SizedBox(height: 12),
                      Expanded(
                        child: Center(
                          child: Text(
                            'Pilih kitab dan pasal, lalu ambil ayat TB. '
                            'Data akan disimpan per perikop dan per ayat di database lokal.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(children: [
                        Expanded(
                          child: Text(_message ?? '',
                              style: Theme.of(context).textTheme.bodySmall),
                        ),
                        FilledButton.icon(
                          onPressed: _importing ? null : _importChapter,
                          icon: const Icon(Icons.download_outlined),
                          label: Text(
                              _importing ? 'Mengambil…' : 'Ambil pasal TB'),
                        ),
                      ]),
                    ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup')),
        ],
      );
}

class _BookOption {
  const _BookOption(this.code, this.name);
  final String code;
  final String name;
}

const _books = <_BookOption>[
  _BookOption('GEN', 'Kejadian'), _BookOption('EXO', 'Keluaran'),
  _BookOption('LEV', 'Imamat'), _BookOption('NUM', 'Bilangan'),
  _BookOption('DEU', 'Ulangan'), _BookOption('JOS', 'Yosua'),
  _BookOption('JDG', 'Hakim-hakim'), _BookOption('RUT', 'Rut'),
  _BookOption('1SA', '1 Samuel'), _BookOption('2SA', '2 Samuel'),
  _BookOption('1KI', '1 Raja-raja'), _BookOption('2KI', '2 Raja-raja'),
  _BookOption('1CH', '1 Tawarikh'), _BookOption('2CH', '2 Tawarikh'),
  _BookOption('EZR', 'Ezra'), _BookOption('NEH', 'Nehemia'),
  _BookOption('EST', 'Ester'), _BookOption('JOB', 'Ayub'),
  _BookOption('PSA', 'Mazmur'), _BookOption('PRO', 'Amsal'),
  _BookOption('ECC', 'Pengkhotbah'), _BookOption('SNG', 'Kidung Agung'),
  _BookOption('ISA', 'Yesaya'), _BookOption('JER', 'Yeremia'),
  _BookOption('LAM', 'Ratapan'), _BookOption('EZK', 'Yehezkiel'),
  _BookOption('DAN', 'Daniel'), _BookOption('HOS', 'Hosea'),
  _BookOption('JOL', 'Yoel'), _BookOption('AMO', 'Amos'),
  _BookOption('OBA', 'Obaja'), _BookOption('JON', 'Yunus'),
  _BookOption('MIC', 'Mikha'), _BookOption('NAM', 'Nahum'),
  _BookOption('HAB', 'Habakuk'), _BookOption('ZEP', 'Zefanya'),
  _BookOption('HAG', 'Hagai'), _BookOption('ZEC', 'Zakharia'),
  _BookOption('MAL', 'Maleakhi'), _BookOption('MAT', 'Matius'),
  _BookOption('MRK', 'Markus'), _BookOption('LUK', 'Lukas'),
  _BookOption('JHN', 'Yohanes'), _BookOption('ACT', 'Kisah Para Rasul'),
  _BookOption('ROM', 'Roma'), _BookOption('1CO', '1 Korintus'),
  _BookOption('2CO', '2 Korintus'), _BookOption('GAL', 'Galatia'),
  _BookOption('EPH', 'Efesus'), _BookOption('PHP', 'Filipi'),
  _BookOption('COL', 'Kolose'), _BookOption('1TH', '1 Tesalonika'),
  _BookOption('2TH', '2 Tesalonika'), _BookOption('1TI', '1 Timotius'),
  _BookOption('2TI', '2 Timotius'), _BookOption('TIT', 'Titus'),
  _BookOption('PHM', 'Filemon'), _BookOption('HEB', 'Ibrani'),
  _BookOption('JAS', 'Yakobus'), _BookOption('1PE', '1 Petrus'),
  _BookOption('2PE', '2 Petrus'), _BookOption('1JN', '1 Yohanes'),
  _BookOption('2JN', '2 Yohanes'), _BookOption('3JN', '3 Yohanes'),
  _BookOption('JUD', 'Yudas'), _BookOption('REV', 'Wahyu'),
];
