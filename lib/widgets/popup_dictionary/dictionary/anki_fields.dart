import 'dart:convert';

import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:immersion_reader/utils/language_utils.dart';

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
  final furigana = reading.isEmpty || reading == term
      ? ''
      : LanguageUtils.distributeFurigana(term: term, reading: reading)
            .map(
              (part) => part.ruby == null || part.ruby!.isEmpty
                  ? part.text
                  : ' ${part.text}[${part.ruby}]',
            )
            .join()
            .trim();
  return [
    _html(term),
    _html(furigana),
    _html(word.getCompleteGlossary().trim()),
    _sentence(word, term),
    '', // SentenceMeaning
    '', // Note
    '', // Link (no Takoboto entry ID)
  ];
}
