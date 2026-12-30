import 'dart:typed_data';

import 'package:a11chats/chats/gallery.dart';
import 'package:a11chats/chats/media.dart';
import 'package:a11chats/chats/player.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;

/// Videos and GIFs inside the app. There is no real player in tests, so this covers what happens around it.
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
    for (var i = 0; i < 6; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 40)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('The tapped video starts by itself, the next one waits, a failure can be retried', (t) async {
    await t.pumpWidget(viewer([video('one'), video('two')]));
    await settle(t);
    // Playing is impossible here, so the tapped one must have tried and failed.
    expect(find.byTooltip('Load again').hitTestable(), findsOneWidget);
    await t.tap(find.byTooltip('Load again').hitTestable());
    await settle(t);
    expect(find.byTooltip('Load again').hitTestable(), findsOneWidget);
    await t.fling(find.byType(PageView), const Offset(300, 0), 1500);
    await settle(t);
    expect(find.byTooltip('Play').hitTestable(), findsOneWidget);
  });

  testWidgets('A GIF that cannot play stays a picture that can be opened', (t) async {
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
}

class _Files extends Fake implements DatabaseApi {
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => Uint8List(8);
}
