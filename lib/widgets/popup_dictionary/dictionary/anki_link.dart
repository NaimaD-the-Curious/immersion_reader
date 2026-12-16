import 'anki_fields.dart';
import 'package:immersion_reader/widgets/settings/general/anki_settings.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AnkiLink extends StatefulWidget {
  const AnkiLink(this.word, this.color, {super.key});
  final Vocabulary word;
  final Color color;

  @override
  State<AnkiLink> createState() => _AnkiLinkState();
}

class _AnkiLinkState extends State<AnkiLink> {
  static const channel = MethodChannel('immersion_reader/anki');
  static const preference = 'anki.lastDeckId';
  static const tag = 'anki.deckPicker';
  static bool active = false;

  Future<void> add() async {
    if (active) return;
    active = true;
    final word = widget.word;
    try {
      final decks = await channel.invokeMapMethod<int, String>('decks');
      if (!mounted) return;
      if (decks == null || decks.isEmpty) {
        SmartDialog.showToast('Open AnkiDroid and create a deck first.');
        return;
      }
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      final ids = decks.keys.toList()
        ..sort((a, b) => decks[a]!.compareTo(decks[b]!));
      final last = prefs.getInt(preference);
      if (last != null && ids.remove(last)) ids.insert(0, last);
      var selected = ids.first;
      // Use the same overlay as the dictionary so the picker appears above it.
      final pickerColor =
          CupertinoTheme.brightnessOf(context) == Brightness.dark
          ? CupertinoColors.lightBackgroundGray
          : null;
      final deck = await SmartDialog.show<int>(
        tag: tag,
        debounce: false,
        useAnimation: false,
        builder: (_) => StatefulBuilder(
          builder: (context, update) => CupertinoAlertDialog(
            title: Text('Add “${word.expression}” to AnkiDroid'),
            content: Column(
              children: [
                const Text('Choose a deck'),
                for (final id in ids)
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    onPressed: () => update(() => selected = id),
                    child: Semantics(
                      selected: id == selected,
                      child: Row(
                        children: [
                          SizedBox(
                            width: 26,
                            child: id == selected
                                ? Icon(
                                    CupertinoIcons.check_mark,
                                    color: pickerColor,
                                    size: 20,
                                  )
                                : null,
                          ),
                          Expanded(
                            child: Text(
                              decks[id]!,
                              style: TextStyle(color: pickerColor),
                              textAlign: TextAlign.start,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
            actions: [
              CupertinoDialogAction(
                textStyle: TextStyle(color: pickerColor),
                onPressed: () => SmartDialog.dismiss(tag: tag),
                child: const Text('Cancel'),
              ),
              CupertinoDialogAction(
                textStyle: TextStyle(color: pickerColor),
                isDefaultAction: true,
                onPressed: () =>
                    SmartDialog.dismiss(tag: tag, result: selected),
                child: const Text('Add'),
              ),
            ],
          ),
        ),
      );
      if (deck == null) return;
      final fields = ankiFields(word);
      if (fields[2].isEmpty) {
        SmartDialog.showToast('A meaning is required for the reverse card.');
        return;
      }
      final status = await channel.invokeMethod<String>('add', {
        'deck': deck,
        'fields': fields,
        'ignoreExisting': prefs.getBool(ignoreExistingKey) ?? true,
      });
      if (status == 'duplicate') {
        SmartDialog.showToast('${word.expression} is already in ${decks[deck]}.');
        return;
      }
      await prefs.setInt(preference, deck);
      SmartDialog.showToast('Added ${word.expression} to ${decks[deck]}');
    } on PlatformException catch (e) {
      SmartDialog.showToast(switch (e.code) {
        'missing' => 'Install AnkiDroid and open it once before adding words.',
        'permission' =>
          'Allow AnkiDroid access in Android Settings for Immersion Reader Custom.',
        'check' =>
          'Could not check existing AnkiDroid entries. Nothing was added.',
        'deck' => 'That deck is no longer available. Choose another deck.',
        _ =>
          'Could not confirm the card. Open AnkiDroid and check your collection.',
      }, displayTime: const Duration(seconds: 5));
    } finally {
      active = false;
    }
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 56,
    child: CupertinoButton(
      padding: EdgeInsets.zero,
      onPressed: add,
      child: Semantics(
        label: 'Add to AnkiDroid',
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(CupertinoIcons.rectangle_stack, size: 29, color: widget.color),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Icon(
                CupertinoIcons.star_fill,
                size: 13,
                color: widget.color,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
