import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:matrix/matrix.dart' hide Device;
import 'package:material_ui/material_ui.dart';

import '../api.dart';
import '../core/device.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/outbox.dart';
import '../core/poll.dart';
import '../core/saved_files.dart';
import '../parts.dart';
import 'voice.dart';

/// Zuletzt gebrauchte Dateien. Was am längsten niemand wollte, fällt zuerst heraus,
/// sobald es zu viele sind oder sie zusammen zu viel Speicher brauchen.
class RecentFiles {
  RecentFiles({this.count = 60, this.bytes = 64 << 20});
  final int count, bytes;

  /// Das zuletzt Gebrauchte steht hinten.
  final _all = <String, ({Future<MatrixFile> file, int size})>{};

  Iterable<String> get keys => _all.keys;

  Future<MatrixFile> get(String key, Future<MatrixFile> Function() load) {
    if (_all.remove(key) case final known?) {
      _all[key] = known;
      return known.file;
    }
    final file = load();
    _all[key] = (file: file, size: 0);
    bool current() => identical(_all[key]?.file, file);
    file.then<void>((f) {
      if (!current()) return;
      _all[key] = (file: file, size: f.bytes.length);
      _trim(key);
    }, onError: (Object _) {
      if (current()) _all.remove(key);
    });
    _trim(key);
    return file;
  }

  void _trim(String keep) {
    var sum = _all.values.fold<int>(0, (n, x) => n + x.size);
    for (final MapEntry(:key, :value) in _all.entries.toList()) {
      if (_all.length <= count && sum <= bytes) return;
      // Was noch lädt, gibt keinen Speicher frei und würde nur doppelt geladen.
      if (key == keep || sum > bytes && _all.length <= count && value.size == 0) continue;
      _all.remove(key);
      sum -= value.size;
    }
  }

  void forget(bool Function(String key) which) => _all.removeWhere((k, _) => which(k));
}

final _files = RecentFiles();

/// Lädt und entschlüsselt einen Anhang, je Nachricht nur einmal.
Future<MatrixFile> loadAttachment(Event e, {bool thumbnail = false}) => _files.get('${e.eventId}$thumbnail',
    () => e.status.isSent ? e.downloadAndDecryptAttachment(getThumbnail: thumbnail) : _loadPending(e));

/// Was noch nicht verschickt ist, liegt nur auf dem Gerät. Fehlt es dort, würde das SDK
/// beim Laden gleich die ganze Nachricht löschen.
Future<MatrixFile> _loadPending(Event e) async {
  final id = e.transactionId;
  final bytes = id == null ? null : await e.room.client.database.getFile(pendingFile(id));
  // Weitergeleitetes und Sticker aus der Sammlung liegen schon auf dem Server.
  if (bytes == null && e.hasAttachment) {
    return Event(
            content: e.content,
            type: e.type,
            eventId: EventId(e.eventId),
            senderId: UserId(e.senderId),
            originServerTs: e.originServerTs,
            room: e.room)
        .downloadAndDecryptAttachment();
  }
  if (bytes == null) throw StateError('File is gone');
  return MatrixFile(
      bytes: bytes, name: e.content.tryGet<String>('filename') ?? e.text, mimeType: e.attachmentMimetype);
}

/// Hat einen Anhang. Vor dem Hochladen fehlt dessen Adresse noch.
bool hasFile(Event e) =>
    e.hasAttachment ||
    !e.status.isSent &&
        (e.type == EventTypes.Sticker ||
            e.type == EventTypes.Message &&
                const {MessageTypes.Image, MessageTypes.Video, MessageTypes.Audio, MessageTypes.File}
                    .contains(e.messageType));

void forgetAttachment(Event e) => _files.forget((k) => k.startsWith(e.eventId));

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

/// Liefert false, wenn jemand beim Speicherort abgebrochen hat.
Future<bool> saveAttachment(BuildContext context, Event e) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final f = await loadAttachment(e);
    if (kIsWeb) {
      // Im Browser gibt es kein Abbrechen.
      await FilePicker.saveFile(fileName: f.name, bytes: f.bytes);
      return true;
    }
    final file = _isFile(e);
    final uri = await Device.instance.saveFile(f.name, f.mimeType, f.bytes, keep: file);
    if (uri != null && file) SavedFiles.of[e.room.client]?.add(e.eventId, uri);
    return uri != null;
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(tr('The file couldn\'t be loaded.'))));
    return true;
  }
}

/// Wird als Datei zum Antippen gezeigt, siehe [_FileView]. Alles andere öffnet die App selbst.
bool _isFile(Event e) =>
    !const {MessageTypes.Image, MessageTypes.Sticker, MessageTypes.Audio, MessageTypes.Video}.contains(e.messageType);

/// Manche Netzwerke, etwa WhatsApp und Discord, verschicken GIFs als stummes Video. Die Bridges kennzeichnen sie.
bool isGifVideo(Event e) => e.messageType == MessageTypes.Video && e.infoMap['fi.mau.gif'] == true;

/// Öffnet einen Anhang, der schon gespeichert ist. Sonst oder wenn er inzwischen gelöscht wurde, wird er gespeichert.
/// Im Browser geht ein PDF in einem neuen Tab auf, alles andere wird heruntergeladen.
Future<void> openAttachment(BuildContext context, Event e) async {
  final messenger = ScaffoldMessenger.of(context);
  if (Device.instance.canView(e.attachmentMimetype)) {
    try {
      if (await Device.instance.viewPdf(() async => (await loadAttachment(e)).bytes)) return;
    } catch (x, s) {
      Logs().e('File could not be shown', x, s);
      messenger.showSnackBar(SnackBar(content: Text(tr('The file couldn\'t be loaded.'))));
      return;
    }
  }
  final opening = await SavedFiles.of[e.room.client]?.open(e.eventId, e.attachmentMimetype);
  switch (opening) {
    case FileOpening.opened:
      return;
    case FileOpening.noApp:
      messenger.showSnackBar(SnackBar(content: Text(tr('No app on this device can open this file.'))));
    case FileOpening.gone || null:
      if (context.mounted) await saveAttachment(context, e);
  }
}

/// Lädt die Bridge einen Sticker nach, kommt er als normales Bild an. Zu erkennen ist er am Format.
bool isStickerImage(Event e) =>
    e.messageType == MessageTypes.Sticker ||
    e.messageType == MessageTypes.Image &&
        e.attachmentMimetype == 'image/webp' &&
        (e.infoMap.tryGet<num>('w') ?? 999) <= 190 &&
        (e.infoMap.tryGet<num>('h') ?? 999) <= 190;

/// Eine Bildunterschrift steht im Text, wenn der Dateiname getrennt vorliegt.
String? captionOf(Event e) {
  final name = e.content.tryGet<String>('filename');
  // [Event.text] statt body: body erfindet einen Fehlertext, wenn nichts dabei steht.
  final text = e.text;
  return name != null && name != text && text.isNotEmpty ? text : null;
}

/// Manche Netzwerke schicken nur winzige Vorschaubilder mit, die im Verlauf
/// verwaschen aussehen. Dann lieber gleich das Original. Bei Videos wäre das
/// der ganze Film. Die Vorschau eines GIFs ist ein Standbild.
bool useThumbnail(Event e) {
  if (!e.hasThumbnail || e.attachmentMimetype == 'image/gif') return false;
  if (e.messageType == MessageTypes.Video) return true;
  final w = e.thumbnailInfoMap.tryGet<num>('w') ?? 0, h = e.thumbnailInfoMap.tryGet<num>('h') ?? 0;
  return w == 0 || h == 0 || (w > h ? w : h) >= 480;
}

/// Sticker, Sprachnachrichten und Dateien. Fotos und Videos zeigt gallery.dart.
class MediaContent extends StatelessWidget {
  const MediaContent({super.key, required this.event, required this.color});
  final Event event;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final type = event.messageType;
    return switch (type) {
      MessageTypes.Image || MessageTypes.Sticker => _StickerView(event),
      MessageTypes.Audio => VoiceView(event, color),
      _ => _FileView(event, color),
    };
  }
}

class _StickerView extends StatefulWidget {
  const _StickerView(this.event);
  final Event event;
  @override
  State<_StickerView> createState() => _StickerViewState();
}

class _StickerViewState extends State<_StickerView> {
  // Die Vorschau eines Stickers ist ein Standbild, bewegt ist nur die ganze Datei.
  late Future<MatrixFile> _file = loadAttachment(widget.event);

  Widget _broken() => Center(
      child: IconButton(
          tooltip: tr('Load again'),
          onPressed: () {
            forgetAttachment(widget.event);
            setState(() => _file = loadAttachment(widget.event));
          },
          icon: const Icon(Icons.refresh)));

  @override
  Widget build(BuildContext context) {
    const width = 160.0;
    final w = widget.event.infoMap.tryGet<num>('w')?.toDouble() ?? 0;
    final h = widget.event.infoMap.tryGet<num>('h')?.toDouble() ?? 0;
    return Semantics(
      image: true,
      label: tr('Sticker'),
      child: SizedBox(
        width: width,
        child: AspectRatio(
          aspectRatio: (w > 0 && h > 0 ? w / h : 1).clamp(0.6, 2.2).toDouble(),
          child: FutureBuilder(
            future: _file,
            builder: (context, d) => d.hasError
                ? _broken()
                : !d.hasData
                    ? const Center(child: Busy())
                    : Image.memory(d.data!.bytes,
                        cacheWidth: (width * MediaQuery.devicePixelRatioOf(context)).round(),
                        fit: BoxFit.contain,
                        gaplessPlayback: true,
                        errorBuilder: (_, _, _) => _broken()),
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

class _FileView extends StatefulWidget {
  const _FileView(this.event, this.color);
  final Event event;
  final Color color;
  @override
  State<_FileView> createState() => _FileViewState();
}

class _FileViewState extends State<_FileView> {
  late final _saved = SavedFiles.of[widget.event.room.client];

  @override
  void initState() {
    super.initState();
    _saved?.check(widget.event.eventId).ignore();
  }

  @override
  void didUpdateWidget(_FileView old) {
    super.didUpdateWidget(old);
    if (old.event.eventId != widget.event.eventId) _saved?.check(widget.event.eventId).ignore();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final _FileView(:event, :color) = widget;
    final size = event.infoMap.tryGet<int>('size');
    return InkWell(
      onTap: () => openAttachment(context, event),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.description_outlined, color: color, size: 32),
          const SizedBox(width: 12),
          Flexible(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(event.content.tryGet<String>('filename') ?? (event.text.isEmpty ? tr('File') : event.text),
                maxLines: 2, overflow: TextOverflow.ellipsis, style: t.bodyLarge?.copyWith(color: color)),
            ListenableBuilder(
                listenable: Listenable.merge([_saved]),
                builder: (_, _) => Text(
                    [
                      if (size != null) fileSize(size),
                      (_saved?.has(event.eventId) ?? false) || Device.instance.canView(event.attachmentMimetype)
                          ? tr('tap to open')
                          : tr('tap to save'),
                    ].join(', '),
                    style: t.bodySmall?.copyWith(color: color))),
          ])),
        ]),
      ),
    );
  }
}

class PollContent extends StatefulWidget {
  const PollContent({super.key, required this.event, required this.poll, required this.timeline, required this.color});
  final Event event;
  final Poll poll;
  final Timeline timeline;
  final Color color;
  @override
  State<PollContent> createState() => _PollContentState();
}

class _PollContentState extends State<PollContent> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(PollContent old) {
    super.didUpdateWidget(old);
    if (old.timeline != widget.timeline) _load();
  }

  /// Stimmen können weit nach der Umfrage kommen und sind dann noch nicht geladen.
  void _load() {
    final e = widget.event;
    _count();
    if (e.status.isSent) widget.timeline.fetchAggregatedEvents(EventId(e.eventId), RelationshipTypes.reference).ignore();
  }

  /// Stand laut Netzwerk, falls es die Stimmen nicht einzeln meldet.
  PollCounts? _counts;

  /// Die eigene Stimme, bis das Netzwerk sie mitzählt.
  Set<String>? _voted;

  Future<void> _count({bool refresh = false}) async {
    final e = widget.event;
    final counts = await PollCounter.of[e.room.client]?.count(e, refresh: refresh);
    if (counts == null || !mounted || e.eventId != widget.event.eventId) return;
    setState(() {
      _counts = counts;
      if (refresh) _voted = null;
    });
  }

  Future<void> _vote(Set<String> answers) async {
    final messenger = ScaffoldMessenger.of(context);
    if (_counts != null) setState(() => _voted = answers);
    try {
      await widget.event.vote(answers);
      if (_counts == null) return;
      // Die Bridge reicht die Stimme erst noch weiter.
      await Future<void>.delayed(const Duration(seconds: 2));
      if (mounted) await _count(refresh: true);
    } catch (e, s) {
      if (mounted) setState(() => _voted = null);
      Logs().w('Vote could not be sent', e, s);
      messenger.showSnackBar(SnackBar(content: Text(tr('Your vote wasn\'t sent.'))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final poll = widget.poll, color = widget.color;
    final result = PollResult(widget.event, widget.timeline);
    final soft = t.bodySmall?.copyWith(color: color.withValues(alpha: 0.75));
    final counts = _counts;
    final ended = result.ended || (counts?.closed ?? false);
    final chosen = _voted ?? counts?.mine ?? result.mine;
    final voters = counts?.voters ?? result.voters;
    final open = !ended && widget.event.canVote;

    Widget answer(({String id, String text}) a) {
      final mine = chosen.contains(a.id), votes = counts?.votes[a.id] ?? (counts == null ? result.votes(a.id) : 0);
      final next = open ? poll.toggle(chosen, a.id) : null;
      return InkWell(
          onTap: next == null ? null : () => _vote(next),
          child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Icon(mine ? Icons.check_circle : Icons.radio_button_unchecked,
                    color: color, size: 20, semanticLabel: mine ? tr('selected') : null),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 5, children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
                    Expanded(child: Text(a.text, style: t.bodyLarge?.copyWith(color: color))),
                    Text('$votes', style: t.bodyMedium?.copyWith(color: color)),
                  ]),
                  // Die Zahl daneben sagt dem Screenreader schon alles.
                  ExcludeSemantics(
                      child: LinearProgressIndicator(
                          value: voters == 0 ? 0 : votes / voters,
                          minHeight: 5,
                          stopIndicatorRadius: 0,
                          borderRadius: BorderRadius.circular(3),
                          color: color.withValues(alpha: 0.7),
                          backgroundColor: color.withValues(alpha: 0.12))),
                ])),
              ])));
    }

    return SizedBox(
      width: 280,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(poll.question, style: t.titleMediumStrong?.copyWith(color: color)),
        if (ended)
          Text(tr('Poll ended'), style: soft)
        else if (open)
          Text(poll.most == 1 ? tr('Select one answer') : tr('Select one or more answers'), style: soft),
        for (final a in poll.answers) answer(a),
        if (result.failed)
          Text(tr('Your vote wasn\'t sent.'), style: soft?.copyWith(color: Theme.of(context).colorScheme.error)),
      ]),
    );
  }
}
