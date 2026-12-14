import 'dart:convert';
import 'dart:io';

class ApiBibleVerse {
  const ApiBibleVerse({
    required this.verse,
    required this.type,
    required this.content,
  });

  final int verse;
  final String type;
  final String content;
}

class SonnyLabBibleApi {
  static const _endpoint = 'https://bible.sonnylab.com/';

  Future<List<ApiBibleVerse>> getChapter({
    required String book,
    required int chapter,
  }) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 15);
    try {
      final request = await client.postUrl(Uri.parse(_endpoint));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      request.write(jsonEncode({
        'query':
            'query { passages(version: tb, book: "${_escape(book)}", chapter: $chapter) { verses { verse type content } } }',
      }));
      final response = await request.close().timeout(const Duration(seconds: 30));
      final responseText = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 30));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
          'API Alkitab merespons HTTP ${response.statusCode}.',
          uri: Uri.parse(_endpoint),
        );
      }
      final decoded = jsonDecode(responseText) as Map<String, dynamic>;
      if (decoded['errors'] != null) {
        throw FormatException('API Alkitab: ${decoded['errors']}');
      }
      final rows = decoded['data']?['passages']?['verses'] as List<dynamic>?;
      if (rows == null || rows.isEmpty) {
        throw const FormatException('API tidak mengembalikan ayat untuk pasal ini.');
      }
      return rows.map((row) {
        final item = row as Map<String, dynamic>;
        return ApiBibleVerse(
          verse: item['verse'] as int? ?? 0,
          type: item['type'] as String? ?? 'content',
          content: item['content'] as String? ?? '',
        );
      }).where((verse) => verse.content.trim().isNotEmpty).toList();
    } finally {
      client.close();
    }
  }

  String _escape(String value) => value.replaceAll('\\', '\\\\').replaceAll('"', '\\"');
}
