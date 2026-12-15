import 'dart:io';
import 'package:kana_kit/kana_kit.dart';
import 'package:immersion_reader/utils/language_utils.dart';
import 'mecab.dart';

final _kanji = RegExp(r'[\u3400-\u9fff々\u{20000}-\u{2ffff}]', unicode: true);
final _kana = RegExp(r'^[ァ-ヺーぁ-ゖ]+$');
const _kit = KanaKit();

typedef _Token = ({
  int start,
  String surface,
  String lemma,
  String kana,
  bool name,
});
typedef Annotation = List<Object?>;

// Indices refer to UTF-16 in the unmodified reader text, including whitespace.
List<_Token> _tokens(String text, Mecab engine) {
  final tokens = <_Token>[];
  var cursor = 0;
  for (final line in engine.parse(text).split('\n')) {
    if (line.isEmpty || line == 'EOS') continue;
    final fields = line.split('\t');
    final surface = fields.first;
    if (surface.isEmpty) continue;
    final start = text.indexOf(surface, cursor);
    if (start < 0) break;
    cursor = start + surface.length;
    tokens.add((
      start: start,
      surface: surface,
      lemma: fields.length > 2 ? fields[2] : surface,
      kana: fields.length > 1 ? fields[1] : '',
      name: fields.length > 3 && fields[3] == '固有名詞',
    ));
  }
  return tokens;
}

// Lower numeric levels are harder. Keep the harder badge when levels conflict.
Map<String, int> vocabularyLevels(List<Map<String, Object?>> rows) {
  final levels = <String, int>{};
  for (final row in rows) {
    final level = int.tryParse(row['frequency'].toString());
    final word = row['expression'] as String;
    if (level != null &&
        level >= 1 &&
        level <= 5 &&
        level < (levels[word] ?? 6)) {
      levels[word] = level;
    }
  }
  return levels;
}

// A null reading signals an existing publisher reading to hide. Never insert
// annotations into the stored EPUB or replace an author's pronunciation.
List<List<Annotation>> analyze(
  Directory dir,
  List<String> texts,
  Map<String, int> levels,
  int known,
) => Mecab.use(
  dir,
  (engine) => [
    for (final text in texts) _annotate(text, engine, levels, known),
  ],
);

List<Annotation> _annotate(
  String text,
  Mecab engine,
  Map<String, int> levels,
  int known,
) {
  final result = <Annotation>[];
  final tokens = _tokens(text, engine);
  for (int i = 0; i < tokens.length;) {
    final first = tokens[i];
    int last = i;
    int? level;
    // UniDic can split a single JLPT compound into several short units.
    for (int j = i; j < tokens.length; j++) {
      final t = tokens[j];
      if (j > i &&
          t.start != tokens[j - 1].start + tokens[j - 1].surface.length) {
        break;
      }
      if (t.start - first.start > 32) break;
      final prefix = text.substring(first.start, t.start);
      final match = levels[prefix + t.surface] ?? levels[prefix + t.lemma];
      if (match != null) {
        level = match;
        last = j;
      }
    }
    final end = tokens[last].start + tokens[last].surface.length;
    if (known > 0 &&
        level != null &&
        level >= known &&
        !tokens.getRange(i, last + 1).any((t) => t.name)) {
      result.add([first.start, end, null]);
    } else {
      for (final t in tokens.getRange(i, last + 1)) {
        if (!_kanji.hasMatch(t.surface) || !_kana.hasMatch(t.kana)) continue;
        final reading = _kit.toHiragana(t.kana);
        var start = t.start;
        final parts = LanguageUtils.distributeFurigana(
          term: t.surface,
          reading: reading,
        );
        for (final part in parts) {
          if (part.ruby != null && _kanji.hasMatch(part.text)) {
            result.add([start, start + part.text.length, part.ruby]);
          }
          start += part.text.length;
        }
      }
    }
    i = last + 1;
  }
  return result;
}
