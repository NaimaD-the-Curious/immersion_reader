// Run from apps/web after SvelteKit sync with npx tsx --test tests/epub-cover.test.mjs
import assert from 'node:assert/strict';
import test from 'node:test';
import { DatabaseService } from '../src/lib/data/database/books-db/database.service.ts';
import getEpubCoverImageFilename from '../src/lib/functions/file-loaders/epub/get-epub-cover-image-filename.ts';

test('open books and list the library with optional Flutter covers', async (t) => {
  const covers = ['', null, undefined, 'data:image/png;base64,!', 'data:image/png;base64,AQ=='];
  const books = covers.map((coverImage, id) => ({ id, coverImage, blobMap: {}, elementHtml: '本文' }));
  globalThis.window = {
    atob,
    flutter_inappwebview: {
      async callHandler(name, id) {
        return structuredClone(name === 'getBooks' ? books : books[id]);
      }
    }
  };
  t.after(() => delete globalThis.window);
  const db = new DatabaseService(Promise.resolve({}));
  const library = await db.getBooks();
  for (const { id } of books) {
    const opened = await db.getBookById(id);
    assert.equal(opened.elementHtml, '本文');
    for (const book of [opened, library[id]]) {
      if (id === covers.length - 1) {
        assert.equal(book.coverImage.type, 'image/png');
        assert.deepEqual(new Uint8Array(await book.coverImage.arrayBuffer()), Uint8Array.of(1));
      } else {
        assert.equal(book.coverImage, undefined);
      }
    }
  }
});

test('EPUB 3 cover-image is a token in the manifest properties list', () => {
  const item = [{ '@_properties': 'scripted cover-image', '@_href': 'images/cover.svg' }];
  const contents = { package: { metadata: {}, manifest: { item } } };
  assert.equal(getEpubCoverImageFilename(contents), 'images/cover.svg');
});
