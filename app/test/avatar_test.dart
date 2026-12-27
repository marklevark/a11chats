import 'dart:typed_data';

import 'package:a11chats/chats/avatar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart';
// ignore: implementation_imports
import 'package:matrix/matrix_api_lite/generated/fixed_model.dart' show FileResponse;

void main() {
  final small = img.encodePng(img.Image(width: 8, height: 8)), full = img.encodePng(img.Image(width: 60, height: 90));

  Future<void> show(WidgetTester t, Client client, Uri? uri) => t.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: ZoomableAvatar(client: client, name: 'Anna', uri: uri, size: 104)))));

  Uint8List shown(WidgetTester t) => (t
          .widget<Image>(find.descendant(of: find.byType(AvatarViewer), matching: find.byType(Image)))
          .image as MemoryImage)
      .bytes;

  testWidgets('Profilbild öffnet sich groß im Original und lässt sich vergrößern', (t) async {
    await show(t, _Media(small, full), Uri.parse('mxc://example.org/one'));
    await t.pumpAndSettle();
    await t.tap(find.byType(ZoomableAvatar));
    await t.pumpAndSettle();
    expect(find.text('Anna'), findsOneWidget);
    expect(shown(t), full);

    final view = find.byType(InteractiveViewer), centre = t.getCenter(view);
    final a = await t.startGesture(centre - const Offset(20, 0)), b = await t.startGesture(centre + const Offset(20, 0));
    for (var i = 0; i < 5; i++) {
      await a.moveBy(const Offset(-20, 0));
      await b.moveBy(const Offset(20, 0));
      await t.pump();
    }
    await a.up();
    await b.up();
    await t.pumpAndSettle();
    final child = find.descendant(of: view, matching: find.byType(Image));
    expect(t.getRect(child).width, greaterThan(t.getSize(view).width * 1.5));

    await t.tap(find.byType(BackButton));
    await t.pumpAndSettle();
    expect(find.byType(AvatarViewer), findsNothing);
  });

  testWidgets('Lädt das Original nicht, bleibt das kleine Bild', (t) async {
    await show(t, _Media(small, null), Uri.parse('mxc://example.org/two'));
    await t.pumpAndSettle();
    await t.tap(find.byType(ZoomableAvatar));
    await t.pumpAndSettle();
    expect(shown(t), small);
  });

  testWidgets('Ohne Profilbild öffnet sich nichts', (t) async {
    await show(t, _Media(small, full), null);
    await t.tap(find.byType(ZoomableAvatar), warnIfMissed: false);
    await t.pumpAndSettle();
    expect(find.byType(AvatarViewer), findsNothing);
  });
}

class _Media extends Client {
  _Media(this.small, this.full) : super('test', database: _NoDatabase());
  final Uint8List small;
  final Uint8List? full;
  @override
  Future<FileResponse> getContentThumbnail(String serverName, String mediaId, int width, int height,
          {Method? method, bool? allowRemote, int? timeoutMs, bool? allowRedirect, bool? animated}) async =>
      FileResponse(contentType: 'image/png', data: small);
  @override
  Future<FileResponse> getContent(String serverName, String mediaId,
          {bool? allowRemote, int? timeoutMs, bool? allowRedirect}) async =>
      full == null ? throw Exception('weg') : FileResponse(contentType: 'image/png', data: full!);
}

class _NoDatabase implements DatabaseApi {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
