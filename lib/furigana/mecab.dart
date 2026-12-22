import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';

// One tagger per analysis batch. MeCab owns and reuses its output buffer.
class Mecab {
  static final _lib = DynamicLibrary.open('libreader_mecab.so');
  static final _open = _lib
      .lookupFunction<
        Pointer<Void> Function(Pointer<Utf8>),
        Pointer<Void> Function(Pointer<Utf8>)
      >('mecab_new2');
  static final _parse = _lib
      .lookupFunction<
        Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>),
        Pointer<Utf8> Function(Pointer<Void>, Pointer<Utf8>)
      >('mecab_sparse_tostr');
  static final _close = _lib
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('mecab_destroy');

  // Surface, kana (not pronunciation), original spelling of lemma, POS subtype.
  static const config = r'''node-format-reader = %m\t%f[17]\t%f[10]\t%f[1]\n
unk-format-reader = %m\n
eos-format-reader = EOS\n
''';

  final Pointer<Void> _tagger;
  Mecab._(this._tagger);

  static T use<T>(Directory dir, T Function(Mecab) action) {
    final args = '-d ${dir.path} -r ${dir.path}/reader.rc -Oreader'
        .toNativeUtf8();
    try {
      final tagger = _open(args);
      if (tagger == nullptr) throw StateError('Could not open UniDic Lite');
      try {
        return action(Mecab._(tagger));
      } finally {
        _close(tagger);
      }
    } finally {
      malloc.free(args);
    }
  }

  String parse(String text) {
    final input = text.toNativeUtf8();
    try {
      final output = _parse(_tagger, input);
      if (output == nullptr) throw StateError('MeCab analysis failed');
      return output.toDartString();
    } finally {
      malloc.free(input);
    }
  }
}
