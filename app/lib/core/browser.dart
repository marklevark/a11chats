import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart';

import 'files.dart';

// Was in der Web-App der Browser übernimmt. browser_stub.dart ist das Gegenstück für Android.

Future<bool> askPermission() async => (await Notification.requestPermission().toDart).toDart == 'granted';

/// Über den Service Worker bekommen Meldungen Knöpfe und überstehen das Neuladen. Null, wo es keinen gibt.
final Future<ServiceWorkerRegistration?> _worker = () async {
  if (!window.navigator.has('serviceWorker')) return null;
  try {
    await window.navigator.serviceWorker.register('notifications.js'.toJS).toDart;
    return await window.navigator.serviceWorker.ready.toDart;
  } catch (_) {
    return null;
  }
}();

/// Was ohne Service Worker gerade zu sehen ist, damit es sich wieder schließen lässt.
final _shown = <String, Notification>{};

void Function(String tag, String action, String text) _onClick = (_, _, _) {};

/// Was eine andere App geteilt hat und noch niemand abgeholt hat.
({String text, List<LocalFile> files})? _shared;
void Function() _onShared = () {};

/// Meldet, dass über das Teilen-Menü etwas ankam, abzuholen mit [takeShared]. Gehört vor [onNotification].
void onShared(void Function() arrived) => _onShared = arrived;

({String text, List<LocalFile> files})? takeShared() {
  final shared = _shared;
  _shared = null;
  return shared;
}

LocalFile _local(File f) => LocalFile(f.name,
    mime: f.type,
    length: () async => f.size,
    read: () async => (await f.arrayBuffer().toDart).toDart.asUint8List());

/// Meldet Klicks auf Benachrichtigungen. [action] ist reply, read oder leer, [text] die Antwort.
void onNotification(void Function(String tag, String action, String text) clicked) {
  _onClick = clicked;
  if (!window.navigator.has('serviceWorker')) return;
  window.navigator.serviceWorker.addEventListener(
      'message',
      ((MessageEvent e) {
        final d = e.data as JSObject;
        String text(String key) => (d[key] as JSString?)?.toDart ?? '';
        if (d.has('shared')) {
          _shared = (text: text('shared'), files: [for (final f in (d['files'] as JSArray<File>).toDart) _local(f)]);
          return _onShared();
        }
        clicked(text('tag'), text('action'), text('text'));
      }).toJS);
  _worker.ignore();
}

/// Holt den Klick ab, der diese Seite geöffnet hat.
Future<void> takeClick() async => (await _worker)?.active?.postMessage('ready'.toJS);

/// [reply] und [read] beschriften die Knöpfe, ohne sie gibt es keine.
Future<void> show(String tag, String title, String body, {Uint8List? picture, String? reply, String? read}) async {
  if (Notification.permission != 'granted') return;
  final own = picture == null ? null : URL.createObjectURL(Blob([picture.toJS].toJS));
  // Der Browser lädt das Bild erst nach dem Anzeigen.
  if (own != null) Timer(const Duration(minutes: 1), () => URL.revokeObjectURL(own));
  // Ohne renotify ersetzt eine weitere Nachricht im selben Chat die alte Meldung lautlos.
  final options = NotificationOptions(body: body, tag: tag, renotify: true, icon: own ?? 'icons/Icon-192.png');
  final worker = await _worker;
  if (worker == null) {
    final n = _shown[tag] = Notification(title, options);
    n.onclick = ((Event _) {
      window.focus();
      close(tag);
      _onClick(tag, '', '');
    }).toJS;
    return;
  }
  options.actions = [
    // Wo der Browser es kann, lässt sich die Antwort gleich in der Meldung schreiben.
    if (reply != null) NotificationAction(action: 'reply', title: reply)..['type'] = 'text'.toJS,
    if (read != null) NotificationAction(action: 'read', title: read),
  ].toJS;
  await worker.showNotification(title, options).toDart;
}

Future<List<Notification>> _open([String? tag]) async {
  final worker = await _worker;
  if (worker == null) return const [];
  final options = tag == null ? GetNotificationOptions() : GetNotificationOptions(tag: tag);
  return (await worker.getNotifications(options).toDart).toDart;
}

/// Kennungen aller Meldungen, die noch zu sehen sind, auch von vor dem Neuladen.
Future<List<String>> shown() async => [..._shown.keys, for (final n in await _open()) n.tag];

Future<void> close(String tag) async {
  _shown.remove(tag)?.close();
  for (final n in await _open(tag)) {
    n.close();
  }
}

Future<void> closeAll() async {
  for (final tag in await shown()) {
    await close(tag);
  }
}

void reload() => window.location.reload();

int? _badge;

/// Zeigt am Symbol der installierten App und im Titel des Tabs, wie viele Chats ungelesen sind.
void badge(int count) {
  // Flutter setzt den Titel bei jedem Aufbau der App zurück, deshalb jedes Mal.
  final title = count == 0 ? 'A11Chats' : '($count) A11Chats';
  if (document.title != title) document.title = title;
  if (count == _badge || !window.navigator.has('setAppBadge')) return;
  _badge = count;
  (count == 0 ? window.navigator.clearAppBadge() : window.navigator.setAppBadge(count)).toDart.ignore();
}

/// Kann der Browser diese Art Datei selbst anzeigen? Nur PDF: Eine fremde Webseite oder SVG liefe mit den Rechten
/// der App und käme an alle Nachrichten.
bool canView(String mime) => mime == 'application/pdf' && window.navigator.pdfViewerEnabled;

/// Zeigt ein PDF in einem neuen Tab. Der geht sofort auf, nach dem Laden hielte ihn der Browser für Werbung.
/// Liefert false, wenn er ihn trotzdem sperrt.
Future<bool> viewPdf(Future<Uint8List> Function() load) async {
  final tab = window.open('', '_blank');
  if (tab == null) return false;
  try {
    final url = objectUrl(await load(), 'application/pdf');
    tab.location.href = url;
    // Bis der Tab zu ist, braucht er die Adresse noch, etwa zum Speichern.
    Timer.periodic(const Duration(seconds: 5), (t) {
      if (!tab.closed) return;
      t.cancel();
      dropUrl(url);
    });
    return true;
  } catch (_) {
    tab.close();
    rethrow;
  }
}

/// Ein Rechtsklick gehört der App, sonst läge das Menü des Browsers über ihrem. In Textfeldern
/// bleibt es: Dort bietet es Einfügen und die Rechtschreibprüfung an.
void claimRightClick() => document.addEventListener(
    'contextmenu',
    ((Event e) {
      final at = e.composedPath().toDart.firstOrNull;
      if (at.isA<HTMLTextAreaElement>() || at.isA<HTMLInputElement>()) return;
      e.preventDefault();
    }).toJS);

/// Meldet Bilder, die eingefügt werden, solange [wanted] zutrifft. Das Ergebnis beendet es.
void Function() onPastedPicture(bool Function() wanted, void Function(Uint8List) take) {
  final listener = ((ClipboardEvent e) {
    final data = e.clipboardData;
    if (data == null || !wanted()) return;
    final types = {for (final t in data.types.toDart) t.toDart};
    // Programme wie Word und Excel legen zum Text noch ein Bild davon ab. Gemeint ist der Text.
    if (types.containsAll(const {'text/plain', 'text/html'})) return;
    final pictures = [
      for (var i = 0; i < data.files.length; i++)
        if (data.files.item(i) case final f? when f.type.startsWith('image/')) f,
    ];
    if (pictures.isEmpty) return;
    e.preventDefault();
    for (final f in pictures) {
      f.arrayBuffer().toDart.then((b) => take(b.toDart.asUint8List())).ignore();
    }
  }).toJS;
  document.addEventListener('paste', listener);
  return () => document.removeEventListener('paste', listener);
}

/// Text lässt sich weiter in Textfelder ziehen, hier zählen nur Dateien.
bool _hasFiles(DragEvent e) => e.dataTransfer?.types.toDart.any((t) => t.toDart == 'Files') ?? false;

/// Ohne das öffnet der Browser eine Datei, die neben einen Chat fällt, und die App ist weg.
/// Gehört vor jedes [onDroppedFiles], denn das hebt die Sperre für seinen Bereich wieder auf.
void claimDrops() {
  final claim = ((DragEvent e) {
    if (!_hasFiles(e)) return;
    e.preventDefault();
    e.dataTransfer!.dropEffect = 'none';
  }).toJS;
  document.addEventListener('dragover', claim);
  document.addEventListener('drop', claim);
}

/// Meldet Dateien, die ins Fenster gezogen werden. [over] sagt, ob sie an dieser Stelle fallen dürfen, nach [out]
/// sind sie wieder weg. [take] bekommt die abgelegten, ohne Ordner. Das Ergebnis beendet es.
void Function() onDroppedFiles(
    {required bool Function(double x, double y) over,
    required void Function() out,
    required void Function(List<LocalFile> files, {required bool folders}) take}) {
  bool fits(DragEvent e) => _hasFiles(e) && over(e.clientX.toDouble(), e.clientY.toDouble());
  final move = ((DragEvent e) {
    if (!fits(e)) return;
    e.preventDefault();
    e.dataTransfer!.dropEffect = 'copy';
  }).toJS;
  final leave = ((DragEvent e) {
    // Sonst wechselt nur das Element unter dem Mauszeiger.
    if (e.relatedTarget == null) out();
  }).toJS;
  final drop = ((DragEvent e) {
    final wanted = fits(e);
    out();
    if (!wanted) return;
    e.preventDefault();
    final files = <LocalFile>[], items = e.dataTransfer!.items;
    var folders = false;
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      if (item.kind != 'file') continue;
      if (item.webkitGetAsEntry()?.isDirectory ?? false) {
        folders = true;
      } else if (item.getAsFile() case final f?) {
        files.add(_local(f));
      }
    }
    take(files, folders: folders);
  }).toJS;
  document.addEventListener('dragover', move);
  document.addEventListener('dragleave', leave);
  document.addEventListener('drop', drop);
  return () {
    document.removeEventListener('dragover', move);
    document.removeEventListener('dragleave', leave);
    document.removeEventListener('drop', drop);
  };
}

ShareData _data(String name, String mime, Uint8List bytes) =>
    ShareData(files: [File([bytes.toJS].toJS, name, FilePropertyBag(type: mime))].toJS);

/// Kennt der Browser ein Teilen-Menü für diese Art Datei? Firefox und Chrome unter Linux haben keines.
bool canShare(String mime) {
  final navigator = window.navigator;
  // Der Name muss zur Art passen, sonst lehnt Chrome die Probe ab.
  final name = 'a.${mime.split('/').last}';
  return navigator.has('canShare') && navigator.canShare(_data(name, mime, Uint8List(1)));
}

/// Öffnet das Teilen-Menü. Abbrechen ist kein Fehler.
Future<void> share(String name, String mime, Uint8List bytes) async {
  try {
    await window.navigator.share(_data(name, mime, bytes)).toDart;
  } catch (e) {
    if (!'$e'.contains('AbortError')) rethrow;
  }
}

/// Macht Daten im Speicher unter einer Adresse abspielbar, bis [dropUrl] sie freigibt.
String objectUrl(Uint8List bytes, String mime) => URL.createObjectURL(Blob([bytes.toJS].toJS, BlobPropertyBag(type: mime)));
void dropUrl(String url) => URL.revokeObjectURL(url);

/// Fragt den Browser nach der Position. Ohne Erlaubnis oder Empfang kommt null.
Future<({double lat, double lon, double? accuracy})?> position() {
  final done = Completer<({double lat, double lon, double? accuracy})?>();
  window.navigator.geolocation.getCurrentPosition(
      ((GeolocationPosition p) => done.complete(
          (lat: p.coords.latitude, lon: p.coords.longitude, accuracy: p.coords.accuracy))).toJS,
      ((GeolocationPositionError _) => done.complete(null)).toJS,
      PositionOptions(enableHighAccuracy: true, timeout: 15000, maximumAge: 60000));
  return done.future;
}
