# Product Ideas

## Personalized furigana based on vocabulary mastery

As a reader, I want readings to fade away as I learn a word and return when I struggle with it. A familiar word can contain difficult kanji, and the same spelling can have several readings.

- Start with the reader’s known JLPT vocabulary level. Match words by dictionary form and reading where possible. Never override a word’s level based on its individual kanji.
- Let readers mark a word and reading as known, always show its reading, or return to automatic behavior. Allow exceptions for character and place names.
- Optionally use local AnkiDroid review history to hide mastered readings and bring back ones the reader repeatedly forgets. Check which review data the Android API exposes before choosing thresholds. For paired cards, prioritize Japanese recognition performance.
- Give manual choices priority. Preserve author-supplied pronunciations and allow a temporary reveal.
- Keep processing and preferences on the device. Use no backend or AI service. Work without AnkiDroid or its permission, using local preferences and JLPT data alone.

Example: learning 人気 as にんき should leave help available for 人気 as ひとけ. A reader can reset that choice without changing their Anki notes.
