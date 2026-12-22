import 'package:flutter_test/flutter_test.dart';
import 'package:immersion_reader/data/reader/book.dart';
import 'package:immersion_reader/migrations/book/book_migrations.dart';

void main() {
  test('a migrated library entry retains its metadata', () async {
    final book = Book(id: 7, title: '本文', version: 1, coverImage: 'cover');
    final migrated = await BookMigrations.migrate(book);
    expect(migrated.version, BookMigrations.latestVersion);
    expect(migrated.id, 7);
    expect(migrated.title, '本文');
    expect(migrated.coverImage, 'cover');
  });
}
