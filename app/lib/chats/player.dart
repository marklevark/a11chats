import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import '../parts.dart';
import 'media.dart';

// Plays videos and GIFs inside the app. Added in this fork.

/// Networks like WhatsApp send GIFs as short silent videos, the bridge marks them.
/// Very large ones only play when opened.
bool isLooping(Event e) =>
    e.messageType == MessageTypes.Video &&
    e.infoMap['fi.mau.gif'] == true &&
    (e.infoMap.tryGet<num>('size') ?? 0) <= 16 << 20;

/// A player and the decrypted file behind it. The file only exists while the player does.
class _Playing {
  _Playing(this.player, this.file);
  final VideoPlayerController player;
  final File? file;
  static Directory? _folder;
  static Future<Directory>? _preparing;
  static int _count = 0;

  /// Whatever a crash left behind is removed the first time.
  static Future<Directory> _prepare() async {
    final d = Directory('${(await getTemporaryDirectory()).path}/playing');
    if (await d.exists()) await d.delete(recursive: true);
    return d.create(recursive: true);
  }

  static Future<_Playing> open(Event e, {required bool loop}) async {
    final f = await loadAttachment(e);
    // A looping GIF must not interrupt music.
    final options = VideoPlayerOptions(mixWithOthers: loop);
    final _Playing p;
    if (kIsWeb) {
      p = _Playing(
          VideoPlayerController.networkUrl(Uri.dataFromBytes(f.bytes, mimeType: f.mimeType), videoPlayerOptions: options),
          null);
    } else {
      final folder = _folder ??= await (_preparing ??= _prepare().whenComplete(() => _preparing = null));
      final file = File('${folder.path}/${_count++}');
      await file.writeAsBytes(f.bytes, flush: true);
      p = _Playing(VideoPlayerController.file(file, videoPlayerOptions: options), file);
    }
    try {
      await p.player.initialize();
      if (loop) {
        await p.player.setLooping(true);
        await p.player.setVolume(0);
      }
      return p;
    } catch (_) {
      // Without waiting: if no player could be created, dispose() never finishes.
      p.player.dispose().ignore();
      await p._delete();
      rethrow;
    }
  }

  Future<void> close() async {
    try {
      await player.dispose();
    } finally {
      await _delete();
    }
  }

  Future<void> _delete() async {
    try {
      await file?.delete();
    } on FileSystemException {
      // Already gone.
    }
  }
}

/// A GIF in the chat: plays silently while it is on screen, otherwise only [still] is shown.
class LoopingVideo extends StatefulWidget {
  const LoopingVideo(this.event, {super.key, required this.size, required this.still, required this.mark});
  final Event event;
  final Size size;
  final Widget still, mark;
  @override
  State<LoopingVideo> createState() => _LoopingVideoState();
}

class _LoopingVideoState extends State<LoopingVideo> {
  ScrollPosition? _position;
  Timer? _soon;
  _Playing? _playing;
  bool _visible = false, _allowed = true;

  /// Raised on every start and stop, so that a late download does not start anything.
  int _run = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (position != _position) {
      _position?.removeListener(_later);
      _position = position?..addListener(_later);
    }
    // Not behind another page, and not if the user turned animations off.
    _allowed = (ModalRoute.of(context)?.isCurrent ?? true) && !MediaQuery.disableAnimationsOf(context);
    _later();
  }

  bool _waiting = false;

  /// While scrolling, the list only moves after its position has changed.
  void _later() {
    if (_waiting) return;
    _waiting = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _waiting = false;
      _check();
    });
  }

  void _check() {
    if (!mounted) return;
    final visible = _allowed && _onScreen();
    if (visible == _visible) return;
    _visible = visible;
    _soon?.cancel();
    if (visible) {
      // Nothing loads for what only flies past while scrolling.
      _soon = Timer(const Duration(milliseconds: 200), () => unawaited(_start()));
    } else {
      _stop();
    }
  }

  bool _onScreen() {
    final box = context.findRenderObject(), view = Scrollable.maybeOf(context)?.context.findRenderObject();
    if (box is! RenderBox || !box.attached || !box.hasSize) return false;
    if (view is! RenderBox || !view.hasSize) return true;
    final top = box.localToGlobal(Offset.zero, ancestor: view).dy;
    return top < view.size.height && top + box.size.height > 0;
  }

  Future<void> _start() async {
    final run = ++_run;
    try {
      final p = await _Playing.open(widget.event, loop: true);
      if (!mounted || run != _run) return await p.close();
      setState(() => _playing = p);
      await p.player.play();
    } catch (e, s) {
      // The still image stays, tapping it opens the GIF.
      Logs().w('GIF cannot be played', e, s);
    }
  }

  void _stop() {
    _run++;
    final p = _playing;
    if (p == null) return;
    if (mounted) setState(() => _playing = null);
    // Only once nothing shows it anymore.
    WidgetsBinding.instance.addPostFrameCallback((_) => p.close().ignore());
  }

  @override
  void dispose() {
    _position?.removeListener(_later);
    _soon?.cancel();
    _run++;
    _playing?.close().ignore();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(alignment: Alignment.center, children: [
        widget.still,
        if (_playing case final p?)
          SizedBox.fromSize(
              size: widget.size,
              child: FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox.fromSize(size: p.player.value.size, child: VideoPlayer(p.player))))
        else
          widget.mark,
      ]);
}

/// A video in full screen. It is only downloaded once it is meant to play.
class FullVideo extends StatefulWidget {
  const FullVideo(this.event,
      {super.key, required this.start, required this.current, required this.controls, required this.still});
  final Event event;

  /// Play right away, because this very video was tapped.
  final bool start;

  /// Is this the page being looked at? All others pause.
  final bool current;

  /// Show pause and seek bar while playing too.
  final bool controls;
  final Widget still;
  @override
  State<FullVideo> createState() => _FullVideoState();
}

class _FullVideoState extends State<FullVideo> {
  late final bool _loop = isLooping(widget.event);
  _Playing? _playing;
  bool _loading = false, _failed = false;

  @override
  void initState() {
    super.initState();
    if (widget.start || _loop && widget.current) {
      _loading = true;
      unawaited(_load());
    }
  }

  @override
  void didUpdateWidget(FullVideo old) {
    super.didUpdateWidget(old);
    if (old.current == widget.current) return;
    if (!widget.current) {
      _playing?.player.pause().ignore();
    } else if (_loop) {
      if (_playing case final p?) {
        p.player.play().ignore();
      } else if (!_loading) {
        _loading = true;
        unawaited(_load());
      }
    }
  }

  Future<void> _open() async {
    if (_loading) return;
    setState(() => (_loading = true, _failed = false));
    await _load();
  }

  Future<void> _load() async {
    try {
      final p = await _Playing.open(widget.event, loop: _loop);
      if (!mounted) return await p.close();
      setState(() => (_playing = p, _loading = false));
      // Swiped on while it was loading.
      if (widget.current) await p.player.play();
    } catch (e, s) {
      Logs().w('Video cannot be played', e, s);
      forgetAttachment(widget.event);
      if (mounted) setState(() => (_loading = false, _failed = true));
    }
  }

  Future<void> _toggle() async {
    final p = _playing?.player;
    if (p == null) return _open();
    if (p.value.isPlaying) return p.pause();
    if (p.value.isCompleted) await p.seekTo(Duration.zero);
    await p.play();
  }

  @override
  void dispose() {
    _playing?.close().ignore();
    super.dispose();
  }

  Widget _button(IconData icon, String label) => IconButton(
      tooltip: label,
      iconSize: 44,
      padding: const EdgeInsets.all(12),
      style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
      onPressed: () => unawaited(_toggle()),
      icon: Icon(icon));

  @override
  Widget build(BuildContext context) {
    final p = _playing?.player;
    if (p == null) {
      return Stack(fit: StackFit.expand, children: [
        widget.still,
        Center(
            child: _loading
                ? const Busy()
                : Column(mainAxisSize: MainAxisSize.min, spacing: 12, children: [
                    if (_failed)
                      Text(tr('The file couldn\'t be loaded.'), style: const TextStyle(color: Colors.white)),
                    _failed
                        ? _button(Icons.refresh, tr('Load again'))
                        : _button(Icons.play_arrow_rounded, tr('Play')),
                  ])),
      ]);
    }
    return ValueListenableBuilder(
        valueListenable: p,
        builder: (context, v, _) => Stack(fit: StackFit.expand, children: [
              Center(child: AspectRatio(aspectRatio: v.aspectRatio, child: VideoPlayer(p))),
              if (!_loop && (widget.controls || !v.isPlaying)) ...[
                Center(
                    child: v.isPlaying
                        ? _button(Icons.pause_rounded, tr('Pause'))
                        : _button(Icons.play_arrow_rounded, tr('Play'))),
                // High enough to stay clear of the reply bar.
                Align(
                    alignment: const Alignment(0, 0.55),
                    child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 20),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                        child: Row(spacing: 12, children: [
                          Text(duration(v.position), style: const TextStyle(color: Colors.white)),
                          Expanded(
                              child: VideoProgressIndicator(p,
                                  allowScrubbing: true,
                                  padding: const EdgeInsets.symmetric(vertical: 18),
                                  colors: const VideoProgressColors(
                                      playedColor: Colors.white,
                                      bufferedColor: Colors.white38,
                                      backgroundColor: Colors.white24))),
                          Text(duration(v.duration), style: const TextStyle(color: Colors.white)),
                        ]))),
              ],
            ]));
  }
}
