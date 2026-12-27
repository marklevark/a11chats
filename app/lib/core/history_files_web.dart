import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'history.dart' show HistoryFiles;

HistoryFiles openHistoryFiles() => _Browser();

/// Web: eine eigene Datenbank im Speicher des Browsers.
class _Browser implements HistoryFiles {
  static const _box = 'rooms';
  late final Future<IDBDatabase> _db = _open();

  Future<IDBDatabase> _open() async {
    final request = window.indexedDB.open('a11chats-search', 1);
    request.onupgradeneeded = ((Event _) {
      (request.result as IDBDatabase).createObjectStore(_box);
    }).toJS;
    return await _wait(request) as IDBDatabase;
  }

  Future<JSAny?> _wait(IDBRequest r) {
    final done = Completer<JSAny?>();
    r.onsuccess = ((Event _) => done.complete(r.result)).toJS;
    r.onerror = ((Event _) => done.completeError(StateError('Browser storage failed: ${r.error?.message}'))).toJS;
    return done.future;
  }

  Future<JSAny?> _run(String mode, IDBRequest Function(IDBObjectStore) use) async =>
      _wait(use((await _db).transaction(_box.toJS, mode).objectStore(_box)));

  @override
  Future<Uint8List?> read(String name) async =>
      (await _run('readonly', (s) => s.get(name.toJS)) as JSUint8Array?)?.toDart;
  @override
  Future<void> write(String name, Uint8List bytes) => _run('readwrite', (s) => s.put(bytes.toJS, name.toJS));
  @override
  Future<void> delete(String name) => _run('readwrite', (s) => s.delete(name.toJS));
  @override
  Future<List<String>> names() async => [
        for (final k in (await _run('readonly', (s) => s.getAllKeys()) as JSArray<JSAny?>).toDart) (k as JSString).toDart
      ];
}
