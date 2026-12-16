"""Check AnkiDroid's browser search syntax with the real Anki backend (pip install anki)."""
from pathlib import Path
from tempfile import TemporaryDirectory

from anki.collection import Collection


def check_decks(col):
    # Japanese can be any field, including a non-key field in a custom model.
    model = col.models.current()
    model["flds"][1]["name"] = "Japanese"
    col.models.save(model)
    parent = col.decks.id("Japanese")
    child = col.decks.id("Japanese::Reading")
    other = col.decks.id("Other")

    def add(deck, word):
        note = col.new_note(col.models.get(model["id"]))
        note.fields[:] = ["book", word]
        col.add_note(note, deck)
        return note.id

    def matches(deck, word):
        return list(col.find_notes(f'did:{deck} "Japanese:{word}"'))

    assert matches(child, "本") == []
    child_note = add(child, "本")
    assert matches(child, "本") == [child_note]
    assert matches(parent, "本") == []
    assert matches(other, "本") == []
    parent_note = add(parent, "本")
    assert matches(parent, "本") == [parent_note]
    assert matches(child, "本") == [child_note]
    assert matches(child, "日本") == []
    assert matches(child, "book") == []


if __name__ == "__main__":
    with TemporaryDirectory() as tmp:
        collection = Collection(str(Path(tmp) / "test.anki2"))
        try:
            check_decks(collection)
        finally:
            collection.close()
    print("Anki deck checks passed")
