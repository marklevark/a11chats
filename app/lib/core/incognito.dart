import 'package:matrix/matrix.dart';

import 'store.dart';

// Reading without others seeing it. Added in this fork.

extension Incognito on Room {
  bool get incognito => Store.of[client]?.isIncognito(id) ?? false;

  /// Marks everything up to [event] as read on all own devices. The network only hears about it
  /// if the chat is not incognito, or with [tell]: the server keeps private receipts from the bridges.
  Future<void> readUpTo(EventId event, {bool tell = false}) =>
      setReadMarker(event, mRead: event, public: tell || !incognito);
}
