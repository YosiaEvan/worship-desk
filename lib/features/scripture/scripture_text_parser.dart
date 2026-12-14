class ParsedScriptureVerse {
  const ParsedScriptureVerse({
    required this.chapter,
    required this.verse,
    required this.text,
  });

  final int chapter;
  final int verse;
  final String text;
}

class ScriptureParseException implements Exception {
  const ScriptureParseException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Splits text containing inline verse numbers, for example `1 Pada... 2 Bumi...`.
class ScriptureTextParser {
  static List<ParsedScriptureVerse> parse({
    required String reference,
    required String content,
  }) {
    final range = _parseRange(reference);
    final source = content.replaceAll('\\', '\n').trim();
    final candidates = <RegExpMatch>[];
    final markerPattern = RegExp(r'\d{1,3}(?=\s*[A-Za-zÀ-ÿ“”"‘’])');
    for (final match in markerPattern.allMatches(source)) {
      final start = match.start;
      if (start > 0 && RegExp(r'[A-Za-z0-9]').hasMatch(source[start - 1])) {
        continue;
      }
      candidates.add(match);
    }
    if (candidates.isEmpty ||
        int.parse(candidates.first.group(0)!) != range.startVerse) {
      throw ScriptureParseException(
        'Nomor ayat pertama tidak cocok dengan rentang $reference.',
      );
    }

    final verses = <ParsedScriptureVerse>[];
    var chapter = range.startChapter;
    var verse = range.startVerse;
    var segmentStart = _afterMarker(source, candidates.first.end);

    void saveSegment(int end) {
      final text = source.substring(segmentStart, end).trim();
      if (text.isEmpty) {
        throw ScriptureParseException('Teks ayat $chapter:$verse kosong.');
      }
      verses.add(ParsedScriptureVerse(
        chapter: chapter,
        verse: verse,
        text: text,
      ));
    }

    for (final marker in candidates.skip(1)) {
      final number = int.parse(marker.group(0)!);
      if (number == verse + 1) {
        saveSegment(marker.start);
        verse = number;
        segmentStart = _afterMarker(source, marker.end);
      } else if (number == 1 && chapter < range.endChapter) {
        saveSegment(marker.start);
        chapter++;
        verse = 1;
        segmentStart = _afterMarker(source, marker.end);
      }
    }
    saveSegment(source.length);

    if (chapter != range.endChapter || verse != range.endVerse) {
      throw ScriptureParseException(
        'Teks terbaca sampai $chapter:$verse, tetapi rentangnya berakhir di ${range.endChapter}:${range.endVerse}. Periksa rentang atau nomor ayat pada teks.',
      );
    }
    return verses;
  }

  static int _afterMarker(String text, int offset) {
    var next = offset;
    while (next < text.length && RegExp(r'\s').hasMatch(text[next])) {
      next++;
    }
    return next;
  }

  static _ScriptureRange _parseRange(String input) {
    final value = input.trim().replaceAll('–', '-').replaceAll('—', '-');
    final match = RegExp(r'^(\d+):(\d+)\s*-\s*(?:(\d+):)?(\d+)$')
        .firstMatch(value);
    if (match == null) {
      throw const ScriptureParseException(
        'Gunakan format rentang seperti 1:1-31 atau 1:1-2:7.',
      );
    }
    final startChapter = int.parse(match.group(1)!);
    final startVerse = int.parse(match.group(2)!);
    final endChapter = int.parse(match.group(3) ?? match.group(1)!);
    final endVerse = int.parse(match.group(4)!);
    if (startChapter < 1 || startVerse < 1 || endChapter < startChapter || endVerse < 1) {
      throw const ScriptureParseException('Rentang ayat tidak valid.');
    }
    return _ScriptureRange(
      startChapter: startChapter,
      startVerse: startVerse,
      endChapter: endChapter,
      endVerse: endVerse,
    );
  }
}

class _ScriptureRange {
  const _ScriptureRange({
    required this.startChapter,
    required this.startVerse,
    required this.endChapter,
    required this.endVerse,
  });

  final int startChapter;
  final int startVerse;
  final int endChapter;
  final int endVerse;
}
