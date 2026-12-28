import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:a11chats/chats/bubble.dart';
import 'package:a11chats/chats/voice.dart';
import 'package:a11chats/theme.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
// ignore: depend_on_referenced_packages
import 'package:just_audio_platform_interface/just_audio_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:matrix/matrix.dart' hide Visibility;
// ignore: implementation_imports
import 'package:matrix/src/models/timeline_chunk.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Ordner für Bilder der Oberfläche, zum Ansehen beim Entwickeln.
final _shots = Platform.environment['A11_SHOTS'];

void main() {
  test('Balken: auf den lautesten bezogen, bei jeder Anzahl', () {
    expect(voiceBars([0, 50, 100, 25], 4), [0, 0.5, 1, 0.25]);
    expect(voiceBars([0, 50, 100, 25], 2), [0.5, 1]);
    expect(voiceBars([10, 20], 4), [0.5, 0.5, 1, 1]);
    expect(voiceBars([], 3), [0, 0, 0]);
    expect(voiceBars([0, 0], 3), [0, 0, 0]);
  });

  test('Eigene Aufnahme: 64 Werte bis 1024, auch bei Stille und ganz kurz', () {
    final w = voiceWaveform([double.negativeInfinity, -50, -25, 0]);
    expect(w, hasLength(64));
    expect(w.first, 0);
    expect(w[40], 512);
    expect(w.last, 1024);
    expect(voiceWaveform([]), List.filled(64, 0));
  });

  testWidgets('Tempo wechseln, abspielen, spulen, am Ende zurück auf Anfang', (t) async {
    t.view.physicalSize = const Size(720, 1100);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await initializeDateFormatting();
    if (_shots != null) {
      final fonts = '${File(Platform.resolvedExecutable).parent.parent.parent.parent.path}/artifacts/material_fonts';
      for (final (family, file) in [('Roboto', 'Roboto-Regular.ttf'), ('MaterialIcons', 'MaterialIcons-Regular.otf')]) {
        final bytes = File('$fonts/$file').readAsBytesSync();
        await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
      }
    }
    SharedPreferences.setMockInitialValues({'look': 'black'});
    for (final name in ['com.ryanheise.audio_session', 'com.ryanheise.android_audio_manager']) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
    final audio = JustAudioPlatform.instance = _Audio();
    final theme = ThemeSettings(await SharedPreferences.getInstance());
    final client = Client('test', database: _Files())..userID = UserId('@me:example.org');
    final room = Room(id: RoomId('!a:example.org'), client: client);
    Event voice(String id, String from, {bool wave = true}) => Event(
        content: {
          'msgtype': 'm.audio',
          'body': 'Sprachnachricht.ogg',
          'url': 'mxc://example.org/$id',
          'info': {'duration': 649000, 'size': 3, 'mimetype': 'audio/ogg'},
          'org.matrix.msc3245.voice': <String, Object?>{},
          'org.matrix.msc1767.audio': {
            'duration': 649000,
            if (wave) 'waveform': [for (var i = 0; i < 64; i++) (500 + 500 * math.sin(i * 1.7) * math.cos(i / 5)).round()],
          },
        },
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: UserId(from),
        status: EventStatus.synced,
        originServerTs: DateTime(2026, 10, 8, 12),
        room: room);
    final all = [voice('a', '@x:example.org'), voice('b', '@me:example.org'), voice('c', '@x:example.org', wave: false)];
    final timeline = Timeline(room: room, chunk: TimelineChunk(events: all));
    addTearDown(timeline.cancelSubscriptions);
    final shot = GlobalKey();
    Widget app(Brightness b) => RepaintBoundary(
        key: shot,
        child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: theme.theme(b),
            home: Scaffold(
                backgroundColor: theme.chatBackground(theme.theme(b).colorScheme),
                body: ListView(children: [
                  for (final e in all)
                    MessageBubble(
                        event: e,
                        timeline: timeline,
                        receipts: ReadReceipts(timeline),
                        theme: theme,
                        first: true,
                        showName: false,
                        transcript: e.eventId == 'b' ? 'Hallo, das ist der Text der Nachricht.' : null,
                        onWording: e.eventId == 'b' ? () {} : null,
                        onReply: () {},
                        onActions: () {},
                        onOpen: () {},
                        onReact: (_, _) {}),
                ]))));
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> save(String name) async {
      if (_shots == null) return;
      await t.runAsync(() async {
        final image = await (shot.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: 2);
        final png = await image.toByteData(format: ui.ImageByteFormat.png);
        await File('$_shots/$name.png').writeAsBytes(png!.buffer.asUint8List());
      });
    }

    await t.pumpWidget(app(Brightness.dark));
    await settle();
    expect(find.text('10:49'), findsNWidgets(3));
    expect(find.text('1×'), findsNWidgets(3));

    // Vor dem Abspielen eine Stelle wählen. Das lädt noch nichts.
    final slider = find.byType(Slider).first;
    await t.tapAt(t.getCenter(slider));
    await settle();
    expect(find.text('5:24'), findsOneWidget);
    expect(audio.players, isEmpty);

    await t.tap(find.text('1×').first);
    await settle();
    expect(find.text('1.25×'), findsNWidgets(3), reason: 'gilt für alle');
    await t.tap(find.byTooltip('Play').first);
    await settle();
    final player = audio.players.single;
    expect(player.speed, 1.25);
    expect(player.position.inSeconds, closeTo(324, 2));
    expect(find.byTooltip('Pause'), findsOneWidget);
    await save('voice_dark');

    for (final (label, speed) in [('1.5×', 1.5), ('2×', 2.0), ('1×', 1.0), ('1.25×', 1.25)]) {
      await t.tap(find.byWidgetPredicate((w) => w is Text && (w.data ?? '').endsWith('×')).first);
      await settle();
      expect(find.text(label), findsNWidgets(3));
      expect(player.speed, speed);
    }
    expect((await SharedPreferences.getInstance()).getDouble('voiceSpeed'), 1.25);

    // Ziehen spult und wischt nicht zum Antworten.
    await t.drag(slider, const Offset(-40, 0));
    await settle();
    expect(player.position.inSeconds, inInclusiveRange(60, 320));

    player.send(ProcessingStateMessage.completed);
    await settle();
    expect(player.position, Duration.zero);
    expect(find.byTooltip('Pause'), findsNothing);
    expect(find.text('0:00'), findsNWidgets(3));

    await t.pumpWidget(app(Brightness.light));
    await settle();
    await save('voice_light');

    // Schmales Telefon mit großer Schrift
    t.view.physicalSize = const Size(640, 1100);
    t.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await settle();
    await save('voice_large');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await settle();
  });
}

class _Audio extends JustAudioPlatform {
  final players = <_Player>[];
  @override
  Future<AudioPlayerPlatform> init(InitRequest request) async {
    final p = _Player(request.id);
    players.add(p);
    return p;
  }

  @override
  Future<DisposePlayerResponse> disposePlayer(DisposePlayerRequest request) async => DisposePlayerResponse();
}

class _Player extends AudioPlayerPlatform {
  _Player(super.id);
  final _events = StreamController<PlaybackEventMessage>.broadcast();
  double speed = 1;
  Duration position = Duration.zero;

  void send(ProcessingStateMessage state) => _events.add(PlaybackEventMessage(
      processingState: state,
      updateTime: DateTime.now(),
      updatePosition: position,
      bufferedPosition: position,
      duration: const Duration(seconds: 649),
      icyMetadata: null,
      currentIndex: 0,
      androidAudioSessionId: null));

  @override
  Stream<PlaybackEventMessage> get playbackEventMessageStream => _events.stream;
  @override
  Future<LoadResponse> load(LoadRequest request) async {
    send(ProcessingStateMessage.ready);
    return LoadResponse(duration: const Duration(seconds: 649));
  }

  @override
  Future<PlayResponse> play(PlayRequest request) async => PlayResponse();
  @override
  Future<PauseResponse> pause(PauseRequest request) async => PauseResponse();
  @override
  Future<SeekResponse> seek(SeekRequest request) async {
    position = request.position ?? Duration.zero;
    send(ProcessingStateMessage.ready);
    return SeekResponse();
  }

  @override
  Future<SetSpeedResponse> setSpeed(SetSpeedRequest request) async {
    speed = request.speed;
    return SetSpeedResponse();
  }

  @override
  Future<SetVolumeResponse> setVolume(SetVolumeRequest request) async => SetVolumeResponse();
  @override
  Future<SetPitchResponse> setPitch(SetPitchRequest request) async => SetPitchResponse();
  @override
  Future<SetSkipSilenceResponse> setSkipSilence(SetSkipSilenceRequest request) async => SetSkipSilenceResponse();
  @override
  Future<SetLoopModeResponse> setLoopMode(SetLoopModeRequest request) async => SetLoopModeResponse();
  @override
  Future<SetShuffleModeResponse> setShuffleMode(SetShuffleModeRequest request) async => SetShuffleModeResponse();
  @override
  Future<SetShuffleOrderResponse> setShuffleOrder(SetShuffleOrderRequest request) async => SetShuffleOrderResponse();
  @override
  Future<SetAndroidAudioAttributesResponse> setAndroidAudioAttributes(SetAndroidAudioAttributesRequest request) async =>
      SetAndroidAudioAttributesResponse();
  @override
  Future<DisposeResponse> dispose(DisposeRequest request) async => DisposeResponse();
}

class _Files implements DatabaseApi {
  @override
  int get maxFileSize => 1 << 20;
  @override
  Future<Uint8List?> getFile(Uri mxcUri) async => Uint8List(3);
  @override
  dynamic noSuchMethod(Invocation i) => null;
}
