import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/dictionary/dictionary_entry.dart';
import 'package:immersion_reader/dictionary/dictionary_entry_meaning.dart';
import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:immersion_reader/utils/language_utils.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dictionary/anki_fields.dart';

void main() {
  test('keeps embedded line breaks within a single dictionary sense', () {
    final fields = ankiFields(
      Vocabulary(
        expression: '誤魔化す',
        entries: [
          for (final sense in ['deceive\n(example)', 'falsify', 'evade'])
            DictionaryEntry(
              term: '誤魔化す',
              meaning: DictionaryEntryMeaning(meanings: [sense]),
            ),
        ],
      ),
    );
    expect(fields[2], 'deceive<br>(example)<br>falsify');
    expect(fields[5], 'evade');
  });

  test('removes separators and converts small katakana in readings', () {
    String reading(String text) =>
        ankiFields(Vocabulary(expression: text, reading: text))[1];
    expect(reading('コンビニ・ストア'), 'こんびにすとあ');
    expect(reading('ヵヶ'), 'ゕゖ');
  });

  test('keeps two whole senses and moves the remaining senses to Note', () {
    final fields = ankiFields(
      Vocabulary(
        expression: '誤魔化す',
        reading: 'ごまかす',
        entries: [
          for (final sense in [
            ['deceive', 'cheat'],
            ['falsify', 'misrepresent'],
            ['evade & dodge'],
            ['pocket'],
          ])
            DictionaryEntry(
              term: '誤魔化す',
              meaning: DictionaryEntryMeaning(meanings: sense),
            ),
        ],
      ),
    );
    expect(fields[1], 'ごまかす');
    expect(fields[2], 'deceive; cheat<br>falsify; misrepresent');
    expect(fields[5], 'evade &amp; dodge<br>pocket');
  });

  test('uses kana spelling when reading is missing and skips blank lines', () {
    final fields = ankiFields(
      Vocabulary(expression: 'ネコ', glossary: 'cat\r\n\r\nfeline'),
    );
    expect(fields[1], 'ねこ');
    expect(fields[2], 'cat<br>feline');
    expect(fields[5], isEmpty);
    expect(ankiFields(Vocabulary(expression: '猫'))[1], isEmpty);
  });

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
      'たべる',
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
