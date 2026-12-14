import 'dart:convert';
import 'dart:io';

import 'package:desktop_multi_window/desktop_multi_window.dart';
import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:screen_retriever/screen_retriever.dart';

import '../../core/database/app_database.dart';
import '../../core/providers.dart';
import '../scripture/manual_scripture_dialog.dart';
import '../song_library/song_library_dialog.dart';
import '../theme/theme_manager_dialog.dart';
import '../local_data/local_database_dialog.dart';
import '../backup/backup_restore_service.dart';

class MainWindowPage extends ConsumerStatefulWidget {
  const MainWindowPage({super.key});

  @override
  ConsumerState<MainWindowPage> createState() => _MainWindowPageState();
}

class _MainWindowPageState extends ConsumerState<MainWindowPage>
    with ScreenListener {
  final _schedule = <_ScheduleEntry>[
    _ScheduleEntry(
        title: 'Pembukaan', type: 'Presentation', slides: ['Pembukaan']),
    _ScheduleEntry(title: 'Lagu pujian', type: 'Song', slides: ['Lagu pujian']),
    _ScheduleEntry(title: 'Doa', type: 'Announcement', slides: ['Doa']),
  ];
  String _scheduleTitle = 'Ibadah Minggu';
  int? _scheduleId;
  int _selected = 0;
  int? _previewIndex;
  int? _liveIndex;
  bool _showSlideNavigator = false;
  String? _previewOverride;
  String? _liveOverride;
  String _outputMode = 'clear';
  String _resource = 'Lagu';
  String? _selectedDisplayId;
  final Map<String, Map<String, dynamic>> _themes = {
    'Default': {
      'fontFamily': '',
      'fontSize': 48.0,
      'fontColor': 'Putih',
      'background': 'Gelap',
      'alignment': 'center',
      'position': 'center',
      'shadow': true,
      'outline': false,
    },
  };
  String _activeThemeName = 'Default';
  Map<String, dynamic> get _presentationTheme => _themes[_activeThemeName]!;
  Map<String, dynamic> _liveTheme = const {
    'fontFamily': '',
    'fontSize': 48.0,
    'fontColor': 'Putih',
    'background': 'Gelap',
    'alignment': 'center',
    'position': 'center',
    'shadow': true,
    'outline': false,
  };

  List<_PresentationSlide> get _presentationSlides => [
        for (final entry in _schedule)
          for (var index = 0; index < entry.slides.length; index++)
            _PresentationSlide(
              title: entry.title,
              content: entry.slides[index],
              reference: index < entry.references.length
                  ? entry.references[index]
                  : null,
              lineStyles: index < entry.lineStyles.length
                  ? entry.lineStyles[index]
                  : const [],
            ),
      ];

  @override
  void initState() {
    super.initState();
    screenRetriever.addListener(this);
    _loadDisplayPreference();
    _loadMostRecentSchedule();
    _loadPresentationThemes();
  }

  Future<void> _loadMostRecentSchedule() async {
    final saved = await ref.read(appDatabaseProvider).getAllSchedules();
    if (saved.isNotEmpty && mounted) await _loadSchedule(saved.first);
  }

  @override
  void dispose() {
    screenRetriever.removeListener(this);
    super.dispose();
  }

  @override
  void onScreenEvent(String eventName) => _refreshDisplayState();

  KeyEventResult _handleArrowNavigation(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (ModalRoute.of(context)?.isCurrent == false) {
      return KeyEventResult.ignored;
    }
    final focusContext = FocusManager.instance.primaryFocus?.context;
    if (focusContext != null &&
        (focusContext.widget is EditableText ||
            focusContext.findAncestorWidgetOfExactType<EditableText>() !=
                null)) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowRight:
      case LogicalKeyboardKey.arrowDown:
        _next();
        return KeyEventResult.handled;
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.arrowUp:
        _previous();
        return KeyEventResult.handled;
      default:
        return KeyEventResult.ignored;
    }
  }

  Future<void> _loadDisplayPreference() async {
    final id =
        await ref.read(appDatabaseProvider).getSetting('audience_display_id');
    if (mounted) setState(() => _selectedDisplayId = id);
  }

  Future<void> _refreshDisplayState() async {
    final displays = await screenRetriever.getAllDisplays();
    if (!mounted) return;
    if (displays.isEmpty) return;
    final selectedStillExists =
        displays.any((display) => display.id == _selectedDisplayId);
    if (!selectedStillExists) {
      final primary = await screenRetriever.getPrimaryDisplay();
      final wasDisconnected = _selectedDisplayId != null;
      _selectedDisplayId = primary.id;
      await ref
          .read(appDatabaseProvider)
          .setSetting('audience_display_id', primary.id);
      await _moveAudienceToDisplay(primary);
      if (wasDisconnected) {
        _showMessage(
            'Monitor output terputus; output dipindahkan ke monitor utama.');
      }
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: {
        const SingleActivator(LogicalKeyboardKey.enter,
            control: true, alt: true): const _GoLiveIntent(),
        const SingleActivator(LogicalKeyboardKey.keyB,
            control: true, alt: true): const _BlackIntent(),
        const SingleActivator(LogicalKeyboardKey.keyC,
            control: true, alt: true): const _ClearIntent(),
        const SingleActivator(LogicalKeyboardKey.keyL,
            control: true, alt: true): const _LogoIntent(),
        const SingleActivator(LogicalKeyboardKey.keyP,
            control: true, alt: true): const _PreviewIntent(),
        const SingleActivator(LogicalKeyboardKey.home,
            control: true, alt: true): const _FirstSlideIntent(),
        const SingleActivator(LogicalKeyboardKey.end, control: true, alt: true):
            const _LastSlideIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _GoLiveIntent: CallbackAction<_GoLiveIntent>(onInvoke: (_) {
            _goLive();
            return null;
          }),
          _BlackIntent: CallbackAction<_BlackIntent>(onInvoke: (_) {
            _setOutputMode('black');
            return null;
          }),
          _ClearIntent: CallbackAction<_ClearIntent>(onInvoke: (_) {
            _clearLive();
            return null;
          }),
          _LogoIntent: CallbackAction<_LogoIntent>(onInvoke: (_) {
            _setOutputMode('logo');
            return null;
          }),
          _PreviewIntent: CallbackAction<_PreviewIntent>(onInvoke: (_) {
            _previewSelected();
            return null;
          }),
          _FirstSlideIntent: CallbackAction<_FirstSlideIntent>(onInvoke: (_) {
            _goToBoundary(last: false);
            return null;
          }),
          _LastSlideIntent: CallbackAction<_LastSlideIntent>(onInvoke: (_) {
            _goToBoundary(last: true);
            return null;
          }),
        },
        child: Focus(
          autofocus: true,
          onKeyEvent: _handleArrowNavigation,
          child: Scaffold(
            body: SafeArea(
              child: Column(children: [
                _menuBar(context),
                const Divider(height: 1),
                Expanded(
                  child: LayoutBuilder(builder: (context, constraints) {
                    // Reserve enough width for two usable presentation monitors.
                    // Below this point, stack Preview and Live vertically.
                    final compact = constraints.maxWidth < 1200;
                    final workspaceWidth = (constraints.maxWidth * 0.23)
                        .clamp(270, 350)
                        .toDouble();
                    return Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                      child: Row(children: [
                        SizedBox(
                          width: workspaceWidth,
                          child: _leftWorkspace(),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: _workArea(compact)),
                      ]),
                    );
                  }),
                ),
                _statusBar(),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _menuBar(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        child: SizedBox(
          height: 58,
          child: Row(children: [
            const SizedBox(width: 22),
            Icon(Icons.church_outlined,
                size: 23, color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 9),
            Text('WORSHIPDESK',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      fontSize: 14,
                    )),
            const SizedBox(width: 22),
            _menu('File', [
              _menuItem('Jadwal baru', Icons.add, _newSchedule),
              _menuItem('Buka jadwal', Icons.folder_open, _openSchedulePicker),
              _menuItem('Simpan jadwal', Icons.save, _saveSchedule),
              _menuItem('Database lokal', Icons.storage, _showLocalDatabase),
              _menuItem(
                  'Buat backup data', Icons.backup_outlined, _createBackup),
              _menuItem('Verifikasi backup', Icons.fact_check_outlined,
                  _verifyBackup),
              _menuItem('Restore backup', Icons.settings_backup_restore,
                  _restoreBackup),
            ]),
            _menu('View', [
              _menuItem('Tampilkan panel resource', Icons.library_music,
                  () => _showMessage('Panel resource aktif')),
              _menuItem('Tampilkan panel jadwal', Icons.view_list,
                  () => _showMessage('Panel jadwal aktif')),
              _menuItem('Buka Audience Output', Icons.tv, _openAudienceOutput),
              _menuItem('Pilih monitor output', Icons.monitor,
                  _chooseAudienceDisplay),
              _menuItem('Kelola tema presentasi', Icons.palette_outlined,
                  _openThemeManager),
            ]),
            _menu('Songs', [
              _menuItem('Song Library', Icons.library_music, _openSongLibrary),
              _menuItem('Import lagu (JSON)', Icons.file_open, _importSongs),
              _menuItem('Export lagu (JSON)', Icons.save_alt, _exportSongs),
            ]),
            _menu('Help', [
              _menuItem(
                  'Keyboard shortcuts', Icons.keyboard, _showKeyboardShortcuts),
              _menuItem(
                  'Tentang WorshipDesk',
                  Icons.info_outline,
                  () => showAboutDialog(
                        context: context,
                        applicationName: 'WorshipDesk',
                        applicationVersion: '0.1.0',
                        applicationLegalese: 'Aplikasi presentasi ibadah',
                      )),
            ]),
            const Spacer(),
            IconButton(
              tooltip: 'Buka Audience Output',
              onPressed: _openAudienceOutput,
              icon: const Icon(Icons.tv_outlined),
            ),
            IconButton(
              tooltip: 'Kelola tema presentasi',
              onPressed: _openThemeManager,
              icon: const Icon(Icons.palette_outlined),
            ),
            const SizedBox(width: 8),
          ]),
        ),
      );

  Widget _menu(String label, List<Widget> children) => MenuAnchor(
        menuChildren: children,
        builder: (context, controller, child) => TextButton(
          onPressed: () =>
              controller.isOpen ? controller.close() : controller.open(),
          style: TextButton.styleFrom(
            foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 12),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(label),
            const SizedBox(width: 3),
            const Icon(Icons.keyboard_arrow_down, size: 16),
          ]),
        ),
      );

  Widget _menuItem(String label, IconData icon, VoidCallback onPressed) =>
      MenuItemButton(
          onPressed: onPressed,
          child: Row(children: [
            Icon(icon, size: 18),
            const SizedBox(width: 10),
            Text(label),
          ]));

  Widget _bentoSurface(Widget child) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Theme.of(context).dividerColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                  alpha: Theme.of(context).brightness == Brightness.dark
                      ? 0.10
                      : 0.035),
              blurRadius: 18,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: child,
      );

  Widget _leftWorkspace() => Column(children: [
        Expanded(flex: 7, child: _bentoSurface(_schedulePanel())),
        const SizedBox(height: 12),
        Expanded(flex: 3, child: _bentoSurface(_resourcePanel())),
      ]);

  Widget _resourcePanel() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _PanelHeader(title: 'Resources'),
          for (final item in [
            ('Lagu', Icons.music_note),
            ('Alkitab', Icons.menu_book),
            ('Presentasi', Icons.slideshow),
          ])
            ListTile(
              selected: _resource == item.$1,
              leading: Icon(item.$2),
              title: Text(item.$1),
              dense: true,
              onTap: () => setState(() => _resource = item.$1),
            ),
          const Spacer(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: OutlinedButton.icon(
              onPressed: _resource == 'Lagu'
                  ? _openSongLibrary
                  : _resource == 'Alkitab'
                      ? _openScriptureLibrary
                      : () => _showMessage(
                          'Pengelolaan $_resource tersedia pada fitur berikutnya'),
              icon: const Icon(Icons.add),
              label: Text(
                  _resource == 'Alkitab' ? 'Kelola ayat' : 'Tambah resource'),
            ),
          ),
        ],
      );

  Widget _schedulePanel() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _PanelHeader(
            title: 'Schedule',
            trailing: IconButton(
              tooltip: 'Tambah item',
              onPressed: _addScheduleItem,
              icon: const Icon(Icons.add),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 2, 6, 8),
            child: Row(children: [
              Expanded(
                child: Text(_scheduleTitle,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
              ),
              IconButton(
                tooltip: 'Ubah nama jadwal',
                onPressed: _renameSchedule,
                icon: const Icon(Icons.edit_outlined, size: 18),
              ),
              IconButton(
                tooltip: 'Buka jadwal tersimpan',
                onPressed: _openSchedulePicker,
                icon: const Icon(Icons.folder_open, size: 18),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            child: SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('Items')),
                ButtonSegment(value: true, label: Text('Slides')),
              ],
              selected: {_showSlideNavigator},
              onSelectionChanged: (value) =>
                  setState(() => _showSlideNavigator = value.first),
              showSelectedIcon: false,
            ),
          ),
          Expanded(
            child: _showSlideNavigator
                ? _scheduleSlidesList()
                : _scheduleItemsList(),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton.tonalIcon(
              onPressed: _saveSchedule,
              icon: const Icon(Icons.save_outlined),
              label: const Text('Simpan jadwal'),
            ),
          ),
        ],
      );

  Widget _scheduleItemsList() => ReorderableListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        itemCount: _schedule.length,
        onReorder: (oldIndex, newIndex) => setState(() {
          if (newIndex > oldIndex) newIndex--;
          final item = _schedule.removeAt(oldIndex);
          _schedule.insert(newIndex, item);
          if (_selected == oldIndex) {
            _selected = newIndex;
          } else if (oldIndex < _selected && newIndex >= _selected) {
            _selected--;
          } else if (oldIndex > _selected && newIndex <= _selected) {
            _selected++;
          }
        }),
        itemBuilder: (context, index) => GestureDetector(
          key: ValueKey('schedule-$index-${_schedule[index].title}'),
          onDoubleTap: () => _goLiveScheduleItem(index),
          child: ListTile(
            selected: _selected == index,
            leading: CircleAvatar(
              radius: 14,
              child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
            ),
            title: Text(_schedule[index].title,
                maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(_schedule[index].type),
            dense: true,
            onTap: () => setState(() {
              _selected = index;
              _previewIndex = _firstSlideIndexForEntry(index);
              _previewOverride = null;
            }),
            trailing: Wrap(spacing: 0, children: [
              IconButton(
                tooltip: 'Edit item Schedule',
                icon: const Icon(Icons.edit_outlined, size: 18),
                onPressed: () => _editScheduleItem(index),
              ),
              IconButton(
                tooltip: 'Hapus item',
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => _removeScheduleItem(index),
              ),
            ]),
          ),
        ),
      );

  Widget _scheduleSlidesList() {
    if (_schedule.isEmpty) {
      return const Center(child: Text('Tambahkan item ke Schedule.'));
    }
    final slides = _schedule[_selected].slides;
    if (slides.isEmpty) {
      return const Center(child: Text('Item ini belum memiliki slide.'));
    }
    final firstIndex = _firstSlideIndexForEntry(_selected) ?? 0;
    return ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      itemCount: slides.length,
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, index) => GestureDetector(
        key: ValueKey('schedule-slide-$_selected-$index'),
        onDoubleTap: () =>
            _goLiveScheduleItem(_selected, slideIndex: index, showSlides: true),
        child: ListTile(
          selected:
              _previewOverride == null && _previewIndex == firstIndex + index,
          leading: CircleAvatar(
            radius: 14,
            child: Text('${index + 1}', style: const TextStyle(fontSize: 12)),
          ),
          title: Text(slides[index].replaceAll('\n', ' '),
              maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text('Slide ${index + 1} dari ${slides.length}'),
          dense: true,
          onTap: () => _previewScheduleSlide(_selected, index),
          trailing: IconButton(
            tooltip: 'Preview slide',
            onPressed: () => _previewScheduleSlide(_selected, index),
            icon: const Icon(Icons.visibility_outlined, size: 18),
          ),
        ),
      ),
    );
  }

  Widget _workArea(bool compact) => LayoutBuilder(
        builder: (context, constraints) {
          final width =
              (constraints.maxWidth - 16).clamp(0, double.infinity).toDouble();
          final height =
              (constraints.maxHeight - 16).clamp(0, double.infinity).toDouble();
          if (compact) {
            const controlsHeight = 116.0;
            final panelSlotHeight = ((height - controlsHeight - 12) / 2)
                .clamp(0, double.infinity)
                .toDouble();
            return Padding(
              padding: const EdgeInsets.all(8),
              child: Column(children: [
                SizedBox(
                  height: panelSlotHeight * 2 + 12,
                  child: Column(children: [
                    SizedBox(height: panelSlotHeight, child: _previewPanel()),
                    const SizedBox(height: 12),
                    SizedBox(height: panelSlotHeight, child: _livePanel()),
                  ]),
                ),
                const SizedBox(height: 12),
                _controls(),
              ]),
            );
          }

          final slotWidth = (width - 16) / 2;
          final idealCanvasHeight = slotWidth * 9 / 16;
          final canvasHeight = idealCanvasHeight
              .clamp(0, (height - 84).clamp(0, double.infinity))
              .toDouble();
          return Padding(
            padding: const EdgeInsets.all(8),
            child: Center(
              child: SizedBox(
                width: width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: canvasHeight,
                      child: Row(children: [
                        Expanded(child: _previewPanel()),
                        const SizedBox(width: 16),
                        Expanded(child: _livePanel()),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    _controls(),
                  ],
                ),
              ),
            ),
          );
        },
      );

  Widget _previewPanel() => _displayPanel(
        title: 'Preview',
        index: _previewIndex,
        content: _previewOverride ?? _contentAt(_previewIndex),
        lineStyles:
            _previewOverride == null ? _lineStylesAt(_previewIndex) : null,
        reference:
            _previewOverride == null ? _referenceAt(_previewIndex) : null,
        background: _presentationTheme['background'],
        action: Tooltip(
          message: 'Go Live (Ctrl+Alt+Enter)',
          child: FilledButton.icon(
            onPressed:
                _schedule.isEmpty && _previewOverride == null ? null : _goLive,
            icon: const Icon(Icons.wifi_tethering),
            label: const Text('Go Live'),
          ),
        ),
      );

  Widget _livePanel() => _displayPanel(
        title: 'Live',
        index: _liveIndex,
        content: _outputMode == 'content'
            ? _liveOverride ?? _contentAt(_liveIndex)
            : _outputMode.toUpperCase() == 'LOGO'
                ? 'LOGO SCREEN'
                : '${_outputMode.toUpperCase()} SCREEN',
        lineStyles: _liveOverride == null && _outputMode == 'content'
            ? _lineStylesAt(_liveIndex)
            : null,
        reference: _outputMode == 'content' && _liveOverride == null
            ? _referenceAt(_liveIndex)
            : null,
        background: _liveTheme['background'],
        live: true,
      );

  Widget _displayPanel(
      {required String title,
      required int? index,
      required String? content,
      List<Map<String, dynamic>>? lineStyles,
      String? reference,
      required Object? background,
      Widget? action,
      bool live = false}) {
    final baseTheme = live ? _liveTheme : _presentationTheme;
    final theme = _themeForSlide(baseTheme, index);
    return Center(
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: Stack(
            children: [
              Positioned.fill(
                child: PresentationBackground(
                  background: background,
                  mediaRoot: ref.read(appPathsProvider).media.path,
                  child: Container(
                    alignment: themePosition(theme['position']),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(36),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  // Main-window panels are scaled previews. The
                                  // theme's exact point size is reserved for the
                                  // full-screen Audience Output.
                                  final previewText =
                                      content ?? 'Belum ada materi';
                                  final previewTextAlign =
                                      switch (theme['alignment']) {
                                    'left' => TextAlign.left,
                                    'right' => TextAlign.right,
                                    _ => TextAlign.center,
                                  };
                                  final preferredFontSize =
                                      constraints.maxWidth / 16;
                                  final previewFontSize =
                                      fitPresentationFontSize(
                                    text: previewText,
                                    theme: theme,
                                    lineStyles: lineStyles ?? const [],
                                    textAlign: previewTextAlign,
                                    preferredFontSize: preferredFontSize,
                                    maxWidth: constraints.maxWidth,
                                    maxHeight: constraints.maxHeight,
                                  );
                                  return SizedBox(
                                    width: constraints.maxWidth,
                                    height: constraints.maxHeight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: SizedBox(
                                        width: constraints.maxWidth,
                                        child: StyledPresentationText(
                                          text: previewText,
                                          theme: theme,
                                          fontSize: previewFontSize,
                                          lineStyles: lineStyles ?? const [],
                                          textAlign: previewTextAlign,
                                        ),
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ),
                        ),
                        if (reference != null && reference.isNotEmpty)
                          Positioned(
                            right: 20,
                            bottom: 14,
                            child: Text(
                              reference,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow
                      .withValues(alpha: 0.92),
                  child: _PanelHeader(
                    title: title,
                    trailing: live ? const _LiveBadge() : action,
                  ),
                ),
              ),
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow
                      .withValues(alpha: 0.92),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  height: 42,
                  child: Row(children: [
                    Text(index == null
                        ? '— / ${_presentationSlides.length}'
                        : '${index + 1} / ${_presentationSlides.length}'),
                    const Spacer(),
                    if (!live)
                      TextButton.icon(
                        onPressed: _schedule.isEmpty ? null : _previewSelected,
                        icon: const Icon(Icons.visibility_outlined),
                        label: const Text('Preview pilihan'),
                      ),
                  ]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controls() => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            IconButton.filledTonal(
                tooltip: 'Sebelumnya (← / ↑)',
                onPressed: _previous,
                icon: const Icon(Icons.skip_previous)),
            IconButton.filledTonal(
                tooltip: 'Berikutnya (→ / ↓)',
                onPressed: _next,
                icon: const Icon(Icons.skip_next)),
            Tooltip(
              message: 'Clear (Ctrl+Alt+C)',
              child: OutlinedButton.icon(
                  onPressed: _clearLive,
                  icon: const Icon(Icons.clear),
                  label: const Text('Clear')),
            ),
            Tooltip(
              message: 'Black (Ctrl+Alt+B)',
              child: OutlinedButton.icon(
                  onPressed: () => _setOutputMode('black'),
                  icon: const Icon(Icons.dark_mode_outlined),
                  label: const Text('Black')),
            ),
            Tooltip(
              message: 'Logo Screen (Ctrl+Alt+L)',
              child: OutlinedButton.icon(
                  onPressed: () => _setOutputMode('logo'),
                  icon: const Icon(Icons.church_outlined),
                  label: const Text('Logo')),
            ),
            OutlinedButton.icon(
                onPressed: _toggleAudienceFullscreen,
                icon: const Icon(Icons.fullscreen),
                label: const Text('Output fullscreen')),
          ],
        ),
      );

  Widget _statusBar() => Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Row(children: [
          Icon(Icons.circle,
              size: 8, color: Theme.of(context).colorScheme.tertiary),
          const SizedBox(width: 8),
          Text('Siap', style: Theme.of(context).textTheme.labelMedium),
          const Spacer(),
          Text(
              'Preview ${_previewIndex == null ? '—' : _previewIndex! + 1}  ·  Live ${_liveIndex == null ? '—' : _liveIndex! + 1}'),
        ]),
      );

  Future<void> _addScheduleItem() async {
    final draft = await showDialog<_ScheduleItemDraft>(
      context: context,
      builder: (context) => _ScheduleItemDialog(
        theme: _presentationTheme,
        mediaRoot: ref.read(appPathsProvider).media.path,
      ),
    );
    if (draft == null) return;
    setState(() {
      _schedule.add(_ScheduleEntry(
        title: draft.title,
        type: draft.type,
        slides: draft.slides,
        lineStyles: draft.lineStyles,
        fontSize: draft.fontSize,
      ));
      _selected = _schedule.length - 1;
      _previewIndex = _firstSlideIndexForEntry(_selected);
      _previewOverride = null;
    });
  }

  Future<void> _editScheduleItem(int index) async {
    final original = _schedule[index];
    final previousLiveEntry = _entryIndexForSlide(_liveIndex);
    final previousLiveOffset = previousLiveEntry == null || _liveIndex == null
        ? 0
        : _liveIndex! - (_firstSlideIndexForEntry(previousLiveEntry) ?? 0);
    final draft = await showDialog<_ScheduleItemDraft>(
      context: context,
      builder: (context) => _ScheduleItemDialog(
        initial: original,
        theme: _presentationTheme,
        mediaRoot: ref.read(appPathsProvider).media.path,
      ),
    );
    if (draft == null || !mounted) return;
    var syncLive = false;
    setState(() {
      _schedule[index] = _ScheduleEntry(
        title: draft.title,
        type: draft.type,
        slides: draft.slides,
        references: original.references,
        lineStyles: draft.lineStyles,
        fontSize: draft.fontSize,
      );
      _selected = index;
      _previewIndex = _firstSlideIndexForEntry(index);
      _previewOverride = null;
      if (_liveOverride == null && previousLiveEntry != null) {
        if (previousLiveEntry == index) {
          final first = _firstSlideIndexForEntry(index) ?? 0;
          _liveIndex = first +
              previousLiveOffset.clamp(0, draft.slides.length - 1).toInt();
          syncLive = _outputMode == 'content';
        } else if (previousLiveEntry > index) {
          _liveIndex =
              _liveIndex! + draft.slides.length - original.slides.length;
        }
      }
    });
    if (syncLive) await _syncAudience();
  }

  void _removeScheduleItem(int index) {
    setState(() {
      _schedule.removeAt(index);
      _selected = _schedule.isEmpty
          ? 0
          : _selected.clamp(0, _schedule.length - 1).toInt();
      _previewIndex = null;
      _liveIndex = null;
      _previewOverride = null;
      _liveOverride = null;
      _outputMode = 'clear';
    });
    _syncAudience();
  }

  Future<void> _newSchedule() async {
    final title = await showDialog<String>(
      context: context,
      builder: (context) => const _ScheduleNameDialog(),
    );
    if (title == null) return;
    setState(() {
      _schedule.clear();
      _selected = 0;
      _scheduleId = null;
      _scheduleTitle = title;
      _previewIndex = null;
      _liveIndex = null;
      _previewOverride = null;
      _liveOverride = null;
      _outputMode = 'clear';
    });
    _syncAudience();
  }

  Future<void> _renameSchedule() async {
    final title = await showDialog<String>(
      context: context,
      builder: (context) => _ScheduleNameDialog(initialValue: _scheduleTitle),
    );
    if (title == null) return;
    setState(() => _scheduleTitle = title);
    if (_scheduleId != null) await _saveSchedule();
  }

  Future<void> _saveSchedule() async {
    final items = _schedule
        .map((entry) => ScheduleItemDraft(
              type: entry.type,
              title: entry.title,
              slides: entry.slides,
              references: entry.references,
              lineStyles: entry.lineStyles,
              fontSize: entry.fontSize,
            ))
        .toList();
    final id = await ref.read(appDatabaseProvider).saveScheduleRecord(
          id: _scheduleId,
          title: _scheduleTitle,
          items: items,
        );
    if (!mounted) return;
    setState(() => _scheduleId = id);
    _showMessage('Jadwal “$_scheduleTitle” tersimpan.');
  }

  Future<void> _openSchedulePicker() async {
    final database = ref.read(appDatabaseProvider);
    final saved = await database.getAllSchedules();
    if (!mounted) return;
    final selected = await showDialog<Schedule>(
      context: context,
      builder: (context) => _SchedulePickerDialog(
        schedules: saved,
        onDelete: (id) async {
          final deleted = await database.deleteScheduleRecord(id);
          if (mounted && _scheduleId == id) {
            setState(() => _scheduleId = null);
          }
          return deleted;
        },
      ),
    );
    if (selected != null) await _loadSchedule(selected);
  }

  Future<void> _loadSchedule(Schedule saved) async {
    final items =
        await ref.read(appDatabaseProvider).getScheduleItems(saved.id);
    if (!mounted) return;
    setState(() {
      _scheduleId = saved.id;
      _scheduleTitle = saved.title;
      _schedule
        ..clear()
        ..addAll(items.map((item) => _ScheduleEntry(
              title: item.title,
              type: item.type,
              slides: item.slides,
              references: item.references,
              lineStyles: item.lineStyles,
              fontSize: item.fontSize,
            )));
      _selected = 0;
      _previewIndex = null;
      _liveIndex = null;
      _previewOverride = null;
      _liveOverride = null;
      _outputMode = 'clear';
    });
    _syncAudience();
  }

  Future<void> _goLive() async {
    final selectedFirstSlide = _firstSlideIndexForEntry(_selected);
    final previewBelongsToSelection = _previewIndex != null &&
        _entryIndexForSlide(_previewIndex) == _selected;
    final targetIndex = _previewOverride == null
        ? (previewBelongsToSelection ? _previewIndex : selectedFirstSlide)
        : null;
    if (_previewOverride == null && _contentAt(targetIndex) == null) {
      _showMessage(
          'Item terpilih belum memiliki slide. Pilih materi lain atau tambahkan slide terlebih dahulu.');
      return;
    }
    setState(() {
      _liveTheme = Map<String, dynamic>.from(_presentationTheme);
      _outputMode = 'content';
      if (_previewOverride != null) {
        _liveOverride = _previewOverride;
        _liveIndex = null;
      } else {
        _liveIndex = targetIndex;
        _liveOverride = null;
      }
    });
    await _syncAudience();
  }

  Future<void> _goLiveScheduleItem(
    int entryIndex, {
    int slideIndex = 0,
    bool showSlides = false,
  }) async {
    if (entryIndex < 0 || entryIndex >= _schedule.length) return;
    final firstSlide = _firstSlideIndexForEntry(entryIndex);
    final entry = _schedule[entryIndex];
    if (firstSlide == null ||
        slideIndex < 0 ||
        slideIndex >= entry.slides.length) {
      return;
    }
    final targetIndex = firstSlide + slideIndex;
    setState(() {
      _selected = entryIndex;
      if (showSlides) _showSlideNavigator = true;
      _previewIndex = targetIndex;
      _previewOverride = null;
      _liveIndex = targetIndex;
      _liveOverride = null;
      _liveTheme = Map<String, dynamic>.from(_presentationTheme);
      _outputMode = 'content';
    });
    await _syncAudience();
  }

  void _previewSelected() {
    final slideIndex = _firstSlideIndexForEntry(_selected);
    if (_contentAt(slideIndex) == null) {
      _showMessage(
          'Item terpilih belum memiliki slide. Pilih materi lain atau tambahkan slide terlebih dahulu.');
      return;
    }
    setState(() {
      _previewIndex = slideIndex;
      _previewOverride = null;
    });
  }

  void _previewScheduleSlide(int entryIndex, int slideIndex) {
    final firstSlide = _firstSlideIndexForEntry(entryIndex);
    if (firstSlide == null) return;
    setState(() {
      _selected = entryIndex;
      _showSlideNavigator = true;
      _previewIndex = firstSlide + slideIndex;
      _previewOverride = null;
    });
  }

  void _previewText(String text) => setState(() {
        _previewOverride = text;
        _previewIndex = null;
      });

  int? _firstSlideIndexForEntry(int entryIndex) {
    if (entryIndex < 0 || entryIndex >= _schedule.length) return null;
    if (_schedule[entryIndex].slides.isEmpty) return null;
    var offset = 0;
    for (var i = 0; i < entryIndex; i++) {
      offset += _schedule[i].slides.length;
    }
    return offset;
  }

  int? _entryIndexForSlide(int? slideIndex) {
    if (slideIndex == null) return null;
    var remaining = slideIndex;
    for (var i = 0; i < _schedule.length; i++) {
      if (remaining < _schedule[i].slides.length) return i;
      remaining -= _schedule[i].slides.length;
    }
    return null;
  }

  String? _contentAt(int? index) {
    final slides = _presentationSlides;
    if (index == null || index < 0 || index >= slides.length) return null;
    return slides[index].content;
  }

  Map<String, dynamic> _themeForSlide(
      Map<String, dynamic> baseTheme, int? slideIndex) {
    final entryIndex = _entryIndexForSlide(slideIndex);
    final fontSize = entryIndex == null ? null : _schedule[entryIndex].fontSize;
    return fontSize == null ? baseTheme : {...baseTheme, 'fontSize': fontSize};
  }

  List<Map<String, dynamic>>? _lineStylesAt(int? index) {
    final slides = _presentationSlides;
    if (index == null || index < 0 || index >= slides.length) return null;
    return slides[index].lineStyles;
  }

  String? _referenceAt(int? index) {
    final slides = _presentationSlides;
    if (index == null || index < 0 || index >= slides.length) return null;
    return slides[index].reference;
  }

  void _next() {
    final slides = _presentationSlides;
    if (slides.isEmpty) return;
    setState(() {
      _outputMode = 'content';
      _liveOverride = null;
      _liveIndex = ((_liveIndex ?? -1) + 1).clamp(0, slides.length - 1).toInt();
      _selected = _entryIndexForSlide(_liveIndex!) ?? 0;
    });
    _syncAudience();
  }

  void _previous() {
    final slides = _presentationSlides;
    if (slides.isEmpty) return;
    setState(() {
      _outputMode = 'content';
      _liveOverride = null;
      _liveIndex = ((_liveIndex ?? slides.length) - 1)
          .clamp(0, slides.length - 1)
          .toInt();
      _selected = _entryIndexForSlide(_liveIndex!) ?? 0;
    });
    _syncAudience();
  }

  void _goToBoundary({required bool last}) {
    final slides = _presentationSlides;
    if (slides.isEmpty) return;
    setState(() {
      _liveOverride = null;
      _outputMode = 'content';
      _liveIndex = last ? slides.length - 1 : 0;
      _selected = _entryIndexForSlide(_liveIndex!) ?? 0;
    });
    _syncAudience();
  }

  Future<WindowController> _openAudienceOutput() async {
    final displays = await screenRetriever.getAllDisplays();
    final matches = displays.where((d) => d.id == _selectedDisplayId);
    final selected = matches.isEmpty
        ? await screenRetriever.getPrimaryDisplay()
        : matches.first;
    if (_selectedDisplayId == null || matches.isEmpty) {
      _selectedDisplayId = selected.id;
      await ref
          .read(appDatabaseProvider)
          .setSetting('audience_display_id', selected.id);
    }
    final windows = await WindowController.getAll();
    for (final window in windows) {
      try {
        if ((jsonDecode(window.arguments) as Map)['type'] == 'audience') {
          await _moveAudienceToDisplay(selected, window: window);
          await window.show();
          return window;
        }
      } catch (_) {
        // Main window arguments or malformed arguments are not audience windows.
      }
    }
    final window = await WindowController.create(WindowConfiguration(
      arguments:
          jsonEncode({'type': 'audience', ..._displayArguments(selected)}),
      hiddenAtLaunch: true,
    ));
    await window.show();
    await Future<void>.delayed(const Duration(milliseconds: 400));
    await _syncAudience();
    return window;
  }

  Map<String, Object> _displayArguments(Display display) {
    final origin = display.visiblePosition ?? Offset.zero;
    final workArea = display.visibleSize ?? display.size;
    var width = workArea.width < 1280 ? workArea.width * 0.88 : 1126.0;
    var height = width * 9 / 16;
    if (height > workArea.height * 0.84) {
      height = workArea.height * 0.84;
      width = height * 16 / 9;
    }
    final position = Offset(
      origin.dx + (workArea.width - width) / 2,
      origin.dy + (workArea.height - height) / 2,
    );
    return {
      'displayId': display.id,
      'x': position.dx,
      'y': position.dy,
      'width': width,
      'height': height,
    };
  }

  Future<void> _chooseAudienceDisplay() async {
    final displays = await screenRetriever.getAllDisplays();
    if (!mounted) return;
    final selected = await showDialog<Display>(
      context: context,
      builder: (context) => _DisplayChoiceDialog(
        displays: displays,
        selectedId: _selectedDisplayId,
      ),
    );
    if (selected == null) return;
    setState(() => _selectedDisplayId = selected.id);
    await ref
        .read(appDatabaseProvider)
        .setSetting('audience_display_id', selected.id);
    final moved = await _moveAudienceToDisplay(selected);
    if (!moved) await _openAudienceOutput();
    _showMessage(
        'Audience Output siap di ${selected.name ?? selected.id}. Seret jendela untuk memindahkannya; gunakan tombol fullscreen bila diperlukan.');
  }

  Future<bool> _moveAudienceToDisplay(Display display,
      {WindowController? window}) async {
    final windows = window == null ? await WindowController.getAll() : [window];
    for (final candidate in windows) {
      Map arguments;
      try {
        arguments = jsonDecode(candidate.arguments) as Map;
      } catch (error) {
        // Main window arguments or malformed arguments are not audience windows.
        continue;
      }
      if (arguments['type'] != 'audience') continue;
      try {
        final moved = await candidate.invokeMethod<bool>(
            'setDisplay', _displayArguments(display));
        if (moved != true) {
          throw StateError('Audience Output tidak mengonfirmasi pemindahan.');
        }
        return true;
      } catch (error) {
        if (mounted) {
          _showMessage('Gagal memindahkan Audience Output: $error');
        }
        return false;
      }
    }
    return false;
  }

  Future<void> _openSongLibrary() async {
    await showDialog<void>(
      context: context,
      builder: (context) => SongLibraryDialog(
        onAddToSchedule: _addSongToSchedule,
        onPreviewSlide: _previewText,
      ),
    );
  }

  Future<void> _openScriptureLibrary() async {
    await showDialog<void>(
      context: context,
      builder: (context) => ManualScriptureDialog(
        database: ref.read(appDatabaseProvider),
        onAddToSchedule: _addScriptureToSchedule,
      ),
    );
  }

  Future<void> _addSongToSchedule(Song song) async {
    var slides =
        await ref.read(appDatabaseProvider).getExpandedSongSlides(song.id);
    if (slides.isEmpty && song.lyrics.trim().isNotEmpty) {
      slides = song.lyrics
          .split(RegExp(r'\n\s*\n'))
          .map((text) => text.trim())
          .where((text) => text.isNotEmpty)
          .toList();
    }
    if (slides.isEmpty) slides = [song.title];
    if (!mounted) return;
    setState(() {
      _schedule.add(_ScheduleEntry(
        title: song.title,
        type: 'Song',
        slides: slides,
      ));
      _selected = _schedule.length - 1;
      _previewIndex = _firstSlideIndexForEntry(_selected);
      _previewOverride = null;
    });
  }

  Future<void> _addScriptureToSchedule(
    ScriptureEntry entry,
    List<ScriptureVerse> verses,
  ) async {
    if (verses.isEmpty) return;
    final selectedReference =
        verses.map((verse) => '${verse.chapter}:${verse.verse}').join(', ');
    final title = entry.title.isEmpty
        ? '${entry.bookName} $selectedReference'
        : '${entry.bookName} $selectedReference — ${entry.title}';
    setState(() {
      _schedule.add(_ScheduleEntry(
        title: title,
        type: 'Scripture',
        slides: verses.map((verse) => verse.text).toList(),
        references: verses
            .map((verse) => '${entry.bookName} ${verse.chapter}:${verse.verse}')
            .toList(),
      ));
      _selected = _schedule.length - 1;
      _previewIndex = _firstSlideIndexForEntry(_selected);
      _previewOverride = null;
    });
    _showMessage(
        '${verses.length} ayat terpilih ditambahkan ke Schedule sebagai slide terpisah.');
  }

  Future<void> _importSongs() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (result == null || result.files.single.path == null) return;
    try {
      final data =
          jsonDecode(await File(result.files.single.path!).readAsString());
      if (data is! List) {
        throw const FormatException('Root JSON harus berupa array lagu.');
      }
      final now = DateTime.now();
      final companions = data.map((item) {
        if (item is! Map<String, dynamic> || item['title'] is! String) {
          throw const FormatException(
              'Setiap lagu harus memiliki title berupa teks.');
        }
        return SongsCompanion.insert(
          title: item['title'] as String,
          author: Value(item['author'] as String?),
          copyright: Value(item['copyright'] as String?),
          ccliNumber: Value(item['ccliNumber'] as String?),
          lyrics: Value(item['lyrics'] as String? ?? ''),
          groupName: Value(item['group'] as String?),
          createdAt:
              DateTime.tryParse(item['createdAt'] as String? ?? '') ?? now,
          updatedAt:
              DateTime.tryParse(item['updatedAt'] as String? ?? '') ?? now,
        );
      }).toList();
      await ref.read(appDatabaseProvider).importSongs(companions);
      _showMessage('${companions.length} lagu berhasil diimpor.');
    } catch (error) {
      _showMessage('Import gagal: $error');
    }
  }

  Future<void> _exportSongs() async {
    final db = ref.read(appDatabaseProvider);
    final songs = await db.select(db.songs).get();
    final content = const JsonEncoder.withIndent('  ').convert(songs
        .map((song) => {
              'title': song.title,
              'author': song.author,
              'copyright': song.copyright,
              'ccliNumber': song.ccliNumber,
              'lyrics': song.lyrics,
              'group': song.groupName,
              'createdAt': song.createdAt.toIso8601String(),
              'updatedAt': song.updatedAt.toIso8601String(),
            })
        .toList());
    final path = await FilePicker.platform.saveFile(
      dialogTitle: 'Ekspor Song Library',
      fileName: 'worshipdesk-songs.json',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (path == null) return;
    await File(path).writeAsString(content);
    _showMessage('${songs.length} lagu diekspor.');
  }

  Future<void> _syncAudience() async {
    final windows = await WindowController.getAll();
    final output = windows.where((window) {
      try {
        return (jsonDecode(window.arguments) as Map)['type'] == 'audience';
      } catch (_) {
        return false;
      }
    });
    if (output.isEmpty) {
      if (_outputMode == 'content' && mounted) {
        _showMessage(
            'Audience Output tidak terhubung. Buka kembali melalui menu View.');
      }
      return;
    }
    final payload = {
      'text': _liveOverride ?? _contentAt(_liveIndex) ?? '',
      'reference': _liveOverride == null ? _referenceAt(_liveIndex) ?? '' : '',
      'mode': _outputMode,
      'mediaRoot': ref.read(appPathsProvider).media.path,
      'lineStyles': _liveOverride == null
          ? _lineStylesAt(_liveIndex) ?? const <Map<String, dynamic>>[]
          : const <Map<String, dynamic>>[],
      'theme': _themeForSlide(_liveTheme, _liveIndex),
    };
    for (final window in output) {
      try {
        debugPrint(
            'Audience Output: mengirim mode=${payload['mode']}, teks=${jsonEncode(payload['text'])} ke ${window.windowId}');
        final response =
            await window.invokeMethod<bool>('setLiveContent', payload);
        debugPrint(
            'Audience Output: respons dari ${window.windowId} = $response');
        if (response != true && mounted) {
          _showMessage('Audience Output tidak mengonfirmasi pembaruan materi.');
        }
      } catch (error) {
        if (mounted) {
          _showMessage('Gagal mengirim materi ke Audience Output: $error');
        }
      }
    }
  }

  Future<void> _loadPresentationThemes() async {
    final database = ref.read(appDatabaseProvider);
    final catalog = await database.getSetting('themes_catalog');
    final activeName = await database.getSetting('active_theme_name');
    if (!mounted) return;
    if (catalog != null) {
      try {
        final decoded = jsonDecode(catalog) as Map<String, dynamic>;
        for (final entry in decoded.entries) {
          _themes[entry.key] = Map<String, dynamic>.from(entry.value as Map);
        }
      } catch (_) {
        // Keep the built-in theme if stored preferences are invalid.
      }
    }
    setState(() {
      if (activeName != null && _themes.containsKey(activeName)) {
        _activeThemeName = activeName;
      }
    });
    _syncAudience();
  }

  Future<void> _openThemeManager() async {
    final themes = await showDialog<Map<String, Map<String, dynamic>>>(
      context: context,
      builder: (context) => ThemeManagerDialog(
        themes: _themes,
        activeName: _activeThemeName,
        mediaRoot: ref.read(appPathsProvider).media.path,
        onUploadBackground: _uploadBackgroundImage,
      ),
    );
    if (themes == null || themes.isEmpty) return;
    final activeName = themes.keys.last;
    await ref.read(appDatabaseProvider).setSetting(
          'themes_catalog',
          jsonEncode(themes),
        );
    await ref
        .read(appDatabaseProvider)
        .setSetting('active_theme_name', activeName);
    if (!mounted) return;
    setState(() {
      _themes
        ..clear()
        ..addAll(themes);
      _activeThemeName = activeName;
    });
    await _syncAudience();
  }

  Future<String?> _uploadBackgroundImage() async {
    final selected = await FilePicker.platform.pickFiles(
      dialogTitle: 'Pilih gambar latar belakang',
      type: FileType.image,
      withData: false,
    );
    if (selected == null || selected.files.isEmpty) return null;
    final sourcePath = selected.files.single.path;
    if (sourcePath == null || sourcePath.isEmpty) {
      _showMessage('File gambar tidak dapat dibaca.');
      return null;
    }
    try {
      final paths = ref.read(appPathsProvider);
      final directory = Directory(p.join(paths.media.path, 'backgrounds'));
      await directory.create(recursive: true);
      final extension = p.extension(sourcePath).toLowerCase();
      final fileName =
          'background_${DateTime.now().microsecondsSinceEpoch}$extension';
      await File(sourcePath).copy(p.join(directory.path, fileName));
      return 'media:backgrounds/$fileName';
    } catch (error) {
      _showMessage('Gagal menyimpan gambar latar: $error');
      return null;
    }
  }

  Future<void> _showLocalDatabase() async {
    await showDialog<void>(
      context: context,
      builder: (context) => LocalDatabaseDialog(
        paths: ref.read(appPathsProvider),
        database: ref.read(appDatabaseProvider),
      ),
    );
  }

  BackupRestoreService get _backupService => BackupRestoreService(
        ref.read(appPathsProvider),
        ref.read(appDatabaseProvider),
      );

  Future<Directory?> _pickBackupFolder(String title) async {
    final path = await FilePicker.platform.getDirectoryPath(
      dialogTitle: title,
    );
    return path == null ? null : Directory(path);
  }

  Future<void> _createBackup() async {
    final destination = await _pickBackupFolder('Pilih folder tujuan backup');
    if (destination == null) return;
    try {
      final backup = await _backupService.createBackup(destination);
      if (mounted) _showMessage('Backup berhasil dibuat: ${backup.path}');
    } catch (error) {
      if (mounted) _showMessage('Backup gagal: $error');
    }
  }

  Future<void> _verifyBackup() async {
    final backup =
        await _pickBackupFolder('Pilih folder backup untuk diverifikasi');
    if (backup == null) return;
    try {
      final result = await _backupService.verifyBackup(backup);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Backup valid'),
          content: Text(
            'Integritas database: ${result.integrity}\n'
            'File media: ${result.mediaFileCount}\n'
            'Dibuat: ${result.createdAt.toLocal()}\n\n'
            'File database dan media sesuai dengan manifest.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _showMessage('Backup tidak valid: $error');
    }
  }

  Future<void> _restoreBackup() async {
    final backup = await _pickBackupFolder('Pilih folder backup untuk restore');
    if (backup == null) return;
    late final BackupVerification verification;
    try {
      verification = await _backupService.verifyBackup(backup);
    } catch (error) {
      if (mounted)
        _showMessage('Restore dibatalkan: backup tidak valid ($error)');
      return;
    }
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restore data dari backup?'),
        content: Text(
          'Data lagu, jadwal, pengaturan, ayat lokal, dan file media saat ini '
          'akan diganti dengan isi backup dari ${verification.createdAt.toLocal()}. '
          'Pastikan backup sudah terverifikasi. Aksi ini tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Restore data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _backupService.restoreBackup(backup);
      if (!mounted) return;
      setState(() {
        _themes
          ..clear()
          ..addAll({
            'Default': {
              'fontFamily': '',
              'fontSize': 48.0,
              'fontColor': 'Putih',
              'background': 'Gelap',
              'alignment': 'center',
              'position': 'center',
              'shadow': true,
              'outline': false,
            },
          });
        _activeThemeName = 'Default';
      });
      await _loadPresentationThemes();
      await _loadMostRecentSchedule();
      await _loadDisplayPreference();
      if (mounted) _showMessage('Restore backup berhasil.');
    } catch (error) {
      if (mounted) _showMessage('Restore gagal: $error');
    }
  }

  void _clearLive() {
    _setOutputMode('clear');
  }

  void _setOutputMode(String mode) {
    setState(() => _outputMode = mode);
    _syncAudience();
  }

  Future<void> _toggleAudienceFullscreen() async {
    final windows = await WindowController.getAll();
    for (final window in windows) {
      try {
        if ((jsonDecode(window.arguments) as Map)['type'] == 'audience') {
          await window.invokeMethod('toggleFullscreen');
          return;
        }
      } catch (_) {
        // Skip non-audience windows.
      }
    }
    _showMessage('Buka Audience Output terlebih dahulu melalui menu View.');
  }

  void _showMessage(String message) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message), duration: const Duration(seconds: 2)));

  void _showKeyboardShortcuts() => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Keyboard shortcuts'),
          content: const SizedBox(
            width: 420,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              _ShortcutRow(keys: 'Ctrl + Alt + P', action: 'Preview pilihan'),
              _ShortcutRow(keys: 'Ctrl + Alt + Enter', action: 'Go Live'),
              _ShortcutRow(keys: '← atau ↑', action: 'Slide sebelumnya'),
              _ShortcutRow(keys: '→ atau ↓', action: 'Slide berikutnya'),
              _ShortcutRow(keys: 'Ctrl + Alt + Home', action: 'Slide pertama'),
              _ShortcutRow(keys: 'Ctrl + Alt + End', action: 'Slide terakhir'),
              _ShortcutRow(keys: 'Ctrl + Alt + B', action: 'Black Screen'),
              _ShortcutRow(keys: 'Ctrl + Alt + C', action: 'Clear Screen'),
              _ShortcutRow(keys: 'Ctrl + Alt + L', action: 'Logo Screen'),
            ]),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup'),
            ),
          ],
        ),
      );
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.title, this.trailing});
  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 52,
        child: Padding(
          padding: const EdgeInsets.only(left: 16),
          child: Row(children: [
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            if (trailing != null) trailing!,
            const SizedBox(width: 6),
          ]),
        ),
      );
}

class _LiveBadge extends StatelessWidget {
  const _LiveBadge();
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          const Icon(Icons.circle, color: Colors.redAccent, size: 9),
          const SizedBox(width: 7),
          Text('LIVE', style: Theme.of(context).textTheme.labelMedium),
        ]),
      );
}

class _DisplayChoiceDialog extends StatelessWidget {
  const _DisplayChoiceDialog(
      {required this.displays, required this.selectedId});

  final List<Display> displays;
  final String? selectedId;

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Pilih monitor Audience Output'),
        content: SizedBox(
          width: 480,
          child: displays.isEmpty
              ? const Text('Tidak ada monitor yang terdeteksi.')
              : ListView.builder(
                  shrinkWrap: true,
                  itemCount: displays.length,
                  itemBuilder: (context, index) {
                    final display = displays[index];
                    return ListTile(
                      leading: Icon(
                        display.id == selectedId
                            ? Icons.radio_button_checked
                            : Icons.monitor,
                      ),
                      title: Text(display.name?.isNotEmpty == true
                          ? display.name!
                          : 'Monitor ${index + 1}'),
                      subtitle: Text(
                        '${display.size.width.round()} × ${display.size.height.round()}  ·  ${display.id}',
                      ),
                      selected: display.id == selectedId,
                      onTap: () => Navigator.of(context).pop(display),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Tutup'),
          ),
        ],
      );
}

class _ScheduleEntry {
  const _ScheduleEntry({
    required this.title,
    required this.type,
    required this.slides,
    this.references = const [],
    this.lineStyles = const [],
    this.fontSize,
  });

  final String title;
  final String type;
  final List<String> slides;
  final List<String> references;
  final List<List<Map<String, dynamic>>> lineStyles;
  final double? fontSize;
}

class _PresentationSlide {
  const _PresentationSlide({
    required this.title,
    required this.content,
    this.reference,
    this.lineStyles = const [],
  });

  final String title;
  final String content;
  final String? reference;
  final List<Map<String, dynamic>> lineStyles;
}

class _GoLiveIntent extends Intent {
  const _GoLiveIntent();
}

class _BlackIntent extends Intent {
  const _BlackIntent();
}

class _ClearIntent extends Intent {
  const _ClearIntent();
}

class _LogoIntent extends Intent {
  const _LogoIntent();
}

class _PreviewIntent extends Intent {
  const _PreviewIntent();
}

class _FirstSlideIntent extends Intent {
  const _FirstSlideIntent();
}

class _LastSlideIntent extends Intent {
  const _LastSlideIntent();
}

class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({required this.keys, required this.action});

  final String keys;
  final String action;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          SizedBox(
            width: 160,
            child:
                Text(keys, style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
          Expanded(child: Text(action)),
        ]),
      );
}

class _ScheduleItemDraft {
  const _ScheduleItemDraft({
    required this.type,
    required this.title,
    required this.slides,
    required this.lineStyles,
    this.fontSize,
  });

  final String type;
  final String title;
  final List<String> slides;
  final List<List<Map<String, dynamic>>> lineStyles;
  final double? fontSize;
}

class _ScheduleNameDialog extends StatefulWidget {
  const _ScheduleNameDialog({this.initialValue = ''});

  final String initialValue;

  @override
  State<_ScheduleNameDialog> createState() => _ScheduleNameDialogState();
}

class _ScheduleNameDialogState extends State<_ScheduleNameDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
            widget.initialValue.isEmpty ? 'Jadwal baru' : 'Ubah nama jadwal'),
        content: SizedBox(
          width: 420,
          child: TextField(
            controller: _controller,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Nama jadwal',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _submit(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal')),
          FilledButton(onPressed: _submit, child: const Text('Lanjutkan')),
        ],
      );

  void _submit() {
    final title = _controller.text.trim();
    if (title.isNotEmpty) Navigator.pop(context, title);
  }
}

class _TextStyleRange {
  const _TextStyleRange({
    required this.start,
    required this.end,
    required this.fontFamily,
    required this.fontColor,
    required this.fontSize,
  });

  final int start;
  final int end;
  final String fontFamily;
  final String fontColor;
  final double? fontSize;

  _TextStyleRange copyWith({int? start, int? end}) => _TextStyleRange(
        start: start ?? this.start,
        end: end ?? this.end,
        fontFamily: fontFamily,
        fontColor: fontColor,
        fontSize: fontSize,
      );

  Map<String, dynamic> toMap({required int start, required int end}) => {
        'start': start,
        'end': end,
        'fontFamily': fontFamily,
        'fontColor': fontColor,
        if (fontSize != null) 'fontSize': fontSize,
      };
}

class _RichTextEditingController extends TextEditingController {
  _RichTextEditingController({super.text});

  final List<_TextStyleRange> _ranges = [];
  List<_TextStyleRange> get ranges => List.unmodifiable(_ranges);

  void restoreRanges(Iterable<_TextStyleRange> ranges) {
    _ranges
      ..clear()
      ..addAll(ranges);
  }

  void adjustRangesForTextChange(String oldText, String newText) {
    var prefix = 0;
    while (prefix < oldText.length &&
        prefix < newText.length &&
        oldText.codeUnitAt(prefix) == newText.codeUnitAt(prefix)) {
      prefix++;
    }
    var oldSuffix = oldText.length;
    var newSuffix = newText.length;
    while (oldSuffix > prefix &&
        newSuffix > prefix &&
        oldText.codeUnitAt(oldSuffix - 1) ==
            newText.codeUnitAt(newSuffix - 1)) {
      oldSuffix--;
      newSuffix--;
    }
    final delta = newSuffix - oldSuffix;
    final updated = <_TextStyleRange>[];
    for (final range in _ranges) {
      if (range.end <= prefix) {
        updated.add(range);
      } else if (range.start >= oldSuffix) {
        updated.add(
            range.copyWith(start: range.start + delta, end: range.end + delta));
      } else if (range.start < prefix && range.end > oldSuffix) {
        updated.add(range.copyWith(end: range.end + delta));
      } else if (range.start < prefix) {
        updated.add(range.copyWith(end: prefix));
      } else if (range.end > oldSuffix) {
        updated.add(range.copyWith(start: newSuffix));
      }
    }
    _ranges
      ..clear()
      ..addAll(updated.where((range) => range.end > range.start));
  }

  void applyStyle({
    required int start,
    required int end,
    required String fontFamily,
    required String fontColor,
    required double fontSize,
  }) {
    final left = start.clamp(0, text.length);
    final right = end.clamp(left, text.length);
    if (right <= left) return;
    final kept = <_TextStyleRange>[];
    for (final range in _ranges) {
      if (range.end <= left || range.start >= right) {
        kept.add(range);
        continue;
      }
      if (range.start < left) kept.add(range.copyWith(end: left));
      if (range.end > right) kept.add(range.copyWith(start: right));
    }
    kept.add(_TextStyleRange(
      start: left,
      end: right,
      fontFamily: fontFamily,
      fontColor: fontColor,
      fontSize: fontSize,
    ));
    _ranges
      ..clear()
      ..addAll(kept..sort((a, b) => a.start.compareTo(b.start)));
    notifyListeners();
  }

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    if (text.isEmpty) return TextSpan(style: style, text: text);
    final composing = value.composing;
    final hasComposing = withComposing &&
        composing.isValid &&
        composing.start >= 0 &&
        composing.end <= text.length;
    final boundaries = <int>{0, text.length};
    for (final range in _ranges) {
      boundaries
        ..add(range.start.clamp(0, text.length))
        ..add(range.end.clamp(0, text.length));
    }
    if (hasComposing) {
      boundaries
        ..add(composing.start)
        ..add(composing.end);
    }
    final points = boundaries.toList()..sort();
    return TextSpan(
      style: style,
      children: [
        for (var index = 0; index < points.length - 1; index++)
          if (points[index] < points[index + 1])
            TextSpan(
              text: text.substring(points[index], points[index + 1]),
              style: _styleFor(points[index], points[index + 1], composing,
                  hasComposing, style),
            ),
      ],
    );
  }

  TextStyle? _styleFor(
    int start,
    int end,
    TextRange composing,
    bool hasComposing,
    TextStyle? baseStyle,
  ) {
    _TextStyleRange? match;
    for (final range in _ranges) {
      if (range.start <= start && range.end >= end) match = range;
    }
    final isComposing =
        hasComposing && start >= composing.start && end <= composing.end;
    if (match == null && !isComposing) return null;
    return TextStyle(
      fontFamily:
          match?.fontFamily.isNotEmpty == true ? match!.fontFamily : null,
      fontSize: match?.fontSize,
      color: match?.fontColor.isNotEmpty == true
          ? themeColor(match!.fontColor)
          : null,
      decoration: isComposing ? TextDecoration.underline : null,
    );
  }
}

class _ScheduleItemDialog extends StatefulWidget {
  const _ScheduleItemDialog({
    this.initial,
    required this.theme,
    required this.mediaRoot,
  });

  final _ScheduleEntry? initial;
  final Map<String, dynamic> theme;
  final String mediaRoot;

  @override
  State<_ScheduleItemDialog> createState() => _ScheduleItemDialogState();
}

class _ScheduleItemDialogState extends State<_ScheduleItemDialog> {
  static const _types = [
    'Song',
    'Scripture',
    'Presentation',
    'Image',
    'Video',
    'Announcement',
  ];
  static const _formatFonts = <(String, String)>[
    ('', 'Ikuti tema'),
    ('Arial', 'Arial'),
    ('Georgia', 'Georgia'),
    ('Consolas', 'Consolas'),
  ];
  static const _formatColors = <(String, String)>[
    ('', 'Tema'),
    ('Putih', 'Putih'),
    ('Kuning', 'Kuning'),
    ('Biru muda', 'Biru muda'),
    ('Hijau muda', 'Hijau muda'),
    ('Merah muda', 'Merah muda'),
    ('Ungu muda', 'Ungu muda'),
  ];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final _RichTextEditingController _content;
  late final TextEditingController _styleSizeController;
  late String _type;
  late List<List<Map<String, dynamic>>> _lineStyles;
  late bool _useCustomFontSize;
  late double _fontSize;
  late String _selectedFontFamily;
  late String _selectedFontColor;
  late String _previousContent;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _title = TextEditingController(text: initial?.title ?? '');
    _content =
        _RichTextEditingController(text: initial?.slides.join('\n\n') ?? '');
    _type = initial?.type ?? 'Presentation';
    _useCustomFontSize = initial?.fontSize != null;
    _fontSize = initial?.fontSize ?? 48;
    _selectedFontFamily = '';
    _selectedFontColor = '';
    _styleSizeController = TextEditingController(
      text: ((initial?.fontSize ?? widget.theme['fontSize'] as num?) ?? 48)
          .toString(),
    );
    _previousContent = _content.text;
    _lineStyles = [
      for (final slide in initial?.lineStyles ?? const [])
        [for (final style in slide) Map<String, dynamic>.from(style)],
    ];
    _restoreTextRanges(initial);
    _title.addListener(_onEditorChanged);
    _content.addListener(_onEditorChanged);
  }

  @override
  void dispose() {
    _title.removeListener(_onEditorChanged);
    _content.removeListener(_onEditorChanged);
    _title.dispose();
    _content.dispose();
    _styleSizeController.dispose();
    super.dispose();
  }

  void _restoreTextRanges(_ScheduleEntry? initial) {
    if (initial == null) return;
    final restored = <_TextStyleRange>[];
    var slideStart = 0;
    for (var slideIndex = 0; slideIndex < initial.slides.length; slideIndex++) {
      final slide = initial.slides[slideIndex];
      final lines = slide.split('\n');
      var lineStart = 0;
      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        if (slideIndex < initial.lineStyles.length &&
            lineIndex < initial.lineStyles[slideIndex].length) {
          final maps = initial.lineStyles[slideIndex][lineIndex]['textRanges'];
          if (maps is List) {
            for (final raw in maps.whereType<Map>()) {
              final range = Map<String, dynamic>.from(raw);
              final localStart = (range['start'] as num?)?.toInt() ?? 0;
              final localEnd = (range['end'] as num?)?.toInt() ?? 0;
              if (localEnd <= localStart) continue;
              restored.add(_TextStyleRange(
                start: slideStart + lineStart + localStart,
                end: slideStart + lineStart + localEnd,
                fontFamily: range['fontFamily'] as String? ?? '',
                fontColor: range['fontColor'] as String? ?? '',
                fontSize: (range['fontSize'] as num?)?.toDouble(),
              ));
            }
          }
        }
        lineStart += lines[lineIndex].length + 1;
      }
      slideStart +=
          slide.length + (slideIndex < initial.slides.length - 1 ? 2 : 0);
    }
    _content.restoreRanges(restored);
  }

  void _onEditorChanged() {
    if (!mounted) return;
    final slides = _currentSlides();
    setState(() {
      _previewSlideIndex = _previewSlideIndex.clamp(0, slides.length - 1);
    });
  }

  int _previewSlideIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final wideLayout = screenSize.width >= 1000;
    final contentHeight = (screenSize.height * 0.72).clamp(380.0, 760.0);
    return AlertDialog(
      title: Text(widget.initial == null
          ? 'Tambah item Schedule'
          : 'Edit item Schedule'),
      content: SizedBox(
        width: wideLayout ? screenSize.width * 0.86 : 560,
        height: contentHeight,
        child: wideLayout
            ? Row(children: [
                Expanded(
                  flex: 5,
                  child: SingleChildScrollView(child: _editorForm()),
                ),
                const VerticalDivider(width: 28, indent: 8, endIndent: 8),
                Expanded(flex: 6, child: _livePreviewPanel()),
              ])
            : SingleChildScrollView(child: _editorForm()),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal')),
        FilledButton(
            onPressed: _submit,
            child: Text(widget.initial == null ? 'Tambah' : 'Simpan')),
      ],
    );
  }

  Widget _editorForm() => Form(
        key: _formKey,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          DropdownButtonFormField<String>(
            initialValue: _type,
            decoration: const InputDecoration(
              labelText: 'Jenis item',
              border: OutlineInputBorder(),
            ),
            items: _types
                .map((type) => DropdownMenuItem(value: type, child: Text(type)))
                .toList(),
            onChanged: (value) => setState(() => _type = value ?? _type),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _title,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Judul item',
              border: OutlineInputBorder(),
            ),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Judul wajib diisi.'
                : null,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _content,
            minLines: 3,
            maxLines: 7,
            onChanged: (_) => _handleContentChanged(),
            decoration: const InputDecoration(
              labelText: 'Konten slide (pisahkan slide dengan baris kosong)',
              alignLabelWithHint: true,
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          _selectionFormattingToolbar(),
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ukuran font khusus untuk item ini'),
            subtitle: const Text('Tanpa ini, ukuran mengikuti tema aktif.'),
            value: _useCustomFontSize,
            onChanged: (value) => setState(() => _useCustomFontSize = value),
          ),
          if (_useCustomFontSize) ...[
            Row(children: [
              const Text('Ukuran font'),
              const Spacer(),
              Text('${_fontSize.round()}'),
            ]),
            Slider(
              min: 16,
              max: 120,
              divisions: 52,
              value: _fontSize.clamp(16, 120).toDouble(),
              label: '${_fontSize.round()}',
              onChanged: (value) => setState(() => _fontSize = value),
            ),
          ],
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _editLineStyles,
              icon: const Icon(Icons.format_paint_outlined, size: 18),
              label: const Text('Atur font dan warna per baris'),
            ),
          ),
        ]),
      );

  Widget _livePreviewPanel() {
    final slides = _currentSlides();
    final slideIndex = _previewSlideIndex.clamp(0, slides.length - 1);
    final slide = slides[slideIndex];
    final allLineStyles = _fitLineStyles(slides);
    final lineStyles = allLineStyles[slideIndex];
    final reference = slideIndex < (widget.initial?.references.length ?? 0)
        ? widget.initial!.references[slideIndex]
        : '';
    final theme = {
      ...widget.theme,
      if (_useCustomFontSize) 'fontSize': _fontSize,
    };

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 0, 4),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.visibility_outlined, size: 18),
          const SizedBox(width: 8),
          Text('Preview langsung',
              style: Theme.of(context).textTheme.titleSmall),
          const Spacer(),
          Chip(label: Text(_type), visualDensity: VisualDensity.compact),
        ]),
        const SizedBox(height: 8),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: PresentationBackground(
                  background: theme['background'],
                  mediaRoot: widget.mediaRoot,
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final textAlign = switch (theme['alignment']) {
                        'left' => TextAlign.left,
                        'right' => TextAlign.right,
                        _ => TextAlign.center,
                      };
                      final textWidth = (constraints.maxWidth - 48)
                          .clamp(1.0, double.infinity)
                          .toDouble();
                      final textHeight = (constraints.maxHeight -
                              48 -
                              (reference.isNotEmpty ? 28 : 0))
                          .clamp(1.0, double.infinity)
                          .toDouble();
                      final fontSize = fitPresentationFontSize(
                        text: slide,
                        theme: theme,
                        lineStyles: lineStyles,
                        textAlign: textAlign,
                        preferredFontSize:
                            (theme['fontSize'] as num).toDouble(),
                        maxWidth: textWidth,
                        maxHeight: textHeight,
                      );
                      return Stack(children: [
                        Center(
                          child: SizedBox(
                            width: textWidth,
                            height: textHeight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: SizedBox(
                                width: textWidth,
                                child: StyledPresentationText(
                                  text: slide,
                                  theme: theme,
                                  fontSize: fontSize,
                                  lineStyles: lineStyles,
                                  textAlign: textAlign,
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (reference.isNotEmpty)
                          Positioned(
                            right: 14,
                            bottom: 8,
                            child: Text(
                              reference,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 12),
                            ),
                          ),
                      ]);
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          IconButton(
            tooltip: 'Slide sebelumnya',
            onPressed: slideIndex == 0
                ? null
                : () => setState(() => _previewSlideIndex--),
            icon: const Icon(Icons.chevron_left),
          ),
          Text('${slideIndex + 1} / ${slides.length} slide'),
          IconButton(
            tooltip: 'Slide berikutnya',
            onPressed: slideIndex >= slides.length - 1
                ? null
                : () => setState(() => _previewSlideIndex++),
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
      ]),
    );
  }

  Widget _selectionFormattingToolbar() => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Theme.of(context).dividerColor),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Blok teks, lalu atur gayanya',
              style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 8),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 132,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedFontFamily,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Font',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final (value, label) in _formatFonts)
                        DropdownMenuItem(value: value, child: Text(label)),
                    ],
                    onChanged: (value) =>
                        setState(() => _selectedFontFamily = value ?? ''),
                  ),
                ),
                SizedBox(
                  width: 74,
                  child: TextField(
                    controller: _styleSizeController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Ukuran',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                SizedBox(
                  width: 126,
                  child: DropdownButtonFormField<String>(
                    initialValue: _selectedFontColor,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Warna',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final (value, label) in _formatColors)
                        DropdownMenuItem(value: value, child: Text(label)),
                    ],
                    onChanged: (value) =>
                        setState(() => _selectedFontColor = value ?? ''),
                  ),
                ),
                FilledButton.tonalIcon(
                  onPressed: _hasTextSelection ? _applySelectedTextStyle : null,
                  icon: const Icon(Icons.format_paint_outlined, size: 18),
                  label: const Text('Terapkan'),
                ),
              ]),
          const SizedBox(height: 4),
          Text(
            _hasTextSelection
                ? 'Gaya diterapkan pada teks yang diblok.'
                : 'Pilih bagian teks terlebih dahulu.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ]),
      );

  bool get _hasTextSelection =>
      _content.selection.isValid && !_content.selection.isCollapsed;

  void _handleContentChanged() {
    final currentText = _content.text;
    _content.adjustRangesForTextChange(_previousContent, currentText);
    _previousContent = currentText;
    _onEditorChanged();
  }

  void _applySelectedTextStyle() {
    final selection = _content.selection;
    if (!selection.isValid || selection.isCollapsed) return;
    final size = double.tryParse(_styleSizeController.text.trim());
    if (size == null || size <= 0) {
      _showFormattingError('Masukkan ukuran font yang valid.');
      return;
    }
    final start = selection.start;
    final end = selection.end;
    _content.applyStyle(
      start: start,
      end: end,
      fontFamily: _selectedFontFamily,
      fontColor: _selectedFontColor,
      fontSize: size.clamp(8, 200).toDouble(),
    );
    _onEditorChanged();
  }

  void _showFormattingError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final title = _title.text.trim();
    final content = _content.text.trim();
    final slides = content.isEmpty
        ? [title]
        : content
            .split(RegExp(r'\n\s*\n'))
            .map((slide) => slide.trim())
            .where((slide) => slide.isNotEmpty)
            .toList();
    final lineStyles = _fitLineStyles(slides);
    Navigator.pop(
      context,
      _ScheduleItemDraft(
        type: _type,
        title: title,
        slides: slides,
        lineStyles: lineStyles,
        fontSize: _useCustomFontSize ? _fontSize : null,
      ),
    );
  }

  List<String> _currentSlides() {
    final content = _content.text.trim();
    if (content.isEmpty)
      return [_title.text.trim().isEmpty ? ' ' : _title.text.trim()];
    return content
        .split(RegExp(r'\n\s*\n'))
        .map((slide) => slide.trim())
        .where((slide) => slide.isNotEmpty)
        .toList();
  }

  List<List<Map<String, dynamic>>> _fitLineStyles(List<String> slides) {
    final slideOffsets = <int>[];
    final source = _content.text;
    var searchFrom = 0;
    for (final slide in slides) {
      var offset = source.indexOf(slide, searchFrom);
      if (offset < 0) offset = searchFrom;
      slideOffsets.add(offset);
      searchFrom = offset + slide.length;
    }

    final result = <List<Map<String, dynamic>>>[];
    for (var slideIndex = 0; slideIndex < slides.length; slideIndex++) {
      final slide = slides[slideIndex];
      final lines = slide.split('\n');
      final slideResult = <Map<String, dynamic>>[];
      var lineStart = 0;
      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        final style = slideIndex < _lineStyles.length &&
                lineIndex < _lineStyles[slideIndex].length
            ? Map<String, dynamic>.from(_lineStyles[slideIndex][lineIndex])
            : <String, dynamic>{};
        style.remove('textRanges');
        final absoluteStart = slideOffsets[slideIndex] + lineStart;
        final absoluteEnd = absoluteStart + lines[lineIndex].length;
        final ranges = <Map<String, dynamic>>[];
        for (final range in _content.ranges) {
          final overlapStart =
              range.start > absoluteStart ? range.start : absoluteStart;
          final overlapEnd = range.end < absoluteEnd ? range.end : absoluteEnd;
          if (overlapEnd <= overlapStart) continue;
          ranges.add(range.toMap(
            start: overlapStart - absoluteStart,
            end: overlapEnd - absoluteStart,
          ));
        }
        if (ranges.isNotEmpty) style['textRanges'] = ranges;
        slideResult.add(style);
        lineStart += lines[lineIndex].length + 1;
      }
      result.add(slideResult);
    }
    return result;
  }

  Future<void> _editLineStyles() async {
    final slides = _currentSlides();
    final styles = await showDialog<List<List<Map<String, dynamic>>>>(
      context: context,
      builder: (context) => _LineStylesDialog(
        slides: slides,
        lineStyles: _fitLineStyles(slides),
      ),
    );
    if (styles != null && mounted) setState(() => _lineStyles = styles);
  }
}

class _LineStylesDialog extends StatefulWidget {
  const _LineStylesDialog({required this.slides, required this.lineStyles});

  final List<String> slides;
  final List<List<Map<String, dynamic>>> lineStyles;

  @override
  State<_LineStylesDialog> createState() => _LineStylesDialogState();
}

class _LineStylesDialogState extends State<_LineStylesDialog> {
  static const _fonts = <(String, String)>[
    ('', 'Ikuti tema'),
    ('Arial', 'Sans serif · Arial'),
    ('Georgia', 'Serif · Georgia'),
    ('Consolas', 'Monospace · Consolas'),
  ];
  static const _colors = [
    ('', 'Ikuti tema'),
    ('Putih', 'Putih'),
    ('Kuning', 'Kuning'),
    ('Biru muda', 'Biru muda'),
    ('Hijau muda', 'Hijau muda'),
    ('Merah muda', 'Merah muda'),
    ('Ungu muda', 'Ungu muda'),
  ];

  late final List<List<Map<String, dynamic>>> _styles = [
    for (final slide in widget.lineStyles)
      [for (final style in slide) Map<String, dynamic>.from(style)],
  ];

  @override
  Widget build(BuildContext context) {
    final rows = <(int, int, String)>[];
    for (var slideIndex = 0; slideIndex < widget.slides.length; slideIndex++) {
      final lines = widget.slides[slideIndex].split('\n');
      for (var lineIndex = 0; lineIndex < lines.length; lineIndex++) {
        if (lines[lineIndex].trim().isNotEmpty) {
          rows.add((slideIndex, lineIndex, lines[lineIndex].trim()));
        }
      }
    }
    return AlertDialog(
      title: const Text('Gaya teks per baris'),
      content: SizedBox(
        width: 680,
        height: 520,
        child: rows.isEmpty
            ? const Center(child: Text('Belum ada baris teks untuk diatur.'))
            : ListView.separated(
                itemCount: rows.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final (slideIndex, lineIndex, text) = rows[index];
                  final style = _styles[slideIndex][lineIndex];
                  final fontFamily = style['fontFamily'] as String? ?? '';
                  final fontColor = style['fontColor'] as String? ?? '';
                  return Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Theme.of(context).dividerColor),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Slide ${slideIndex + 1} · Baris ${lineIndex + 1}',
                          style: Theme.of(context).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(text,
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: fontFamily,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Jenis font',
                                isDense: true,
                              ),
                              items: [
                                for (final (value, label) in _fonts)
                                  DropdownMenuItem(
                                    value: value,
                                    child: Text(label,
                                        overflow: TextOverflow.ellipsis),
                                  ),
                              ],
                              onChanged: (value) => setState(
                                  () => style['fontFamily'] = value ?? ''),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: fontColor,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Warna teks',
                                isDense: true,
                              ),
                              items: [
                                for (final (value, label) in _colors)
                                  DropdownMenuItem(
                                    value: value,
                                    child: Row(children: [
                                      if (value.isNotEmpty) ...[
                                        Icon(Icons.circle,
                                            size: 12, color: themeColor(value)),
                                        const SizedBox(width: 7),
                                      ],
                                      Flexible(
                                        child: Text(label,
                                            overflow: TextOverflow.ellipsis),
                                      ),
                                    ]),
                                  ),
                              ],
                              onChanged: (value) => setState(
                                  () => style['fontColor'] = value ?? ''),
                            ),
                          ),
                        ]),
                      ],
                    ),
                  );
                },
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _styles),
          child: const Text('Simpan gaya'),
        ),
      ],
    );
  }
}

class _SchedulePickerDialog extends StatefulWidget {
  const _SchedulePickerDialog({
    required this.schedules,
    required this.onDelete,
  });

  final List<Schedule> schedules;
  final Future<int> Function(int id) onDelete;

  @override
  State<_SchedulePickerDialog> createState() => _SchedulePickerDialogState();
}

class _SchedulePickerDialogState extends State<_SchedulePickerDialog> {
  late final List<Schedule> _schedules = [...widget.schedules];

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Buka jadwal tersimpan'),
        content: SizedBox(
          width: 560,
          height: 420,
          child: _schedules.isEmpty
              ? const Center(child: Text('Belum ada jadwal tersimpan.'))
              : ListView.separated(
                  itemCount: _schedules.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final schedule = _schedules[index];
                    return ListTile(
                      leading: const Icon(Icons.event_note),
                      title: Text(schedule.title),
                      subtitle:
                          Text('Diperbarui ${schedule.updatedAt.toLocal()}'),
                      onTap: () => Navigator.pop(context, schedule),
                      trailing: IconButton(
                        tooltip: 'Hapus jadwal',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _delete(schedule),
                      ),
                    );
                  },
                ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Tutup')),
        ],
      );

  Future<void> _delete(Schedule schedule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus jadwal?'),
        content: Text('Jadwal “${schedule.title}” akan dihapus.'),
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
    if (confirmed != true) return;
    await widget.onDelete(schedule.id);
    if (mounted)
      setState(() => _schedules.removeWhere((item) => item.id == schedule.id));
  }
}
