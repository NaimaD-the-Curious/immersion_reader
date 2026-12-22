import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum ReadingRule { automatic, known, learning }

class WordRules {
  static const _key = 'furigana.words.v1';
  static final changes = ValueNotifier<Map<String, ReadingRule>>(const {});

  static Future<Map<String, ReadingRule>> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    final values = raw == null
        ? <String, dynamic>{}
        : jsonDecode(raw) as Map<String, dynamic>;
    return changes.value = {
      for (final entry in values.entries)
        if (entry.value == 'known' || entry.value == 'learning')
          entry.key: ReadingRule.values.byName(entry.value as String),
    };
  }

  static Future<void> set(String expression, ReadingRule rule) async {
    final word = expression.trim();
    if (word.isEmpty) return;
    final next = {...changes.value};
    if (rule == ReadingRule.automatic) {
      next.remove(word);
    } else {
      next[word] = rule;
    }
    await _save(next);
  }

  static Future<void> reset() => _save({});

  static Future<void> _save(Map<String, ReadingRule> rules) async {
    final prefs = await SharedPreferences.getInstance();
    final saved = await prefs.setString(
      _key,
      jsonEncode(rules.map((word, rule) => MapEntry(word, rule.name))),
    );
    if (!saved) throw StateError('Could not save furigana preferences');
    changes.value = rules;
  }
}
