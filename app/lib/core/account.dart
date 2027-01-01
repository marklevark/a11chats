import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_vodozemac/flutter_vodozemac.dart' as vod_init;
import 'package:http/http.dart' as http;
import 'package:matrix/encryption/utils/crypto_setup_extension.dart';
import 'package:matrix/matrix.dart' hide Contact, Device;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:vodozemac/vodozemac.dart' show CryptoUtils;
import 'package:vodozemac/vodozemac.dart' as vod show isInitialized;

import '../api.dart';
import 'accounts.dart';
import 'background.dart';
import 'backup.dart';
import 'contacts.dart';
import 'device.dart';
import 'drafts.dart';
import 'emojis.dart';
import 'health.dart';
import 'history.dart';
import 'saved_files.dart';
import 'schedule.dart';
import 'server_fetch.dart';
import 'imports.dart';
import 'outbox.dart';
import 'poll.dart';
import 'push.dart';
import 'read_times.dart';
import 'server_update.dart';
import 'share.dart';
import 'store.dart';
import 'i18n.dart';

/// Aus dem Passwort abgeleitete Schlüssel. Der Server bekommt nur [login] zu
/// sehen und kann daraus weder das Passwort noch [storage] berechnen.
class DerivedKeys {
  DerivedKeys._(this.login, this.storage);
  DerivedKeys.fromJson(Map<String, dynamic> j) : this._(j['login'] as String, j['storage'] as String);
  Map<String, String> toJson() => {'login': login, 'storage': storage};
  final String login, storage;

  /// Schlüssel für die Einstellungen, die alle Geräte gemeinsam haben.
  Uint8List get data => CryptoUtils.hmac(
      key: Uint8List.fromList(utf8.encode(storage)), input: Uint8List.fromList(utf8.encode('a11chats/data')));

  static const iterations = 600000;

  static DerivedKeys from(String user, String serverName, String password) {
    String derive(String purpose) {
      final bytes = CryptoUtils.pbkdf2(
          passphrase: Uint8List.fromList(utf8.encode(password)),
          salt: Uint8List.fromList(utf8.encode('a11chats/$purpose/@$user:$serverName')),
          iterations: iterations);
      return [for (final b in bytes.take(32)) b.toRadixString(16).padLeft(2, '0')].join();
    }

    return DerivedKeys._(derive('login'), derive('storage'));
  }
}

/// Anmeldung, Sitzung und Verschlüsselung.
class AccountService extends ChangeNotifier {
  AccountService(this.client, this._prefs)
      : store = Store(client, _prefs),
        usage = Usage(_prefs),
        drafts = Drafts(_prefs) {
    Accounts.of[client] = _accounts;
    Store.of[client] = store;
    ReadTimes.of[client] = _readTimes;
    SavedFiles.of[client] = _savedFiles;
    RecentEmojis.of[client] = _recentEmojis;
  }
  final Client client;
  final SharedPreferences _prefs;

  /// Schlüssel einer noch nicht fertigen Einrichtung. Wird die App währenddessen
  /// beendet, geht es beim nächsten Start damit weiter. Danach wird er gelöscht.
  static const _pendingKey = 'pendingSetup';
  bool _signingIn = false;
  final Store store;
  final Usage usage;
  final Drafts drafts;
  late final _accounts = Accounts(_prefs);
  late final _readTimes = ReadTimes(client, _prefs);
  late final _savedFiles = SavedFiles(_prefs);
  late final _recentEmojis = RecentEmojis(_prefs);

  /// Alte Nachrichten zum Durchsuchen, verschlüsselt auf dem Gerät.
  late final history = History(client, () => store.derive('search'));
  late final planned = PlannedList(client);

  /// Alles, was gerade im Hintergrund verschickt wird.
  late final outbox = Outbox(client);
  Background? _background;
  Connection? _connection;

  /// Wie die App von neuen Nachrichten erfährt. Null vor der Anmeldung.
  Connection? get connection => _connection;
  Contacts? _contacts;
  Api? _api;
  Api get api => _api ??= Api(session);
  ServerUpdate? _serverUpdate;
  ServerUpdate get serverUpdate => _serverUpdate ??= ServerUpdate(api);
  Health? _health;
  Health get health => _health ??= Health(api, _prefs, accounts: _accounts);
  BackupState? _backup;
  BackupState get backup => _backup ??= BackupState(api);
  Imports? _imports;
  Imports get imports => _imports ??= Imports(session);
  Contacts get contacts => _contacts ??= Contacts(api, client);

  /// Falls die alten Nachrichtenschlüssel nicht geladen werden konnten.
  String? cryptoProblem;

  /// Jeder Hintergrund-Thread lädt sie für sich. Im Browser gibt es nur einen, dort wäre ein zweites Mal ein Fehler.
  static Future<void> loadCrypto() async {
    if (!vod.isInitialized()) await vod_init.init(wasmPath: './assets/assets/vodozemac/');
  }

  static Future<AccountService> create(SharedPreferences prefs) async {
    await loadCrypto();
    final MatrixSdkDatabase database;
    if (kIsWeb) {
      database = await MatrixSdkDatabase.init('a11chats');
    } else {
      final dir = await getApplicationSupportDirectory();
      final cache = await getTemporaryDirectory();
      database = await MatrixSdkDatabase.init('a11chats',
          database: await sqflite.openDatabase('${dir.path}/a11chats.sqlite'),
          maxFileSize: 20 * 1024 * 1024,
          fileStorageLocation: cache.uri,
          deleteFilesAfterDuration: const Duration(days: 60));
    }
    final client = Client('a11chats',
        database: database,
        importantStateEvents: {'m.bridge', 'uk.half-shot.bridge', 'com.beeper.room_features', 'com.beeper.disappearing_timer'},
        roomPreviewLastEvents: {'org.matrix.msc3381.poll.start'},
        verificationMethods: const {},
        // Sonst steht die Oberfläche still, solange ein Foto verkleinert oder entschlüsselt wird.
        nativeImplementations: NativeImplementationsIsolate(compute, vodozemacInit: loadCrypto),
        shareKeysWith: ShareKeysWith.all,
        logLevel: kReleaseMode ? Level.warning : Level.info);
    final service = AccountService(client, prefs);
    // Kann schon beim ersten Abholen etwas zu melden sein, bevor [Background] zuhört.
    final missed = <Event>[];
    final listening = [
      client.onNotification.stream.listen(missed.add),
      client.onTimelineEvent.stream.where(Background.isQuietCall).listen(missed.add),
    ];
    // Weckt Google die App, holt sie einmal ab und bleibt nicht verbunden.
    if (Connection.isReady(prefs)) client.backgroundSync = false;
    await client.init(waitForFirstSync: false, waitUntilLoadCompletedLoaded: false);
    service._watchInvites();
    if (service.loggedIn) {
      await service._begin(missed);
      unawaited(service._resumeSetup());
    } else {
      client.backgroundSync = true;
      await prefs.remove(_pendingKey);
    }
    for (final l in listening) {
      unawaited(l.cancel());
    }
    unawaited(Device.instance.ready());
    return service;
  }

  /// Erst wenn auch die Schlüssel eingerichtet sind, ist die Anmeldung fertig.
  bool get loggedIn => client.isLogged() && !_signingIn;
  Session get session => Session(client.homeserver!, client.userID!, client.accessToken!);

  Future<void> login(Uri server, String userInput, String password) async {
    final user = userInput.trim().toLowerCase();
    if (user.isEmpty || password.isEmpty) throw ApiException(tr('Please enter username and password.'));
    final keys = DerivedKeys.from(user, await _serverName(server), password);
    client.homeserver = server;
    _signingIn = true;
    try {
      await store.setKey(keys.data);
      await _prefs.setString(_pendingKey, jsonEncode({'user': user, ...keys.toJson()}));
      await _signIn(user, password, keys);
      await client.firstSyncReceived;
      if (_synced) {
        await _setUpEncryption(user, keys);
      } else {
        // Viele Chats: Die App zeigt schon, dass sie lädt, die Schlüssel folgen danach.
        unawaited(_resumeSetup());
      }
      await _begin();
    } catch (_) {
      if (!client.isLogged()) {
        await store.setKey(null);
        await _prefs.remove(_pendingKey);
      }
      rethrow;
    } finally {
      _signingIn = false;
      notifyListeners();
    }
  }

  Future<void> _resumeSetup() async {
    final text = _prefs.getString(_pendingKey);
    if (text == null) return;
    final j = jsonDecode(text) as Map<String, dynamic>;
    await _setUpEncryption(j['user'] as String, DerivedKeys.fromJson(j));
    _background?.retryPreviews();
    notifyListeners();
  }

  Future<void> _signIn(String user, String password, DerivedKeys keys) async {
    try {
      try {
        await _login(user, keys.login);
      } on MatrixException catch (e) {
        if (e.error != MatrixError.M_FORBIDDEN) rethrow;
        // Konto aus einer früheren Version: einmalig auf die Ableitung umstellen.
        await _login(user, password);
        await client.changePassword(keys.login, oldPassword: password, logoutDevices: false);
      }
    } on MatrixException catch (e) {
      throw ApiException(switch (e.error) {
        MatrixError.M_FORBIDDEN => tr('Wrong username or password.'),
        MatrixError.M_LIMIT_EXCEEDED => tr('Too many attempts. Please wait a moment.'),
        _ => tr('Sign-in failed: {0}', [e.errorMessage]),
      });
    } on http.ClientException {
      throw ApiException(tr('The server can\'t be reached. Please check the address and your internet connection.'));
    }
  }

  Future<void> _begin([List<Event> missed = const []]) async {
    PollCounter.of[client] = PollCounter(api);
    if (kIsWeb) ServerFetch.session = () => session;
    _readTimes.keep(client.rooms);
    await store.reload();
    final background = _background ??= Background(this, _prefs, missed: missed);
    unawaited((_connection ??= Connection(client, _prefs, api, background)).start());
  }

  Future<void> _login(String user, String password) => client.login(LoginType.mLoginPassword,
      identifier: AuthenticationUserIdentifier(user: user),
      password: password,
      initialDeviceDisplayName: kIsWeb ? 'A11Chats Web' : 'A11Chats Android');

  /// Der Server nennt seinen Namen selbst, die Adresse kann davon abweichen.
  Future<String> _serverName(Uri server) async {
    try {
      final r = await http.get(server.replace(path: '/.well-known/matrix/client')).timeout(const Duration(seconds: 15));
      final base = ((jsonDecode(r.body) as Map)['m.homeserver'] as Map)['base_url'] as String;
      return Uri.parse(base).host;
    } catch (_) {
      throw ApiException(tr('No A11Chats server was found at this address.'));
    }
  }

  /// Kennt die App schon alles, was sie zum Einrichten der Schlüssel braucht?
  bool get _synced =>
      client.prevBatch != null && client.userDeviceKeys[client.userID]?.deviceKeys[client.deviceID] != null;

  /// Wartet auf den ersten vollständigen Abruf. Das SDK bricht ihn nach 10 Sekunden ab, meldet ihn
  /// trotzdem als erledigt und holt ihn erst danach ohne Zeitgrenze nach. Liefert false, wenn sich
  /// der Nutzer inzwischen abgemeldet hat.
  Future<bool> _waitForSync() async {
    final device = client.deviceID;
    if (!_synced) await client.onSyncStatus.stream.firstWhere((_) => client.deviceID != device || _synced);
    return client.deviceID == device;
  }

  Future<void> _setUpEncryption(String user, DerivedKeys keys) async {
    if (!await _waitForSync()) return;
    final uia = client.onUiaRequest.stream.listen((r) => r.completeStage(AuthenticationPassword(
        session: r.session, password: keys.login, identifier: AuthenticationUserIdentifier(user: user))));
    try {
      final state = await client.getCryptoIdentityState();
      if (!state.initialized) {
        await client.initCryptoIdentity(passphrase: keys.storage);
      } else if (!state.connected) {
        await client.restoreCryptoIdentity(keys.storage);
      }
      cryptoProblem = null;
      await _prefs.remove(_pendingKey);
    } catch (e, s) {
      Logs().e('Encryption setup failed', e, s);
      cryptoProblem = tr('Older messages can\'t be decrypted on this device.');
    } finally {
      await uia.cancel();
    }
  }

  /// Einladungen der eigenen Bridges sind Chats und werden direkt angenommen.
  void _watchInvites() {
    client.onSync.stream.listen((_) {
      for (final room in client.rooms.where((r) => r.membership == Membership.invite)) {
        final inviter = room.getState(EventTypes.RoomMember, client.userID!)?.senderId;
        if (inviter != null && inviter.endsWith(':${client.userID!.split(':').last}')) room.join().ignore();
      }
    });
  }

  Future<void> logout() async {
    outbox.clear();
    await _connection?.stop();
    _connection = null;
    _background?.dispose();
    _background = null;
    PollCounter.of[client] = null;
    _api = null;
    _serverUpdate?.dispose();
    _serverUpdate = null;
    _backup?.dispose();
    _backup = null;
    await _health?.clear();
    _health = null;
    await _accounts.clear();
    await drafts.clear();
    await _savedFiles.clear();
    await _readTimes.clear();
    await _recentEmojis.clear();
    planned.clear();
    await history.clear();
    _contacts = null;
    _imports?.dispose();
    _imports = null;
    await Device.instance.stopBackground();
    await usage.clear();
    await store.setKey(null);
    await _prefs.remove(_pendingKey);
    try {
      await client.logout();
    } catch (_) {
      await client.clear();
    }
    notifyListeners();
  }
}
