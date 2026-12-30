import 'package:a11chats/core/lists.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// | steht für den Cursor.
TextEditingValue _at(String s, {TextRange composing = TextRange.empty}) => TextEditingValue(
    text: s.replaceFirst('|', ''), selection: TextSelection.collapsed(offset: s.indexOf('|')), composing: composing);

String _show(TextEditingValue v) => v.text.replaceRange(v.selection.baseOffset, v.selection.baseOffset, '|');

String _change(TextEditingValue old, String now) => _show(const ListFormatter().formatEditUpdate(old, _at(now)));

String _enter(String s) => _change(_at(s), s.replaceFirst('|', '\n|'));

void main() {
  test('Striche, Punkte und Zahlen gehen in der nächsten Zeile weiter', () {
    for (final c in ['-', '*', '•', '–']) {
      expect(_enter('$c Milch|'), '$c Milch\n$c |');
    }
    expect(_enter('Einkauf:\n1. Milch|'), 'Einkauf:\n1. Milch\n2. |');
    expect(_enter('1. a\n2. b|'), '1. a\n2. b\n3. |');
    expect(_enter('8) a\n9) b|'), '8) a\n9) b\n10) |');
    expect(_enter('- a\n  - b|'), '- a\n  - b\n  - |');
    expect(_enter('- Milch| und Brot'), '- Milch\n- | und Brot');
  });

  test('Ein leerer Punkt beendet die Liste', () {
    expect(_enter('- a\n- |'), '- a\n|');
    expect(_enter('1. a\n2. |'), '1. a\n|');
    expect(_enter('- a\n- |\nEnde'), '- a\n|\nEnde');
  });

  test('Ein eingeschobener Punkt zählt die folgenden weiter', () {
    expect(_enter('1. a|\n2. b\n3. c\n\n4. d'), '1. a\n2. |\n3. b\n4. c\n\n4. d');
    expect(_enter('1. a|\n   - x\n2. b'), '1. a\n2. |\n   - x\n3. b');
  });

  test('Was keine Liste ist, bleibt', () {
    for (final s in ['Hallo|', '-Milch|', '-|', '1.5 Liter|', '24. Dezember geht|', '2026. Ende|', '|- a', 'a - b|']) {
      expect(_enter(s), s.replaceFirst('|', '\n|'));
    }
  });

  test('Nur ein Umbruch zählt, nicht Einfügen oder Löschen', () {
    expect(_change(_at('|'), '- a\n|'), '- a\n|');
    expect(_change(_at('- a\nb|'), '- a\n|'), '- a\n|');
    expect(_change(_at('- a\n- |'), '- a\n-|'), '- a\n-|');
    expect(_change(_at('- a\n|'), '- a\n|'), '- a\n|');
  });

  test('Die Tastatur darf das letzte Wort beim Umbruch noch korrigieren', () {
    expect(_change(_at('- Mlich|', composing: const TextRange(start: 2, end: 7)), '- Milch\n|'), '- Milch\n- |');
  });

  test('Der begonnene leere Punkt geht nicht mit hinaus', () {
    expect(finishedText('- a\n- b\n- '), '- a\n- b');
    expect(finishedText('1. a\n2. '), '1. a');
    expect(finishedText(' - '), '-');
    expect(finishedText('Hallo\n-'), 'Hallo\n-');
    expect(finishedText('Wie viele?\n3.'), 'Wie viele?\n3.');
    expect(finishedText('- a\n- b '), '- a\n- b');
  });
}
