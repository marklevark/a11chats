import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../core/browser_stub.dart' if (dart.library.js_interop) '../core/browser.dart' as web;
import '../core/files.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import 'media.dart';

// Videos und GIFs abspielen. Den Rahmen im Verlauf und das Vollbild baut gallery.dart.

/// Ein geladenes Video, bereit zum Abspielen. Nach dem Ansehen gehört es mit [dispose] weggeräumt.
class LoadedVideo {
  LoadedVideo._(this.player, this._source);
  final VideoPlayerController player;

  /// Entschlüsselte Zwischendatei, im Browser eine Adresse im Speicher.
  final String _source;

  /// Mit [gif] läuft es stumm in Schleife, hält keine Musik an und den Bildschirm nicht wach.
  static Future<LoadedVideo> load(Event e, {bool gif = false}) async {
    final f = await loadAttachment(e);
    final options = VideoPlayerOptions(mixWithOthers: gif, preventsDisplaySleepDuringVideoPlayback: !gif);
    final LoadedVideo clip;
    if (kIsWeb) {
      final url = web.objectUrl(f.bytes, f.mimeType);
      clip = LoadedVideo._(VideoPlayerController.networkUrl(Uri.parse(url), videoPlayerOptions: options), url);
    } else {
      final file = File(await clipPath());
      clip = LoadedVideo._(VideoPlayerController.file(file, videoPlayerOptions: options), file.path);
    }
    try {
      if (!kIsWeb) await File(clip._source).writeAsBytes(f.bytes);
      await clip.player.initialize();
      // Kennt das Gerät nur das Tonformat, bleibt das Bild leer.
      if (clip.player.value.size.isEmpty) throw StateError('No picture');
      if (gif) {
        await clip.player.setLooping(true);
        await clip.player.setVolume(0);
      }
      return clip;
    } catch (_) {
      clip.dispose();
      rethrow;
    }
  }

  void dispose() {
    // Kam der Spieler nie zustande, wird sein dispose nicht fertig. Die Datei muss trotzdem weg.
    player.dispose().ignore();
    kIsWeb ? web.dropUrl(_source) : dropFile(_source).ignore();
  }
}

/// Zeichen dafür, dass sich hier ein Video abspielen lässt.
class VideoMark extends StatelessWidget {
  const VideoMark({super.key, required this.size});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Icon(Icons.play_circle_outline, size: size, color: Colors.white, shadows: videoShadow);
}

const videoShadow = [Shadow(blurRadius: 6, color: Colors.black87)];

/// Ein als Video verschicktes GIF. Es füllt seinen Rahmen und läuft, solange es zu sehen ist.
/// Bis es geladen ist, bleibt frei, was darunterliegt.
class GifClip extends StatefulWidget {
  const GifClip(this.event, {super.key});
  final Event event;
  @override
  State<GifClip> createState() => _GifClipState();
}

class _GifClipState extends State<GifClip> {
  LoadedVideo? _clip;
  bool _still = false, _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Liegt eine andere Seite darüber, hält es an.
    final visible = TickerMode.valuesOf(context).enabled;
    // Wer am Gerät Bewegung abschaltet, sieht das Standbild und kann es im Vollbild ansehen.
    final wanted = !MediaQuery.disableAnimationsOf(context);
    _still = !wanted;
    if (visible && wanted && !_started) {
      _started = true;
      unawaited(_load());
    }
    final player = _clip?.player;
    (visible && wanted ? player?.play() : player?.pause())?.ignore();
  }

  Future<void> _load() async {
    try {
      final clip = await LoadedVideo.load(widget.event, gif: true);
      if (!mounted) return clip.dispose();
      setState(() => _clip = clip);
      if (TickerMode.valuesOf(context).enabled && !_still) await clip.player.play();
    } catch (e, s) {
      Logs().w('GIF cannot be played', e, s);
      if (mounted) setState(() => _still = true);
    }
  }

  @override
  void dispose() {
    _clip?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final player = _clip?.player;
    if (player == null) return _still ? const Center(child: VideoMark(size: 48)) : const SizedBox();
    return FittedBox(
        fit: BoxFit.cover,
        clipBehavior: Clip.hardEdge,
        child: SizedBox.fromSize(size: player.value.size, child: VideoPlayer(player)));
  }
}

/// Großer Knopf in der Mitte. Er ist da, solange das Video steht, sonst nur mit [shown].
class PlayButton extends StatelessWidget {
  const PlayButton(this.player, {super.key, required this.shown});
  final VideoPlayerController player;
  final bool shown;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: player,
      builder: (context, v, _) => v.isPlaying && !shown
          ? const SizedBox()
          : IconButton(
              tooltip: v.isPlaying ? tr('Pause') : tr('Play'),
              iconSize: 40,
              padding: const EdgeInsets.all(12),
              style: IconButton.styleFrom(backgroundColor: Colors.black54, foregroundColor: Colors.white),
              onPressed: () => togglePlay(player),
              icon: Icon(v.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded)));
}

void togglePlay(VideoPlayerController p) => (p.value.isPlaying ? p.pause() : p.play()).ignore();

/// Leiste zum Spulen mit der Zeit davor und dahinter.
class SeekBar extends StatefulWidget {
  const SeekBar(this.player, {super.key});
  final VideoPlayerController player;
  @override
  State<SeekBar> createState() => _SeekBarState();
}

class _SeekBarState extends State<SeekBar> {
  /// Gewählte Stelle beim Ziehen. Der Spieler kommt nicht immer sofort hinterher.
  double? _chosen;
  bool _resume = false;

  void _start(double v) {
    _resume = widget.player.value.isPlaying;
    widget.player.pause().ignore();
  }

  void _move(double v) {
    setState(() => _chosen = v);
    widget.player.seekTo(widget.player.value.duration * v).ignore();
  }

  Future<void> _end(double v) async {
    final p = widget.player;
    await p.seekTo(p.value.duration * v);
    if (!mounted) return;
    setState(() => _chosen = null);
    // Ganz am Ende finge es sonst von vorn an.
    if (_resume && v < 1) await p.play();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
      valueListenable: widget.player,
      builder: (context, v, _) {
        final total = v.duration;
        final value =
            _chosen ?? (total == Duration.zero ? 0.0 : (v.position.inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0));
        Widget time(Duration d) => ExcludeSemantics(
            child: Text(duration(d),
                style: const TextStyle(color: Colors.white, fontFeatures: [FontFeature.tabularFigures()])));
        return Row(spacing: 12, children: [
          time(total * value),
          Expanded(
              child: SliderTheme(
                  data: const SliderThemeData(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      trackHeight: 3,
                      activeTrackColor: Colors.white,
                      inactiveTrackColor: Colors.white24,
                      thumbColor: Colors.white,
                      overlayColor: Colors.white24,
                      thumbShape: RoundSliderThumbShape(enabledThumbRadius: 7, elevation: 0, pressedElevation: 0),
                      overlayShape: RoundSliderOverlayShape(overlayRadius: 16)),
                  child: Semantics(
                      label: tr('Video'),
                      child: Slider(
                          value: value,
                          semanticFormatterCallback: (v) => tr('{0} of {1}', [duration(total * v), duration(total)]),
                          onChangeStart: _start,
                          onChanged: _move,
                          onChangeEnd: _end)))),
          time(total),
        ]);
      });
}
