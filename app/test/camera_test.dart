import 'dart:io';
import 'dart:ui' as ui;

import 'package:a11chats/chats/camera_page.dart';
import 'package:a11chats/chats/image_editor.dart';
import 'package:a11chats/chats/shots.dart';
// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_camera.dart';

/// Ordner für Bildschirmfotos der Kamera, nur zum Ansehen.
final _shots = Platform.environment['A11_SHOTS'];

void main() {
  late FakeCamera camera;
  late Directory folder;
  List<Shot>? result;
  var gallery = 0;
  final shot = GlobalKey();

  setUp(() {
    folder = Directory.systemTemp.createTempSync('a11-camera');
    camera = FakeCamera(folder, Uint8List.fromList(img.encodeJpg(img.Image(width: 300, height: 400)..clear(img.ColorRgb8(30, 90, 200)))));
    CameraPlatform.instance = camera;
    VideoPlayerPlatform.instance = FakePlayer();
    result = null;
    gallery = 0;
  });
  tearDown(() => folder.deleteSync(recursive: true));

  /// Dateien und Bilder brauchen echte Zeit.
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 8; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> save(WidgetTester t, String name) async {
    if (_shots == null) return;
    await t.runAsync(() async {
      final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$_shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
    });
  }

  Future<void> open(WidgetTester t, {bool photos = true, bool videos = true, String caption = ''}) async {
    t.view
      ..physicalSize = const Size(720, 1600)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            home: Builder(
                builder: (c) => TextButton(
                    onPressed: () async => result = await Navigator.of(c).push(MaterialPageRoute<List<Shot>>(
                        builder: (_) => CameraPage(
                            title: 'Anna', photos: photos, videos: videos, caption: caption, onGallery: () => gallery++))),
                    child: const Text('los'))))));
    await t.tap(find.text('los'));
    await settle(t);
  }

  late final shutter = find.bySemanticsLabel('Take a photo');
  final thumbs = find.descendant(of: find.byType(ShotsPage), matching: find.byType(ShotThumb));
  Future<void> photo(WidgetTester t) async {
    await t.tap(shutter);
    await settle(t);
  }

  testWidgets('Foto: Vorschau mit Beschriftung, die Kamera ist dabei aus, nichts bleibt liegen', (t) async {
    await open(t, caption: 'Schon getippt');
    expect(camera.opened.single.enableAudio, isFalse, reason: 'fürs Foto braucht es kein Mikrofon');
    await save(t, 'kamera');
    await photo(t);
    expect(find.byType(ShotsPage), findsOneWidget);
    expect(camera.running, 0);
    expect(camera.files, isEmpty);
    expect(find.text('Schon getippt'), findsOneWidget);
    await save(t, 'vorschau');
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    expect(find.byType(CameraPage), findsNothing);
    final s = result!.single;
    expect(s.caption.text, 'Schon getippt');
    final file = (await t.runAsync(s.take))!.file as MatrixImageFile;
    expect((file.mimeType, file.width, file.height), ('image/jpeg', 300, 400));
  });

  testWidgets('Text liegt auf dem Bild, lässt sich verschieben, ändern und zurücknehmen', (t) async {
    await open(t);
    await photo(t);
    await t.tap(find.byTooltip('Text'));
    await settle(t);
    await t.enterText(find.byType(TextField).last, 'XXXX');
    await t.tap(find.text('Done'));
    await settle(t);
    final edit = t.widget<PhotoCanvas>(find.byType(PhotoCanvas)).edit;
    final words = edit.marks.single as Words;
    expect(words.at, const Offset(150, 200));
    final area = find.bySemanticsLabel('Photo');
    await t.dragFrom(t.getCenter(area), const Offset(0, 100), touchSlopY: 0);
    await settle(t);
    // Das Bild ist 336 breit zu sehen, 100 auf dem Schirm sind darin gut 89.
    expect(words.at.dy, closeTo(200 + 100 * 300 / 336, 2));
    expect(words.at.dx, closeTo(150, 1));
    await save(t, 'text');
    final out = await t.runAsync(edit.render);
    final picture = img.decodeJpg(out!.bytes)!;
    bool red(int y) => [for (var x = 0; x < 300; x++) picture.getPixel(x, y)].any((p) => p.r > 180 && p.b < 120);
    expect(red(words.at.dy.round()), isTrue);
    expect(red(100), isFalse);
    // Antippen öffnet ihn wieder, leer heißt weg.
    await t.tapAt(t.getCenter(area) + const Offset(0, 100));
    await settle(t);
    await t.enterText(find.byType(TextField).last, '');
    await t.tap(find.text('Done'));
    await settle(t);
    expect(edit.marks, isEmpty);
  });

  testWidgets('Mehrere Aufnahmen: weitere machen, einzelne entfernen, Reihenfolge bleibt', (t) async {
    await open(t);
    await photo(t);
    await t.enterText(find.byType(TextField), 'eins');
    await t.tap(find.byTooltip('Add another'));
    await settle(t);
    expect(camera.running, 1);
    expect(find.byTooltip('Gallery'), findsNothing);
    await photo(t);
    await t.enterText(find.byType(TextField), 'zwei');
    await t.tap(find.byTooltip('Add another'));
    await settle(t);
    await photo(t);
    await save(t, 'mehrere');
    expect(thumbs, findsNWidgets(3));
    await t.tap(thumbs.at(1));
    await settle(t);
    expect(find.text('zwei'), findsOneWidget);
    await t.tap(thumbs.at(1));
    await settle(t);
    expect(thumbs, findsNWidgets(2));
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    expect([for (final s in result!) s.caption.text], ['eins', '']);
  });

  testWidgets('Verwerfen fragt nur, wenn etwas verloren ginge, und löscht die Dateien', (t) async {
    await open(t);
    await photo(t);
    await t.tap(find.byTooltip('Discard'));
    await settle(t);
    expect(find.byType(ShotsPage), findsNothing);
    await photo(t);
    await t.enterText(find.byType(TextField), 'Text');
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.text('Discard this capture?'), findsOneWidget);
    await t.tap(find.text('Discard'));
    await settle(t);
    expect(find.byType(ShotsPage), findsNothing);
    await t.binding.handlePopRoute();
    await settle(t);
    expect(find.byType(CameraPage), findsNothing);
    expect(result, isNull);
    expect(camera.running, 0);
  });

  testWidgets('Halten nimmt ein Video auf, Ziehen zoomt, danach ist wieder Foto dran', (t) async {
    await open(t);
    final g = await t.startGesture(t.getCenter(shutter));
    await t.pump(const Duration(milliseconds: 600));
    await settle(t);
    expect(camera.calls, contains('start'));
    expect((camera.opened.last.enableAudio, camera.opened.last.resolutionPreset), (true, ResolutionPreset.high));
    await g.moveBy(const Offset(0, -160));
    await t.pump();
    expect(camera.calls.last, 'zoom 3.0');
    // Die Dauer misst die echte Uhr.
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
    await t.pump(const Duration(milliseconds: 300));
    await save(t, 'aufnahme');
    await g.up();
    await settle(t);
    expect(find.byType(ShotsPage), findsOneWidget);
    expect(camera.files, hasLength(1));
    await save(t, 'video');
    await t.tap(find.byTooltip('Send'));
    await settle(t);
    final file = (await t.runAsync(result!.single.take))!.file as MatrixVideoFile;
    expect((file.mimeType, file.width, file.height), ('video/mp4', 720, 1280));
    expect(file.bytes, [1, 2, 3]);
    expect(file.duration, greaterThan(700));
    expect(camera.files, isEmpty);
  });

  testWidgets('Zu kurz gehalten: kein Video, die Datei ist weg, die Kamera wieder auf Foto', (t) async {
    await open(t);
    final g = await t.startGesture(t.getCenter(shutter));
    await t.pump(const Duration(milliseconds: 600));
    await g.up();
    await settle(t);
    await settle(t);
    expect(find.byType(ShotsPage), findsNothing);
    expect(camera.files, isEmpty);
    expect(camera.running, 1);
    expect(camera.opened.last.resolutionPreset, ResolutionPreset.ultraHigh);
  });

  testWidgets('Ohne Mikrofon entsteht das Video ohne Ton', (t) async {
    camera.microphone = false;
    await open(t);
    await t.tap(find.text('Video'));
    await settle(t);
    expect(camera.opened.last.enableAudio, isFalse);
    expect(find.textContaining('no sound'), findsOneWidget);
    await t.tap(find.bySemanticsLabel('Record a video'));
    await settle(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
    await t.tap(find.bySemanticsLabel('Stop recording'));
    await settle(t);
    expect(find.byType(ShotsPage), findsOneWidget);
  });

  testWidgets('Ohne Erlaubnis steht da, was fehlt, danach geht es ohne Neustart weiter', (t) async {
    camera.camera = false;
    await open(t);
    expect(find.text('Please allow access to the camera.'), findsOneWidget);
    expect(find.text('Open settings'), findsOneWidget);
    await save(t, 'verweigert');
    camera.camera = true;
    await t.tap(find.text('Try again'));
    await settle(t);
    expect(camera.running, 1);
    expect(find.text('Try again'), findsNothing);
  });

  testWidgets('Im Hintergrund ist die Kamera aus, eine laufende Aufnahme bleibt erhalten', (t) async {
    await open(t);
    void go(List<AppLifecycleState> states) => states.forEach(t.binding.handleAppLifecycleStateChanged);
    go([AppLifecycleState.inactive]);
    await settle(t);
    expect(camera.running, 1, reason: 'so meldet sich auch die Frage nach der Erlaubnis');
    go([AppLifecycleState.hidden, AppLifecycleState.paused]);
    await settle(t);
    expect(camera.running, 0);
    go([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await settle(t);
    expect(camera.running, 1);
    await t.tap(find.text('Video'));
    await settle(t);
    await t.tap(find.bySemanticsLabel('Record a video'));
    await settle(t);
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 700)));
    go([AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]);
    await settle(t);
    go([AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]);
    await settle(t);
    expect(find.byType(ShotsPage), findsOneWidget);
    expect(camera.running, 0);
  });

  testWidgets('Blitz, Kamerawechsel, Scharfstellen, Zoom und Galerie', (t) async {
    await open(t);
    await t.tap(find.byTooltip('Flash off'));
    await settle(t);
    await t.tap(find.byTooltip('Flash automatic'));
    await settle(t);
    expect(camera.calls, containsAllInOrder(['flash off', 'flash auto', 'flash always']));
    await t.tap(find.text('1×'));
    await settle(t);
    expect(find.text('2×'), findsOneWidget);
    await t.tapAt(const Offset(180, 250));
    await settle(t);
    expect(camera.calls, contains('focus'));
    await t.tap(find.byTooltip('Switch camera'));
    await settle(t);
    expect(camera.calls, containsAllInOrder(['close', 'open 1']));
    expect(find.byTooltip('Flash on'), findsNothing, reason: 'vorn gibt es keinen');
    await t.tap(find.byTooltip('Gallery'));
    await settle(t);
    expect(gallery, 1);
    expect(find.byType(CameraPage), findsNothing);
    await t.pump(const Duration(seconds: 3));
  });

  testWidgets('Spiegelverkehrte Fotos aus dem Browser werden gerade gerückt', (t) async {
    final half = img.Image(width: 40, height: 20)..clear(img.ColorRgb8(0, 0, 255));
    img.fillRect(half, x1: 0, y1: 0, x2: 19, y2: 19, color: img.ColorRgb8(255, 0, 0));
    final out = await t.runAsync(() => PhotoEdit(img.encodePng(half), mirrored: true).render());
    final picture = img.decodeJpg(out!.bytes)!;
    expect(picture.getPixel(5, 10).b, greaterThan(200));
    expect(picture.getPixel(35, 10).r, greaterThan(200));
  });

  testWidgets('Quer gehalten passt alles nebeneinander', (t) async {
    await open(t);
    t.view.physicalSize = const Size(1440, 640);
    await settle(t);
    await save(t, 'quer');
    expect(t.getCenter(shutter).dx, greaterThan(500));
    await photo(t);
    await t.tap(find.byTooltip('Add another'));
    await settle(t);
    await photo(t);
    await save(t, 'quer-vorschau');
    expect(find.byType(ShotsPage), findsOneWidget);
  });

  testWidgets('Nimmt das Netzwerk nur Fotos, gibt es kein Video', (t) async {
    await open(t, videos: false);
    expect(find.text('Video'), findsNothing);
    final g = await t.startGesture(t.getCenter(shutter));
    await t.pump(const Duration(milliseconds: 600));
    await settle(t);
    await g.up();
    await settle(t);
    expect(camera.calls, isNot(contains('start')));
  });
}
