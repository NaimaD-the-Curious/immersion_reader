import 'dart:convert';

import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:kana_kit/kana_kit.dart';

String _html(String text) => const HtmlEscape()
    .convert(text.replaceAll('\u001f', ' '))
    .replaceAll('\n', '<br>');

String _sentence(Vocabulary word, String term) {
  final text = word.sentence;
  final start = word.sentenceOffset ?? text.indexOf(term);
  final length = word.getLongestPreDeinflectedLength();
  if (start < 0 || length <= 0 || start + length > text.length) {
    return _html(text);
  }
  final end = start + length;
  return '${_html(text.substring(0, start))}'
      '<mark>${_html(text.substring(start, end))}</mark>'
      '${_html(text.substring(end))}';
}

String _hiragana(String pronunciation) {
  const kana = KanaKit();
  if (!kana.isKana(pronunciation)) return '';
  return kana
      .toHiragana(pronunciation)
      .replaceAll('ヵ', 'ゕ')
      .replaceAll('ヶ', 'ゖ')
      .replaceAll(RegExp(r'[^ぁ-ゖゝゞ]'), '');
}

// Field order matches the two-template model registered in MainActivity.
List<String> ankiFields(Vocabulary word) {
  final term = word.expression!.trim();
  final reading = word.reading?.trim() ?? '';
  // Only saved glossaries lack structured entry boundaries.
  final entries = word.entries.isEmpty
      ? const LineSplitter().convert(word.glossary)
      : word.glossaryEntries;
  final senses = entries
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty);
  return [
    _html(term),
    _hiragana(reading.isEmpty ? term : reading),
    _html(senses.take(2).join('\n')),
    _sentence(word, term),
    '', // SentenceMeaning
    _html(senses.skip(2).join('\n')), // Note
    '', // Link (no Takoboto entry ID)
  ];
}
