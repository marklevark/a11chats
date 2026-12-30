import 'dart:async';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:camera_platform_interface/camera_platform_interface.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

/// Kamera ohne Gerät. Legt Aufnahmen in [folder] ab, wie es das Plugin im Zwischenspeicher tut.
class FakeCamera extends CameraPlatform {
  FakeCamera(this.folder, this.photo);
  final Directory folder;
  final Uint8List photo;
  final calls = <String>[];
  final opened = <MediaSettings>[];
  var cameras = const [
    CameraDescription(name: '0', lensDirection: CameraLensDirection.back, sensorOrientation: 90),
    CameraDescription(name: '1', lensDirection: CameraLensDirection.front, sensorOrientation: 270),
  ];
  bool camera = true, microphone = true;
  int _next = 0;
  final _open = <int>{};
  int get running => _open.length;
  final _ready = StreamController<CameraInitializedEvent>.broadcast();

  List<String> get files => [for (final f in folder.listSync()) f.uri.pathSegments.last];

  @override
  Future<List<CameraDescription>> availableCameras() async => cameras;
  @override
  Future<int> createCameraWithSettings(CameraDescription d, MediaSettings s) async {
    if (!camera) throw PlatformException(code: 'CameraAccessDenied');
    if (s.enableAudio && !microphone) throw PlatformException(code: 'AudioAccessDenied');
    opened.add(s);
    calls.add('open ${d.name}');
    return _next++;
  }

  @override
  Future<void> initializeCamera(int id, {ImageFormatGroup imageFormatGroup = ImageFormatGroup.unknown}) async {
    _open.add(id);
    assert(running == 1, 'nie zwei Kameras zugleich');
    scheduleMicrotask(
        () => _ready.add(CameraInitializedEvent(id, 1280, 720, ExposureMode.auto, true, FocusMode.auto, true)));
  }

  @override
  Stream<CameraInitializedEvent> onCameraInitialized(int id) => _ready.stream.where((e) => e.cameraId == id);
  @override
  Stream<CameraErrorEvent> onCameraError(int id) => StreamController<CameraErrorEvent>().stream;
  @override
  Stream<DeviceOrientationChangedEvent> onDeviceOrientationChanged() => const Stream.empty();
  @override
  Widget buildPreview(int id) => const ColoredBox(color: Color(0xFF445566));
  @override
  Future<double> getMinZoomLevel(int id) async => 1;
  @override
  Future<double> getMaxZoomLevel(int id) async => 8;
  @override
  Future<void> setZoomLevel(int id, double zoom) async => calls.add('zoom ${zoom.toStringAsFixed(1)}');
  @override
  Future<void> setFlashMode(int id, FlashMode mode) async => calls.add('flash ${mode.name}');
  @override
  Future<void> setFocusPoint(int id, dynamic point) async => calls.add('focus');
  @override
  Future<void> setExposurePoint(int id, dynamic point) async {}
  @override
  Future<XFile> takePicture(int id) async {
    calls.add('photo');
    return XFile((File('${folder.path}/CAP${_next++}.jpg')..writeAsBytesSync(photo)).path);
  }

  @override
  Future<void> startVideoCapturing(VideoCaptureOptions options) async => calls.add('start');
  @override
  Future<XFile> stopVideoRecording(int id) async {
    calls.add('stop');
    return XFile((File('${folder.path}/REC${_next++}.mp4')..writeAsBytesSync([1, 2, 3])).path);
  }

  @override
  Future<void> dispose(int id) async {
    if (_open.remove(id)) calls.add('close');
  }
}

/// Spieler, der jedes Video für hochkant und zwei Sekunden lang hält.
class FakePlayer extends VideoPlayerPlatform {
  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;
  @override
  Stream<VideoEvent> videoEventsFor(int id) => Stream.value(VideoEvent(
      eventType: VideoEventType.initialized, duration: const Duration(seconds: 2), size: const Size(720, 1280)));
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const ColoredBox(color: Color(0xFF223344));
  @override
  Future<void> dispose(int id) async {}
  @override
  Future<void> setMixWithOthers(bool mix) async {}
  @override
  Future<void> setLooping(int id, bool looping) async {}
  @override
  Future<void> setVolume(int id, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int id, double speed) async {}
  @override
  Future<void> play(int id) async {}
  @override
  Future<void> pause(int id) async {}
  @override
  Future<void> seekTo(int id, Duration position) async {}
  @override
  Future<Duration> getPosition(int id) async => Duration.zero;
}
