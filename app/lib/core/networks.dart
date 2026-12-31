import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path_parsing/path_parsing.dart';

import 'accounts.dart';
import 'emojis.dart';
import 'i18n.dart';
import 'logos.dart';

/// Alles, was die App über ein Netzwerk wissen muss.
class NetworkStyle {
  const NetworkStyle(this.id, this.name, this.color, this.appFlows, this.webFlows, this._appHint,
      {this._webHint, this._scan, this.calls = false, this.video = false, this.optional = false});
  final String id, name, _appHint;
  final String? _webHint, _scan;
  final Color color;

  /// Lässt sich dort anrufen, auch mit Video? Sonst öffnet sich nur der Chat in der Original-App.
  final bool calls, video;

  /// Läuft auf dem Server erst, wenn man es dort einschaltet.
  final bool optional;

  /// Anmeldewege in bevorzugter Reihenfolge.
  final List<String> appFlows, webFlows;
  List<String> get preferred => kIsWeb ? webFlows : appFlows;

  /// Dunkle Markenfarben sind auf dunklem Grund kaum zu sehen.
  Color colorOn(Brightness b) {
    if (b == Brightness.light || color.computeLuminance() > 0.22) return color;
    return HSLColor.fromColor(color).withLightness(0.7).toColor();
  }

  String get hint => tr(kIsWeb ? _webHint ?? _scan ?? _appHint : _appHint);

  /// Was in der Original-App zu tun ist, mit dem Text der Bridge, wenn sie einen schickt.
  String todo(String message) => message.isEmpty
      ? tr('{0} is waiting for you to confirm something. Please open the {0} app.', [name])
      : trBridge(message);

  /// Hinweis über einem QR-Code.
  String get scanHint => _scan == null ? hint : tr(_scan);
}

const networkStyles = <String, NetworkStyle>{
  'whatsapp': NetworkStyle('whatsapp', 'WhatsApp', Color(0xFF25D366), ['phone', 'qr'], ['qr', 'phone'],
      'Connect with your phone number.',
      scan: 'Scan the QR code in WhatsApp under “Linked devices”.', calls: true, video: true),
  'signal': NetworkStyle('signal', 'Signal', Color(0xFF3B45FD), ['qr'], ['qr'],
      'Easiest to connect in the web app on a computer.',
      scan: 'Scan the QR code in Signal under “Linked devices”.', calls: true, video: true),
  'telegram': NetworkStyle('telegram', 'Telegram', Color(0xFF26A5E4), ['phone', 'qr'], ['qr', 'phone'],
      'Connect with your phone number.',
      scan: 'Scan the QR code in Telegram under “Devices”.', calls: true, video: true, optional: true),
  'gmessages': NetworkStyle('gmessages', 'Google Messages', Color(0xFF1A73E8), ['google', 'qr'], ['qr', 'google'],
      'With your Google account, as in Google Messages.', webHint: 'Please connect in the Android app.', calls: true),
  'facebook': NetworkStyle('facebook', 'Messenger', Color(0xFF0866FF), ['messenger-lite-android', 'messenger-lite', 'facebook'],
      ['messenger-lite-android', 'messenger-lite'], 'With your Facebook username and password.'),
  'instagram': NetworkStyle('instagram', 'Instagram', Color(0xFFD62976), ['instagram-password', 'android'],
      ['instagram-password', 'android'], 'With username and password.'),
  'linkedin': NetworkStyle(
      'linkedin', 'LinkedIn', Color(0xFF0A66C2), ['password'], ['password'], 'With email and password.'),
  'discord': NetworkStyle('discord', 'Discord', Color(0xFF5865F2), ['token', 'qr', 'machine'], ['qr', 'machine'],
      'With your Discord account. Discord does not allow this officially and could block your account.',
      scan: 'Scan the QR code in the Discord app under “Scan QR Code” in the settings.', optional: true),
};

/// Bubble colors in merged chats, so that the network can be seen at a glance. Own messages are the stronger tone.
extension NetworkBubble on NetworkStyle {
  Color bubble(Brightness brightness, {required bool own}) {
    final c = HSLColor.fromColor(color), dark = brightness == Brightness.dark;
    return c
        .withSaturation(c.saturation.clamp(0, dark ? 0.45 : 0.6))
        .withLightness(dark ? (own ? 0.22 : 0.13) : (own ? 0.84 : 0.93))
        .toColor();
  }
}

/// Logo eines Netzwerks in seinen Farben.
class NetworkLogo extends StatelessWidget {
  const NetworkLogo(this.network, {super.key, required this.size});
  final NetworkStyle network;
  final double size;
  @override
  Widget build(BuildContext context) => CustomPaint(
      size: Size.square(size), painter: _LogoPainter(network, network.colorOn(Theme.of(context).brightness)));
}

final _logos = <String, Path>{};

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.network, this.color);
  final NetworkStyle network;
  final Color color;
  static const _gradient = LinearGradient(
      begin: Alignment.bottomLeft,
      end: Alignment.topRight,
      colors: [Color(0xFFFEDA75), Color(0xFFFA7E1E), Color(0xFFD62976), Color(0xFF962FBF), Color(0xFF4F5BD5)]);

  @override
  void paint(Canvas canvas, Size size) {
    final path = _logos.putIfAbsent(network.id, () {
      final p = _PathBuilder();
      writeSvgPathDataToPath(logoPaths[network.id], p);
      return p.path;
    });
    // Die Vorlagen sind 24 Einheiten breit.
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    if (network.id == 'instagram') paint.shader = _gradient.createShader(const Rect.fromLTWH(0, 0, 24, 24));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.network.id != network.id || old.color != color;
}

class _PathBuilder extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double x1, double y1, double x2, double y2, double x3, double y3) =>
      path.cubicTo(x1, y1, x2, y2, x3, y3);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

const labelPrefix = 'u.';

class _Names extends MatrixDefaultLocalizations {
  const _Names();
  @override
  String get emptyChat => tr('Empty chat');
  @override
  String groupWith(String displayname) => tr('Group with {0}', [displayname]);
}

bool _isBridgeBot(String user) => networkStyles.keys.any((id) => user.startsWith('@${id}bot:'));

/// The account of a bridge or an assistant like Meta AI. They never read anything.
bool isAutomatic(String user) => _isBridgeBot(user) || user.startsWith('@whatsapp_bot-');

/// Partner je Direktchat, gültig für den Eintrag, aus dem er stammt.
final _partners = Expando<(BasicEvent, Map<String, String>)>();

extension A11Room on Room {
  /// Gegenüber in einem Direktchat, wie [directChatMatrixID]. Das SDK baut dafür
  /// bei jedem Aufruf die Liste aller Direktchats neu auf. Für die Chatliste
  /// wächst das quadratisch mit der Zahl der Chats.
  String? get partner {
    if (membership == Membership.invite) return directChatMatrixID;
    final source = client.accountData['m.direct'];
    if (source == null) return null;
    var known = _partners[client];
    if (known == null || !identical(known.$1, source)) {
      final byRoom = <String, String>{};
      for (final MapEntry(key: user, value: rooms) in source.content.entries) {
        if (rooms is! List) continue;
        for (final room in rooms.whereType<String>()) {
          byRoom.putIfAbsent(room, () => user);
        }
      }
      _partners[client] = known = (source, byRoom);
    }
    return known.$2[id.toString()];
  }

  /// Name des Chats. Die Discord-Bridge benennt Direktchats nicht, dann setzt das SDK ihn aus
  /// den Mitgliedern zusammen und zählt dabei den Bot der Bridge mit.
  String get title {
    const names = _Names();
    final heroes = summary.mHeroes ?? const <String>[];
    if (name.isNotEmpty || isBridgeControl || !heroes.any(_isBridgeBot)) return getLocalizedDisplayname(names);
    final other = partner;
    final people = other != null ? [other] : [for (final h in heroes) if (h != client.userID && !_isBridgeBot(h)) h];
    if (people.isEmpty) return names.emptyChat;
    final all = people.map((id) => unsafeGetUserFromMemoryOrFallback(UserId(id)).calcDisplayname(i18n: names)).join(', ');
    return other != null ? all : names.groupWith(all);
  }

  /// Was die Bridge über den Chat sagt.
  Iterable<Map<String, Object?>> get _bridgeInfo => [
        for (final type in const ['m.bridge', 'uk.half-shot.bridge'])
          for (final state in states[type]?.values ?? const <StrippedStateEvent>[]) state.content,
      ];

  /// Netzwerk des Chats laut Bridge, sonst null.
  NetworkStyle? get network {
    for (final info in _bridgeInfo) {
      final bot = info.tryGet<String>('bridgebot') ?? '';
      for (final n in networkStyles.values) {
        if (bot.startsWith('@${n.id}bot:')) return n;
      }
    }
    final other = partner;
    if (other != null) {
      for (final n in networkStyles.values) {
        if (other.startsWith('@${n.id}_')) return n;
      }
    }
    return null;
  }

  /// Kennung des eigenen Kontos, über das der Chat läuft, siehe [Account.id]. Null, wenn die Bridge
  /// keines nennt, etwa bei Gruppen auf einem älteren Server.
  String? get login {
    for (final info in _bridgeInfo) {
      if (info['channel'] case {'fi.mau.receiver': final String id} when id.isNotEmpty) return id;
    }
    return null;
  }

  /// Name des eigenen Kontos, aber nur, wenn es im selben Netzwerk mehrere gibt.
  String? get accountName => switch ((network, login)) {
        (final n?, final id?) => Accounts.of[client]?.name(n.id, id),
        _ => null,
      };

  /// Netzwerk des Chats, bei mehreren Konten dort mit dem Konto.
  String? get networkName => switch (network) { final n? => withAccount(n.name, accountName), null => null };

  /// Members as the network counts them: the bridge's own account sits in every one of its chats, see also MembersPage.
  int get memberCount {
    final joined = summary.mJoinedMemberCount ?? 0;
    return network == null || joined == 0 ? joined : joined - 1;
  }

  /// Tells merged chats apart. Two groups can be in the same network, so theirs starts with the name.
  String get mergedName => switch (networkName) {
        null => title,
        final n when isGroup => '$title ($n)',
        final n => n,
      };

  /// Direct chats belong to a person, groups only go together with groups.
  bool get canMerge => isDirectChat || isGroup;
  bool canMergeWith(Room other) =>
      other.id != id && other.canMerge && isDirectChat == other.isDirectChat;

  /// Direktchat mit [user] über dasselbe eigene Konto wie hier. Gibt es mehrere, gilt der zuletzt benutzte.
  Room? directWith(String user) {
    final ids = client.accountData['m.direct']?.content[user];
    if (ids is! List) return null;
    final mine = login;
    Room? best;
    for (final id in ids.whereType<String>()) {
      final r = client.getRoomById(RoomId(id));
      if (r == null || r.membership != Membership.join || mine != null && (r.login ?? mine) != mine) continue;
      if (best == null || r.latestEventReceivedTime.isAfter(best.latestEventReceivedTime)) best = r;
    }
    return best;
  }

  /// Verwaltungschat mit einer Bridge, für die Chatliste uninteressant.
  bool get isBridgeControl {
    final other = partner;
    return other != null && _isBridgeBot(other);
  }

  /// Was das Netzwerk in diesem Chat kann. Ohne Angabe der Bridge gilt alles als möglich.
  bool can(String feature) {
    final caps = features;
    if (caps == null) return true;
    final v = caps[feature];
    return v is bool ? v : v is num && v > 0;
  }

  bool canSendType(String type) {
    final files = features?['file'];
    return files is! Map || files.containsKey(type);
  }

  /// Nimmt das Netzwerk dieses Dateiformat an? Fehlt die Liste, wird es versucht.
  bool accepts(String type, String mime) {
    final files = features?['file'];
    final f = files is Map ? files[type] : null;
    final known = f is Map ? f['mime_types'] : null;
    if (known is! Map) return canSendType(type);
    final level = known[mime] ?? known['${mime.split('/').first}/*'] ?? known['*/*'];
    return level is num && level > 0;
  }

  /// Kann eine Datei dieser Art einen Text von [length] Zeichen tragen?
  bool canCaption(String type, int length) {
    final files = features?['file'];
    if (files is! Map) return true;
    final f = files[type];
    if (f is! Map) return false;
    final level = f['caption'], most = f['max_caption_length'];
    return level is num && level > 0 && (most is! num || most <= 0 || length <= most);
  }

  Map<String, Object?>? get features => states['com.beeper.room_features']?.values.firstOrNull?.content;

  /// Tippt gerade jemand anderes?
  bool get othersTyping => typingUsers.any((u) => u.id != client.userID);

  bool get archived => isLowPriority;
  bool get muted => pushRuleState != PushRuleState.notify;

  /// In Kanälen und auf Servern kennt die Bridge oft nur wenige Mitglieder, dort zählt ihre Angabe.
  bool get isGroup {
    if (partner != null) return false;
    for (final info in _bridgeInfo) {
      if (!info.containsKey('bridgebot')) continue;
      // Ohne Angabe ist es eine Gruppe oder ein Kanal.
      return (info['com.beeper.room_type.v2'] ?? info['com.beeper.room_type']) != 'dm';
    }
    return (summary.mJoinedMemberCount ?? 0) > 2;
  }

  /// Nur mit diesen Emojis kann man hier reagieren, null heißt mit allen. Eigene Emojis
  /// von Telegram und Discord sind eine mxc-Adresse und lassen sich nicht auswählen.
  List<String>? get allowedReactions => switch (features?['allowed_reactions']) {
        final List<Object?> list when list.isNotEmpty => [
            for (final a in list.whereType<String>())
              if (!a.startsWith('mxc://')) a,
          ],
        _ => null,
      };

  /// Emojis, mit denen man hier reagieren kann: die üblichen, soweit erlaubt, aufgefüllt mit
  /// anderen erlaubten. Manche Netzwerke und Gruppen lassen nur bestimmte zu.
  List<String> reactions(List<String> usual) {
    final allowed = allowedReactions;
    if (allowed == null) return usual;
    final list = {for (final a in allowed) plainEmoji(a): a};
    final known = {for (final u in usual) if (list.containsKey(plainEmoji(u))) plainEmoji(u): u};
    return {...known, for (final MapEntry(:key, :value) in list.entries) if (!known.containsKey(key)) key: value}
        .values
        .take(usual.length)
        .toList();
  }

  List<String> get labels =>
      [for (final t in tags.keys) if (t.startsWith(labelPrefix)) t.substring(labelPrefix.length)]..sort();
}
