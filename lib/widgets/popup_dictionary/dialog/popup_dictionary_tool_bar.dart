import 'package:flutter/cupertino.dart';

class PopupDictionaryToolBar extends StatelessWidget {
  final Color backgroundColor;
  final VoidCallback dismissPopupDictionary;
  const PopupDictionaryToolBar({
    super.key,
    required this.backgroundColor,
    required this.dismissPopupDictionary,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: backgroundColor,
      child: Align(
        alignment: Alignment.centerRight,
        heightFactor: 1,
        child: SizedBox.square(
          dimension: 56,
          child: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: dismissPopupDictionary,
            child: const Icon(
              CupertinoIcons.clear_thick,
              size: 24,
              color: CupertinoColors.systemGrey,
              semanticLabel: 'Close dictionary',
            ),
          ),
        ),
      ),
    );
  }
}
