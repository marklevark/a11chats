import 'dart:async';
import 'dart:math' as math;

import 'package:just_audio/just_audio.dart';
import 'package:matrix/matrix.dart' hide Visibility;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/format.dart';
import '../core/i18n.dart';
import 'media.dart';

const voiceSpeeds = [1.0, 1.25, 1.5, 2.0];

/// Das Tempo gilt für alle Sprachnachrichten und bleibt auf dem Gerät gemerkt.
class VoiceSpeed extends ValueNotifier<double> {
  VoiceSpeed() : super(voiceSpeeds.first) {
    _load().ignore();
  }
  static const _key = 'voiceSpeed';

  Future<void> _load() async {
    final saved = (await SharedPreferences.getInstance()).getDouble(_key);
    if (voiceSpeeds.contains(saved)) value = saved!;
  }

  void next() {
    value = voiceSpeeds[(voiceSpeeds.indexOf(value) + 1) % voiceSpeeds.length];
    SharedPreferences.getInstance().then((p) => p.setDouble(_key, value)).ignore();
  }
}

/// Verteilt Lautstärken auf [count] Balken zwischen 0 und 1. Der lauteste ist 1.
List<double> voiceBars(List<num> levels, int count) {
  final peak = levels.fold<num>(0, math.max);
  if (peak <= 0) return List.filled(count, 0);
  return [
    for (var i = 0; i < count; i++)
      levels
              .sublist(i * levels.length ~/ count, ((i + 1) * levels.length / count).ceil())
              .fold<num>(0, math.max) /
          peak,
  ];
}

/// Lautstärke in Dezibel als Anteil von 0 bis 1.
double loudness(double decibels) => ((decibels + 50) / 50).clamp(0, 1);

/// Lautstärken einer eigenen Aufnahme in Dezibel, so wie sie mit der Nachricht verschickt werden.
List<int> voiceWaveform(List<double> decibels) => [
      for (final b in voiceBars([for (final d in decibels) loudness(d)], 64)) (b * 1024).round(),
    ];

/// Sprachnachricht: Abspielen, Lautstärkeverlauf zum Spulen und Tempo.
class VoiceView extends StatefulWidget {
  const VoiceView(this.event, this.color, {super.key});
  final Event event;
  final Color color;
  @override
  State<VoiceView> createState() => _VoiceViewState();
}

class _VoiceViewState extends State<VoiceView> {
  static AudioPlayer? _current;
  static final _speed = VoiceSpeed();
  AudioPlayer? _player;
  bool _loading = false;

  /// Gewählte Stelle beim Ziehen, oder bevor die Nachricht geladen ist.
  double? _chosen;

  @override
  void initState() {
    super.initState();
    _speed.addListener(_applySpeed);
  }

  @override
  void dispose() {
    _speed.removeListener(_applySpeed);
    if (_current == _player) _current = null;
    _player?.dispose();
    super.dispose();
  }

  void _applySpeed() => _player?.setSpeed(_speed.value).ignore();

  Duration get _total =>
      _player?.duration ?? Duration(milliseconds: widget.event.infoMap.tryGet<num>('duration')?.round() ?? 0);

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
        await fresh.setSpeed(_speed.value);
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
      // Während des Ladens kann ein anderes Tempo gewählt worden sein.
      if (p.speed != _speed.value) _applySpeed();
      p.processingStateStream.listen((s) {
        if (s == ProcessingState.completed) _rewind(p!).ignore();
      });
      if (_chosen case final v?) await _seek(v);
      if (!mounted) return;
    }
    if (p.playing) return p.pause();
    if (_current != p) await _current?.pause();
    _current = p;
    unawaited(p.play());
  }

  /// Am Ende wieder bereit für das nächste Abspielen.
  Future<void> _rewind(AudioPlayer p) async {
    await p.pause();
    await p.seek(Duration.zero);
  }

  Future<void> _seek(double v) async {
    await _player?.seek(_total * v);
    if (mounted && _player != null && _chosen == v) setState(() => _chosen = null);
  }

  @override
  Widget build(BuildContext context) {
    final p = _player;
    final t = Theme.of(context);
    final color = widget.color;
    final small = t.textTheme.labelMedium
        ?.copyWith(color: color.withValues(alpha: 0.7), fontFeatures: const [FontFeature.tabularFigures()]);
    final levels = widget.event.content
            .tryGetMap<String, Object?>('org.matrix.msc1767.audio')
            ?.tryGet<List<Object?>>('waveform')
            ?.whereType<num>()
            .toList() ??
        const <num>[];
    const height = 40.0;
    return SizedBox(
      width: 300,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox.square(
            dimension: height,
            child: StreamBuilder(
                stream: p?.playingStream,
                builder: (context, d) {
                  final playing = d.data ?? false;
                  return IconButton(
                      padding: EdgeInsets.zero,
                      tooltip: playing ? tr('Pause') : tr('Play'),
                      color: color,
                      iconSize: 32,
                      onPressed: _toggle,
                      icon: _loading
                          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : Icon(playing ? Icons.pause_rounded : Icons.play_arrow_rounded));
                })),
        const SizedBox(width: 4),
        Expanded(
            child: StreamBuilder(
                stream: p?.positionStream,
                builder: (context, pos) {
                  final total = _total;
                  final value = _chosen ??
                      (total == Duration.zero
                          ? 0.0
                          : ((pos.data ?? Duration.zero).inMilliseconds / total.inMilliseconds).clamp(0.0, 1.0));
                  return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    SizedBox(
                        height: height,
                        child: SliderTheme(
                            data: SliderThemeData(
                                padding: EdgeInsets.zero,
                                trackHeight: 28,
                                trackShape: _WaveTrack(levels),
                                activeTrackColor: t.colorScheme.primary,
                                inactiveTrackColor: color.withValues(alpha: 0.35),
                                thumbColor: t.colorScheme.primary,
                                thumbShape: const RoundSliderThumbShape(
                                    enabledThumbRadius: _WaveTrack.thumb, elevation: 0, pressedElevation: 0),
                                overlayShape: const RoundSliderOverlayShape(overlayRadius: 16)),
                            child: Semantics(
                                label: tr('Voice message'),
                                child: Slider(
                                    value: value,
                                    semanticFormatterCallback: (v) =>
                                        tr('{0} of {1}', [duration(total * v), duration(total)]),
                                    onChanged: (v) => setState(() => _chosen = v),
                                    onChangeEnd: _seek)))),
                    ExcludeSemantics(
                        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, spacing: 6, children: [
                      for (final d in [total * value, if (total > Duration.zero) total])
                        // Bei sehr großer Schrift lieber etwas kleiner als abgeschnitten.
                        Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(duration(d), style: small))),
                    ])),
                  ]);
                })),
        const SizedBox(width: 10),
        ValueListenableBuilder(
            valueListenable: _speed,
            builder: (context, speed, _) {
              final digits = '$speed'.replaceFirst(RegExp(r'\.0$'), '');
              final text = '${language == 'de' ? digits.replaceFirst('.', ',') : digits}×';
              return Semantics(
                  button: true,
                  label: tr('Playback speed'),
                  value: text,
                  excludeSemantics: true,
                  onTap: _speed.next,
                  child: InkResponse(
                      onTap: _speed.next,
                      radius: 30,
                      child: SizedBox(
                          height: height,
                          child: Center(
                              widthFactor: 1,
                              child: Container(
                                  constraints: const BoxConstraints(minWidth: 58, maxWidth: 84, minHeight: 32),
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  decoration:
                                      ShapeDecoration(shape: const StadiumBorder(), color: color.withValues(alpha: 0.1)),
                                  child: Center(
                                      widthFactor: 1,
                                      heightFactor: 1,
                                      child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child:
                                              Text(text, style: t.textTheme.labelLarge?.copyWith(color: color)))))))));
            }),
      ]),
    );
  }
}

/// Zeichnet die Leiste eines [Slider] als Balken, so hoch wie die Nachricht an der
/// Stelle laut ist. Schickt ein Netzwerk keine Lautstärken mit, bleiben es Punkte.
class _WaveTrack extends SliderTrackShape {
  const _WaveTrack(this.levels);
  final List<num> levels;
  static const thumb = 7.0, _bar = 2.5, _step = 5.0;

  @override
  Rect getPreferredRect(
          {required RenderBox parentBox,
          Offset offset = Offset.zero,
          required SliderThemeData sliderTheme,
          bool isEnabled = false,
          bool isDiscrete = false}) =>
      Rect.fromCenter(
          center: offset + parentBox.size.center(Offset.zero),
          width: math.max(0, parentBox.size.width - thumb * 2),
          height: sliderTheme.trackHeight!);

  @override
  void paint(PaintingContext context, Offset offset,
      {required RenderBox parentBox,
      required SliderThemeData sliderTheme,
      required Animation<double> enableAnimation,
      required Offset thumbCenter,
      Offset? secondaryOffset,
      bool isEnabled = false,
      bool isDiscrete = false,
      required TextDirection textDirection}) {
    final r = getPreferredRect(parentBox: parentBox, offset: offset, sliderTheme: sliderTheme);
    final bars = voiceBars(levels, r.width ~/ _step + 1);
    final played = Paint()..color = sliderTheme.activeTrackColor!;
    final ahead = Paint()..color = sliderTheme.inactiveTrackColor!;
    for (final (i, b) in bars.indexed) {
      final x = bars.length == 1 ? r.left : r.left + r.width * i / (bars.length - 1);
      context.canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(x, r.center.dy), width: _bar, height: math.max(_bar, r.height * b)),
              const Radius.circular(_bar / 2)),
          x < thumbCenter.dx ? played : ahead);
    }
  }
}
