import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/app_database.dart';
import '../../core/providers.dart';

const _sectionTypes = [
  'Intro',
  'Verse',
  'Chorus',
  'Bridge',
  'Ending',
  'Custom'
];

class SongSlideEditorDialog extends ConsumerStatefulWidget {
  const SongSlideEditorDialog({
    super.key,
    required this.song,
    required this.onPreviewSlide,
  });

  final Song song;
  final ValueChanged<String> onPreviewSlide;

  @override
  ConsumerState<SongSlideEditorDialog> createState() =>
      _SongSlideEditorDialogState();
}

class _SongSlideEditorDialogState extends ConsumerState<SongSlideEditorDialog> {
  List<_EditableSection> _sections = [];
  int _selectedSection = 0;
  int _selectedSlide = 0;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final database = ref.read(appDatabaseProvider);
    var structure = await database.getSongStructure(widget.song.id);
    if (structure.isEmpty) {
      final blocks = widget.song.lyrics
          .split(RegExp(r'\n\s*\n'))
          .map((block) => block.trim())
          .where((block) => block.isNotEmpty)
          .toList();
      structure = [
        SongSectionDraft(
          type: 'Verse',
          title: 'Verse 1',
          repeatCount: 1,
          slides: blocks.isEmpty ? [''] : blocks,
        ),
      ];
    }
    if (!mounted) return;
    setState(() {
      _sections = structure.map(_EditableSection.fromDraft).toList();
      _loading = false;
    });
  }

  @override
  void dispose() {
    for (final section in _sections) {
      section.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog(
        child: SizedBox(
          width: 1100,
          height: 720,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(22, 14, 12, 14),
              child: Row(children: [
                const Icon(Icons.view_carousel_outlined),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Kelola slide — ${widget.song.title}',
                      style: Theme.of(context).textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ),
                TextButton.icon(
                  onPressed: _loading || _sections.isEmpty
                      ? null
                      : () => widget.onPreviewSlide(_currentSlideText),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('Preview slide'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _loading || _saving ? null : _save,
                  icon: const Icon(Icons.save_outlined),
                  label: Text(_saving ? 'Menyimpan…' : 'Simpan'),
                ),
                IconButton(
                  tooltip: 'Tutup',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close),
                ),
              ]),
            ),
            const Divider(height: 1),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _sectionsPanel(),
            ),
          ]),
        ),
      );

  Widget _sectionsPanel() => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
          child: Row(children: [
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Semua bagian lagu',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 3),
                  Text(
                      'Gunakan + untuk menambahkan Verse, Chorus/Reff, Bridge, dan bagian lain.'),
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Tambah bagian',
              icon: const Icon(Icons.add),
              onSelected: _addSection,
              itemBuilder: (context) => _sectionTypes
                  .map((type) => PopupMenuItem(
                      value: type, child: Text(_sectionTypeLabel(type))))
                  .toList(),
            ),
          ]),
        ),
        Expanded(
          child: _sections.isEmpty
              ? const Center(child: Text('Tambahkan bagian lagu.'))
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  itemCount: _sections.length,
                  buildDefaultDragHandles: false,
                  onReorder: _reorderSections,
                  itemBuilder: (context, index) => _sectionCard(index),
                ),
        ),
      ]);

  Widget _sectionCard(int index) {
    final section = _sections[index];
    return Card(
      key: ValueKey('section-${section.identity}'),
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            ReorderableDragStartListener(
              index: index,
              child: const Padding(
                padding: EdgeInsets.only(right: 12),
                child: Icon(Icons.drag_handle),
              ),
            ),
            Expanded(
              child: TextFormField(
                key: ValueKey('section-title-${section.identity}'),
                initialValue: section.title,
                decoration: const InputDecoration(
                  labelText: 'Nama bagian',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                onChanged: (value) => setState(() => section.title = value),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 136,
              child: DropdownButtonFormField<String>(
                initialValue: section.type,
                decoration: const InputDecoration(
                  labelText: 'Jenis',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: _sectionTypes
                    .map((type) => DropdownMenuItem(
                        value: type, child: Text(_sectionTypeLabel(type))))
                    .toList(),
                onChanged: (value) =>
                    setState(() => section.type = value ?? 'Custom'),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 120,
              child: DropdownButtonFormField<int>(
                initialValue: section.repeatCount,
                decoration: const InputDecoration(
                  labelText: 'Ulang',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [1, 2, 3, 4]
                    .map((count) => DropdownMenuItem(
                          value: count,
                          child: Text('${count}×'),
                        ))
                    .toList(),
                onChanged: (value) =>
                    setState(() => section.repeatCount = value ?? 1),
              ),
            ),
            IconButton(
              tooltip: 'Hapus bagian ${section.title}',
              onPressed: () => _deleteSection(index),
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: Text(
                '${_sectionTypeLabel(section.type)} · ${section.title} · ${section.slides.length} slide${section.slides.length == 1 ? '' : 's'}',
                style: Theme.of(context).textTheme.titleSmall,
              ),
            ),
            TextButton.icon(
              onPressed: () => _addSlide(section),
              icon: const Icon(Icons.add),
              label: const Text('Tambah slide'),
            ),
          ]),
          const Divider(height: 1),
          for (var slideIndex = 0;
              slideIndex < section.slides.length;
              slideIndex++) ...[
            _slideRow(section, slideIndex),
            if (slideIndex < section.slides.length - 1)
              const Divider(height: 1),
          ],
        ]),
      ),
    );
  }

  Widget _slideRow(_EditableSection section, int index) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            width: 228,
            child: Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(
                  '${_sectionTypeLabel(section.type)} · ${section.title} · Slide ${index + 1}',
                  style: Theme.of(context).textTheme.labelLarge),
            ),
          ),
          Expanded(
            child: TextField(
              controller: section.slides[index],
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                hintText: 'Tulis lirik pada slide ini',
                border: OutlineInputBorder(),
                isDense: true,
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          IconButton(
            tooltip: 'Preview slide ini',
            onPressed: () {
              setState(() {
                _selectedSection = _sections.indexOf(section);
                _selectedSlide = index;
              });
              widget.onPreviewSlide(section.slides[index].text);
            },
            icon: const Icon(Icons.visibility_outlined),
          ),
          IconButton(
            tooltip: 'Geser slide ke atas',
            onPressed: index == 0 ? null : () => _moveSlide(section, index, -1),
            icon: const Icon(Icons.arrow_upward),
          ),
          IconButton(
            tooltip: 'Geser slide ke bawah',
            onPressed: index == section.slides.length - 1
                ? null
                : () => _moveSlide(section, index, 1),
            icon: const Icon(Icons.arrow_downward),
          ),
          IconButton(
            tooltip: 'Hapus slide',
            onPressed: section.slides.length <= 1
                ? null
                : () => _deleteSlide(section, index),
            icon: const Icon(Icons.delete_outline),
          ),
        ]),
      );

  String get _currentSlideText {
    if (_sections.isEmpty) return '';
    final section =
        _sections[_selectedSection.clamp(0, _sections.length - 1).toInt()];
    return section
        .slides[_selectedSlide.clamp(0, section.slides.length - 1).toInt()]
        .text;
  }

  String _sectionTypeLabel(String type) =>
      type == 'Chorus' ? 'Chorus / Reff' : type;

  void _addSection(String type) => setState(() {
        final number =
            _sections.where((section) => section.type == type).length + 1;
        _sections.add(_EditableSection(
          type: type,
          title: type == 'Custom' ? 'Bagian kustom' : '$type $number',
          repeatCount: 1,
          slideTexts: [''],
        ));
        _selectedSection = _sections.length - 1;
        _selectedSlide = 0;
      });

  void _deleteSection(int index) => setState(() {
        _sections.removeAt(index).dispose();
        _selectedSection = _sections.isEmpty
            ? 0
            : _selectedSection.clamp(0, _sections.length - 1).toInt();
        _selectedSlide = 0;
      });

  void _reorderSections(int oldIndex, int newIndex) => setState(() {
        final selectedIdentity = _sections[_selectedSection].identity;
        if (newIndex > oldIndex) newIndex--;
        final section = _sections.removeAt(oldIndex);
        _sections.insert(newIndex, section);
        _selectedSection =
            _sections.indexWhere((item) => item.identity == selectedIdentity);
      });

  void _addSlide(_EditableSection section) => setState(() {
        section.addSlide('');
        _selectedSlide = section.slides.length - 1;
      });

  void _deleteSlide(_EditableSection section, int index) => setState(() {
        section.removeSlide(index);
        _selectedSlide =
            _selectedSlide.clamp(0, section.slides.length - 1).toInt();
      });

  void _moveSlide(_EditableSection section, int index, int delta) =>
      setState(() {
        final target =
            (index + delta).clamp(0, section.slides.length - 1).toInt();
        section.moveSlide(index, target);
        if (_sections.indexOf(section) == _selectedSection) {
          _selectedSlide = target;
        }
      });

  Future<void> _save() async {
    if (_sections.any((section) => section.title.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nama bagian tidak boleh kosong.')));
      return;
    }
    setState(() => _saving = true);
    final structure = _sections
        .map((section) => SongSectionDraft(
              type: section.type,
              title: section.title.trim(),
              repeatCount: section.repeatCount,
              slides: section.slides.map((slide) => slide.text.trim()).toList(),
            ))
        .toList();
    await ref
        .read(appDatabaseProvider)
        .saveSongStructure(widget.song.id, structure);
    if (mounted) Navigator.of(context).pop();
  }
}

class _EditableSection {
  _EditableSection({
    required this.type,
    required this.title,
    required this.repeatCount,
    required List<String> slideTexts,
  }) : slides = slideTexts
            .map((text) => TextEditingController(text: text))
            .toList();

  factory _EditableSection.fromDraft(SongSectionDraft draft) =>
      _EditableSection(
        type: draft.type,
        title: draft.title,
        repeatCount: draft.repeatCount.clamp(1, 4).toInt(),
        slideTexts: draft.slides.isEmpty ? [''] : draft.slides,
      );

  final Object identity = Object();
  String type;
  String title;
  int repeatCount;
  final List<TextEditingController> slides;

  void addSlide(String text) {
    slides.add(TextEditingController(text: text));
  }

  void removeSlide(int index) {
    slides.removeAt(index).dispose();
  }

  void moveSlide(int oldIndex, int newIndex) {
    final controller = slides.removeAt(oldIndex);
    slides.insert(newIndex, controller);
  }

  void dispose() {
    for (final slide in slides) {
      slide.dispose();
    }
  }
}
