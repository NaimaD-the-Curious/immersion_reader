import 'package:flutter/cupertino.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dialog/dictionary_dialog.dart';
import 'package:immersion_reader/widgets/popup_dictionary/dialog/popup_dictionary_tool_bar.dart';

void main() {
  testWidgets(
    'Android dictionary consumes outside taps and has a large close target',
    (tester) async {
      var bookTaps = 0;
      var dismissed = 0;
      await tester.pumpWidget(
        CupertinoApp(
          builder: FlutterSmartDialog.init(),
          home: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => bookTaps++,
          ),
        ),
      );
      void close() => SmartDialog.dismiss(force: true);
      for (final passThrough in [true, false]) {
        showDictionaryDialog(
          allowLookupWhilePopupActive: passThrough,
          enableSlideAnimation: false,
          dismiss: close,
          onDismiss: () => dismissed++,
          builder: (_) => PopupDictionaryToolBar(
            backgroundColor: CupertinoColors.white,
            dismissPopupDictionary: close,
          ),
        );
        await tester.pumpAndSettle();
        final button = find.byType(CupertinoButton);
        expect(tester.getSize(button), const Size.square(56));
        await tester.tapAt(const Offset(20, 580));
        await tester.pumpAndSettle();
        expect(button, findsOneWidget);
        await tester.tapAt(
          passThrough
              ? const Offset(20, 100)
              : tester.getTopLeft(button) + const Offset(3, 3),
        );
        await tester.pumpAndSettle();
        expect(button, findsNothing);
        expect(bookTaps, 0);
      }
      expect(dismissed, 2);
      await tester.tapAt(const Offset(20, 100));
      expect(bookTaps, 1);
    },
  );
}
