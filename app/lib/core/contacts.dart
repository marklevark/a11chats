import 'package:matrix/matrix.dart' hide Contact, Device;

import '../api.dart';
import 'fuzzy.dart';
import 'networks.dart';

class Contact {
  const Contact({required this.network, required this.id, required this.name, this.avatar, this.phone, this.username, this.mxid, this.room});
  Contact.fromJson(this.network, Map<String, dynamic> j)
      : id = j['id'] as String,
        name = _name(j),
        avatar = Uri.tryParse(j['avatar_url'] as String? ?? ''),
        phone = _identifier(j, 'tel:'),
        username = const ['instagram:', 'linkedin:', 'signal:', 'telegram:', 'discord:']
            .map((p) => _identifier(j, p))
            .nonNulls
            .firstOrNull,
        mxid = j['mxid'] as String?,
        room = _filled(j['dm_room_mxid']);
  final String network, id, name;
  final Uri? avatar;
  final String? phone, username, mxid, room;

  /// Kennung im Netzwerk selbst, etwa die Nummer des Telegram-Kontos.
  String? get remoteId => RegExp('^@${network}_([0-9]+):').firstMatch(mxid ?? '')?[1];

  /// Telegram-Bots und Meldungen von Telegram selbst gehören nicht ins Telefonbuch.
  bool get isService =>
      network == 'telegram' && (remoteId == '777000' || (phone == null && (username?.toLowerCase().endsWith('bot') ?? false)));

  static String? _filled(Object? v) => v is String && v.isNotEmpty ? v : null;
  static String? _identifier(Map<String, dynamic> j, String prefix) {
    for (final i in (j['identifiers'] as List? ?? const [])) {
      if (i is String && i.startsWith(prefix)) return i.substring(prefix.length);
    }
    return null;
  }

  static String _name(Map<String, dynamic> j) => _filled(j['name']) ?? _identifier(j, 'tel:') ?? j['id'] as String;
}

/// Nur Ziffern mit führendem Plus, damit gleiche Nummern gleich aussehen.
String? normalPhone(String input) {
  var s = input.replaceAll(RegExp(r'[^0-9+]'), '');
  if (s.startsWith('00')) s = '+${s.substring(2)}';
  return RegExp(r'^\+[1-9][0-9]{6,14}$').hasMatch(s) ? s : null;
}

/// Erster echter Name, das kann auch nur ein Emoji sein. Fehlt einer, trägt die Bridge die Nummer als Namen ein.
String? bestName(Iterable<String> names) {
  for (final n in names) {
    if (n.contains(RegExp(r'[\p{L}\p{So}]', unicode: true)) && n != 'Unbekannt') return n.trim();
  }
  return null;
}

/// Zeilen fürs Telefonbuch. Chats mit derselben Nummer und vom Nutzer zusammengefasste Chats sind
/// dieselbe Person. Sie heißt überall gleich, und zwar wie in WhatsApp, sofern dort ein Name bekannt ist.
List<Map<String, Object?>> addressBook(List<Contact> everyone, List<String> Function(String room) personOf) {
  final list = everyone.where((c) => !c.isService);
  final sorted = [
    for (final c in list) if (c.network == 'whatsapp') c,
    for (final c in list) if (c.network != 'whatsapp') c,
  ];
  // Jede Nummer und jeder Chat zeigt auf eine andere Kennung derselben Person, die letzte steht für sie.
  final same = <String, String>{};
  String person(String key) {
    while (same[key] != null) {
      key = same[key]!;
    }
    return key;
  }

  String own(Contact c) => c.room ?? '${c.network}/${c.id}';
  for (final c in sorted) {
    for (final key in [...personOf(own(c)), ?c.phone]) {
      final (a, b) = (person(key), person(own(c)));
      if (a != b) same[a] = b;
    }
  }
  final names = <String, String>{};
  for (final c in sorted) {
    if (bestName([c.name]) case final name?) names.putIfAbsent(person(own(c)), () => name);
  }
  return [
    for (final c in sorted)
      {
        'person': person(own(c)),
        'room': c.room,
        'name': names[person(own(c))] ?? c.name,
        'phone': c.phone,
        'network': networkStyles[c.network]!.name,
      },
  ];
}

/// Vielleicht dieselbe Person: gleiche Telefonnummer oder, wenn [phone] falsch ist, nur gleicher Name.
/// Jeder Eintrag in [people] steht für die Chats, die schon zusammengefasst sind.
typedef Suggestion = ({bool phone, List<List<Contact>> people});

final _word = RegExp(r'\p{L}+', unicode: true);

/// Gleiche Namen ergeben denselben Schlüssel, egal in welcher Reihenfolge und Schreibweise.
/// Ein einzelner Vorname sagt zu wenig, dann gibt es keinen.
String? _nameKey(String name) {
  final words = [for (final m in _word.allMatches(fold(name))) m[0]!]..sort();
  return words.length < 2 ? null : words.join(' ');
}

/// Vorschläge, welche Chats sich zusammenfassen lassen. Jeder Chat steht höchstens in einem,
/// gleiche Nummern gehen vor. [notSame] sind Chats, für die der Nutzer das abgelehnt hat.
List<Suggestion> suggestMerges(
    List<Contact> everyone, List<String> Function(String room) personOf, List<List<String>> notSame) {
  final people = <String, List<Contact>>{};
  for (final c in everyone) {
    if (c.room case final room? when !c.isService) (people[personOf(room).first] ??= []).add(c);
  }
  final refused = [for (final n in notSame) n.toSet()];
  final out = <Suggestion>[], used = <String>{};
  for (final phone in [true, false]) {
    final same = <String, Set<String>>{};
    for (final MapEntry(key: id, value: chats) in people.entries) {
      for (final c in chats) {
        final key = phone ? c.phone : _nameKey(c.name);
        if (key != null) (same[key] ??= {}).add(id);
      }
    }
    for (final ids in same.values) {
      final free = ids.difference(used);
      if (free.length < 2) continue;
      final rooms = [for (final id in free) for (final c in people[id]!) c.room!];
      if (refused.any((n) => n.containsAll(rooms))) continue;
      used.addAll(free);
      out.add((phone: phone, people: [for (final id in free) people[id]!]));
    }
  }
  return out;
}

/// Telefonnummer aus der Kennung, falls das Netzwerk sie dort nennt.
String? phoneFromId(String? mxid) {
  final m = RegExp(r'^@whatsapp_([1-9][0-9]{6,14}):').firstMatch(mxid ?? '');
  return m == null ? null : '+${m[1]}';
}

class Contacts {
  Contacts(this.api, this.client);
  final Api api;
  final Client client;
  final _cache = <String, List<Contact>>{};

  /// Kontakte eines Kontos, siehe [Account.id].
  Future<List<Contact>> of(String network, {String? login, bool refresh = false}) async {
    final key = '$network/$login';
    if (!refresh && _cache[key] != null) return _cache[key]!;
    final list = await api.contacts(network, login: login);
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return _cache[key] = list;
  }

  final _everyone = <String, Future<List<Contact>>>{};

  /// Auch Personen, die nicht im Telefonbuch stehen. Nur sie haben sonst weder Nummer noch Namen.
  Future<List<Contact>> _known(String network, String? login) => _everyone['$network/$login'] ??= () async {
        final out = <Contact>[];
        // Nur WhatsApp sucht ohne Text im eigenen Verzeichnis, andere fragen dafür ihren Anbieter.
        for (final load in [
          () => of(network, login: login),
          if (network == 'whatsapp') () => api.searchUsers(network, '', login: login),
        ]) {
          try {
            out.addAll(await load());
          } on ApiException {
            // Nicht jedes Netzwerk liefert eine Kontaktliste.
          }
        }
        if (out.isEmpty) _everyone.remove('$network/$login')?.ignore();
        return out;
      }();

  /// Person hinter einem Direktchat. [known] ist die Kontaktliste seines Kontos, falls sie schon da ist.
  Future<Contact?> forRoom(Room room, [List<Contact>? known]) async {
    final net = room.network?.id;
    final other = room.directChatMatrixID;
    if (net == null || other == null) return null;
    return _find(net, room.login, other, room.title, room: room.id, avatar: room.avatar, known: known);
  }

  /// Jemand aus einer Gruppe, auch ohne Direktchat.
  Future<Contact> forMember(Room group, String user, String name) => _find(group.network!.id, group.login, user, name);

  Future<Contact> _find(String net, String? login, String other, String title,
      {String? room, Uri? avatar, List<Contact>? known}) async {
    final hits = [for (final c in known ?? await _known(net, login)) if (room != null && c.room == room || c.mxid == other) c];
    final hit = hits.firstOrNull;
    final phone = hits.map((c) => c.phone).nonNulls.firstOrNull ?? phoneFromId(other) ?? normalPhone(title);
    return Contact(
        network: net,
        id: hit?.id ?? other,
        name: bestName([for (final c in hits) c.name, title]) ?? phone ?? title,
        avatar: hit?.avatar ?? avatar,
        phone: phone,
        username: hit?.username,
        mxid: other,
        room: room ?? hit?.room);
  }

  /// Alle Personen mit Direktchat, wie sie ins Telefonbuch sollen.
  Future<List<Contact>> direct({bool refresh = false}) async {
    if (refresh) {
      _everyone.clear();
      _cache.clear();
    }
    final rooms = [
      for (final r in client.rooms)
        if (r.membership == Membership.join && r.isDirectChat && !r.isBridgeControl && r.network != null) r,
    ];
    // Jedes Konto nur einmal und alle zugleich fragen. Antwortet eine Bridge nicht, wartete sonst jeder Chat neu auf sie.
    final accounts = {for (final r in rooms) (r.network!.id, r.login)}.toList();
    final lists = await Future.wait([for (final (net, login) in accounts) _known(net, login)]);
    final known = Map.fromIterables(accounts, lists);
    return [for (final r in rooms) ?await forRoom(r, known[(r.network!.id, r.login)])];
  }

  /// Chats, die laut Telefonnummer zur selben Person gehören.
  Future<List<Room>> samePerson(Room room) async {
    final phone = (await forRoom(room))?.phone;
    if (phone == null) return const [];
    return [
      for (final c in await direct())
        if (c.room != room.id && c.phone == phone) ?client.getRoomById(RoomId(c.room!)),
    ];
  }
}
