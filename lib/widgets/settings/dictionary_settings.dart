import 'word_rules_page.dart';
import 'dart:async';
import 'dart:io';
import 'package:immersion_reader/furigana/reader_furigana.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/cupertino.dart';
import 'package:immersion_reader/data/settings/updates/dictionary_update.dart';
import 'package:immersion_reader/data/settings/updates/settings_update.dart';
import 'package:immersion_reader/managers/dictionary/dictionary_manager.dart';
import 'package:immersion_reader/managers/settings/settings_manager.dart';
import 'package:immersion_reader/data/settings/dictionary_setting.dart';
import 'package:immersion_reader/dictionary/dictionary_parser.dart';
import 'package:immersion_reader/dictionary/user_dictionary.dart';
import 'package:immersion_reader/utils/common/loading_dialog.dart';
import 'package:immersion_reader/utils/system_dialog.dart';
import 'package:file_picker/file_picker.dart';
import 'package:immersion_reader/widgets/common/text/app_text.dart';

class DictionarySettings extends StatefulWidget {
  const DictionarySettings({super.key});

  @override
  State<DictionarySettings> createState() => _DictionarySettingsState();
}

enum DictionaryImportStage {
  extracting,
  parsing,
  dictionaryCreation,
  vocabInsertion,
  frequencyInsertion,
  pitchInsertion,
  writingData,
}

String importStageToString(DictionaryImportStage progress) {
  switch (progress) {
    case DictionaryImportStage.extracting:
      return "Extracting dictionary";
    case DictionaryImportStage.parsing:
      return "Parsing dictionary";
    case DictionaryImportStage.dictionaryCreation:
      return "Creating dictionary";
    case DictionaryImportStage.vocabInsertion:
      return "Inserting vocab data";
    case DictionaryImportStage.frequencyInsertion:
      return "Inserting frequency data";
    case DictionaryImportStage.pitchInsertion:
      return "Inserting pitch data";
    case DictionaryImportStage.writingData:
      return "Writing to database...";
  }
}

class _DictionarySettingsState extends State<DictionarySettings> {
  List<bool> enabledDictionaries = [];
  bool isEditMode = false;
  bool isAllowOperations = true;
  bool? hasUpdates;
  DictionaryUpdate? availableDictionaryUpdate;
  int? idOfDictionaryToUpdate;

  StreamController<(DictionaryImportStage, double)> progressController =
      StreamController<(DictionaryImportStage, double)>();

  void getEnabledDictionaries(List<DictionarySetting> dictSettings) {
    enabledDictionaries = dictSettings
        .map((DictionarySetting dictSetting) => dictSetting.enabled)
        .toList();
  }

  void resetProgressController() {
    progressController = StreamController<(DictionaryImportStage, double)>();
  }

  int? known;
  String? importStatus;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) refreshPack();
  }

  Future<void> refreshPack() async {
    final installed = await ReaderFurigana.installed();
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(
        () => known = installed ? prefs.getInt(knownLevelKey) ?? -1 : null,
      );
    }
  }

  Future<void> chooseLevel() async {
    final choice = await showCupertinoModalPopup<int>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('Known JLPT vocabulary'),
        message: const Text(
          'Hide readings for words at your level and easier. Unlisted words and names keep their readings.',
        ),
        actions: [
          for (final item in levelLabels.entries)
            CupertinoActionSheetAction(
              isDefaultAction: known == item.key,
              onPressed: () => Navigator.pop(context, item.key),
              child: Text(item.value),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ),
    );
    if (choice == null) return;
    await (await SharedPreferences.getInstance()).setInt(knownLevelKey, choice);
    if (mounted) setState(() => known = choice);
  }

  Future<void> requestDictionaryZipFile() async {
    if (!isAllowOperations) return;
    setState(() {
      isAllowOperations = false;
      importStatus = 'Opening dictionary…';
    });
    try {
      // Android providers can label ZIPs as generic binary files. Inspect the
      // selected archive instead of asking DocumentsUI to filter by MIME type.
      final files = await FilePicker.platform.pickFiles(
        type: Platform.isAndroid ? FileType.any : FileType.custom,
        allowedExtensions: Platform.isAndroid ? null : ['zip'],
      );
      if (!mounted || files == null || files.paths.isEmpty) return;
      final zipFile = File(files.paths.first!);
      setState(() => importStatus = 'Checking and installing dictionary…');
      if (Platform.isAndroid && await ReaderFurigana.install(zipFile.path)) {
        await refreshPack();
        if (mounted) {
          showInfoDialog(
            context,
            'UniDic Lite installed. Reopen your book to apply the selected level.',
          );
        }
      } else {
        final dictionary = await parseDictionary(
          zipFile: zipFile,
          progressController: progressController,
        );
        await SettingsManager().settingsStorage!.addDictionary(
          userDictionary: dictionary,
          progressController: progressController,
        );
      }
      isEditMode = false;
    } catch (_) {
      if (mounted) {
        showInfoDialog(
          context,
          'Import failed. Choose a Yomichan or original UniDic Lite ZIP and check free space. UniDic Lite needs about 260 MB.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          resetProgressController();
          importStatus = null;
          isAllowOperations = true;
        });
      }
    }
  }

  Future<void> removeDictionary({
    required int dictionaryId,
    String message = 'Removing dictionary',
  }) async {
    LoadingDialog().showLoadingDialog(msg: message);
    await SettingsManager().settingsStorage!.removeDictionary(dictionaryId);
    setState(() {
      isEditMode = false;
    });
    LoadingDialog().dismissLoadingDialog();
  }

  Future<void> checkUpdates() async {
    // get current version
    var currentSettings = await SettingsManager().settingsStorage!
        .getDictionarySettings();
    for (final setting in currentSettings) {
      if (setting.title == SettingsUpdate.jmdictEnglishKey) {
        // check updates
        var updates = await SettingsManager().settingsStorage!.getUpdates();
        if (updates != null) {
          if (updates.dictionaryUpdate.extendedVersion >
              setting.extendedVersion) {
            setState(() {
              hasUpdates = true;
              availableDictionaryUpdate = updates.dictionaryUpdate;
              idOfDictionaryToUpdate = setting.id;
            });
          } else {
            setState(() {
              hasUpdates = false;
            });
          }
        }
      }
    }
  }

  Future<void> updateDictionary() async {
    if (availableDictionaryUpdate != null && idOfDictionaryToUpdate != null) {
      final zipFile = await availableDictionaryUpdate!.getUpdatedDictionary();
      if (zipFile != null) {
        UserDictionary userDictionary = await parseDictionary(
          zipFile: zipFile,
          progressController: progressController,
          dictionaryVersion: availableDictionaryUpdate!.version,
        );
        setState(() {
          isAllowOperations = false;
        });
        await SettingsManager().settingsStorage!.addDictionary(
          userDictionary: userDictionary,
          progressController: progressController,
        );
        resetProgressController();
        await removeDictionary(
          dictionaryId: idOfDictionaryToUpdate!,
          message: 'Removing old dictionary',
        );
        setState(() {
          hasUpdates = false;
          isAllowOperations = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Color backgroundColor = CupertinoDynamicColor.resolve(
      const CupertinoDynamicColor.withBrightness(
        color: CupertinoColors.systemGroupedBackground,
        darkColor: CupertinoColors.black,
      ),
      context,
    );

    return CupertinoPageScaffold(
      backgroundColor: backgroundColor,
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Dictionaries'),
        leading: isEditMode
            ? GestureDetector(
                onTap: isAllowOperations ? requestDictionaryZipFile : null,
                child: const Icon(CupertinoIcons.plus),
              )
            : GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                },
                child: const Icon(CupertinoIcons.left_chevron),
              ),
        trailing: CupertinoButton(
          onPressed: () {
            setState(() {
              isEditMode = !isEditMode;
            });
          },
          padding: const EdgeInsets.all(0.0),
          child: isEditMode
              ? const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.bold),
                )
              : const Text('Edit'),
        ),
      ),
      child: FutureBuilder<List<DictionarySetting>>(
        future: SettingsManager().settingsStorage!.getDictionarySettings(),
        builder: (context, snapshot) {
          if (snapshot.hasData) {
            getEnabledDictionaries(snapshot.data!);
            return SafeArea(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    if (importStatus != null)
                      CupertinoListTile(
                        leading: const CupertinoActivityIndicator(),
                        title: Text(importStatus!),
                      ),
                    if (Platform.isAndroid && isAllowOperations)
                      CupertinoListSection.insetGrouped(
                        header: const Text('OFFLINE FURIGANA'),
                        footer: Text(
                          known == null
                              ? 'Import the UniDic Lite ZIP using Edit → +. Allow 260 MB.'
                              : 'Reopen your book after changing levels. Turn off Hide furigana in the reader to see readings.',
                        ),
                        children: [
                          CupertinoListTile(
                            title: const Text('UniDic Lite'),
                            subtitle: Text(
                              known == null
                                  ? 'Not installed'
                                  : 'Known JLPT vocabulary',
                            ),
                            additionalInfo: Text(
                              levelLabels[known] ?? 'Import',
                            ),
                            trailing: const CupertinoListTileChevron(),
                            onTap: known == null
                                ? requestDictionaryZipFile
                                : chooseLevel,
                          ),
                          if (known != null)
                            CupertinoListTile(
                              title: const Text('Word overrides'),
                              trailing: const CupertinoListTileChevron(),
                              onTap: () => Navigator.of(context).push(
                                CupertinoPageRoute<void>(
                                  builder: (_) => const WordRulesPage(),
                                ),
                              ),
                            ),
                          if (isEditMode && known != null)
                            CupertinoListTile(
                              title: const Text(
                                'Remove UniDic Lite',
                                style: TextStyle(
                                  color: CupertinoColors.destructiveRed,
                                ),
                              ),
                              onTap: () => showAlertDialog(
                                context,
                                'Remove offline readings? Your books and other dictionaries will stay intact.',
                                onConfirmCallback: () async {
                                  await ReaderFurigana.remove();
                                  await refreshPack();
                                },
                              ),
                            ),
                        ],
                      ),
                    StreamBuilder<(DictionaryImportStage, double)>(
                      stream: progressController.stream,
                      builder: (context, streamSnapshot) {
                        if (streamSnapshot.connectionState ==
                            ConnectionState.active) {
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(height: 20),
                              streamSnapshot.data!.$2 >=
                                      0 // stages with no progress value have negative progress
                                  ? AppText(
                                      '${importStageToString(streamSnapshot.data!.$1)}: ${streamSnapshot.data!.$2.round()}%',
                                    )
                                  : AppText(
                                      importStageToString(
                                        streamSnapshot.data!.$1,
                                      ),
                                    ),
                            ],
                          );
                        } else {
                          return Container(); // No progress to show initially
                        }
                      },
                    ),
                    if (isAllowOperations && !isEditMode)
                      switch (hasUpdates) {
                        null => CupertinoButton(
                          onPressed: checkUpdates,
                          child: const Text('Check for updates'),
                        ),
                        true => Column(
                          children: [
                            AppText(
                              'Version ${availableDictionaryUpdate!.version} for ${availableDictionaryUpdate!.dictionaryKey} is available.',
                            ),
                            CupertinoButton(
                              onPressed: updateDictionary,
                              child: const Text("Update dictionary"),
                            ),
                          ],
                        ),
                        false => AppText("You're on the latest version!"),
                      },
                    CupertinoListSection(
                      header: const Text('Dictionary'),
                      children: [
                        ...snapshot.data!.asMap().entries.map((entry) {
                          int index = entry.key;
                          DictionarySetting dictionarySetting = entry.value;
                          return CupertinoListTile(
                            title: Text(dictionarySetting.title),
                            leading: !isEditMode
                                ? null
                                : GestureDetector(
                                    onTap: () => {
                                      showAlertDialog(
                                        context,
                                        "Do you want to delete ${dictionarySetting.title}?",
                                        onConfirmCallback: () =>
                                            removeDictionary(
                                              dictionaryId:
                                                  dictionarySetting.id,
                                            ),
                                      ),
                                    },
                                    child: const Icon(
                                      CupertinoIcons.minus_circle_fill,
                                      color: CupertinoColors.destructiveRed,
                                    ),
                                  ),
                            trailing: isEditMode
                                ? const SizedBox()
                                : CupertinoSwitch(
                                    value: enabledDictionaries[index],
                                    onChanged: (bool? value) {
                                      DictionaryManager()
                                          .toggleDictionaryEnabled(
                                            dictionarySetting,
                                          );
                                      setState(() {});
                                    },
                                  ),
                          );
                        }),
                      ],
                    ),
                  ],
                ),
              ),
            );
          } else {
            return const CupertinoActivityIndicator(
              animating: true,
              radius: 24,
            );
          }
        },
      ),
    );
  }
}
