import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

const _themeColors = <String, Color>{
  'Putih': Colors.white,
  'Kuning': Color(0xFFFFD54F),
  'Biru muda': Color(0xFF80D8FF),
  'Hijau muda': Color(0xFFA5D6A7),
  'Merah muda': Color(0xFFFF8A80),
  'Ungu muda': Color(0xFFCE93D8),
};

const _backgroundColors = <String, Color>{
  'Gelap': Color(0xFF101820),
  'Hitam': Colors.black,
  'Biru gelap': Color(0xFF102A43),
  'Hijau gelap': Color(0xFF12352A),
};

const backgroundImageOptions = <String, String>{
  'image:dawn_mountains': 'Gunung senja',
  'image:ocean_waves': 'Laut tenang',
  'image:forest_hills': 'Perbukitan hijau',
  'image:abstract_navy': 'Abstrak biru',
};

String? backgroundImageAsset(Object? value) => switch (value) {
      'image:dawn_mountains' => 'assets/backgrounds/dawn_mountains.png',
      'image:ocean_waves' => 'assets/backgrounds/ocean_waves.png',
      'image:forest_hills' => 'assets/backgrounds/forest_hills.png',
      'image:abstract_navy' => 'assets/backgrounds/abstract_navy.png',
      _ => null,
    };

String? backgroundImageFile(Object? value, String mediaRoot) {
  if (value is! String || !value.startsWith('media:')) return null;
  final relative = value.substring('media:'.length).replaceAll('\\', '/');
  if (relative.isEmpty ||
      p.isAbsolute(relative) ||
      p.split(relative).contains('..')) {
    return null;
  }
  return p.join(mediaRoot, relative);
}

class ThemeManagerDialog extends StatefulWidget {
  const ThemeManagerDialog({
    super.key,
    required this.themes,
    required this.activeName,
    required this.mediaRoot,
    required this.onUploadBackground,
  });

  final Map<String, Map<String, dynamic>> themes;
  final String activeName;
  final String mediaRoot;
  final Future<String?> Function() onUploadBackground;

  @override
  State<ThemeManagerDialog> createState() => _ThemeManagerDialogState();
}

class _ThemeManagerDialogState extends State<ThemeManagerDialog> {
  late final Map<String, Map<String, dynamic>> _themes = {
    for (final entry in widget.themes.entries)
      entry.key: Map<String, dynamic>.from(entry.value),
  };
  late final TextEditingController _name = TextEditingController(
    text: _themes.containsKey(widget.activeName)
        ? widget.activeName
        : _themes.keys.firstOrNull ?? 'Tema ibadah',
  );
  late final TextEditingController _font = TextEditingController(
    text: _active['fontFamily'] as String? ?? '',
  );
  late final TextEditingController _fontSizeController;
  late Map<String, dynamic> _active =
      Map<String, dynamic>.from(_themes[_name.text] ?? _defaults);

  @override
  void initState() {
    super.initState();
    _fontSizeController = TextEditingController(
      text: presentationReferenceSizeToPercent(
        (_active['fontSize'] as num).toDouble(),
      ).toStringAsFixed(1),
    );
  }

  Map<String, dynamic> get _defaults => {
        'fontFamily': '',
        'fontSize': 48.0,
        'fontColor': 'Putih',
        'background': 'Gelap',
        'alignment': 'center',
        'position': 'center',
        'shadow': true,
        'outline': false,
      };

  @override
  void dispose() {
    _name.dispose();
    _font.dispose();
    _fontSizeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Kelola tema presentasi'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (_themes.isNotEmpty)
                DropdownButtonFormField<String>(
                  value: _themes.containsKey(_name.text) ? _name.text : null,
                  decoration:
                      const InputDecoration(labelText: 'Tema tersimpan'),
                  items: [
                    for (final name in _themes.keys)
                      DropdownMenuItem(value: name, child: Text(name)),
                  ],
                  onChanged: (name) {
                    if (name == null) return;
                    setState(() {
                      _name.text = name;
                      _active = Map<String, dynamic>.from(_themes[name]!);
                      _font.text = _active['fontFamily'] as String? ?? '';
                      _fontSizeController.text =
                          presentationReferenceSizeToPercent(
                        (_active['fontSize'] as num).toDouble(),
                      ).toStringAsFixed(1);
                    });
                  },
                ),
              TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nama tema'),
              ),
              TextField(
                controller: _font,
                decoration: const InputDecoration(
                  labelText: 'Nama font (kosongkan untuk font bawaan)',
                ),
                onChanged: (value) => _set('fontFamily', value.trim()),
              ),
              const SizedBox(height: 12),
              Row(children: [
                const Expanded(child: Text('Ukuran font di kanvas')),
                SizedBox(
                  width: 112,
                  child: TextField(
                    controller: _fontSizeController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      suffixText: '%',
                      isDense: true,
                      border: OutlineInputBorder(),
                    ),
                    onChanged: _changeFontSize,
                    onSubmitted: _commitFontSize,
                  ),
                ),
              ]),
              Slider(
                min: 1,
                max: 15,
                divisions: 140,
                value: presentationReferenceSizeToPercent(
                  (_active['fontSize'] as num).toDouble(),
                ).clamp(1, 15),
                onChanged: (value) {
                  _fontSizeController.text = value.toStringAsFixed(1);
                  _set('fontSize', presentationPercentToReferenceSize(value));
                },
              ),
              _choice('Warna teks', 'fontColor', _themeColors.keys.toList()),
              _backgroundChoice(),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _uploadBackground,
                  icon: const Icon(Icons.upload_file_outlined),
                  label: const Text('Upload gambar sendiri'),
                ),
              ),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: PresentationBackground(
                    background: _active['background'],
                    mediaRoot: widget.mediaRoot,
                    child: Center(
                      child: StyledPresentationText(
                        text: 'Pratinjau tema',
                        theme: _active,
                        fontSize: 28,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ),
              _choice('Perataan teks', 'alignment', const [
                'left',
                'center',
                'right',
              ], labels: const {
                'left': 'Kiri',
                'center': 'Tengah',
                'right': 'Kanan'
              }),
              _choice('Posisi vertikal', 'position', const [
                'top',
                'center',
                'bottom',
              ], labels: const {
                'top': 'Atas',
                'center': 'Tengah',
                'bottom': 'Bawah'
              }),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Bayangan teks'),
                value: _active['shadow'] as bool,
                onChanged: (value) => _set('shadow', value),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Outline teks'),
                value: _active['outline'] as bool,
                onChanged: (value) => _set('outline', value),
              ),
            ]),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton.icon(
            onPressed: _save,
            icon: const Icon(Icons.save_outlined),
            label: const Text('Simpan tema'),
          ),
        ],
      );

  Widget _choice(String label, String key, List<String> values,
          {Map<String, String> labels = const {}}) =>
      DropdownButtonFormField<String>(
        value: values.contains(_active[key])
            ? _active[key] as String
            : values.first,
        decoration: InputDecoration(labelText: label),
        items: [
          for (final value in values)
            DropdownMenuItem(value: value, child: Text(labels[value] ?? value)),
        ],
        onChanged: (value) {
          if (value != null) _set(key, value);
        },
      );

  Widget _backgroundChoice() {
    final available = {
      ..._backgroundColors.keys,
      ...backgroundImageOptions.keys,
    };
    final current = _active['background'] as String?;
    final customImage = current != null && current.startsWith('media:');
    return DropdownButtonFormField<String>(
      initialValue: available.contains(current) ? current : 'Gelap',
      decoration: const InputDecoration(labelText: 'Latar belakang'),
      items: [
        for (final entry in _backgroundColors.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Row(children: [
              Icon(Icons.circle, size: 14, color: entry.value),
              const SizedBox(width: 8),
              Text(entry.key),
            ]),
          ),
        for (final entry in backgroundImageOptions.entries)
          DropdownMenuItem(
            value: entry.key,
            child: Row(children: [
              const Icon(Icons.image_outlined, size: 16),
              const SizedBox(width: 8),
              Text(entry.value),
            ]),
          ),
        if (customImage)
          DropdownMenuItem(
            value: current,
            child: Row(children: [
              const Icon(Icons.image_outlined, size: 16),
              const SizedBox(width: 8),
              Text(p.basename(current.substring('media:'.length))),
            ]),
          ),
      ],
      onChanged: (value) {
        if (value != null) _set('background', value);
      },
    );
  }

  Future<void> _uploadBackground() async {
    final background = await widget.onUploadBackground();
    if (!mounted || background == null) return;
    _set('background', background);
  }

  void _set(String key, Object value) =>
      setState(() => _active = {..._active, key: value});

  void _changeFontSize(String input) {
    final value = double.tryParse(input);
    if (value == null || value < 1 || value > 15) return;
    setState(() => _active = {
          ..._active,
          'fontSize': presentationPercentToReferenceSize(value),
        });
  }

  void _commitFontSize(String input) {
    final parsed = double.tryParse(input);
    final percent = (parsed ??
            presentationReferenceSizeToPercent(
              (_active['fontSize'] as num).toDouble(),
            ))
        .clamp(1, 15)
        .toDouble();
    setState(() => _active = {
          ..._active,
          'fontSize': presentationPercentToReferenceSize(percent),
        });
    _fontSizeController.text = percent.toStringAsFixed(1);
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    _themes.remove(name);
    _themes[name] = {..._active, 'fontFamily': _font.text.trim()};
    Navigator.pop(context, _themes);
  }
}

Color themeColor(Object? value, {Color fallback = Colors.white}) {
  final colorName = value is String ? value : '';
  return _themeColors[colorName] ?? _backgroundColors[colorName] ?? fallback;
}

Color themeBackground(Object? value) =>
    _backgroundColors[value] ?? const Color(0xFF101820);

const double presentationReferenceWidth = 1920;
const double _presentationReferenceHeight = 1080;
// Flutter's fontSize describes the em box, which looks oversized when treated
// as a literal percentage of the full slide height. Calibrate the shared
// renderer so a given percentage remains readable and consistent everywhere.
const double _presentationGlyphScale = 0.65;

double presentationReferenceSizeToPercent(double referenceSize) =>
    referenceSize / _presentationReferenceHeight * 100;

double presentationPercentToReferenceSize(double percent) =>
    percent / 100 * _presentationReferenceHeight;

double presentationFontSizeForWidth(double referenceFontSize, double width) =>
    referenceFontSize * width / presentationReferenceWidth;

double presentationInsetForWidth(double width) => width * 0.0375;

class PresentationBackground extends StatelessWidget {
  const PresentationBackground({
    super.key,
    required this.background,
    this.mediaRoot = '',
    this.child,
    this.dimImage = true,
  });

  final Object? background;
  final String mediaRoot;
  final Widget? child;
  final bool dimImage;

  @override
  Widget build(BuildContext context) {
    final asset = backgroundImageAsset(background);
    final file = backgroundImageFile(background, mediaRoot);
    final hasImage = asset != null || file != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!hasImage)
          ColoredBox(color: themeBackground(background))
        else if (asset != null)
          Image.asset(asset, fit: BoxFit.cover)
        else
          Image.file(
            File(file!),
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                ColoredBox(color: themeBackground(background)),
          ),
        if (hasImage && dimImage) const ColoredBox(color: Color(0x33000000)),
        if (child != null) child!,
      ],
    );
  }
}

Alignment themeAlignment(Object? value) => switch (value) {
      'left' => Alignment.centerLeft,
      'right' => Alignment.centerRight,
      _ => Alignment.center,
    };

Alignment themePosition(Object? value) => switch (value) {
      'top' => Alignment.topCenter,
      'bottom' => Alignment.bottomCenter,
      _ => Alignment.center,
    };

double fitPresentationFontSize({
  required String text,
  required Map<String, dynamic> theme,
  required List<Map<String, dynamic>> lineStyles,
  required TextAlign textAlign,
  required double preferredFontSize,
  required double maxWidth,
  required double maxHeight,
}) {
  if (text.isEmpty || maxWidth <= 0 || maxHeight <= 0) {
    return preferredFontSize;
  }

  final baseFamily = (theme['fontFamily'] as String?)?.trim();
  final base = TextStyle(
    fontFamily: baseFamily == null || baseFamily.isEmpty ? null : baseFamily,
    fontWeight: FontWeight.w600,
  );
  final lines = text.split('\n');
  // Keep shrinking even for unusually long lyrics or narrow displays. This is
  // only a safety floor; the preferred size remains in effect when it fits.
  double low = preferredFontSize < 8 ? preferredFontSize : 8;
  var high = preferredFontSize;

  double measuredHeight(double fontSize) {
    final scale = fontSize / (preferredFontSize / _presentationGlyphScale);
    final painter = TextPainter(
      text: TextSpan(
        style: base.copyWith(fontSize: fontSize),
        children: [
          for (var index = 0; index < lines.length; index++)
            _measurementLineSpan(
              lines[index],
              index < lineStyles.length ? lineStyles[index] : const {},
              newline: index < lines.length - 1,
              scale: scale,
            ),
        ],
      ),
      textAlign: textAlign,
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: maxWidth);
    return painter.height;
  }

  if (measuredHeight(low) > maxHeight) return low;
  for (var iteration = 0; iteration < 12; iteration++) {
    final candidate = (low + high) / 2;
    if (measuredHeight(candidate) <= maxHeight) {
      low = candidate;
    } else {
      high = candidate;
    }
  }
  return low;
}

TextSpan _measurementLineSpan(
  String line,
  Map<String, dynamic> style, {
  required bool newline,
  required double scale,
}) {
  final family = (style['fontFamily'] as String?)?.trim();
  final lineSize = (style['fontSize'] as num?)?.toDouble();
  final ranges = (style['textRanges'] as List?)
          ?.whereType<Map>()
          .map((range) => Map<String, dynamic>.from(range))
          .toList() ??
      <Map<String, dynamic>>[];
  ranges.sort((a, b) => ((a['start'] as num?)?.toInt() ?? 0)
      .compareTo((b['start'] as num?)?.toInt() ?? 0));
  final children = <TextSpan>[];
  var offset = 0;
  for (final range in ranges) {
    final start =
        ((range['start'] as num?)?.toInt() ?? 0).clamp(0, line.length);
    final end =
        ((range['end'] as num?)?.toInt() ?? 0).clamp(start, line.length);
    if (start > offset)
      children.add(TextSpan(text: line.substring(offset, start)));
    if (end > start) {
      final rangeFamily = (range['fontFamily'] as String?)?.trim();
      final rangeSize = (range['fontSize'] as num?)?.toDouble();
      children.add(TextSpan(
        text: line.substring(start, end),
        style: TextStyle(
          fontFamily:
              rangeFamily == null || rangeFamily.isEmpty ? null : rangeFamily,
          fontSize: rangeSize == null ? null : rangeSize * scale,
        ),
      ));
    }
    offset = end;
  }
  if (offset < line.length)
    children.add(TextSpan(text: line.substring(offset)));
  if (newline) children.add(const TextSpan(text: '\n'));
  return TextSpan(
    style: TextStyle(
      fontFamily: family == null || family.isEmpty ? null : family,
      fontSize: lineSize == null ? null : lineSize * scale,
    ),
    children: children,
  );
}

class StyledPresentationText extends StatelessWidget {
  const StyledPresentationText({
    super.key,
    required this.text,
    required this.theme,
    required this.fontSize,
    required this.textAlign,
    this.lineStyles = const [],
    this.fontScale = 1,
  });

  final String text;
  final Map<String, dynamic> theme;
  final double fontSize;
  final TextAlign textAlign;
  final List<Map<String, dynamic>> lineStyles;
  final double fontScale;

  @override
  Widget build(BuildContext context) {
    final fontFamily = (theme['fontFamily'] as String?)?.trim();
    final outlineStyle = TextStyle(
      fontFamily: fontFamily == null || fontFamily.isEmpty ? null : fontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.black,
    );
    final fillStyle = TextStyle(
      color: themeColor(theme['fontColor']),
      fontFamily: fontFamily == null || fontFamily.isEmpty ? null : fontFamily,
      fontSize: fontSize,
      fontWeight: FontWeight.w600,
      shadows: theme['shadow'] == true
          ? const [
              Shadow(
                color: Colors.black87,
                blurRadius: 8,
                offset: Offset(2, 2),
              ),
            ]
          : null,
    );
    final lines = text.split('\n');
    List<TextSpan> spans({required bool includeColor}) => [
          for (var index = 0; index < lines.length; index++)
            _lineSpan(
              lines[index],
              index < lineStyles.length ? lineStyles[index] : const {},
              newline: index < lines.length - 1,
              includeColor: includeColor,
              scale: fontScale,
            ),
        ];
    return Stack(
      alignment: Alignment.center,
      children: [
        if (theme['outline'] == true)
          ExcludeSemantics(
            child: Text.rich(
              TextSpan(
                  style: outlineStyle, children: spans(includeColor: false)),
              textAlign: textAlign,
            ),
          ),
        Text.rich(
          TextSpan(style: fillStyle, children: spans(includeColor: true)),
          textAlign: textAlign,
        ),
      ],
    );
  }

  TextSpan _lineSpan(
    String line,
    Map<String, dynamic> lineStyle, {
    required bool newline,
    required bool includeColor,
    required double scale,
  }) {
    final baseStyle = _lineStyle(
      lineStyle,
      includeColor: includeColor,
      scale: scale,
    );
    final ranges = (lineStyle['textRanges'] as List?)
            ?.whereType<Map>()
            .map((range) => Map<String, dynamic>.from(range))
            .toList() ??
        <Map<String, dynamic>>[];
    ranges.sort((a, b) => (a['start'] as int).compareTo(b['start'] as int));
    final children = <TextSpan>[];
    var offset = 0;
    for (final range in ranges) {
      final start = (range['start'] as int).clamp(0, line.length);
      final end = (range['end'] as int).clamp(start, line.length);
      if (start > offset) {
        children.add(TextSpan(text: line.substring(offset, start)));
      }
      if (end > start) {
        children.add(TextSpan(
          text: line.substring(start, end),
          style: _rangeStyle(range, includeColor: includeColor, scale: scale),
        ));
      }
      offset = end;
    }
    if (offset < line.length) {
      children.add(TextSpan(text: line.substring(offset)));
    }
    if (newline) children.add(const TextSpan(text: '\n'));
    return TextSpan(style: baseStyle, children: children);
  }

  TextStyle? _rangeStyle(
    Map<String, dynamic> style, {
    required bool includeColor,
    required double scale,
  }) {
    final fontFamily = style['fontFamily'] as String?;
    final colorName = style['fontColor'] as String?;
    final fontSize = style['fontSize'] as num?;
    if ((fontFamily == null || fontFamily.isEmpty) &&
        (!includeColor || colorName == null || colorName.isEmpty) &&
        fontSize == null) {
      return null;
    }
    return TextStyle(
      fontFamily: fontFamily == null || fontFamily.isEmpty ? null : fontFamily,
      fontSize: fontSize == null ? null : fontSize.toDouble() * scale,
      color: !includeColor || colorName == null || colorName.isEmpty
          ? null
          : themeColor(colorName),
    );
  }

  TextStyle? _lineStyle(
    Map<String, dynamic> style, {
    required bool includeColor,
    required double scale,
  }) {
    final fontFamily = style['fontFamily'] as String?;
    final colorName = style['fontColor'] as String?;
    final fontSize = style['fontSize'] as num?;
    if ((fontFamily == null || fontFamily.isEmpty) &&
        (!includeColor || colorName == null || colorName.isEmpty) &&
        fontSize == null) {
      return null;
    }
    return TextStyle(
      fontFamily: fontFamily == null || fontFamily.isEmpty ? null : fontFamily,
      fontSize: fontSize == null ? null : fontSize.toDouble() * scale,
      color: !includeColor || colorName == null || colorName.isEmpty
          ? null
          : themeColor(colorName),
    );
  }
}

/// Renders slide text using the same 16:9-relative sizing in editor previews
/// and the full-screen audience output.
class PresentationTextViewport extends StatelessWidget {
  const PresentationTextViewport({
    super.key,
    required this.text,
    required this.theme,
    this.lineStyles = const [],
    this.reference = '',
    this.emptyMessage = 'Materi yang diterima kosong',
  });

  final String text;
  final Map<String, dynamic> theme;
  final List<Map<String, dynamic>> lineStyles;
  final String reference;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          // Use one 16:9 presentation canvas in every context, including
          // audience displays with a different native aspect ratio.
          final canvasWidth = constraints.maxWidth
              .clamp(0.0, constraints.maxHeight * 16 / 9)
              .toDouble();
          final canvasHeight = canvasWidth * 9 / 16;
          final inset = presentationInsetForWidth(canvasWidth);
          final reservedReferenceHeight = reference.isEmpty ? 0.0 : inset;
          final textWidth =
              (canvasWidth - inset * 2).clamp(1.0, double.infinity).toDouble();
          final textHeight =
              (canvasHeight - inset * 2 - reservedReferenceHeight)
                  .clamp(1.0, double.infinity)
                  .toDouble();
          final textAlign = switch (theme['alignment']) {
            'left' => TextAlign.left,
            'right' => TextAlign.right,
            _ => TextAlign.center,
          };
          final referenceFontSize = presentationFontSizeForWidth(
            (theme['fontSize'] as num?)?.toDouble() ?? 48,
            canvasWidth,
          );
          final preferredFontSize = referenceFontSize * _presentationGlyphScale;
          final fontSize = fitPresentationFontSize(
            text: text,
            theme: theme,
            lineStyles: lineStyles,
            textAlign: textAlign,
            preferredFontSize: preferredFontSize,
            maxWidth: textWidth,
            maxHeight: textHeight,
          );
          return Center(
            child: SizedBox(
              width: canvasWidth,
              height: canvasHeight,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.noScaling),
                child: Stack(
                  children: [
                    Align(
                      alignment: themePosition(theme['position']),
                      child: Padding(
                        padding: EdgeInsets.all(inset),
                        child: SizedBox(
                          width: textWidth,
                          height: textHeight,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: textWidth,
                              child: text.trim().isEmpty
                                  ? Text(
                                      emptyMessage,
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: presentationFontSizeForWidth(
                                          28,
                                          canvasWidth,
                                        ),
                                      ),
                                    )
                                  : StyledPresentationText(
                                      text: text,
                                      theme: theme,
                                      fontSize: fontSize,
                                      fontScale: fontSize / referenceFontSize,
                                      lineStyles: lineStyles,
                                      textAlign: textAlign,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (reference.isNotEmpty)
                      Positioned.fill(
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Padding(
                            padding: EdgeInsets.only(
                              right: inset,
                              bottom: inset * 0.4,
                            ),
                            child: Text(
                              reference,
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: presentationFontSizeForWidth(
                                  24,
                                  canvasWidth,
                                ),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}
