import 'package:flutter/cupertino.dart';
import 'package:shared_preferences/shared_preferences.dart';

const ignoreExistingKey = 'anki.ignoreExisting';

class AnkiSettings extends StatefulWidget {
  const AnkiSettings({super.key});

  @override
  State<AnkiSettings> createState() => _AnkiSettingsState();
}

class _AnkiSettingsState extends State<AnkiSettings> {
  late final preferences = SharedPreferences.getInstance();

  @override
  Widget build(BuildContext context) => FutureBuilder<SharedPreferences>(
    future: preferences,
    builder: (context, snapshot) {
      final prefs = snapshot.data;
      return CupertinoListSection(
        header: const Text('AnkiDroid'),
        footer: const Text(
          'Skip both cards if a note in the selected deck has the same Japanese field.',
        ),
        children: [
          CupertinoListTile(
            title: const Text('Ignore existing entries'),
            trailing: CupertinoSwitch(
              value: prefs?.getBool(ignoreExistingKey) ?? true,
              onChanged: prefs == null
                  ? null
                  : (value) async {
                      await prefs.setBool(ignoreExistingKey, value);
                      if (mounted) setState(() {});
                    },
            ),
          ),
        ],
      );
    },
  );
}
