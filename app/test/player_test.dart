import 'dart:async';
import 'dart:io';

import 'package:a11chats/chats/gallery.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/chats/player.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Videos and GIFs inside the app. The player itself is simulated.
void main() {
  late Room room;
  setUpAll(() async {
    await initializeDateFormatting();
    room = Room(id: RoomId('!a:example.org'), client: Client('test', database: _Files())..userID = UserId('@me:example.org'));
  });

  Event media(String id, String type, Map<String, Object?> info) => Event(
      content: {'msgtype': type, 'body': id, 'filename': id, 'url': 'mxc://example.org/$id', 'info': info},
      type: EventTypes.Message,
      eventId: EventId(id),
      senderId: UserId('@me:example.org'),
      status: EventStatus.synced,
      originServerTs: DateTime(2026, 10, 8, 12),
      room: room);
  Event video(String id, [Map<String, Object?> info = const {}]) =>
      media(id, 'm.video', {'w': 400, 'h': 300, 'mimetype': 'video/mp4', 'size': 1000, ...info});

  test('Only marked videos of moderate size loop in the chat', () {
    expect(isLooping(video('a')), isFalse);
    expect(isLooping(video('a', {'fi.mau.gif': true})), isTrue);
    expect(isLooping(video('a', {'fi.mau.gif': true, 'size': 50 << 20})), isFalse);
    expect(isLooping(media('a', 'm.image', {'fi.mau.gif': true})), isFalse);
  });

  test('Videos count as pictures without a still image too, GIF files show the moving original', () {
    expect(isVisual(video('a')), isTrue);
    final gif = {'mimetype': 'image/gif', 'thumbnail_url': 'mxc://example.org/t', 'thumbnail_info': {'w': 600, 'h': 600}};
    expect(useThumbnail(media('a', 'm.image', gif)), isFalse);
    expect(useThumbnail(media('a', 'm.image', {...gif, 'mimetype': 'image/jpeg'})), isTrue);
  });

  // One for all tests, like in the app.
  final temp = Directory.systemTemp.createTempSync('player_test');
  tearDownAll(() => temp.deleteSync(recursive: true));
  late _Player player;
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('plugins.flutter.io/path_provider'), (_) async => temp.path);
    VideoPlayerPlatform.instance = player = _Player();
  });
  List<String> files() => [for (final f in temp.listSync(recursive: true).whereType<File>()) f.path];

  Widget viewer(List<Event> events) => MaterialApp(
      home: MediaViewer(
          events: events,
          start: 0,
          display: (e) => e,
          actions: (_) => const [],
          onForward: (_) async {},
          canReply: (_) => false,
          onReply: (_, _) async => true,
          canReact: (_) => false,
          reactions: (_) => const {},
          onReact: (_, _) async {},
          older: (_) async => const []));

  Future<void> settle(WidgetTester t) async {
    // Every step with a real file takes a round of its own.
    for (var i = 0; i < 40; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 5)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('The tapped video starts by itself, the next one waits, a failure can be retried', (t) async {
    player.broken = true;
    await t.pumpWidget(viewer([video('one'), video('two')]));
    await settle(t);
    // Playing fails here, so the tapped one must have tried and failed.
    expect(find.byTooltip('Load again').hitTestable(), findsOneWidget);
    await t.tap(find.byTooltip('Load again').hitTestable());
    await settle(t);
    expect(find.byTooltip('Load again').hitTestable(), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await settle(t);
    expect(find.byTooltip('Play').hitTestable(), findsOneWidget);
  });

  testWidgets('A GIF that cannot play stays a picture that can be opened', (t) async {
    player.broken = true;
    var opened = 0;
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(children: [
      MediaFrame(event: video('gif', {'fi.mau.gif': true}), radius: 8, onOpen: () => opened++),
      const SizedBox(height: 3000),
    ]))));
    await settle(t);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    await t.tap(find.byType(MediaFrame));
    expect(opened, 1);
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await settle(t);
    expect(t.takeException(), isNull);
  });

  testWidgets('A video plays with sound, pauses when swiped away and leaves no file behind', (t) async {
    await t.pumpWidget(viewer([video('one'), video('two')]));
    await settle(t);
    expect(player.playing, {1}, reason: 'only the tapped one');
    expect(player.volume[1], isNot(0));
    expect(files(), hasLength(1));
    expect(find.byTooltip('Pause'), findsNothing, reason: 'nothing covers the playing video');
    await t.tapAt(t.getCenter(find.byType(PageView)));
    await settle(t);
    await t.tap(find.byTooltip('Pause'));
    await settle(t);
    expect(player.playing, isEmpty);
    await t.tap(find.byTooltip('Play').hitTestable());
    await settle(t);
    expect(player.playing, {1});
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await settle(t);
    expect(player.playing, isEmpty);
    await t.pumpWidget(const SizedBox());
    await settle(t);
    expect(player.open, isEmpty);
    expect(files(), isEmpty);
  });

  testWidgets('A GIF loops silently, only while it is on screen', (t) async {
    await t.pumpWidget(MaterialApp(
        home: Scaffold(
            body: ListView(scrollCacheExtent: const ScrollCacheExtent.pixels(5000), children: [
      MediaFrame(event: video('gif2', {'fi.mau.gif': true}), radius: 8, onOpen: () {}),
      const SizedBox(height: 3000),
    ]))));
    await settle(t);
    expect(player.playing, hasLength(1));
    final id = player.playing.single;
    expect((player.volume[id], player.looping[id]), (0, true));
    expect(find.byIcon(Icons.play_circle_outline), findsNothing);
    await t.drag(find.byType(ListView), const Offset(0, -2000));
    await settle(t);
    expect(player.open, isEmpty);
    expect(files(), isEmpty);
    await t.drag(find.byType(ListView), const Offset(0, 2500));
    await settle(t);
    expect(player.playing, hasLength(1));
    await t.pumpWidget(const SizedBox());
    await settle(t);
    expect(player.open, isEmpty);
  });
}

class _Player extends VideoPlayerPlatform {
  bool broken = false;
  int _next = 1;
  final open = <int>{}, playing = <int>{};
  final volume = <int, double>{}, looping = <int, bool>{};
  @override
  Future<void> init() async {}
  @override
  Future<void> setMixWithOthers(bool mix) async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    if (broken) throw PlatformException(code: 'broken');
    open.add(_next);
    return _next++;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int id) => (StreamController<VideoEvent>()
        ..add(VideoEvent(
            eventType: VideoEventType.initialized, duration: const Duration(seconds: 9), size: const Size(400, 300))))
      .stream;

  @override
  Future<void> play(int id) async => playing.add(id);
  @override
  Future<void> pause(int id) async => playing.remove(id);
  @override
  Future<void> setVolume(int id, double v) async => volume[id] = v;
  @override
  Future<void> setLooping(int id, bool on) async => looping[id] = on;
  @override
  Future<void> setPlaybackSpeed(int id, double speed) async {}
  @override
  Future<void> seekTo(int id, Duration to) async {}
  @override
  Future<Duration> getPosition(int id) async => Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox.expand();
  @override
  Future<void> dispose(int id) async {
    open.remove(id);
    playing.remove(id);
  }
}

class _Files extends Fake implements DatabaseApi {
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => Uint8List(8);
}
