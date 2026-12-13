import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/languages/common/vocabulary.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dialog/dictionary_dialog.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dictionary/anki_link.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Anki picker over dictionary remembers successful adds only', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final calls = <MethodCall>[];
    String? error;
    final decks = {1: 'Default', 1234567890123: 'Japanese::Reading'};
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('immersion_reader/anki'),
      (call) async {
        if (error != null) throw PlatformException(code: error);
        if (call.method == 'decks') return decks;
        calls.add(call);
        return null;
      },
    );
    await tester.pumpWidget(
      CupertinoApp(builder: FlutterSmartDialog.init(), home: const SizedBox()),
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
        CupertinoColors.activeBlue,
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    const link = 'Add to AnkiDroid';
    await tap(link);
    await tap('Japanese::Reading');
    await tap('Cancel');
    expect(calls, isEmpty);
    await tap(link);
    await tap('Japanese::Reading');
    await tap('Add');
    expect(calls.single.method, 'add');
    expect(calls.single.arguments, {
      'deck': 1234567890123,
      'fields': ['本', 'ほん', 'book &amp; text<br>volume', '本です。'],
    });
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    await tap(link);
    await tap('Add');
    expect(calls.last.arguments['deck'], 1234567890123);
    expect(calls.length, 2);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    decks.remove(1234567890123);
    await tap(link);
    expect(find.text('Default'), findsOneWidget);
    expect(find.text('Japanese::Reading'), findsNothing);
    await tap('Cancel');
    error = 'missing';
    await tap(link);
    expect(find.textContaining('Install AnkiDroid'), findsOneWidget);
    expect(calls.length, 2);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    SmartDialog.dismiss();
    await tester.pumpAndSettle();
  });
}
