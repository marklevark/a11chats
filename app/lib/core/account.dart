import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_vodozemac/flutter_vodozemac.dart' as vod_init;
import 'package:http/http.dart' as http;
import 'package:matrix/encryption/utils/crypto_setup_extension.dart';
import 'package:matrix/matrix.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' as sqflite;
import 'package:vodozemac/vodozemac.dart' show CryptoUtils;

import '../api.dart';

/// Aus dem Passwort abgeleitete Schlüssel. Der Server bekommt nur [login] zu
/// sehen und kann daraus weder das Passwort noch [storage] berechnen.
class DerivedKeys {
  DerivedKeys._(this.login, this.storage);
  final String login, storage;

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
  AccountService(this.client);
  final Client client;

  /// Falls die alten Nachrichtenschlüssel nicht geladen werden konnten.
  String? cryptoProblem;

  static Future<AccountService> create() async {
    await vod_init.init(wasmPath: './assets/assets/vodozemac/');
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
        importantStateEvents: {'m.bridge', 'uk.half-shot.bridge'},
        verificationMethods: const {},
        shareKeysWith: ShareKeysWith.all,
        logLevel: kReleaseMode ? Level.warning : Level.info);
    final service = AccountService(client);
    await client.init(waitForFirstSync: false, waitUntilLoadCompletedLoaded: false);
    service._watchInvites();
    return service;
  }

  bool get loggedIn => client.isLogged();
  Session get session => Session(client.homeserver!, client.userID!, client.accessToken!);

  Future<void> login(Uri server, String userInput, String password) async {
    final user = userInput.trim().toLowerCase();
    if (user.isEmpty || password.isEmpty) throw ApiException('Bitte Benutzername und Passwort eingeben.');
    final keys = DerivedKeys.from(user, await _serverName(server), password);
    client.homeserver = server;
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
        MatrixError.M_FORBIDDEN => 'Benutzername oder Passwort ist falsch.',
        MatrixError.M_LIMIT_EXCEEDED => 'Zu viele Versuche. Bitte kurz warten.',
        _ => 'Anmeldung fehlgeschlagen: ${e.errorMessage}',
      });
    } on http.ClientException {
      throw ApiException('Der Server ist nicht erreichbar. Bitte Adresse und Internetverbindung prüfen.');
    }
    await _setUpEncryption(user, keys);
    notifyListeners();
  }

  Future<void> _login(String user, String password) => client.login(LoginType.mLoginPassword,
      identifier: AuthenticationUserIdentifier(user: user),
      password: password,
      initialDeviceDisplayName: kIsWeb ? 'a11chats Web' : 'a11chats Android');

  /// Der Server nennt seinen Namen selbst, die Adresse kann davon abweichen.
  Future<String> _serverName(Uri server) async {
    try {
      final r = await http.get(server.replace(path: '/.well-known/matrix/client')).timeout(const Duration(seconds: 15));
      final base = ((jsonDecode(r.body) as Map)['m.homeserver'] as Map)['base_url'] as String;
      return Uri.parse(base).host;
    } catch (_) {
      throw ApiException('Unter dieser Adresse wurde kein a11chats-Server gefunden.');
    }
  }

  Future<void> _setUpEncryption(String user, DerivedKeys keys) async {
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
    } catch (e, s) {
      Logs().e('Verschlüsselung konnte nicht eingerichtet werden', e, s);
      cryptoProblem = 'Ältere Nachrichten lassen sich auf diesem Gerät nicht entschlüsseln.';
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
    try {
      await client.logout();
    } catch (_) {
      await client.clear();
    }
    notifyListeners();
  }
}
