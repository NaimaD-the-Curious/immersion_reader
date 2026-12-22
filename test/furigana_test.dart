import 'package:immersion_reader/furigana/word_rules.dart';
import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/furigana/analysis.dart';
import 'package:immersion_reader/furigana/dictionary_pack.dart';
import 'package:immersion_reader/furigana/reader_furigana.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:shared_preferences/shared_preferences.dart';
// Use the same platform interface as the installed path_provider plugin.
// ignore: depend_on_referenced_packages
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.root);
  final Directory root;

  @override
  Future<String> getApplicationSupportPath() async => root.path;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'without Android support the bridge leaves the book unchanged',
    () async {
      expect(await ReaderFurigana.handle([]), -1);
      expect(
        await ReaderFurigana.handle([
          ['日本語'],
        ]),
        isNull,
      );
    },
    skip: Platform.isAndroid,
  );
  test('unfiltered picker rejects unrelated files before extraction', () async {
    final root = Directory.systemTemp.createTempSync();
    addTearDown(() => root.deleteSync(recursive: true));
    final file = File('${root.path}/file.zip')..writeAsStringSync('plain text');
    final destination = '${root.path}/pack';
    await expectLater(
      installPack(file.path, destination),
      throwsA(isA<Exception>()),
    );
    final archive = Archive()..addFile(ArchiveFile.string('other.txt', 'test'));
    file.writeAsBytesSync(ZipEncoder().encode(archive));
    await expectLater(
      installPack(file.path, destination),
      throwsFormatException,
    );
    expect(Directory(destination).existsSync(), false);
  });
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
      final zip = File('${root.path}/no-extension')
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
      final original = PathProviderPlatform.instance;
      addTearDown(() => PathProviderPlatform.instance = original);
      PathProviderPlatform.instance = _TestPaths(root);
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final dir = Directory(await ReaderFurigana.path());
      expect(await ReaderFurigana.installed(), false);
      expect(await ReaderFurigana.install(pack!), true);
      expect(await ReaderFurigana.installed(), true);
      expect(prefs.getInt(knownLevelKey), 3);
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
      final words = [
        '私',
        '私は学生です。',
        '私たち',
        '私立',
        '私物',
        '食べました',
        '高かった',
        '経済政策',
      ];
      final base = analyze(dir, words, levels, 3);
      expect(base.first.first[2], 'わたくし');
      final hidden = analyze(
        dir,
        words,
        levels,
        3,
        rules: {
          '私': ReadingRule.known,
          '経済政策': ReadingRule.known,
          '食べる': ReadingRule.learning,
          '高い': ReadingRule.learning,
        },
      );
      for (final row in hidden.take(3)) {
        expect(row.first, [0, 1, null]);
      }
      expect(hidden[3], base[3]);
      expect(hidden[4], base[4]);
      expect(hidden[5].first, [0, 1, 'た']);
      expect(hidden[6].first, [0, 1, 'たか']);
      expect(hidden[7], [
        [0, 4, null],
      ]);
      final showAll = analyze(
        dir,
        words,
        levels,
        0,
        rules: {'食べる': ReadingRule.known, '高い': ReadingRule.known},
      );
      expect(showAll[5].first[2], isNull);
      expect(showAll[6].first[2], isNull);
      final batch = analyze(dir, List.filled(512, texts.first), levels, 3);
      expect(batch, everyElement(equals(n3.first)));
      await prefs.setInt(knownLevelKey, 2);
      expect(await ReaderFurigana.install(pack), true);
      expect(prefs.getInt(knownLevelKey), 2);
      await ReaderFurigana.remove();
      expect(await ReaderFurigana.installed(), false);
      expect(prefs.containsKey(knownLevelKey), false);
      expect(File(dbFile).existsSync(), true);
    },
    skip: pack == null
        ? 'Set UNIDIC_ZIP and build reader_mecab for integration testing'
        : false,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
