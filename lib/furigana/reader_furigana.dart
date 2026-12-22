import 'dart:io';
import 'dart:isolate';
import 'package:immersion_reader/dictionary/dictionary_options.dart';
import 'package:immersion_reader/managers/settings/settings_manager.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'analysis.dart';
import 'word_rules.dart';
import 'dictionary_pack.dart';

const knownLevelKey = 'furigana.knownLevel';
const levelLabels = {
  -1: 'Original EPUB',
  0: 'Show all',
  1: 'N1',
  2: 'N2',
  3: 'N3',
  4: 'N4',
  5: 'N5',
};

Future<Map<String, int>> loadLevels(Database db) async => vocabularyLevels(
  await db.rawQuery(
    """SELECT expression, frequency FROM VocabFreq
    JOIN Dictionary ON dictionaryId = Dictionary.id WHERE Dictionary.title = 'JLPT'""",
  ),
);

class ReaderFurigana {
  static Future<String> path() async =>
      '${(await getApplicationSupportDirectory()).path}/unidic-lite';
  static Future<bool> installed() async =>
      File('${await path()}/reader.rc').exists();

  static Future<bool> install(String zip) async {
    final dir = await path();
    final ok = await Isolate.run(() => installPack(zip, dir));
    if (ok) {
      final prefs = await SharedPreferences.getInstance();
      if (!prefs.containsKey(knownLevelKey)) {
        await prefs.setInt(knownLevelKey, 3);
      }
    }
    return ok;
  }

  static Future<void> remove() async {
    final dir = Directory(await path());
    if (await dir.exists()) await dir.delete(recursive: true);
    await (await SharedPreferences.getInstance()).remove(knownLevelKey);
  }

  static Future<int> level() async {
    if (!Platform.isAndroid) return -1;
    final n =
        (await SharedPreferences.getInstance()).getInt(knownLevelKey) ?? -1;
    if (n < 0 ||
        !levelLabels.containsKey(n) ||
        !await installed() ||
        await SettingsManager().getLookupLanguage() != LookupLanguage.ja) {
      return -1;
    }
    return n;
  }

  static Future<Object?> handle(List<dynamic> args) async {
    try {
      final known = await level();
      if (args.isEmpty) return known;
      if (known < 0) return null;
      final rows = List<String>.from(args.first as List);
      if (rows.length > 1024 ||
          rows.fold<int>(0, (n, s) => n + s.length) > 64000) {
        return null;
      }
      final dir = await path();
      final levels = await loadLevels(
        SettingsManager().settingsStorage!.database!,
      );
      final rules = await WordRules.load();
      return await Isolate.run(
        () => analyze(Directory(dir), rows, levels, known, rules: rules),
      );
    } catch (_) {
      // Reading the original book must still work if the pack is unavailable.
      return null;
    }
  }
}
