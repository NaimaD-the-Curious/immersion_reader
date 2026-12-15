import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/dictionary/dictionary_entry.dart';
import 'package:immersion_reader/dictionary/dictionary_entry_meaning.dart';
import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:immersion_reader/utils/language_utils.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dictionary/anki_fields.dart';

void main() {
  test('marks only the tapped conjugation and escapes surrounding HTML', () {
    const text = '前。  🍎を食べた。  食べた＆<私>も食べたよ。次。';
    final sentence = LanguageUtils.sentenceAt(text, text.lastIndexOf('食べた'));
    final word = Vocabulary(
      expression: '食べる',
      reading: 'たべる',
      sentence: sentence.text,
      entries: [
        DictionaryEntry(
          term: '食べる',
          transformedText: '食べた',
          meaning: DictionaryEntryMeaning(meanings: ['eat']),
        ),
      ],
    )..sentenceOffset = sentence.offset;
    expect(ankiFields(word), [
      '食べる',
      '食[た]べる',
      'eat',
      '食べた＆&lt;私&gt;も<mark>食べた</mark>よ。',
      '',
      '',
      '',
    ]);
  });
  test('offsets follow the tapped word through trimming and non-BMP text', () {
    const text = '。  🍎を見ました！次。';
    final sentence = LanguageUtils.sentenceAt(text, text.indexOf('見'));
    final word = Vocabulary(
      expression: '見る',
      sentence: sentence.text,
      entries: [
        DictionaryEntry(
          term: '見る',
          transformedText: '見ました',
          meaning: DictionaryEntryMeaning(meanings: ['see']),
        ),
      ],
    )..sentenceOffset = sentence.offset;
    expect(ankiFields(word)[3], '🍎を<mark>見ました</mark>！');
  });
}
