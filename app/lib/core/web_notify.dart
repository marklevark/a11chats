import 'dart:js_interop';

import 'package:web/web.dart';

Future<bool> askPermission() async => (await Notification.requestPermission().toDart).toDart == 'granted';

void show(String tag, String title, String body, void Function() onClick) {
  if (Notification.permission != 'granted') return;
  final n = Notification(title, NotificationOptions(body: body, tag: tag, icon: 'icons/Icon-192.png'));
  n.onclick = ((Event _) {
    window.focus();
    n.close();
    onClick();
  }).toJS;
}
