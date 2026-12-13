import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';

void showDictionaryDialog({
  required bool allowLookupWhilePopupActive,
  required bool enableSlideAnimation,
  required VoidCallback dismiss,
  required VoidCallback onDismiss,
  required WidgetBuilder builder,
}) {
  final android = defaultTargetPlatform == TargetPlatform.android;
  final passThrough = !android && allowLookupWhilePopupActive;
  SmartDialog.show(
    alignment: Alignment.bottomCenter,
    usePenetrate: passThrough,
    permanent: passThrough,
    keepSingle: true,
    onDismiss: onDismiss,
    maskColor: CupertinoColors.transparent,
    // Consume the whole tap before restoring focus to the Android WebView.
    clickMaskDismiss: !android,
    maskWidget: android
        ? GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: dismiss,
            child: const SizedBox.expand(),
          )
        : null,
    animationTime: Duration(milliseconds: enableSlideAnimation ? 200 : 0),
    nonAnimationTypes: [SmartNonAnimationType.continueKeepSingle],
    builder: builder,
  );
}
