# Offline furigana on Android

Download the **UniDic-Lite-1.0.8** artifact from the Offline UniDic Lite dictionary workflow. Keep the ZIP intact. In Settings → Dictionaries tap UniDic Lite or use Edit → +. Allow about 260 MB for the installed files, plus space for the ZIP and any previous installation during replacement.

Choose the level of vocabulary you already know. N3 is the default and hides N3, N4 and N5 readings. Show all adds readings wherever possible. Original EPUB turns off analysis. Reopen the book after a change. Use Japanese lookup and leave Hide furigana off.

The paginated reader uses MeCab with UniDic Lite on the device. It matches words and compounds against the local JLPT vocabulary table. Conflicting levels use the harder badge. Names and unlisted words keep available readings. Author readings take priority. Automatic readings can be wrong or unavailable, especially for names, unusual spellings and words split across HTML elements. The EPUB is never rewritten.

## Personal word overrides

With offline furigana enabled, tap the eye beside a dictionary entry to mark it Known and hide its reading. Tap again to restore Automatic. Hold the eye to choose Learning, which shows a reading when available, or to select either of the other modes. Changes apply across books. The same spelling shares one choice across readings. Matching uses whole words and their dictionary forms.

Open Settings → Dictionaries → Word overrides to search and edit the list. Choose Automatic to remove one entry. Reset all clears every override after confirmation. The list is stored separately from favorites and survives removing and reinstalling the dictionary.

## Reproducing the tests on Linux

Use Flutter 3.38.7, CMake 3.22 or later, a C++ compiler, SQLite, Python with Playwright, Chromium and zip. From the repository root run

```sh
scratch=$(mktemp -d)
python3 tools/unidic.py "$scratch/dictionary"
(cd "$scratch/dictionary" && zip -q ../UniDic-Lite.zip *)
cmake -S android/app/src/main/cpp -B "$scratch/native" -DCMAKE_BUILD_TYPE=Release
cmake --build "$scratch/native" -j 3
flutter pub get
UNIDIC_ZIP="$scratch/UniDic-Lite.zip" LD_LIBRARY_PATH="$scratch/native:$LD_LIBRARY_PATH" flutter test
python3 tools/test_furigana_web.py
(cd resources/ebook-reader && pnpm install --frozen-lockfile && pnpm build)
python3 tools/test_furigana_refresh.py
```

Without UNIDIC_ZIP the real dictionary test is skipped. The Chromium checks use a simulated Flutter bridge. Confirm file picking, performance, pagination and tapping in an actual Android WebView on the target tablet.
