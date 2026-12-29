import 'dart:typed_data';

Future<bool> askPermission() async => false;
void show(String tag, String title, String body, void Function() onClick, {Uint8List? picture}) {}
void close(String tag) {}
void closeAll() {}
void claimRightClick() {}
void Function() onPastedPicture(bool Function() wanted, void Function(Uint8List) take) => () {};
Future<({double lat, double lon, double? accuracy})?> position() async => null;
bool canShare(String mime) => false;
Future<void> share(String name, String mime, Uint8List bytes) async {}
