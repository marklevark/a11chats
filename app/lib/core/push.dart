import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:matrix/matrix.dart' hide Device;
import 'package:shared_preferences/shared_preferences.dart';

import '../api.dart';
import 'background.dart';
import 'device.dart';

/// Hält die App auf dem Laufenden. Ohne Push bleibt die Verbindung zum Server
/// dauerhaft offen. Bietet der Server Push über Google an, endet sie im Hintergrund,
/// und ein leeres Wecksignal sagt der App, wann sie neue Nachrichten abholen soll.
class Connection extends ChangeNotifier with WidgetsBindingObserver {
  Connection(this._client, this._prefs, this._api, this._background);
  final Client _client;
  final SharedPreferences _prefs;
  final Api _api;
  final Background _background;

  static const _readyKey = 'pushReady', _offKey = 'pushOff', _idKey = 'pushDevice', _testedKey = 'pushTested';
  static const appId = 'org.a11chats.a11chats';

  /// Erst wahr, wenn das Gerät bei Google und beim Server angemeldet ist. Bis dahin
  /// bleibt die eigene Verbindung bestehen, damit nichts verloren geht.
  static bool isReady(SharedPreferences prefs) => Device.android && (prefs.getBool(_readyKey) ?? false);
  bool get ready => isReady(_prefs);

  /// Bietet der Server Push an? Null, solange das nicht bekannt ist.
  bool? offered;

  /// Der Server bietet Push an, aber das Testsignal kam nicht an.
  bool problem = false;

  /// Vom Nutzer abschaltbar, gilt nur für dieses Gerät.
  bool get wanted => !(_prefs.getBool(_offKey) ?? false);

  final _settled = Completer<void>();

  /// Fertig, sobald nach dem Start feststeht, ob Push genutzt wird.
  Future<void> get settled => _settled.future;

  bool _front = false, _closed = false;
  Timer? _leaving;
  DateTime? _checked;

  Future<void> start() async {
    if (!Device.android) return _settled.complete();
    WidgetsBinding.instance.addObserver(this);
    _front = switch (WidgetsBinding.instance.lifecycleState) {
      AppLifecycleState.resumed || AppLifecycleState.inactive => true,
      _ => false,
    };
    Device.instance.onWake = wake;
    if (ready) {
      _cold = !_front;
      await Device.instance.pauseBackground();
      if (_front) _client.backgroundSync = true;
    } else {
      await Device.instance.startBackground();
    }
    if (_front || !ready) await check();
    if (!_settled.isCompleted) _settled.complete();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _front = true;
      _cold = false;
      _leaving?.cancel();
      if (ready) {
        _client.backgroundSync = true;
        Device.instance.hold(false).ignore();
      }
      final last = _checked;
      if (last == null || DateTime.now().difference(last) > const Duration(hours: 1)) check();
    } else if (state != AppLifecycleState.inactive && _front) {
      _front = false;
      if (ready) _leave();
    }
  }

  /// Bleibt nach dem Verlassen noch kurz verbunden, bis alles gesendet ist.
  void _leave() {
    Device.instance.hold(true).ignore();
    final since = DateTime.now();
    _leaving?.cancel();
    _leaving = Timer.periodic(const Duration(seconds: 15), (t) async {
      final sending = _background.sending || _client.rooms.any((r) => r.lastEvent?.status.isSending ?? false);
      // Viele Bilder dürfen länger dauern, solange es vorangeht.
      final moved = _background.sendingMoved;
      final last = moved != null && moved.isAfter(since) ? moved : since;
      if (sending && DateTime.now().difference(last) < const Duration(minutes: 10)) return;
      t.cancel();
      await _rest();
    });
  }

  Future<void> _rest() async {
    await _client.abortSync();
    await _background.settle();
    if (_front || _closed) {
      // Inzwischen ist die App wieder offen.
      if (!_closed) _client.backgroundSync = true;
      return;
    }
    await Device.instance.hold(false);
  }

  Future<bool>? _waking;
  bool _again = false;

  /// Holt neue Nachrichten ab und meldet sie. Liefert false, wenn der Server nicht erreichbar war.
  Future<bool> wake() {
    if (_test case final t? when !t.isCompleted) t.complete();
    _again = true;
    return _waking ??= _fetch().whenComplete(() => _waking = null);
  }

  Future<bool> _fetch() async {
    var ok = true;
    // Kommt währenddessen ein weiteres Signal, kann dessen Nachricht schon fehlen.
    while (_again && !_closed) {
      _again = false;
      if (!_front && ready) ok = await _sync();
    }
    await _background.settle();
    return ok;
  }

  /// Gerade erst im Hintergrund gestartet, dann holt das SDK schon von selbst einmal ab.
  bool _cold = false;

  Future<bool> _sync() async {
    bool done() => _client.onSyncStatus.value?.status == SyncStatus.finished;
    if (_cold) {
      _cold = false;
      await _client.firstSyncReceived;
      if (done()) return true;
    }
    final end = DateTime.now().add(const Duration(seconds: 40));
    do {
      // Eine Anfrage von vor dem Ruhezustand bekommt vielleicht nie mehr eine Antwort.
      await _client.abortSync();
      if (_front) {
        _client.backgroundSync = true;
        return true;
      }
      await _client.oneShotSync(timeout: Duration.zero);
      if (done()) return true;
      await Future<void>.delayed(const Duration(seconds: 2));
    } while (DateTime.now().isBefore(end) && _client.isLogged());
    return false;
  }

  /// Gleicht ab, ob der Server Push anbietet und das Gerät dafür angemeldet ist.
  Future<void> check() async {
    _checked = DateTime.now();
    try {
      final offer = await _api.pushOffer();
      offered = offer != null;
      if (offer == null || !wanted) return await _useOwn();
      final gateway = offer.remove('gateway')!;
      final id = await Device.instance.registerPush(offer);
      if (_closed) return;
      if (id == null) return await _useOwn();
      await _announce(id, gateway);
      if (!await _arrives(id)) {
        problem = true;
        return await _useOwn();
      }
      if (_closed) return;
      problem = false;
      final before = ready;
      await _prefs.setBool(_readyKey, true);
      if (!before) {
        await Device.instance.pauseBackground();
        if (!_front) _leave();
      }
    } catch (e) {
      // Kein Netz: Es bleibt, wie es war.
      _checked = null;
      Logs().w('Push could not be checked', e);
    } finally {
      if (!_closed) notifyListeners();
    }
  }

  Completer<void>? _test;

  /// Kommt ein Signal wirklich an? Geprüft wird beim Einschalten und danach einmal am Tag.
  Future<bool> _arrives(String id) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    if (ready && now - (_prefs.getInt(_testedKey) ?? 0) < const Duration(days: 1).inMilliseconds) return true;
    final test = _test = Completer<void>();
    try {
      await _api.testPush(id);
      await test.future.timeout(const Duration(seconds: 30));
      await _prefs.setInt(_testedKey, now);
      return true;
    } on TimeoutException {
      return false;
    } on ApiException catch (e) {
      // Ohne Statuscode fehlt nur gerade das Netz.
      if (e.status == null) rethrow;
      return false;
    } finally {
      _test = null;
    }
  }

  Future<void> _announce(String id, String gateway) async {
    final mine = [for (final p in await _client.getPushers() ?? const <Pusher>[]) if (p.appId == appId) p];
    final old = _prefs.getString(_idKey);
    if (old != null && old != id && mine.any((p) => p.pushkey == old)) {
      await _client.deletePusher(PusherId(appId: appId, pushkey: old));
    }
    if (!mine.any((p) => p.pushkey == id && '${p.data.url}' == gateway)) {
      await _client.postPusher(Pusher(
          appId: appId,
          pushkey: id,
          appDisplayName: 'A11Chats',
          deviceDisplayName: _client.deviceName ?? 'Android',
          kind: 'http',
          lang: 'en',
          data: PusherData(url: Uri.parse(gateway), format: 'event_id_only')));
    }
    await _prefs.setString(_idKey, id);
  }

  /// Zurück zur eigenen dauerhaften Verbindung.
  Future<void> _useOwn() async {
    if (!ready) return;
    await _prefs.setBool(_readyKey, false);
    _leaving?.cancel();
    await Device.instance.startBackground();
    await Device.instance.hold(false);
    _client.backgroundSync = true;
    final id = _prefs.getString(_idKey);
    await _prefs.remove(_idKey);
    await Device.instance.unregisterPush();
    if (id != null) await _client.deletePusher(PusherId(appId: appId, pushkey: id));
  }

  Future<void> setWanted(bool on) async {
    await _prefs.setBool(_offKey, !on);
    await check();
  }

  /// Beim Abmelden. Der Server vergisst das Gerät dabei von selbst.
  Future<void> stop() async {
    _closed = true;
    _leaving?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    Device.instance.onWake = null;
    await _prefs.remove(_readyKey);
    await _prefs.remove(_idKey);
    await Device.instance.unregisterPush();
    await Device.instance.hold(false);
  }
}
