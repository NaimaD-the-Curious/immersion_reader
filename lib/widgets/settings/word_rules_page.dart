import 'package:flutter/cupertino.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:immersion_reader/furigana/word_rules.dart';
import 'package:immersion_reader/managers/reader/reader_js_manager.dart';
import 'package:immersion_reader/utils/system_dialog.dart';

const _labels = {
  ReadingRule.automatic: 'Automatic',
  ReadingRule.known: 'Known',
  ReadingRule.learning: 'Learning',
};

Future<void> _change(Future<void> Function() save) async {
  try {
    await save();
  } catch (_) {
    SmartDialog.showToast('Could not save furigana preferences.');
    return;
  }
  try {
    await ReaderJsManager().evaluateJavascript(
      source: """
      document.dispatchEvent(new CustomEvent('ttu-action', {detail: {type: 'refreshFurigana'}}));
    """,
    );
  } catch (_) {
    SmartDialog.showToast('Saved. Reopen the book to refresh furigana.');
  }
}

Future<void> _choose(String word) async {
  const tag = 'furigana.word';
  final current = WordRules.changes.value[word] ?? ReadingRule.automatic;
  final choice = await SmartDialog.show<ReadingRule>(
    tag: tag,
    useAnimation: false,
    debounce: false,
    builder: (context) => CupertinoAlertDialog(
      title: Text('Furigana for $word'),
      content: const Text('Applies to this word in all books.'),
      actions: [
        for (final item in _labels.entries)
          CupertinoDialogAction(
            isDefaultAction: current == item.key,
            onPressed: () => SmartDialog.dismiss(tag: tag, result: item.key),
            child: Text(
              switch (item.key) {
                ReadingRule.automatic => 'Automatic · Follow JLPT',
                ReadingRule.known => 'Known · Hide reading',
                ReadingRule.learning => 'Learning · Show reading',
              },
              style: TextStyle(
                color: CupertinoColors.label.resolveFrom(context),
              ),
            ),
          ),
        CupertinoDialogAction(
          onPressed: () => SmartDialog.dismiss(tag: tag),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
  if (choice != null && current != choice) {
    await _change(() => WordRules.set(word, choice));
  }
}

class WordRuleButton extends StatelessWidget {
  const WordRuleButton(this.word, this.color, {super.key});
  final String word;
  final Color color;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: WordRules.changes,
    builder: (context, rules, _) {
      final rule = rules[word] ?? ReadingRule.automatic;
      final next = rule == ReadingRule.automatic
          ? ReadingRule.known
          : ReadingRule.automatic;
      return Semantics(
        label: 'Furigana for $word, ${_labels[rule]}',
        hint: 'Tap for ${_labels[next]}. Hold for all choices.',
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPress: () => _choose(word),
          onTap: () => _change(() => WordRules.set(word, next)),
          child: SizedBox.square(
            dimension: 56,
            child: Icon(
              switch (rule) {
                ReadingRule.automatic => CupertinoIcons.eye,
                ReadingRule.known => CupertinoIcons.eye_slash,
                ReadingRule.learning => CupertinoIcons.eye_fill,
              },
              size: 24,
              color: color,
            ),
          ),
        ),
      );
    },
  );
}

class WordRulesPage extends StatefulWidget {
  const WordRulesPage({super.key});
  @override
  State<WordRulesPage> createState() => _WordRulesPageState();
}

class _WordRulesPageState extends State<WordRulesPage> {
  String query = '';

  @override
  void initState() {
    super.initState();
    WordRules.load();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: WordRules.changes,
    builder: (context, rules, _) {
      final words = rules.keys.where((word) => word.contains(query)).toList()
        ..sort();
      return CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: const Text('Word overrides'),
          trailing: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: rules.isEmpty
                ? null
                : () => showAlertDialog(
                    context,
                    'Restore automatic furigana for all ${rules.length} words?',
                    onConfirmCallback: () => _change(WordRules.reset),
                  ),
            child: const Text('Reset all'),
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: CupertinoSearchTextField(
                  placeholder: 'Search words',
                  onChanged: (value) => setState(() => query = value.trim()),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Tap the eye in the dictionary to hide a reading. Hold it to choose Learning. Choose Automatic to remove an override.',
                  style: TextStyle(
                    fontSize: 14,
                    color: CupertinoColors.secondaryLabel.resolveFrom(context),
                  ),
                ),
              ),
              Expanded(
                child: words.isEmpty
                    ? Center(
                        child: Text(
                          rules.isEmpty
                              ? 'No word overrides yet'
                              : 'No matches',
                        ),
                      )
                    : ListView.builder(
                        itemCount: words.length,
                        itemBuilder: (context, index) {
                          final word = words[index];
                          return CupertinoListTile(
                            title: Text(word),
                            additionalInfo: Text(_labels[rules[word]]!),
                            trailing: const CupertinoListTileChevron(),
                            onTap: () => _choose(word),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
