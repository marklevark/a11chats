import 'dart:typed_data';

import 'package:a11chats/chats/avatar.dart';
import 'package:a11chats/chats/avatar_preview.dart';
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

  testWidgets('Vorschau zeigt sofort das kleine Bild, dann das Original, und ein Tipp öffnet es groß', (t) async {
    final client = _Media(small, full), uri = Uri.parse('mxc://example.org/three');
    Uint8List inPreview() => (t
            .widget<Image>(find.descendant(of: find.byType(AvatarPreview), matching: find.byType(Image)))
            .image as MemoryImage)
        .bytes;

    await loadAvatar(client, uri);
    await t.pumpWidget(MaterialApp(
        home: Scaffold(body: AvatarPreview(client: client, name: 'Anna', avatar: uri, contact: Future.value()))));
    expect(inPreview(), small, reason: 'schon im ersten Bild');
    await t.pumpAndSettle();
    expect(inPreview(), full);
    await t.tapAt(t.getCenter(find.byType(Image)));
    await t.pumpAndSettle();
    expect(shown(t), full);
    expect(client.loaded, 1, reason: 'das Original wird nicht noch einmal geladen');
  });

  test('Was der Server nicht hat, wird nicht bei jedem Aufbau neu angefragt', () async {
    final client = _Media(small, null)..missing = true, uri = Uri.parse('mxc://example.org/missing');
    for (var i = 0; i < 5; i++) {
      expect(await loadAvatar(client, uri), isNull);
    }
    expect(client.asked, 1);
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
  int loaded = 0, asked = 0;
  bool missing = false;
  @override
  Future<FileResponse> getContentThumbnail(String serverName, String mediaId, int width, int height,
          {Method? method, bool? allowRemote, int? timeoutMs, bool? allowRedirect, bool? animated}) async {
    asked++;
    if (missing) throw MatrixException.fromJson({'errcode': 'M_NOT_FOUND', 'error': 'weg'});
    return FileResponse(contentType: 'image/png', data: small);
  }

  @override
  Future<FileResponse> getContent(String serverName, String mediaId,
          {bool? allowRemote, int? timeoutMs, bool? allowRedirect}) async {
    loaded++;
    return full == null ? throw Exception('weg') : FileResponse(contentType: 'image/png', data: full!);
  }
}

class _NoDatabase implements DatabaseApi {
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
