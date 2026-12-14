import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' show Value;

import '../../core/database/app_database.dart';
import '../../core/providers.dart';

class SongLibraryDialog extends ConsumerStatefulWidget {
  const SongLibraryDialog({
    super.key,
    required this.onAddToSchedule,
    required this.onPreviewSlide,
  });

  final ValueChanged<Song> onAddToSchedule;
  final ValueChanged<String> onPreviewSlide;

  @override
  ConsumerState<SongLibraryDialog> createState() => _SongLibraryDialogState();
}

class _SongLibraryDialogState extends ConsumerState<SongLibraryDialog> {
  String _query = '';
  String _groupFilter = 'Semua grup';

  @override
  Widget build(BuildContext context) {
    final database = ref.watch(appDatabaseProvider);
    return Dialog(
      child: SizedBox(
        width: 1000,
        height: 680,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 12, 12),
              child: Row(children: [
                const Icon(Icons.library_music),
                const SizedBox(width: 12),
                Text('Song Library',
                    style: Theme.of(context).textTheme.titleLarge),
                const Spacer(),
                FilledButton.icon(
                  onPressed: () => _editSong(),
                  icon: const Icon(Icons.add),
                  label: const Text('Tambah lagu'),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      hintText: 'Cari judul, penulis, atau lirik',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    onChanged: (value) =>
                        setState(() => _query = value.trim().toLowerCase()),
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 220,
                  child: StreamBuilder<List<Song>>(
                    stream: database.watchAllSongs(),
                    builder: (context, snapshot) {
                      final groups = (snapshot.data ?? const <Song>[])
                          .map((song) => song.groupName?.trim() ?? '')
                          .where((group) => group.isNotEmpty)
                          .toSet()
                          .toList()
                        ..sort();
                      final items = ['Semua grup', ...groups];
                      if (!items.contains(_groupFilter))
                        _groupFilter = 'Semua grup';
                      return DropdownButtonFormField<String>(
                        value: _groupFilter,
                        decoration: const InputDecoration(
                          labelText: 'Grup',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: items
                            .map((group) => DropdownMenuItem(
                                  value: group,
                                  child: Text(group,
                                      overflow: TextOverflow.ellipsis),
                                ))
                            .toList(),
                        onChanged: (value) => setState(
                            () => _groupFilter = value ?? 'Semua grup'),
                      );
                    },
                  ),
                ),
              ]),
            ),
            Expanded(
              child: StreamBuilder<List<Song>>(
                stream: database.watchAllSongs(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Center(
                        child: Text('Gagal memuat lagu: ${snapshot.error}'));
                  }
                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final songs = snapshot.data!.where((song) {
                    final matchesGroup = _groupFilter == 'Semua grup' ||
                        song.groupName == _groupFilter;
                    final haystack =
                        '${song.title} ${song.author ?? ''} ${song.lyrics}'
                            .toLowerCase();
                    return matchesGroup && haystack.contains(_query);
                  }).toList();
                  if (songs.isEmpty) {
                    return const Center(
                        child: Text('Belum ada lagu yang cocok.'));
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    itemCount: songs.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final song = songs[index];
                      return ListTile(
                        leading:
                            const CircleAvatar(child: Icon(Icons.music_note)),
                        title: Text(song.title),
                        subtitle: Text([
                          if (song.author?.isNotEmpty == true) song.author!,
                          if (song.groupName?.isNotEmpty == true)
                            song.groupName!,
                        ].join(' · ').isEmpty
                            ? 'Tanpa penulis atau grup'
                            : [
                                if (song.author?.isNotEmpty == true)
                                  song.author!,
                                if (song.groupName?.isNotEmpty == true)
                                  song.groupName!,
                              ].join(' · ')),
                        onTap: () => _addToSchedule(song),
                        trailing: Wrap(spacing: 2, children: [
                          IconButton(
                            tooltip: 'Tambahkan ke Schedule',
                            onPressed: () => _addToSchedule(song),
                            icon: const Icon(Icons.playlist_add),
                          ),
                          IconButton(
                            tooltip: 'Ubah lagu',
                            onPressed: () => _editSong(song),
                            icon: const Icon(Icons.edit_outlined),
                          ),
                          IconButton(
                            tooltip: 'Hapus lagu',
                            onPressed: () => _deleteSong(song),
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ]),
                      );
                    },
                  );
                },
              ),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                    'Klik lagu atau ikon daftar untuk menambahkannya ke Schedule.'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _editSong([Song? song]) async {
    final draft = await showDialog<_SongDraft>(
      context: context,
      builder: (context) => _SongEditorDialog(song: song),
    );
    if (draft == null) return;
    final now = DateTime.now();
    final companion = SongsCompanion.insert(
      title: draft.title,
      author: Value(_nullable(draft.author)),
      copyright: Value(_nullable(draft.copyright)),
      ccliNumber: Value(_nullable(draft.ccliNumber)),
      lyrics: Value(draft.lyrics),
      groupName: Value(_nullable(draft.groupName)),
      createdAt: song?.createdAt ?? now,
      updatedAt: now,
    );
    final database = ref.read(appDatabaseProvider);
    final songId = await database.saveSong(companion, id: song?.id);
    final slides = _splitLyricsIntoSlides(draft.lyrics);
    await database.saveSongStructure(
      songId,
      slides.isEmpty
          ? const <SongSectionDraft>[]
          : [
              SongSectionDraft(
                type: 'Verse',
                title: 'Lirik',
                repeatCount: 1,
                slides: slides,
              ),
            ],
    );
  }

  Future<void> _deleteSong(Song song) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus lagu?'),
        content: Text('Lagu “${song.title}” akan dihapus dari library.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (confirmed == true)
      await ref.read(appDatabaseProvider).deleteSong(song.id);
  }

  void _addToSchedule(Song song) {
    widget.onAddToSchedule(song);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('“${song.title}” ditambahkan ke Schedule.')),
    );
  }

  String? _nullable(String value) => value.trim().isEmpty ? null : value.trim();
}

class _SongDraft {
  const _SongDraft({
    required this.title,
    required this.author,
    required this.copyright,
    required this.ccliNumber,
    required this.lyrics,
    required this.groupName,
  });

  final String title;
  final String author;
  final String copyright;
  final String ccliNumber;
  final String lyrics;
  final String groupName;
}

class _SongEditorDialog extends StatefulWidget {
  const _SongEditorDialog({this.song});
  final Song? song;

  @override
  State<_SongEditorDialog> createState() => _SongEditorDialogState();
}

class _SongEditorDialogState extends State<_SongEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _author;
  late final TextEditingController _copyright;
  late final TextEditingController _ccli;
  late final TextEditingController _group;
  late final TextEditingController _lyrics;

  @override
  void initState() {
    super.initState();
    final song = widget.song;
    _title = TextEditingController(text: song?.title ?? '');
    _author = TextEditingController(text: song?.author ?? '');
    _copyright = TextEditingController(text: song?.copyright ?? '');
    _ccli = TextEditingController(text: song?.ccliNumber ?? '');
    _group = TextEditingController(text: song?.groupName ?? '');
    _lyrics = TextEditingController(text: song?.lyrics ?? '');
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _copyright.dispose();
    _ccli.dispose();
    _group.dispose();
    _lyrics.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.song == null ? 'Tambah lagu' : 'Ubah lagu'),
        content: SizedBox(
          width: 620,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextFormField(
                  controller: _title,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Judul *'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Judul wajib diisi.'
                      : null,
                ),
                TextFormField(
                    controller: _author,
                    decoration: const InputDecoration(labelText: 'Penulis')),
                TextFormField(
                    controller: _copyright,
                    decoration: const InputDecoration(labelText: 'Copyright')),
                TextFormField(
                    controller: _ccli,
                    decoration: const InputDecoration(
                        labelText: 'Nomor CCLI (opsional)')),
                TextFormField(
                    controller: _group,
                    decoration:
                        const InputDecoration(labelText: 'Grup / kategori')),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _lyrics,
                  minLines: 10,
                  maxLines: 16,
                  decoration: const InputDecoration(
                    labelText: 'Lirik lagu (satu baris kosong = slide baru)',
                    hintText:
                        'Baris baru biasa tetap dalam slide yang sama. Sisipkan satu baris kosong untuk memulai slide berikutnya.',
                    alignLabelWithHint: true,
                    border: OutlineInputBorder(),
                  ),
                ),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          FilledButton(onPressed: _save, child: const Text('Simpan')),
        ],
      );

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.pop(
        context,
        _SongDraft(
          title: _title.text.trim(),
          author: _author.text.trim(),
          copyright: _copyright.text.trim(),
          ccliNumber: _ccli.text.trim(),
          lyrics: _lyrics.text.trim(),
          groupName: _group.text.trim(),
        ));
  }
}

List<String> _splitLyricsIntoSlides(String lyrics) => lyrics
    .split(RegExp(r'(?:\r?\n)[\t ]*(?:\r?\n)+'))
    .map((block) => block.trim())
    .where((block) => block.isNotEmpty)
    .toList();
