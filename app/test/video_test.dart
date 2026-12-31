import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:a11chats/chats/gallery.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/chats/video.dart';
import 'package:a11chats/core/files.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:video_player/video_player.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

import 'fake_camera.dart';

/// Ordner für Bilder der Oberfläche, zum Ansehen beim Entwickeln.
final _shots = Platform.environment['A11_SHOTS'];

void main() {
  late Client client;
  late Room room;
  late Directory temp;
  late _Player player;
  final files = <String, Uint8List>{};
  final shot = GlobalKey();

  setUpAll(() async {
    await initializeDateFormatting();
    client = Client('test', database: _Files(files))..userID = UserId('@me:example.org');
    room = Room(id: RoomId('!a:example.org'), client: client);
  });

  setUp(() {
    temp = Directory.systemTemp.createTempSync('a11-video');
    VideoPlayerPlatform.instance = player = _Player();
    TestWidgetsFlutterBinding.ensureInitialized()
        .defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
  });
  tearDown(() => temp.deleteSync(recursive: true));

  Event media(String id, String mime, {bool gif = false, bool still = true}) {
    files['mxc://example.org/$id'] = Uint8List.fromList(id.codeUnits);
    files['mxc://example.org/$id-still'] =
        Uint8List.fromList(img.encodePng(img.Image(width: 90, height: 160)..clear(img.ColorRgb8(200, 90, 30))));
    return Event(
        content: {
          'msgtype': mime.startsWith('video') ? 'm.video' : 'm.image',
          'body': '$id.mp4',
          'url': 'mxc://example.org/$id',
          'info': {
            'w': 720,
            'h': 1280,
            'size': 2500000,
            'duration': 2000,
            'mimetype': mime,
            if (gif) 'fi.mau.gif': true,
            if (still) 'thumbnail_url': 'mxc://example.org/$id-still',
            if (still) 'thumbnail_info': {'mimetype': 'image/png', 'w': 720, 'h': 1280, 'size': 500},
          },
        },
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: UserId('@me:example.org'),
        status: EventStatus.synced,
        originServerTs: DateTime(2026, 10, 8, 12),
        room: room);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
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

  Future<void> show(WidgetTester t, Widget page, {bool still = false}) async {
    t.view
      ..physicalSize = const Size(800, 1700)
      ..devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            builder: (c, child) =>
                MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still), child: child!),
            home: page)));
    await settle(t);
  }

  Widget viewer(List<Event> events, {Future<void> Function(Event)? onForward}) => MediaViewer(
      events: events,
      start: 0,
      display: (e) => e,
      actions: (_) => const [],
      onForward: onForward ?? (_) async {},
      canReply: (_) => true,
      onReply: (_, _) async => true,
      canReact: (_) => false,
      reactions: (_) => const {},
      onReact: (_, _) async {},
      older: (_) async => const []);

  Widget frame(Event e) => Scaffold(body: ListView(children: [MediaFrame(event: e, radius: 12, onOpen: () {})]));

  /// Entfernt alles und wartet, bis auch die Dateien weg sind.
  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await settle(t);
  }

  testWidgets('Vollbild: Video spielt gleich mit Ton, lässt sich anhalten und spulen, nichts bleibt liegen', (t) async {
    await show(t, viewer([media('film', 'video/mp4')]));
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(player.plain, containsAllInOrder(['mix false', 'awake true', 'loop false', 'volume 1.0', 'play']));
    expect(temp.listSync(), hasLength(1));
    expect(find.byTooltip('Pause'), findsNothing, reason: 'zuerst ist nur das Video zu sehen');

    await t.tapAt(const Offset(200, 200));
    await settle(t);
    await save(t, 'video');
    await t.tap(find.byTooltip('Pause'));
    await settle(t);
    expect(player.calls.last, '1 pause');
    expect(find.byTooltip('Play'), findsOneWidget);

    await t.tap(find.byType(Slider));
    await settle(t);
    final at = int.parse(player.calls.lastWhere((c) => c.contains('seek')).split(' ').last);
    expect(at, closeTo(1000, 60));
    expect(player.calls.last, isNot('1 play'), reason: 'angehalten bleibt angehalten');

    await t.sendKeyEvent(LogicalKeyboardKey.space);
    await settle(t);
    expect(player.playing, {1});

    await close(t);
    expect(player.open, isEmpty);
    expect(temp.listSync(), isEmpty);
  });

  testWidgets('Vollbild: beim Blättern und unter einer anderen Seite spielt nichts weiter', (t) async {
    await show(
        t,
        Builder(
            builder: (c) => viewer([media('neu', 'video/mp4'), media('alt', 'video/mp4', still: false)],
                onForward: (_) => Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => const Scaffold())))));
    expect(player.playing, {1});
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await settle(t);
    expect(player.open, {2});
    expect(player.playing, {2});
    expect(temp.listSync(), hasLength(1));

    await t.tapAt(const Offset(200, 200));
    await settle(t);
    await t.tap(find.byTooltip('Forward'));
    await settle(t);
    await settle(t);
    expect(player.playing, isEmpty);
    await close(t);
    expect(temp.listSync(), isEmpty);
  });

  testWidgets('Vollbild: geht es nicht, lässt sich das Video speichern oder neu laden', (t) async {
    player.broken = true;
    await show(t, viewer([media('kaputt', 'video/x-msvideo')]));
    expect(find.text('The video can\'t be played.'), findsOneWidget);
    expect(find.text('Save video'), findsOneWidget);
    expect(temp.listSync(), isEmpty);
    await save(t, 'video_kaputt');
    player.broken = false;
    await t.tap(find.text('Load again'));
    await settle(t);
    expect(find.text('Save video'), findsNothing);
    expect(player.playing, {2});
    await close(t);
  });

  testWidgets('Im Verlauf: ein Video wartet, bis es geöffnet wird, auch ohne Standbild', (t) async {
    final blank = media('blank', 'video/mp4', still: false);
    expect(isVisual(blank), isTrue);
    await show(t, frame(blank));
    await save(t, 'video_ohne_bild');
    expect(find.byType(VideoMark), findsOneWidget);
    expect(find.textContaining('0:02'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await show(t, frame(media('ruhig', 'video/mp4')));
    expect(find.byType(VideoMark), findsOneWidget);
    expect(player.calls, isEmpty);
  });

  testWidgets('Im Verlauf: ein GIF als Video läuft stumm in Schleife', (t) async {
    await show(t, frame(media('gif', 'video/mp4', gif: true)));
    expect(find.byType(VideoPlayer), findsOneWidget);
    expect(find.byType(VideoMark), findsNothing);
    expect(player.plain, containsAllInOrder(['mix true', 'awake false', 'loop true', 'volume 0.0', 'play']));
    await close(t);
    expect(player.open, isEmpty);
    expect(temp.listSync(), isEmpty);
  });

  testWidgets('Im Verlauf: ohne Bewegung am Gerät und bei Fehlern bleibt das Standbild', (t) async {
    await show(t, frame(media('still', 'video/mp4', gif: true)), still: true);
    expect(player.calls, isEmpty);
    expect(find.byType(VideoMark), findsOneWidget);
    await close(t);
    player.broken = true;
    await show(t, frame(media('defekt', 'video/mp4', gif: true)));
    expect(find.byType(VideoMark), findsOneWidget);
    await close(t);
  });

  test('Bewegte GIFs kommen als Ganzes, ihre Vorschau ist ein Standbild', () {
    expect(useThumbnail(media('a', 'image/gif')), isFalse);
    expect(useThumbnail(media('b', 'image/jpeg')), isTrue);
    expect(isGifVideo(media('c', 'video/mp4', gif: true)), isTrue);
    expect(isGifVideo(media('d', 'video/mp4')), isFalse);
  });

  test('Beim Start verschwinden liegen gebliebene Videos, sonst nichts', () async {
    final clip = File(await clipPath())..createSync();
    final other = File('${temp.path}/clipboard.txt')..createSync();
    await clearCaptures();
    expect((clip.existsSync(), other.existsSync()), (false, true));
  });
}

/// Merkt sich je Spieler, was er tun sollte.
class _Player extends FakePlayer {
  final calls = <String>[];
  final open = <int>{}, playing = <int>{};
  bool broken = false;
  var _next = 0;

  /// Aufrufe ohne Nummer, solange es nur einen Spieler gibt.
  List<String> get plain => [for (final c in calls) c.replaceFirst(RegExp(r'^\d+ '), '')];

  @override
  Future<void> setMixWithOthers(bool mix) async => calls.add('mix $mix');
  @override
  Future<void> setPreventsDisplaySleepDuringVideoPlayback(int id, bool on) async => calls.add('$id awake $on');
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    expect(File.fromUri(Uri.parse(options.dataSource.uri!)).existsSync(), isTrue);
    open.add(++_next);
    return _next;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int id) =>
      broken ? Stream.error(PlatformException(code: 'x', message: 'x')) : super.videoEventsFor(id);
  @override
  Future<void> dispose(int id) async => (open.remove(id), playing.remove(id));
  @override
  Future<void> setLooping(int id, bool looping) async => calls.add('$id loop $looping');
  @override
  Future<void> setVolume(int id, double volume) async => calls.add('$id volume $volume');
  @override
  Future<void> play(int id) async {
    calls.add('$id play');
    playing.add(id);
  }

  @override
  Future<void> pause(int id) async {
    calls.add('$id pause');
    playing.remove(id);
  }

  @override
  Future<void> seekTo(int id, Duration position) async => calls.add('$id seek ${position.inMilliseconds}');
}

class _Files implements DatabaseApi {
  _Files(this.files);
  final Map<String, Uint8List> files;
  @override
  int get maxFileSize => 1 << 24;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => files['$mxcUri'];
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
