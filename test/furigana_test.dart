import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/furigana/analysis.dart';
import 'package:immersion_reader/furigana/dictionary_pack.dart';
import 'package:immersion_reader/furigana/reader_furigana.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  test('conflicting JLPT badges choose the harder vocabulary level', () {
    expect(
      vocabularyLevels([
        {'expression': '上手', 'frequency': '5'},
        {'expression': '上手', 'frequency': '1'},
        {'expression': '上手', 'frequency': '5'},
        {'expression': 'invalid', 'frequency': '0'},
      ]),
      {'上手': 1},
    );
  });
  test(
    'lookup ZIP passes through and incomplete analyzer cannot replace a working pack',
    () async {
      final root = Directory.systemTemp.createTempSync();
      addTearDown(() => root.deleteSync(recursive: true));
      final target = root.createTempSync();
      final existing = File('${target.path}/reader.rc')
        ..writeAsStringSync('old');
      final archive = Archive()
        ..addFile(ArchiveFile.string('index.json', '{"title":"Sample"}'));
      final zip = File('${root.path}/test.zip')
        ..writeAsBytesSync(ZipEncoder().encode(archive));
      expect(await installPack(zip.path, target.path), false);
      archive.addFile(ArchiveFile.string('../sys.dic', 'bad'));
      zip.writeAsBytesSync(ZipEncoder().encode(archive));
      await expectLater(
        installPack(zip.path, target.path),
        throwsFormatException,
      );
      expect(existing.readAsStringSync(), 'old');
      expect(File('${root.path}/sys.dic').existsSync(), false);
    },
  );
  final pack = Platform.environment['UNIDIC_ZIP'];
  test(
    'real MeCab, UniDic and shipped JLPT database',
    () async {
      final root = Directory.systemTemp.createTempSync();
      addTearDown(() => root.deleteSync(recursive: true));
      final dir = Directory('${root.path}/pack');
      expect(await installPack(pack!, dir.path), true);
      final dbFile = '${root.path}/data.db';
      final input = InputFileStream('assets/settings/data.db.zip');
      final output = OutputFileStream(dbFile);
      ZipDecoder()
          .decodeStream(input)
          .findFile('data.db')!
          .writeContent(output);
      await output.close();
      await input.close();
      sqfliteFfiInit();
      final db = await databaseFactoryFfi.openDatabase(
        dbFile,
        options: OpenDatabaseOptions(readOnly: true),
      );
      final levels = await loadLevels(db);
      await db.close();
      expect(levels.length, greaterThan(8000));
      expect(levels['経済'], 4);
      expect(levels['政策'], 1);
      final texts = ['🍎 経済政策を検討した。', '食べました。', 'かなだけ', '上手', '改革', '政府', '東京'];
      final n3 = analyze(dir, texts, levels, 3);
      final all = analyze(dir, texts, levels, 0);
      expect(n3[0].last, [8, 10, null]);
      expect(n3[0], contains(equals([3, 5, null])));
      expect(n3[0], contains(equals([5, 7, 'せいさく'])));
      expect(n3[1], contains(equals([0, 2, null])));
      expect(all[1], [
        [0, 1, 'た'],
      ]);
      expect(all[2], isEmpty);
      expect(n3[3].first[2], isNotNull);
      expect(n3[4], [
        [0, 2, 'かいかく'],
      ]);
      expect(n3[5], [
        [0, 2, null],
      ]);
      expect(n3[6].first[2], isNotNull);
      for (final known in [1, 2, 3, 4, 5]) {
        final row = analyze(dir, ['経済政策'], levels, known).single;
        expect(row, [
          [0, 2, known <= 4 ? null : 'けいざい'],
          [2, 4, known == 1 ? null : 'せいさく'],
        ]);
      }
      // A known compound wins even if a component has a harder badge.
      expect(analyze(dir, ['経済政策'], {...levels, '経済政策': 4}, 3).single, [
        [0, 4, null],
      ]);
      expect(analyze(dir, ['経済  政策'], {}, 3).single, [
        [0, 2, 'けいざい'],
        [4, 6, 'せいさく'],
      ]);
      expect(analyze(dir, ['東京'], {'東京': 5}, 3).single.first[2], 'とうきょう');
      final batch = analyze(dir, List.filled(512, texts.first), levels, 3);
      expect(batch, everyElement(equals(n3.first)));
    },
    skip: pack == null
        ? 'Set UNIDIC_ZIP and build reader_mecab for integration testing'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
