import 'package:flutter/services.dart';

/// Anfang eines Listenpunkts: Einzug, Strich oder Punkt oder Zahl mit . oder ), dann Abstand.
final _item = RegExp(r'^([ \t]*)(?:([-*•–])|(\d{1,3})([.)]))([ \t]+)');

/// Führt Listen beim Schreiben weiter: Eine neue Zeile hinter einem Punkt beginnt mit dem nächsten, eine neue
/// Zeile in einem leeren Punkt beendet die Liste.
class ListFormatter extends TextInputFormatter {
  const ListFormatter();

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (!_brokeLine(oldValue, newValue)) return newValue;
    final at = newValue.selection.baseOffset;
    final before = newValue.text.substring(0, at - 1), after = newValue.text.substring(at);
    final start = before.lastIndexOf('\n') + 1, above = before.substring(0, start), line = before.substring(start);
    final m = _item.firstMatch(line);
    if (m == null) return newValue;
    final number = int.tryParse(m[3] ?? '');
    // „24. Dezember“ am Zeilenanfang ist noch keine Liste.
    if (number != null && number > 1 && !above.split('\n').any((l) => _follows(_item.firstMatch(l), m))) return newValue;
    if (m.end == line.length && (after.isEmpty || after.startsWith('\n'))) return _value(above, after);
    final marker = number == null ? m[0]! : '${m[1]}${number + 1}${m[4]}${m[5]}';
    return _value('$before\n$marker', number == null ? after : _renumber(after, m, number + 1));
  }

  static TextEditingValue _value(String before, String after) =>
      TextEditingValue(text: '$before$after', selection: TextSelection.collapsed(offset: before.length));

  /// Ob gerade nur eine Zeile umbrochen wurde. Das Wort davor darf die Tastatur dabei noch korrigiert haben.
  static bool _brokeLine(TextEditingValue old, TextEditingValue now) {
    final was = old.selection, at = now.selection.baseOffset;
    if (!was.isValid || !now.selection.isCollapsed || at < 1 || now.text[at - 1] != '\n') return false;
    if (now.text.substring(at) != was.textAfter(old.text)) return false;
    final before = now.text.substring(0, at - 1), had = was.textBefore(old.text);
    if (before == had) return true;
    final word = old.composing;
    return word.isValid &&
        !word.isCollapsed &&
        word.end == had.length &&
        before.startsWith(had.substring(0, word.start)) &&
        !before.substring(word.start).contains('\n');
  }

  /// Zählt die Punkte hinter einem eingeschobenen weiter. [used] ist dessen Zahl.
  static String _renumber(String after, RegExpMatch like, int used) {
    final lines = after.split('\n');
    for (var i = 1; i < lines.length; i++) {
      final m = _item.firstMatch(lines[i]);
      if (m != null && m[1] == like[1] && m[4] == like[4] && m[3] == '$used') {
        lines[i] = '${m[1]}${++used}${lines[i].substring(m[1]!.length + m[3]!.length)}';
      } else if (!lines[i].startsWith(RegExp(r'[ \t]'))) {
        break;
      }
    }
    return lines.join('\n');
  }
}

/// Ob [next] in derselben Liste direkt auf [m] folgt.
bool _follows(RegExpMatch? m, RegExpMatch next) =>
    m != null &&
    m[1] == next[1] &&
    m[2] == next[2] &&
    m[4] == next[4] &&
    (next[3] == null || int.parse(next[3]!) == int.parse(m[3]!) + 1);

/// Der Text, wie er gesendet wird: ohne Leerraum am Rand und ohne den leeren Punkt, den [ListFormatter] am Ende
/// einer Liste schon begonnen hat.
String finishedText(String typed) {
  final text = typed.trim(), lines = text.split('\n');
  if (lines.length < 2) return text;
  final last = '${lines.removeLast()} ', m = _item.firstMatch(last);
  if (m == null || m.end != last.length || !lines.any((l) => _follows(_item.firstMatch(l), m))) return text;
  return lines.join('\n').trimRight();
}
