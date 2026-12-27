import 'dart:async';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/format.dart' as f show duration;
import '../core/i18n.dart';

final _files = <String, Future<MatrixFile>>{};

/// Lädt und entschlüsselt einen Anhang, je Nachricht nur einmal.
Future<MatrixFile> loadAttachment(Event e, {bool thumbnail = false}) {
  final key = '${e.eventId}$thumbnail';
  if (_files.length > 60) _files.remove(_files.keys.first);
  return _files.putIfAbsent(key, () {
    final f = e.downloadAndDecryptAttachment(getThumbnail: thumbnail);
    f.then<void>((_) {}, onError: (Object _) => _files.remove(key));
    return f;
  });
}

void forgetAttachment(Event e) => _files.removeWhere((k, _) => k.startsWith(e.eventId));

/// Lädt ein Bild, das nicht selbst eine Nachricht ist. Für das SDK sieht es aus wie eine.
Future<Uint8List> loadContent(Room room, String id, Map<String, Object?> content) async => (await loadAttachment(Event(
        content: content,
        type: EventTypes.Message,
        eventId: EventId(id),
        senderId: room.client.userID!,
        originServerTs: DateTime.fromMillisecondsSinceEpoch(0),
        room: room)))
    .bytes;

/// Lädt einen gemerkten Sticker.
Future<Uint8List> loadStored(Client client, Map<String, dynamic> content) => loadContent(
    Room(id: RoomId('!sticker:local'), client: client),
    'sticker-${(content['file'] as Map?)?['url'] ?? content['url']}',
    content.cast<String, Object?>());

Future<void> saveAttachment(BuildContext context, Event e) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final f = await loadAttachment(e);
    await FilePicker.saveFile(fileName: f.name, bytes: f.bytes);
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(tr('The file couldn\'t be loaded.'))));
  }
}

/// Lädt die Bridge einen Sticker nach, kommt er als normales Bild an. Zu erkennen ist er am Format.
bool isStickerImage(Event e) =>
    e.messageType == MessageTypes.Sticker ||
    e.messageType == MessageTypes.Image &&
        e.attachmentMimetype == 'image/webp' &&
        (e.infoMap.tryGet<num>('w') ?? 999) <= 190 &&
        (e.infoMap.tryGet<num>('h') ?? 999) <= 190;

class MediaContent extends StatelessWidget {
  const MediaContent({super.key, required this.event, required this.color});
  final Event event;
  final Color color;

  /// Eine Bildunterschrift steht im Text, wenn der Dateiname getrennt vorliegt.
  String? get _caption {
    final name = event.content.tryGet<String>('filename');
    // [Event.text] statt body: body erfindet einen Fehlertext, wenn nichts dabei steht.
    final text = event.text;
    return name != null && name != text && text.isNotEmpty ? text : null;
  }

  @override
  Widget build(BuildContext context) {
    final type = event.messageType;
    final media = switch (type) {
      MessageTypes.Image || MessageTypes.Sticker => _ImageView(event, sticker: isStickerImage(event)),
      MessageTypes.Audio => _AudioView(event, color),
      _ => _FileView(event, color, video: type == MessageTypes.Video),
    };
    final caption = _caption;
    if (caption == null) return media;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      media,
      const SizedBox(height: 6),
      Text(caption, style: Theme.of(context).textTheme.bodyLarge?.copyWith(color: color)),
    ]);
  }
}

class _ImageView extends StatefulWidget {
  const _ImageView(this.event, {required this.sticker});
  final Event event;
  final bool sticker;
  @override
  State<_ImageView> createState() => _ImageViewState();
}

class _ImageViewState extends State<_ImageView> {
  // Die Vorschau eines Stickers ist ein Standbild, bewegt ist nur die ganze Datei.
  Future<MatrixFile> _load() => loadAttachment(widget.event, thumbnail: !widget.sticker && widget.event.hasThumbnail);
  late Future<MatrixFile> _file = _load();

  Widget _broken() => Center(
      child: IconButton(
          tooltip: tr('Load again'),
          onPressed: () {
            forgetAttachment(widget.event);
            setState(() => _file = _load());
          },
          icon: const Icon(Icons.refresh)));

  @override
  Widget build(BuildContext context) {
    final event = widget.event, sticker = widget.sticker;
    final w = event.infoMap.tryGet<num>('w')?.toDouble() ?? 0;
    final h = event.infoMap.tryGet<num>('h')?.toDouble() ?? 0;
    final width = sticker ? 160.0 : 260.0;
    final ratio = (w > 0 && h > 0 ? w / h : (sticker ? 1 : 4 / 3)).clamp(0.6, 2.2).toDouble();
    // Nur so groß entpacken, wie das Bild gezeigt wird. Fotos kommen oft in
    // voller Kameraauflösung, das kostet beim Scrollen viel Zeit und Speicher.
    // Ist ein Foto breiter als sein Rahmen, füllt es ihn in der Höhe und
    // braucht entsprechend mehr Breite.
    final wider = !sticker && w > 0 && h > 0 ? (w / h / ratio).clamp(1, 4) : 1;
    final decode = (width * wider * MediaQuery.devicePixelRatioOf(context)).round();
    return Semantics(
      image: true,
      label: sticker ? tr('Sticker') : tr('Photo'),
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: ratio,
          child: FutureBuilder(
            future: _file,
            builder: (context, d) {
              if (d.hasError) return _broken();
              if (!d.hasData) return const Center(child: CircularProgressIndicator());
              return GestureDetector(
                  onTap: sticker ? null : () => openImage(context, event, d.data!.bytes),
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(sticker ? 0 : 10),
                      child: Image.memory(d.data!.bytes,
                          cacheWidth: decode,
                          fit: sticker ? BoxFit.contain : BoxFit.cover,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => _broken())));
            },
          ),
        ),
      ),
    );
  }
}

/// Quadratische Vorschau für die Medienübersicht.
class MediaTile extends StatefulWidget {
  const MediaTile(this.event, {super.key, required this.onTap});
  final Event event;
  final VoidCallback onTap;
  @override
  State<MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<MediaTile> {
  bool get _video => widget.event.messageType == MessageTypes.Video;

  // Ohne Vorschaubild müsste für ein Standbild der ganze Film geladen werden.
  late final Future<MatrixFile>? _file =
      _video && !widget.event.hasThumbnail ? null : loadAttachment(widget.event, thumbnail: widget.event.hasThumbnail);

  @override
  Widget build(BuildContext context) => Semantics(
      button: true,
      label: '${_video ? tr('Video') : tr('Photo')}, ${dayLabel(widget.event.originServerTs)}',
      child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: InkWell(
              onTap: widget.onTap,
              child: Stack(fit: StackFit.expand, children: [
                FutureBuilder(
                    future: _file,
                    builder: (_, d) => d.data == null
                        ? d.hasError
                            ? const Icon(Icons.broken_image_outlined)
                            : const SizedBox()
                        : Ink.image(image: _small(context, d.data!.bytes), fit: BoxFit.cover)),
                if (_video) const Center(child: Icon(Icons.play_circle_outline, size: 34, color: Colors.white)),
              ]))));

  /// Die Kachel schneidet zu: die kürzere Seite muss sie ganz füllen.
  ImageProvider _small(BuildContext context, Uint8List bytes) {
    final side = (130 * MediaQuery.devicePixelRatioOf(context)).round();
    final info = widget.event.infoMap;
    final wide = (info.tryGet<num>('w') ?? 0) > (info.tryGet<num>('h') ?? 0);
    return ResizeImage(MemoryImage(bytes), width: wide ? null : side, height: wide ? side : null);
  }
}

void openImage(BuildContext context, Event event, Uint8List preview) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _FullImage(event, preview)));

class _FullImage extends StatelessWidget {
  const _FullImage(this.event, this.preview);
  final Event event;
  final Uint8List preview;
  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, actions: [
          IconButton(
              tooltip: tr('Save'),
              icon: const Icon(Icons.download_outlined),
              onPressed: () => saveAttachment(context, event)),
        ]),
        body: Center(
            child: InteractiveViewer(
                maxScale: 6,
                child: FutureBuilder(
                    future: loadAttachment(event),
                    builder: (_, d) =>
                        Image.memory(d.data?.bytes ?? preview, fit: BoxFit.contain, gaplessPlayback: true)))),
      );
}

class _FileView extends StatelessWidget {
  const _FileView(this.event, this.color, {required this.video});
  final Event event;
  final Color color;
  final bool video;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final size = event.infoMap.tryGet<int>('size');
    return InkWell(
      onTap: () => saveAttachment(context, event),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(video ? Icons.movie_outlined : Icons.description_outlined, color: color, size: 32),
          const SizedBox(width: 12),
          Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.content.tryGet<String>('filename') ?? (event.text.isEmpty ? tr('File') : event.text),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyLarge?.copyWith(color: color)),
            Text([if (size != null) fileSize(size), tr('tap to save')].join(', '),
                style: t.bodySmall?.copyWith(color: color)),
          ])),
        ]),
      ),
    );
  }
}

class _AudioView extends StatefulWidget {
  const _AudioView(this.event, this.color);
  final Event event;
  final Color color;
  @override
  State<_AudioView> createState() => _AudioViewState();
}

class _AudioViewState extends State<_AudioView> {
  static AudioPlayer? _current;
  AudioPlayer? _player;
  bool _loading = false;

  @override
  void dispose() {
    if (_current == _player) _current = null;
    _player?.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_loading) return;
    var p = _player;
    if (p == null) {
      setState(() => _loading = true);
      final fresh = AudioPlayer();
      try {
        final f = await loadAttachment(widget.event);
        // Als Daten-Adresse, damit die entschlüsselte Datei nicht auf der Platte landet.
        await fresh.setUrl(Uri.dataFromBytes(f.bytes, mimeType: f.mimeType).toString());
        p = fresh;
      } catch (_) {
        await fresh.dispose();
        if (mounted) {
          setState(() => _loading = false);
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(tr('The voice message can\'t be played.'))));
        }
        return;
      }
      if (!mounted) return unawaited(p.dispose());
      setState(() {
        _player = p;
        _loading = false;
      });
    }
    if (p.playing && p.processingState != ProcessingState.completed) return p.pause();
    if (_current != p) await _current?.pause();
    _current = p;
    if (p.processingState == ProcessingState.completed) await p.seek(Duration.zero);
    unawaited(p.play());
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    final info = Duration(milliseconds: widget.event.infoMap.tryGet<int>('duration') ?? 0);
    return StreamBuilder(
        stream: p?.positionStream,
        builder: (context, pos) => StreamBuilder(
            stream: p?.playerStateStream,
            builder: (context, state) {
              final total = p?.duration ?? info;
              final at = pos.data ?? Duration.zero;
              final playing = (state.data?.playing ?? false) && state.data?.processingState != ProcessingState.completed;
              return Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                    tooltip: playing ? tr('Pause') : tr('Play'),
                    color: widget.color,
                    onPressed: _toggle,
                    icon: _loading
                        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : Icon(playing ? Icons.pause : Icons.play_arrow)),
                SizedBox(
                    width: 150,
                    child: Slider(
                        value: total.inMilliseconds == 0
                            ? 0
                            : (at.inMilliseconds / total.inMilliseconds).clamp(0, 1).toDouble(),
                        onChanged: p == null ? null : (v) => p.seek(total * v))),
                Text(f.duration(at > Duration.zero ? at : total),
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(color: widget.color)),
              ]);
            }));
  }
}

class PollContent extends StatelessWidget {
  const PollContent({super.key, required this.event, required this.timeline, required this.color});
  final Event event;
  final Timeline timeline;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    if (event.type != PollEventContent.startType) return Text(event.text, style: t.bodyLarge?.copyWith(color: color));
    final poll = event.parsedPollEventContent.pollStartContent;
    final votes = event.getPollResponses(timeline);
    final mine = votes[event.room.client.userID!] ?? const <String>{};
    final ended = event.getPollHasBeenEnded(timeline);

    Future<void> vote(String id) async {
      final next = poll.maxSelections == 1
          ? {id}
          : mine.contains(id)
              ? ({...mine}..remove(id))
              : {...mine, id};
      if (next.length > poll.maxSelections) return;
      final messenger = ScaffoldMessenger.of(context);
      try {
        await event.answerPoll(next.toList());
      } catch (_) {
        messenger.showSnackBar(SnackBar(content: Text(tr('Your vote wasn\'t sent.'))));
      }
    }

    return SizedBox(
      width: 280,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(poll.question.mText, style: t.titleMedium?.copyWith(color: color)),
        for (final a in poll.answers)
          InkWell(
              // Vor dem Versand hat die Umfrage noch keine endgültige Kennung.
              onTap: ended || !event.status.isSent ? null : () => vote(a.id),
              child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    Icon(mine.contains(a.id) ? Icons.check_circle : Icons.radio_button_unchecked,
                        color: color, size: 20, semanticLabel: mine.contains(a.id) ? tr('selected') : null),
                    const SizedBox(width: 10),
                    Expanded(child: Text(a.mText, style: t.bodyLarge?.copyWith(color: color))),
                    Text('${votes.values.where((v) => v.contains(a.id)).length}',
                        style: t.bodyMedium?.copyWith(color: color)),
                  ]))),
        if (ended) Text(tr('Poll ended'), style: t.bodySmall?.copyWith(color: color)),
      ]),
    );
  }
}
