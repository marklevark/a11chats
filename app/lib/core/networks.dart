import 'package:matrix/matrix.dart';
import 'package:material_ui/material_ui.dart';

/// Netzwerke mit eigenen Farben und Symbolen, keine Markenzeichen der Anbieter.
class NetworkStyle {
  const NetworkStyle(this.id, this.name, this.icon, this.color);
  final String id, name;
  final IconData icon;
  final Color color;
}

const networkStyles = <String, NetworkStyle>{
  'whatsapp': NetworkStyle('whatsapp', 'WhatsApp', Icons.phone_in_talk_outlined, Color(0xFF3F7D5B)),
  'signal': NetworkStyle('signal', 'Signal', Icons.lock_outline, Color(0xFF4A64B0)),
  'gmessages': NetworkStyle('gmessages', 'SMS und RCS', Icons.sms_outlined, Color(0xFF8A6A1F)),
  'instagram': NetworkStyle('instagram', 'Instagram', Icons.photo_camera_outlined, Color(0xFF9B4468)),
  'linkedin': NetworkStyle('linkedin', 'LinkedIn', Icons.work_outline, Color(0xFF3B6E84)),
};

const labelPrefix = 'u.';

class _German extends MatrixDefaultLocalizations {
  const _German();
  @override
  String get emptyChat => 'Leerer Chat';
  @override
  String groupWith(String displayname) => 'Gruppe mit $displayname';
}

extension A11Room on Room {
  String get title => getLocalizedDisplayname(const _German());

  /// Netzwerk des Chats laut Bridge, sonst null.
  NetworkStyle? get network {
    for (final type in const ['m.bridge', 'uk.half-shot.bridge']) {
      for (final state in states[type]?.values ?? const <StrippedStateEvent>[]) {
        final bot = state.content.tryGet<String>('bridgebot') ?? '';
        for (final n in networkStyles.values) {
          if (bot.startsWith('@${n.id}bot:')) return n;
        }
      }
    }
    final other = directChatMatrixID;
    if (other != null) {
      for (final n in networkStyles.values) {
        if (other.startsWith('@${n.id}_')) return n;
      }
    }
    return null;
  }

  /// Verwaltungschat mit einer Bridge, für die Chatliste uninteressant.
  bool get isBridgeControl {
    final other = directChatMatrixID;
    return other != null && networkStyles.keys.any((id) => other.startsWith('@${id}bot:'));
  }

  /// Was das Netzwerk in diesem Chat kann. Ohne Angabe der Bridge gilt alles als möglich.
  bool can(String feature) {
    final caps = _features;
    if (caps == null) return true;
    final v = caps[feature];
    return v is bool ? v : v is num && v > 0;
  }

  bool canSendType(String type) {
    final files = _features?['file'];
    return files is! Map || files.containsKey(type);
  }

  Map<String, Object?>? get _features => states['com.beeper.room_features']?.values.firstOrNull?.content;

  /// Tippt gerade jemand anderes?
  bool get othersTyping => typingUsers.any((u) => u.id != client.userID);

  bool get archived => isLowPriority;
  bool get muted => pushRuleState != PushRuleState.notify;
  bool get isGroup => !isDirectChat && (summary.mJoinedMemberCount ?? 0) > 2;

  List<String> get labels =>
      [for (final t in tags.keys) if (t.startsWith(labelPrefix)) t.substring(labelPrefix.length)]..sort();
}
