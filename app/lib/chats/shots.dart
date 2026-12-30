import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/files.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import '../core/networks.dart';
import '../core/outbox.dart';
import '../parts.dart';
import 'image_editor.dart';

/// Ein Foto oder Video aus der Kamera, das noch nicht verschickt ist.
class Shot {
  Shot.photo(PhotoEdit this.photo)
      : path = null,
        mime = null,
        still = null,
        length = Duration.zero;
  Shot.video(String this.path, {this.mime, this.still, required this.length}) : photo = null;

  final PhotoEdit? photo;

  /// Datei des Videos, im Browser eine Adresse im Speicher.
  final String? path;
  final String? mime;
  final Uint8List? still;
  final Duration length;
  final caption = TextEditingController();

  /// Größe des Videos, sobald der Spieler sie kennt.
  Size? size;

  bool get changed =>
      path != null || caption.text.trim().isNotEmpty || (photo?.marks.isNotEmpty ?? false) || (photo?.turns ?? 0) != 0;

  /// Liest die Aufnahme zum Senden. Die Datei eines Videos ist danach weg.
  Future<({MatrixFile file, MatrixImageFile? thumbnail})> take() async {
    if (photo case final p?) return (file: await p.render(), thumbnail: null);
    final bytes = kIsWeb ? await http.readBytes(Uri.parse(path!)) : await takeFile(path!);
    // Der Browser hängt den Codec an.
    final type = (mime ?? 'video/mp4').split(';').first;
    final MatrixImageFile? thumbnail;
    if (still case final s?) {
      final size = await imageSize(s);
      thumbnail = MatrixImageFile(
          bytes: s, name: 'video.jpg', mimeType: 'image/jpeg', width: size['w'], height: size['h']);
    } else {
      thumbnail = null;
    }
    return (
      file: MatrixVideoFile(
          bytes: bytes,
          name: 'video.${type.split('/').last}',
          mimeType: type,
          width: size?.width.round() ?? thumbnail?.width,
          height: size?.height.round() ?? thumbnail?.height,
          duration: length.inMilliseconds),
      thumbnail: thumbnail,
    );
  }

  /// Erst aufrufen, wenn die Aufnahme nirgends mehr zu sehen ist.
  void discard() {
    photo?.dispose();
    caption.dispose();
    if (path case final p?) dropFile(p).ignore();
  }
}

/// Verschickt Aufnahmen im Hintergrund, in ihrer Reihenfolge. [gone] ist fertig, sobald
/// die Kamera nicht mehr zu sehen ist. Liefert false, wenn etwas liegen blieb.
Future<bool> sendShots(Outbox outbox, Room room, List<Shot> shots, {Event? inReplyTo, required Future<void> gone}) async {
  final sent = <Future<bool>>[];
  var lost = false;
  await outbox.during(() async {
    final texts = [for (final s in shots) s.caption.text.trim()];
    for (final (i, shot) in shots.indexed) {
      try {
        final (:file, :thumbnail) = await shot.take();
        if (file.bytes.length > uploadLimit) throw StateError('Too large');
        final text = texts[i], inside = text.isNotEmpty && room.canCaption(file.msgType, text.length);
        final m = outbox.file(room, file,
            inReplyTo: sent.isEmpty ? inReplyTo : null,
            extraContent: inside ? {'body': text} : null,
            thumbnail: thumbnail);
        sent.add(m.sent);
        await m.shown;
        if (text.isNotEmpty && !inside) sent.add(outbox.text(room, text).sent);
      } catch (e, s) {
        Logs().e('Capture could not be sent', e, s);
        lost = true;
      }
      gone.then((_) => shot.discard()).ignore();
    }
  });
  return !(await Future.wait(sent)).contains(false) && !lost;
}

Future<bool> confirmDiscard(BuildContext context, int count) async =>
    await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
              title: Text(count == 1 ? tr('Discard this capture?') : tr('Discard {0} captures?', [count])),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tr('Cancel'))),
                TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tr('Discard'))),
              ],
            )) ??
    false;

/// Kleines Bild einer Aufnahme, so wie sie gerade bearbeitet ist.
class ShotThumb extends StatelessWidget {
  const ShotThumb(this.shot, {super.key});
  final Shot shot;
  @override
  Widget build(BuildContext context) => ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: ColoredBox(
          color: Colors.white12,
          child: Stack(fit: StackFit.expand, children: [
            if (shot.photo case final p?) PhotoThumb(p),
            if (shot.still case final s?) Image.memory(s, fit: BoxFit.cover, cacheWidth: 160),
            if (shot.path != null) const Center(child: Icon(Icons.play_arrow_rounded, color: Colors.white)),
          ])));
}

/// Helle Zeichen auf Schwarz, oben und unten am Bildschirm.
const darkBars = SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    statusBarBrightness: Brightness.dark,
    systemNavigationBarColor: Colors.black,
    systemNavigationBarContrastEnforced: false,
    systemNavigationBarIconBrightness: Brightness.light);

enum After { send, more, discard }

/// Vorschau vor dem Senden: ansehen, bearbeiten, beschriften, weitere aufnehmen.
class ShotsPage extends StatefulWidget {
  const ShotsPage({super.key, required this.shots, required this.title, this.start = 0});

  /// Wird direkt geändert, wenn man einzelne Aufnahmen entfernt.
  final List<Shot> shots;
  final String title;
  final int start;

  /// Jedes Foto liegt entpackt im Speicher.
  static const most = 10;

  @override
  State<ShotsPage> createState() => _ShotsPageState();
}

class _ShotsPageState extends State<ShotsPage> {
  late int _at = widget.start;
  Tool _tool = Tool.none;
  Color _color = markColors.first;

  List<Shot> get _shots => widget.shots;
  Shot get _shot => _shots[_at];

  Future<void> _discard() async {
    if ((_shots.length > 1 || _shot.changed) && !await confirmDiscard(context, _shots.length)) return;
    if (mounted) Navigator.pop(context, After.discard);
  }

  void _remove() {
    final shot = _shot;
    setState(() {
      _shots.removeAt(_at);
      if (_at == _shots.length) _at--;
      _tool = Tool.none;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => shot.discard());
  }

  void _show(int i) => i == _at
      ? _remove()
      : setState(() {
          _at = i;
          _tool = Tool.none;
        });

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: false,
      onPopInvokedWithResult: (popped, _) => popped
          ? null
          // Zurück beendet erst das Werkzeug.
          : _tool != Tool.none
              ? setState(() => _tool = Tool.none)
              : _discard(),
      child: ListenableBuilder(
          listenable: Listenable.merge([_shot.photo]),
          builder: (context, _) => _page(context)));

  Widget _page(BuildContext context) {
    final photo = _shot.photo;
    return Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
            systemOverlayStyle: darkBars,
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            leading: IconButton(tooltip: tr('Discard'), onPressed: _discard, icon: const Icon(Icons.close)),
            actions: photo == null
                ? null
                : editorTools(context, photo, _tool, _color,
                    enabled: true,
                    // Noch einmal getippt legt man das Werkzeug weg.
                    onTool: (t) => setState(() => _tool = t == _tool ? Tool.none : t))),
        body: SafeArea(
            child: Column(children: [
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: photo != null
                      ? PhotoCanvas(photo, key: ObjectKey(_shot), tool: _tool, color: _color)
                      : _VideoPreview(_shot, key: ObjectKey(_shot)))),
          if (_tool == Tool.draw)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: SizedBox(height: 48, child: ColorRow(_color, (c) => setState(() => _color = c)))),
          if (_shots.length > 1) _strip(),
          _caption(context),
        ])));
  }

  Widget _strip() => SizedBox(
      height: 64,
      child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          children: [
            for (final (i, s) in _shots.indexed)
              Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Semantics(
                      button: true,
                      selected: i == _at,
                      label: i == _at
                          ? tr('Remove')
                          : tr('{0} of {1}', [i + 1, _shots.length]),
                      excludeSemantics: true,
                      child: GestureDetector(
                          onTap: () => _show(i),
                          child: Container(
                              width: 56,
                              foregroundDecoration: BoxDecoration(
                                  color: i == _at ? Colors.black45 : null,
                                  borderRadius: BorderRadius.circular(10),
                                  border: i == _at ? Border.all(color: Colors.white, width: 2) : null),
                              child: Stack(fit: StackFit.expand, children: [
                                ShotThumb(s),
                                if (i == _at) const Icon(Icons.delete_outline, color: Colors.white),
                              ]))))),
          ]));

  Widget _caption(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          if (_shots.length < ShotsPage.most)
            Padding(
                padding: const EdgeInsets.all(2),
                child: IconButton(
                    tooltip: tr('Add another'),
                    color: Colors.white,
                    onPressed: () => Navigator.pop(context, After.more),
                    icon: const Icon(Icons.add_a_photo_outlined))),
          Expanded(
              child: TextField(
                  key: ObjectKey(_shot),
                  controller: _shot.caption,
                  minLines: 1,
                  maxLines: 4,
                  cursorColor: Colors.white,
                  style: const TextStyle(color: Colors.white),
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                      hintText: tr('Add a message'),
                      hintStyle: const TextStyle(color: Colors.white60),
                      filled: true,
                      fillColor: Colors.white12,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(26), borderSide: BorderSide.none)))),
          const SizedBox(width: 6),
          SizedBox.square(
              dimension: 52,
              child: IconButton.filled(
                  tooltip: tr('Send'),
                  onPressed: _shots.any((s) => s.photo?.failed ?? false) ? null : () => Navigator.pop(context, After.send),
                  icon: const Icon(Icons.send_rounded))),
        ]),
        const SizedBox(height: 4),
        Text(tr('Send to {0}', [widget.title]),
            maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 13)),
      ]));
}

/// Spielt ein gerade aufgenommenes Video ab.
class _VideoPreview extends StatefulWidget {
  const _VideoPreview(this.shot, {super.key});
  final Shot shot;
  @override
  State<_VideoPreview> createState() => _VideoPreviewState();
}

class _VideoPreviewState extends State<_VideoPreview> {
  // Die Einstellungen gelten sonst weiter vom letzten GIF, und Musik liefe neben dem Video.
  late final _player = kIsWeb
      ? VideoPlayerController.networkUrl(Uri.parse(widget.shot.path!), videoPlayerOptions: VideoPlayerOptions())
      : VideoPlayerController.file(File(widget.shot.path!), videoPlayerOptions: VideoPlayerOptions());
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _player.initialize().then((_) {
      widget.shot.size = _player.value.size;
      if (mounted) setState(() {});
    }).catchError((Object e, StackTrace s) {
      Logs().w('Video cannot be previewed', e, s);
      if (mounted) setState(() => _failed = true);
    });
  }

  @override
  void dispose() {
    _player.dispose();
    super.dispose();
  }

  void _toggle() {
    final v = _player.value;
    if (!v.isInitialized) return;
    if (v.isPlaying) {
      _player.pause();
      return;
    }
    if (v.isCompleted) _player.seekTo(Duration.zero);
    _player.play();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: _player,
      builder: (context, v, _) => Column(children: [
            Expanded(
                child: Semantics(
                    button: true,
                    label: v.isPlaying ? tr('Pause') : tr('Play'),
                    child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _toggle,
                        child: Stack(alignment: Alignment.center, children: [
                          if (v.isInitialized)
                            AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(_player))
                          else if (widget.shot.still case final s?)
                            Image.memory(s, fit: BoxFit.contain),
                          if (_failed)
                            Text(tr('The preview can\'t be played, but the video can be sent.'),
                                textAlign: TextAlign.center, style: const TextStyle(color: Colors.white))
                          else if (!v.isInitialized)
                            const Busy()
                          else if (!v.isPlaying)
                            const IgnorePointer(
                                child: CircleAvatar(
                                    radius: 32,
                                    backgroundColor: Colors.black54,
                                    foregroundColor: Colors.white,
                                    child: Icon(Icons.play_arrow_rounded, size: 40))),
                        ])))),
            const SizedBox(height: 8),
            Row(spacing: 12, children: [
              Expanded(
                  child: v.isInitialized
                      ? VideoProgressIndicator(_player,
                          allowScrubbing: true,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          colors: const VideoProgressColors(playedColor: Colors.white, backgroundColor: Colors.white24))
                      : const SizedBox()),
              Text(duration(widget.shot.length), style: const TextStyle(color: Colors.white)),
            ]),
          ]));
}
