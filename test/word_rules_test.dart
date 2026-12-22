import 'package:flutter/cupertino.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/furigana/word_rules.dart';
import 'package:immersion_reader/widgets/settings/word_rules_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await WordRules.load();
  });

  testWidgets('tap toggles known and long press chooses Learning', (
    tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        builder: FlutterSmartDialog.init(),
        home: const Center(child: WordRuleButton('私', CupertinoColors.white)),
      ),
    );
    final eye = find.byType(WordRuleButton);
    expect(tester.getSize(eye), const Size.square(56));
    await tester.tap(eye);
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.eye_slash), findsOneWidget);
    expect(await WordRules.load(), {'私': ReadingRule.known});
    await tester.tap(eye);
    await tester.pumpAndSettle();
    expect(await WordRules.load(), isEmpty);
    await tester.longPress(eye);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Learning · Show reading'));
    await tester.pumpAndSettle();
    expect(find.byIcon(CupertinoIcons.eye_fill), findsOneWidget);
    expect(await WordRules.load(), {'私': ReadingRule.learning});
  });

  testWidgets('search, restore a single word and confirm reset', (
    tester,
  ) async {
    await WordRules.set(' 私 ', ReadingRule.known);
    await WordRules.set('食べる', ReadingRule.learning);
    await tester.pumpWidget(
      CupertinoApp(
        builder: FlutterSmartDialog.init(),
        home: const WordRulesPage(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('食べる'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), '食');
    await tester.pumpAndSettle();
    expect(find.text('私'), findsNothing);
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('食べる');
    await tap('Automatic · Follow JLPT');
    expect(await WordRules.load(), {'私': ReadingRule.known});
    await tap('Reset all');
    await tap('No');
    expect(await WordRules.load(), isNotEmpty);
    await tap('Reset all');
    await tap('Yes');
    expect(await WordRules.load(), isEmpty);
  });
}
