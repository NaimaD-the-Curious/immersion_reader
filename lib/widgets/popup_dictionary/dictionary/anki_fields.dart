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

// Field order matches the two-template model registered in MainActivity.
List<String> ankiFields(Vocabulary word) {
  final term = word.expression!.trim();
  final reading = word.reading?.trim() ?? '';
  const kana = KanaKit();
  final pronunciation = reading.isEmpty ? term : reading;
  final senses = const LineSplitter()
      .convert(word.getCompleteGlossary())
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty);
  return [
    _html(term),
    kana.isKana(pronunciation) ? kana.toHiragana(pronunciation) : '',
    _html(senses.take(2).join('\n')),
    _sentence(word, term),
    '', // SentenceMeaning
    _html(senses.skip(2).join('\n')), // Note
    '', // Link (no Takoboto entry ID)
  ];
}
