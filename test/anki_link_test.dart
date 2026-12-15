import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dialog/dictionary_dialog.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dictionary/anki_link.dart';
import 'package:immersion_reader/widgets/settings/general/anki_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Ignore existing entries defaults on and remembers changes', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    const screen = CupertinoApp(
      home: CupertinoPageScaffold(child: AnkiSettings()),
    );
    await tester.pumpWidget(screen);
    await tester.pumpAndSettle();
    final toggle = find.byType(CupertinoSwitch);
    expect(tester.widget<CupertinoSwitch>(toggle).value, isTrue);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(screen);
    await tester.pumpAndSettle();
    expect(tester.widget<CupertinoSwitch>(toggle).value, isFalse);
  });
  testWidgets('Anki picker over dictionary remembers successful adds only', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final calls = <MethodCall>[];
    String? error;
    var duplicate = false;
    final decks = {1: 'Default', 1234567890123: 'Japanese::Reading'};
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('immersion_reader/anki'),
      (call) async {
        if (error != null) throw PlatformException(code: error);
        if (call.method == 'decks') return decks;
        calls.add(call);
        if (duplicate && call.arguments['ignoreExisting']) return 'duplicate';
        return null;
      },
    );
    await tester.pumpWidget(
      CupertinoApp(
        theme: const CupertinoThemeData(brightness: Brightness.dark),
        builder: FlutterSmartDialog.init(),
        home: const SizedBox(),
      ),
    );
    showDictionaryDialog(
      allowLookupWhilePopupActive: false,
      enableSlideAnimation: false,
      dismiss: () => SmartDialog.dismiss(),
      onDismiss: () {},
      builder: (_) => AnkiLink(
        Vocabulary(
          expression: '本',
          reading: 'ほん',
          glossary: 'book & text\nvolume',
          sentence: '本です。',
        ),
        CupertinoColors.lightBackgroundGray,
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    final icon = find.byType(AnkiLink);
    expect(find.text('Add to AnkiDroid'), findsNothing);
    expect(tester.getSize(icon), const Size.square(56));
    await tester.tapAt(tester.getTopLeft(icon) + const Offset(3, 3));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('Default')).style?.color,
      CupertinoColors.lightBackgroundGray,
    );
    await tap('Japanese::Reading');
    await tap('Cancel');
    expect(calls, isEmpty);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tap('Japanese::Reading');
    await tap('Add');
    expect(calls.single.method, 'add');
    expect(calls.single.arguments, {
      'deck': 1234567890123,
      'ignoreExisting': true,
      'fields': [
        '本',
        '本[ほん]',
        'book &amp; text<br>volume',
        '<mark>本</mark>です。',
        '',
        '',
        '',
      ],
    });
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tap('Add');
    expect(calls.last.arguments['deck'], 1234567890123);
    expect(calls.length, 2);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    duplicate = true;
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tap('Default');
    await tap('Add');
    expect(find.textContaining('already in AnkiDroid'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('anki.lastDeckId'), 1234567890123);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await prefs.setBool(ignoreExistingKey, false);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    await tap('Add');
    expect(calls.last.arguments['ignoreExisting'], false);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    decks.remove(1234567890123);
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Japanese::Reading'), findsNothing);
    await tap('Cancel');
    error = 'missing';
    await tester.tap(icon);
    await tester.pumpAndSettle();
    expect(find.textContaining('Install AnkiDroid'), findsOneWidget);
    expect(calls.length, 4);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    SmartDialog.dismiss();
    await tester.pumpAndSettle();
  });
}
