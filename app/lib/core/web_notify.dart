import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart';

Future<bool> askPermission() async => (await Notification.requestPermission().toDart).toDart == 'granted';

void show(String tag, String title, String body, void Function() onClick, {Uint8List? picture}) {
  if (Notification.permission != 'granted') return;
  final own = picture == null ? null : URL.createObjectURL(Blob([picture.toJS].toJS));
  final n = Notification(title, NotificationOptions(body: body, tag: tag, icon: own ?? 'icons/Icon-192.png'));
  // Der Browser lädt das Bild erst nach dem Anzeigen.
  if (own != null) Timer(const Duration(minutes: 1), () => URL.revokeObjectURL(own));
  n.onclick = ((Event _) {
    window.focus();
    n.close();
    onClick();
  }).toJS;
}
