import 'dart:io';
import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'mecab.dart';

// Only verified UniDic Lite 1.0.8 files may be memory-mapped by native code.
const _files = {
  'sys.dic': (
    187680870,
    '122c4c91f026bf4b65bbe2dfd8b9f8eeb6ab56d8eb2a7287a68bca75708ba513',
  ),
  'unk.dic': (
    5475,
    'e3b92803feeb6c2712c796b905317ec192a59729d2c1e92b2728d454169541c4',
  ),
  'matrix.bin': (
    71544726,
    '88fb99efe1075d9b8b40e01bb2751e4095f1612618f2490af776eb5ed39190a9',
  ),
  'char.bin': (
    262496,
    'dd31396563d8924645b80fd3c9aa7b13ca089d7748f25553a1d6bc3f9b511ae8',
  ),
  'dicrc': (
    1444,
    'fcd17f35752de1417859a15e2e1f043d666da03f36dc632e8c0ed46887883a59',
  ),
  'BSD': (
    1515,
    '7917ecfaf95a5ba7b4f45aa9a845ac931d79c90f39b7e711442dbc21c612560f',
  ),
};

class _LimitedOutput extends OutputFileStream {
  _LimitedOutput(String path, this.remaining)
    : super.withFileHandle(FileHandle(path, mode: FileAccess.write));
  int remaining;

  @override
  void writeBytes(List<int> bytes, {int? length}) {
    remaining -= length ?? bytes.length;
    if (remaining < 0) {
      throw const FormatException('File exceeds expected size');
    }
    super.writeBytes(bytes, length: length);
  }
}

// Returns false only for ordinary lookup dictionaries. Run on a worker isolate.
Future<bool> installPack(String zip, String destination) async {
  final stream = InputFileStream(zip);
  try {
    final archive = ZipDecoder().decodeStream(stream, throwOnError: true);
    if (!archive.any(
      (f) => f.name.endsWith('sys.dic') || f.name.endsWith('matrix.bin'),
    )) {
      // Only pass lookup dictionaries on to the native ZIP extractor.
      if (!archive.any((entry) => entry.isFile && entry.name == 'index.json')) {
        throw const FormatException('Missing dictionary index');
      }
      return false;
    }
    if (archive.length != _files.length ||
        !archive.every(
          (f) => f.isFile && !f.isSymbolicLink && _files[f.name]?.$1 == f.size,
        )) {
      throw const FormatException(
        'Expected the original UniDic Lite 1.0.8 ZIP',
      );
    }
    final target = Directory(destination);
    final staging = await target.parent.createTemp('unidic-');
    try {
      for (final entry in archive) {
        final file = File('${staging.path}/${entry.name}');
        final out = _LimitedOutput(file.path, entry.size);
        try {
          entry.writeContent(out);
        } finally {
          await out.close();
        }
        final digest = await sha256.bind(file.openRead()).first;
        if (digest.toString() != _files[entry.name]!.$2) {
          throw const FormatException('Invalid UniDic Lite checksum');
        }
      }
      await File('${staging.path}/reader.rc').writeAsString(Mecab.config);
      Mecab.use(staging, (engine) {
        if (!engine.parse('日本語').contains('ニ')) {
          throw const FormatException('UniDic Lite failed its reading check');
        }
      });
      // Renaming within the support directory keeps the previous installation
      // available until the replacement passes every check.
      final previous = Directory('$destination.previous');
      if (await previous.exists()) await previous.delete(recursive: true);
      if (await target.exists()) await target.rename(previous.path);
      try {
        await staging.rename(destination);
      } catch (_) {
        if (await previous.exists()) await previous.rename(destination);
        rethrow;
      }
      if (await previous.exists()) await previous.delete(recursive: true);
      return true;
    } finally {
      if (await staging.exists()) await staging.delete(recursive: true);
    }
  } finally {
    await stream.close();
  }
}
