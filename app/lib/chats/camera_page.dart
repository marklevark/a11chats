import 'dart:async';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:matrix/matrix.dart' show Logs;
import 'package:material_ui/material_ui.dart';

import '../core/device.dart';
import '../core/files.dart';
import '../core/format.dart';
import '../core/i18n.dart';
import 'image_editor.dart';
import 'shots.dart';

/// Nimmt Fotos und Videos auf, ohne die App zu verlassen. Tippen macht ein Foto, Halten ein Video.
///
/// Liefert die Aufnahmen, sobald in der Vorschau auf Senden getippt wird. Wer sie bekommt, räumt sie auf.
class CameraPage extends StatefulWidget {
  const CameraPage({super.key, required this.title, this.photos = true, this.videos = true, this.caption = '', this.onGallery});

  /// An wen es geht.
  final String title;

  /// Was das Netzwerk annimmt.
  final bool photos, videos;

  /// Schon Getipptes wird zur Beschriftung der ersten Aufnahme.
  final String caption;

  /// Öffnet stattdessen die Galerie.
  final VoidCallback? onGallery;

  @override
  State<CameraPage> createState() => _CameraPageState();
}

class _CameraPageState extends State<CameraPage> with WidgetsBindingObserver {
  /// Bei dieser Datenrate bleiben drei Minuten sicher unter [uploadLimit].
  static const _videoRate = 3000000, _longest = Duration(minutes: 3);

  /// Darunter war es ein Versehen.
  static const _shortest = Duration(milliseconds: 700);

  final _shots = <Shot>[];
  bool _captioned = false;
  List<CameraDescription> _cameras = const [];
  CameraController? _camera;
  bool _front = false;

  /// Gewählte Art der Aufnahme. Beim Halten wird auch im Fotomodus ein Video daraus.
  late bool _video = !widget.photos;
  bool _held = false;

  /// Es wird gerade ausgelöst, begonnen oder beendet.
  bool _busy = false;
  bool _sound = true;
  DateTime? _since;
  Timer? _tick;

  /// Standbild fürs Video. Android liest es später aus der Datei.
  Uint8List? _still;

  FlashMode _flash = FlashMode.off;
  bool _torch = false;
  double _zoom = 1, _least = 1, _most = 1, _zoomBefore = 1;

  /// Wohin zuletzt scharf gestellt wurde, von 0 bis 1.
  Offset? _focus;
  Timer? _focusGone;

  /// Warum kein Bild da ist. [_denied] heißt, dass die Erlaubnis fehlt.
  String? _problem;
  bool _denied = false;

  /// Die Kamera soll laufen: Die Seite ist zu sehen und keine Vorschau liegt darüber.
  bool _wanted = true;

  /// Das Plugin kennt nur eine Kamera. Öffnen und Schließen dürfen sich nie überholen.
  Future<void> _queue = Future.value();
  Future<T> _run<T>(Future<T> Function() step) {
    final done = _queue.then((_) => step());
    _queue = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<void> _next(Future<void> Function() step) =>
      _run(step).catchError((Object e, StackTrace s) => Logs().w('Camera step failed', e, s));

  bool get _recording => _since != null;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _next(_open);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _wanted = false;
    _tick?.cancel();
    _focusGone?.cancel();
    final recording = _recording;
    _next(() async {
      // Sonst bliebe die halbe Aufnahme unverschlüsselt liegen.
      if (recording) await _camera?.stopVideoRecording().then((f) => dropFile(f.path));
    });
    _next(_close);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Beim Nachfragen nach der Erlaubnis meldet Android nur „inactive“, da darf nichts zugehen.
    switch (state) {
      case AppLifecycleState.inactive when _recording && !kIsWeb:
        _stop();
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        if (_recording) _stop();
        _next(_close);
      case AppLifecycleState.resumed:
        _next(_open);
      default:
    }
  }

  void _say(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  CameraDescription? _pick() {
    CameraDescription? facing(CameraLensDirection d) => _cameras.where((c) => c.lensDirection == d).firstOrNull;
    final back = facing(CameraLensDirection.back), front = facing(CameraLensDirection.front);
    return (_front ? front ?? back : back ?? front) ?? _cameras.firstOrNull;
  }

  bool get _twoSided => _cameras.map((c) => c.lensDirection).toSet().length > 1;

  /// Blitz und Dauerlicht hat nur die Rückseite. Browser können es fast nie.
  bool get _light => !kIsWeb && _camera?.description.lensDirection == CameraLensDirection.back;

  Future<void> _open() async {
    if (_camera != null || !_wanted || !mounted) return;
    CameraController? c;
    try {
      if (_cameras.isEmpty) _cameras = await availableCameras();
      final which = _pick();
      if (which == null) throw CameraException('none', 'No camera');
      c = await _start(which);
      if (!mounted || !_wanted) return await c.dispose();
      await _prepare(c);
      if (!mounted) return await c.dispose();
      setState(() {
        _camera = c;
        _problem = null;
        _denied = false;
      });
    } catch (e, s) {
      Logs().w('Camera could not be opened', e, s);
      await c?.dispose();
      if (!mounted) return;
      setState(() {
        _denied = e is CameraException && e.code.startsWith('CameraAccess');
        _problem = _denied
            ? tr('Please allow access to the camera.')
            : e is CameraException && (e.code == 'none' || e.code == 'cameraNotFound')
                ? tr('No camera found.')
                : tr('The camera couldn\'t be opened. Another app may be using it.');
      });
    }
  }

  /// Nach dem Mikrofon wird erst beim ersten Video gefragt. Ohne geht es auch, nur ohne Ton.
  Future<CameraController> _start(CameraDescription which) async {
    final video = _video || _held;
    Future<CameraController> open({required bool sound}) async {
      final c = CameraController(which, video ? ResolutionPreset.high : ResolutionPreset.ultraHigh,
          enableAudio: sound, videoBitrate: video ? _videoRate : null, audioBitrate: video ? 96000 : null);
      try {
        await c.initialize();
        return c;
      } catch (_) {
        await c.dispose();
        rethrow;
      }
    }

    if (!video || !_sound) return open(sound: false);
    try {
      return await open(sound: true);
    } on CameraException {
      final c = await open(sound: false);
      _sound = false;
      _say(tr('The video will have no sound because access to the microphone is missing.'));
      return c;
    }
  }

  Future<void> _prepare(CameraController c) async {
    try {
      _least = await c.getMinZoomLevel();
      _most = math.min(10, await c.getMaxZoomLevel());
      _zoom = _zoom.clamp(_least, math.max(_least, _most));
      if (_zoom != 1) await c.setZoomLevel(_zoom);
    } catch (_) {
      // Viele Browser können nicht zoomen.
      _least = _most = _zoom = 1;
    }
    if (!kIsWeb) await _applyLight(c);
  }

  Future<void> _applyLight(CameraController c) async {
    final back = c.description.lensDirection == CameraLensDirection.back;
    final mode = !back
        ? FlashMode.off
        : _video || _held
            ? (_torch ? FlashMode.torch : FlashMode.off)
            : _flash;
    try {
      await c.setFlashMode(mode);
    } catch (e) {
      Logs().d('No flash', e);
    }
  }

  Future<void> _close() async {
    final c = _camera;
    if (c == null) return;
    _camera = null;
    if (mounted) setState(() {});
    // Erst das Bild wegnehmen, dann die Kamera, sonst zeichnet die Seite ins Leere.
    if (mounted) await WidgetsBinding.instance.endOfFrame.timeout(const Duration(milliseconds: 100), onTimeout: () {});
    await c.dispose();
  }

  Future<void> _reopen() {
    _next(_close);
    return _next(_open);
  }

  void _add(Shot shot) {
    if (!_captioned) shot.caption.text = widget.caption;
    _captioned = true;
    setState(() => _shots.add(shot));
  }

  Future<void> _photo() async {
    final c = _camera;
    if (c == null || _busy) return;
    setState(() => _busy = true);
    HapticFeedback.lightImpact().ignore();
    try {
      final shot = await _run(c.takePicture);
      final bytes = kIsWeb ? await shot.readAsBytes() : await takeFile(shot.path);
      if (!mounted) return;
      _add(Shot.photo(PhotoEdit(bytes, mirrored: _mirrored(c))));
      await _review();
    } catch (e, s) {
      Logs().e('Photo failed', e, s);
      _say(tr('The photo couldn\'t be taken.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Im Browser spiegelt das Plugin Fotos wie das Livebild, außer von der Rückseite. Schrift wäre
  /// so nicht zu lesen. Videos und Fotos am Handy kommen richtig herum.
  bool _mirrored(CameraController c) => kIsWeb && c.description.lensDirection != CameraLensDirection.back;

  Future<Uint8List?> _webStill(CameraController c) async {
    try {
      final edit = PhotoEdit(await (await c.takePicture()).readAsBytes(), mirrored: _mirrored(c));
      final still = await edit.render();
      edit.dispose();
      return still.bytes;
    } catch (e) {
      Logs().d('No still', e);
      return null;
    }
  }

  Future<void> _record() async {
    if (_busy || _recording) return;
    setState(() => _busy = true);
    try {
      await _queue;
      final c = _camera;
      if (c == null || !mounted) return;
      // Beim Umschalten oder Nachfragen kann der Finger längst weg sein.
      if (!_video && !_held) return;
      if (kIsWeb) _still = await _webStill(c);
      await _run(c.startVideoRecording);
      if (!mounted) return;
      HapticFeedback.mediumImpact().ignore();
      setState(() {
        _since = DateTime.now();
        _tick = Timer.periodic(const Duration(milliseconds: 250), (_) {
          if (DateTime.now().difference(_since!) >= _longest) {
            _stop();
          } else {
            setState(() {});
          }
        });
      });
    } catch (e, s) {
      Logs().e('Video could not start', e, s);
      _say(tr('The recording couldn\'t start.'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _stop() async {
    final c = _camera, since = _since;
    if (c == null || since == null) return;
    final length = DateTime.now().difference(since);
    _tick?.cancel();
    setState(() {
      _since = null;
      _busy = true;
    });
    try {
      // In der Reihe, damit die Kamera nicht zugeht, bevor die Datei fertig ist.
      final file = await _run(c.stopVideoRecording);
      if (!mounted || length < _shortest) {
        await dropFile(file.path);
        return;
      }
      final still = kIsWeb ? _still : await Device.instance.videoFrame(file.path).catchError((_) => null);
      if (!mounted) return await dropFile(file.path);
      _add(Shot.video(file.path, mime: file.mimeType, still: still, length: length));
      _held = false;
      await _review();
    } catch (e, s) {
      Logs().e('Video failed', e, s);
      _say(tr('The video couldn\'t be recorded.'));
      await _reopen();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _hold() async {
    if (!widget.videos || _busy || _recording || _camera == null) return;
    _held = true;
    if (!_video) _reopen().ignore();
    await _record();
    if (!mounted) return;
    if (!_held) await _release();
  }

  /// Der Finger ist weg.
  Future<void> _release() async {
    _held = false;
    // Läuft der Start noch, kümmert sich [_hold] danach darum.
    if (_busy) return;
    if (_recording) await _stop();
    // Aus der Vorschau zurück ist die Kamera schon wieder richtig eingestellt.
    if (mounted && !_video && _camera?.mediaSettings.resolutionPreset == ResolutionPreset.high) await _reopen();
  }

  /// Zeigt die Aufnahmen. Die Kamera ist so lange aus.
  Future<void> _review() async {
    _wanted = false;
    _next(_close);
    final navigator = Navigator.of(context);
    final page = MaterialPageRoute<After>(
        builder: (_) => ShotsPage(shots: _shots, title: widget.title, start: _shots.length - 1));
    final after = await navigator.push(page);
    if (!mounted) return;
    if (after == After.send) {
      navigator.pop(List.of(_shots));
      _shots.clear();
      return;
    }
    if (after == After.discard) _drop(page.completed);
    setState(() => _wanted = true);
    _next(_open);
  }

  /// Verwirft alles, sobald es nicht mehr zu sehen ist.
  void _drop(Future<void>? gone) {
    final old = List.of(_shots);
    _shots.clear();
    _captioned = false;
    (gone ?? Future.value()).then((_) {
      for (final s in old) {
        s.discard();
      }
    });
  }

  void _setVideo(bool on) {
    if (on == _video || _busy || _recording) return;
    setState(() => _video = on);
    _reopen();
  }

  void _turn() {
    if (!_twoSided || _busy || _recording) return;
    setState(() {
      _front = !_front;
      _zoom = 1;
      _focus = null;
    });
    _reopen();
  }

  void _setZoom(double v) {
    final c = _camera;
    if (c == null || _most <= _least) return;
    setState(() => _zoom = v.clamp(_least, _most));
    c.setZoomLevel(_zoom).ignore();
  }

  void _focusOn(Offset at) {
    final c = _camera;
    if (c == null || !c.value.focusPointSupported) return;
    setState(() => _focus = at);
    _focusGone?.cancel();
    _focusGone = Timer(const Duration(seconds: 2), () => mounted ? setState(() => _focus = null) : null);
    c.setFocusPoint(at).ignore();
    c.setExposurePoint(at).ignore();
  }

  void _nextLight() {
    final c = _camera;
    if (c == null) return;
    setState(() {
      if (_video) {
        _torch = !_torch;
      } else {
        _flash = switch (_flash) { FlashMode.off => FlashMode.auto, FlashMode.auto => FlashMode.always, _ => FlashMode.off };
      }
    });
    _applyLight(c);
  }

  Future<void> _leave() async {
    if (_shots.isNotEmpty && !await confirmDiscard(context, _shots.length)) return;
    if (!mounted) return;
    _drop(ModalRoute.of(context)?.completed);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => PopScope(
      canPop: _shots.isEmpty,
      onPopInvokedWithResult: (popped, _) => popped ? null : _leave(),
      child: Theme(
          data: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                  seedColor: Theme.of(context).colorScheme.primary, brightness: Brightness.dark)),
          child: AnnotatedRegion(value: darkBars, child: Scaffold(
              backgroundColor: Colors.black,
              body: SafeArea(
                  child: LayoutBuilder(builder: (_, box) {
                // Quer gehaltenes Handy: Die Knöpfe stehen daneben, sonst bliebe vom Bild nichts übrig.
                final side = box.maxWidth > box.maxHeight && box.maxHeight < 500;
                return Stack(children: [
                  Positioned.fill(right: side ? _sideWidth : 0, child: _problem == null ? _picture() : _trouble(side)),
                  Positioned(top: 4, left: 4, right: side ? _sideWidth : 4, child: _top()),
                  side
                      ? Positioned(top: 0, right: 0, bottom: 0, width: _sideWidth, child: _controls(side))
                      : Positioned(left: 0, right: 0, bottom: 0, child: _controls(side)),
                ]);
              }))))));

  static const _sideWidth = 176.0;

  Widget _picture() {
    final c = _camera;
    if (c == null) return const SizedBox();
    return Align(
        alignment: const Alignment(0, -0.4),
        child: CameraPreview(c,
            child: LayoutBuilder(
                builder: (_, box) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _focusOn(Offset((d.localPosition.dx / box.maxWidth).clamp(0, 1),
                        (d.localPosition.dy / box.maxHeight).clamp(0, 1))),
                    onDoubleTap: _twoSided ? _turn : null,
                    onScaleStart: (_) => _zoomBefore = _zoom,
                    onScaleUpdate: (d) => d.pointerCount > 1 ? _setZoom(_zoomBefore * d.scale) : null,
                    child: Stack(children: [
                      if (_focus case final f?)
                        Positioned(
                            left: f.dx * box.maxWidth - 32,
                            top: f.dy * box.maxHeight - 32,
                            child: Container(
                                width: 64,
                                height: 64,
                                decoration: BoxDecoration(
                                    border: Border.all(color: Colors.white, width: 1.5),
                                    borderRadius: BorderRadius.circular(12)))),
                    ])))));
  }

  Widget _trouble(bool side) => Center(
      child: Padding(
          padding: EdgeInsets.fromLTRB(32, 32, 32, side ? 32 : 200),
          child: Column(mainAxisSize: MainAxisSize.min, spacing: 16, children: [
            const Icon(Icons.no_photography_outlined, size: 48, color: Colors.white70),
            Text(_problem!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
            Wrap(alignment: WrapAlignment.center, spacing: 8, children: [
              FilledButton.tonal(onPressed: () => _next(_open), child: Text(tr('Try again'))),
              // Nach zwei Absagen fragt Android nicht mehr.
              if (_denied && Device.android)
                FilledButton.tonal(onPressed: Device.instance.openSettings, child: Text(tr('Open settings'))),
            ]),
          ])));

  Widget _button(IconData icon, String label, VoidCallback? tap) => IconButton(
      tooltip: label,
      onPressed: tap,
      color: Colors.white,
      disabledColor: Colors.white38,
      style: IconButton.styleFrom(backgroundColor: Colors.black45, minimumSize: const Size.square(48)),
      icon: Icon(icon));

  Widget _top() => Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        _button(Icons.close, tr('Close'), _leave),
        if (_since case final since?)
          Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(color: Colors.red.shade700, borderRadius: BorderRadius.circular(16)),
              child: Text(duration(DateTime.now().difference(since)),
                  style: const TextStyle(
                      color: Colors.white, fontSize: 16, fontFeatures: [FontFeature.tabularFigures()]))),
        if (_light)
          _video
              ? _button(_torch ? Icons.flashlight_on : Icons.flashlight_off, _torch ? tr('Light on') : tr('Light off'),
                  _nextLight)
              : _button(
                  switch (_flash) {
                    FlashMode.auto => Icons.flash_auto,
                    FlashMode.always => Icons.flash_on,
                    _ => Icons.flash_off,
                  },
                  switch (_flash) {
                    FlashMode.auto => tr('Flash automatic'),
                    FlashMode.always => tr('Flash on'),
                    _ => tr('Flash off'),
                  },
                  _recording ? null : _nextLight)
        else
          const SizedBox.square(dimension: 48),
      ]);

  Widget _controls(bool side) {
    final idle = !_busy && !_recording;
    return Container(
        padding: side ? const EdgeInsets.all(4) : const EdgeInsets.fromLTRB(16, 24, 16, 12),
        decoration: side ? null : const BoxDecoration(
            gradient: LinearGradient(
                begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87])),
        child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, spacing: side ? 4 : 12, children: [
          if (_camera != null && _most > _least)
            Semantics(
                label: tr('Zoom'),
                child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: Colors.white, backgroundColor: Colors.black45),
                    onPressed: () => _setZoom(_zoom < 1.95 ? 2 : 1),
                    child: Text('${decimal(_zoom)}×'))),
          Flex(
              direction: side ? Axis.vertical : Axis.horizontal,
              mainAxisSize: side ? MainAxisSize.min : MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
            SizedBox.square(
                dimension: 56,
                child: _shots.isNotEmpty
                    ? Badge(
                        label: Text('${_shots.length}'),
                        child: IconButton(
                            tooltip: tr('Show captures'),
                            padding: EdgeInsets.zero,
                            onPressed: idle ? _review : null,
                            icon: SizedBox.square(dimension: 52, child: ShotThumb(_shots.last))))
                    : widget.onGallery == null
                        ? null
                        : _button(Icons.photo_library_outlined, tr('Gallery'), idle
                            ? () {
                                Navigator.pop(context);
                                widget.onGallery!();
                              }
                            : null)),
            _shutter(),
            SizedBox.square(
                dimension: 56,
                child: _twoSided ? _button(Icons.cameraswitch_outlined, tr('Switch camera'), idle ? _turn : null) : null),
          ]),
          if (widget.photos && widget.videos)
            Visibility.maintain(
                visible: !_recording,
                child: FittedBox(fit: BoxFit.scaleDown, child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [
                  for (final v in [true, false])
                    ChoiceChip(
                        label: Text(v ? tr('Video') : tr('Photo')),
                        selected: v == _video,
                        showCheckmark: false,
                        onSelected: idle ? (_) => _setVideo(v) : null),
                ]))),
          // Behält seinen Platz, sonst rutscht der Auslöser beim Halten unter dem Finger weg.
          if (widget.photos && widget.videos && !side)
            Visibility.maintain(
                visible: !_video && !_recording,
                child: Text(tr('Hold for video, tap for photo'),
                    textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70, fontSize: 13))),
        ]));
  }

  Widget _shutter() {
    final red = _video || _held || _recording;
    final ready = _camera != null && !_busy;
    void tap() => _recording ? _stop() : _video ? _record() : _photo();
    return Semantics(
        button: true,
        enabled: ready,
        label: _recording ? tr('Stop recording') : _video ? tr('Record a video') : tr('Take a photo'),
        excludeSemantics: true,
        onTap: ready ? tap : null,
        child: GestureDetector(
            onTap: ready ? tap : null,
            onLongPressStart: _video ? null : (_) => _hold(),
            // Mit dem Finger nach oben wird das Bild größer.
            onLongPressMoveUpdate: (d) =>
                _recording ? _setZoom(1 + math.max(0, -d.localOffsetFromOrigin.dy - 40) / 60) : null,
            onLongPressEnd: _video ? null : (_) => _release(),
            onLongPressCancel: _video ? null : () => _held ? _release() : null,
            child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 80,
                height: 80,
                padding: EdgeInsets.all(_recording ? 22 : 6),
                decoration: BoxDecoration(
                    shape: BoxShape.circle, border: Border.all(color: ready || _recording ? Colors.white : Colors.white38, width: 4)),
                child: AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    decoration: BoxDecoration(
                        color: red ? Colors.red : (ready ? Colors.white : Colors.white38),
                        borderRadius: BorderRadius.circular(_recording ? 6 : 40))))));
  }
}
