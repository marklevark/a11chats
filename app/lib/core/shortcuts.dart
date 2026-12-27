import 'package:flutter/services.dart';

import 'i18n.dart';

/// Was sich mit der Tastatur auslösen lässt, vor allem im Browser.
enum Shortcut { search, previous, next, archive, read, mute, find, create, help, close }

/// Buchstaben zählen nach ihrer Lage: mit Alt gedrückt ergeben sie auf manchen Tastaturen Sonderzeichen.
final _letters = {
  PhysicalKeyboardKey.keyA: Shortcut.archive,
  PhysicalKeyboardKey.keyU: Shortcut.read,
  PhysicalKeyboardKey.keyM: Shortcut.mute,
  PhysicalKeyboardKey.keyF: Shortcut.find,
  PhysicalKeyboardKey.keyN: Shortcut.create,
  PhysicalKeyboardKey.keyH: Shortcut.help,
};

Shortcut? shortcutOf(KeyEvent e, [HardwareKeyboard? keyboard]) {
  final k = keyboard ?? HardwareKeyboard.instance;
  final alt = k.isAltPressed, shift = k.isShiftPressed, command = k.isControlPressed || k.isMetaPressed;
  if (e is KeyUpEvent) return null;
  if (alt && !shift && !command) {
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) return Shortcut.previous;
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) return Shortcut.next;
  }
  // Alles andere soll beim Gedrückthalten nicht mehrmals geschehen.
  if (e is! KeyDownEvent) return null;
  if (alt && shift && !command) return _letters[e.physicalKey];
  if (command && !alt && !shift && e.physicalKey == PhysicalKeyboardKey.keyK) return Shortcut.search;
  if (!alt && !shift && !command && e.logicalKey == LogicalKeyboardKey.escape) return Shortcut.close;
  return null;
}

/// Für die Übersicht in den Einstellungen.
List<(String, String)> get shortcutHelp => [
      (tr('Ctrl + K'), tr('Search chats and messages')),
      (tr('Alt + ↑ or ↓'), tr('Previous or next chat')),
      (tr('Alt + Shift + {0}', ['N']), tr('New chat')),
      (tr('Alt + Shift + {0}', ['F']), tr('Search in this chat')),
      (tr('Alt + Shift + {0}', ['A']), tr('Archive or unarchive this chat')),
      (tr('Alt + Shift + {0}', ['U']), tr('Mark this chat as read or unread')),
      (tr('Alt + Shift + {0}', ['M']), tr('Mute or unmute this chat')),
      (tr('Alt + Shift + {0}', ['H']), tr('Show this overview')),
      (tr('Esc'), tr('Close search, selection or reply')),
    ];
