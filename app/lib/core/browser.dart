import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart';

// Was in der Web-App der Browser übernimmt. browser_stub.dart ist das Gegenstück für Android.

Future<bool> askPermission() async => (await Notification.requestPermission().toDart).toDart == 'granted';

/// Was gerade zu sehen ist, damit es sich wieder schließen lässt.
final _shown = <String, Notification>{};

void show(String tag, String title, String body, void Function() onClick, {Uint8List? picture}) {
  if (Notification.permission != 'granted') return;
  final own = picture == null ? null : URL.createObjectURL(Blob([picture.toJS].toJS));
  // Ohne renotify ersetzt eine weitere Nachricht im selben Chat die alte Meldung lautlos.
  final n = _shown[tag] = Notification(
      title, NotificationOptions(body: body, tag: tag, renotify: true, icon: own ?? 'icons/Icon-192.png'));
  // Der Browser lädt das Bild erst nach dem Anzeigen.
  if (own != null) Timer(const Duration(minutes: 1), () => URL.revokeObjectURL(own));
  n.onclick = ((Event _) {
    window.focus();
    close(tag);
    onClick();
  }).toJS;
}

void close(String tag) => _shown.remove(tag)?.close();

void closeAll() => [..._shown.keys].forEach(close);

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
