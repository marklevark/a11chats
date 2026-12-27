import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'history.dart' show HistoryFiles;

HistoryFiles openHistoryFiles() => _Folder();

/// Android: ein eigener Ordner im privaten Speicher der App.
class _Folder implements HistoryFiles {
  late final Future<Directory> _dir =
      getApplicationSupportDirectory().then((d) => Directory('${d.path}/search').create(recursive: true));

  @override
  Future<Uint8List?> read(String name) async {
    final f = File('${(await _dir).path}/$name');
    return await f.exists() ? await f.readAsBytes() : null;
  }

  /// Erst daneben schreiben, damit ein Abbruch nicht die alte Fassung zerstört.
  @override
  Future<void> write(String name, Uint8List bytes) async {
    final path = '${(await _dir).path}/$name';
    await File('$path.new').writeAsBytes(bytes, flush: true);
    await File('$path.new').rename(path);
  }

  @override
  Future<void> delete(String name) async {
    final f = File('${(await _dir).path}/$name');
    if (await f.exists()) await f.delete();
  }

  @override
  Future<List<String>> names() async =>
      [await for (final f in (await _dir).list()) f.uri.pathSegments.last];
}
