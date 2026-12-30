import 'dart:typed_data';

Future<bool> askPermission() async => false;
void onNotification(void Function(String tag, String action, String text) clicked) {}
Future<void> takeClick() async {}
Future<void> show(String tag, String title, String body, {Uint8List? picture, String? reply, String? read}) async {}
Future<List<String>> shown() async => const [];
Future<void> close(String tag) async {}
Future<void> closeAll() async {}
void reload() {}
void claimRightClick() {}
void Function() onPastedPicture(bool Function() wanted, void Function(Uint8List) take) => () {};
String objectUrl(Uint8List bytes, String mime) => throw UnsupportedError('Only in the browser');
void dropUrl(String url) {}
Future<({double lat, double lon, double? accuracy})?> position() async => null;
bool canShare(String mime) => false;
Future<void> share(String name, String mime, Uint8List bytes) async {}
