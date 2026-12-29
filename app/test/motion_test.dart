import 'package:a11chats/motion.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Übergänge: Der alte Inhalt stört nicht mehr, der neue behält seinen Zustand, und am Ende bleibt nichts übrig.
void main() {
  const soon = Duration(milliseconds: 40), later = Duration(seconds: 1);
  Future<void> show(WidgetTester t, Widget w) =>
      t.pumpWidget(MaterialApp(home: Scaffold(body: Align(alignment: Alignment.topLeft, child: w))));

  testWidgets('Umblenden: Alt und Neu kurz zusammen, nur das Neue nimmt Tipps an', (t) async {
    final taps = <String>[];
    Widget page(String name) => Swap(
        child: TextButton(key: ValueKey(name), onPressed: () => taps.add(name), child: Text(name)));
    await show(t, page('Alt'));
    expect(t.hasRunningAnimations, isFalse);
    await show(t, page('Neu'));
    await t.pump(soon);
    expect(find.text('Alt'), findsOneWidget);
    expect(find.semantics.byLabel('Alt'), findsNothing);
    expect(find.semantics.byLabel('Neu'), findsOne);
    await t.tap(find.text('Alt'), warnIfMissed: false);
    expect(taps, ['Neu']);
    await t.pump(later);
    expect(find.text('Alt'), findsNothing);
    await t.pumpAndSettle();
  });

  testWidgets('Umblenden: Ein Feld behält Text und Cursor, auch bei schnellem Hin und Her', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    Widget page(bool field) =>
        Swap(child: field ? TextField(key: const ValueKey('f'), focusNode: focus) : const Text('Aufnahme'));
    await show(t, page(true));
    await t.enterText(find.byType(TextField), 'Hallo');
    final state = t.state(find.byType(EditableText));
    await show(t, page(true));
    expect(t.state(find.byType(EditableText)), same(state));
    for (final on in [false, true, false, true]) {
      await show(t, page(on));
      await t.pump(soon);
    }
    expect(find.byType(TextField), findsOneWidget);
    focus.requestFocus();
    await t.pump(later);
    expect(focus.hasFocus, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('Aufklappen: Anfangs einfach da, danach wächst und schrumpft es', (t) async {
    Widget page(bool on) => Unfold(child: on ? const SizedBox(width: 100, height: 100) : null);
    double height() => t.getSize(find.byType(Unfold)).height;
    await show(t, page(true));
    expect(height(), 100);
    await show(t, page(false));
    await t.pump(soon);
    expect(height(), inExclusiveRange(0, 100));
    await t.pump(later);
    expect(height(), 0);
    await show(t, page(true));
    await t.pump(soon);
    expect(height(), inExclusiveRange(0, 100));
    await t.pump(later);
    expect(height(), 100);
  });

  testWidgets('Liste: Weggefallenes klappt an seiner Stelle zu und kann zurückkommen', (t) async {
    Widget page(String names) => FoldList(
        builder: (list) => Column(mainAxisSize: MainAxisSize.min, children: list),
        children: [for (final n in names.split('')) SizedBox(key: ValueKey(n), height: 50, child: Text(n))]);
    double top(String n) => t.getTopLeft(find.text(n)).dy;
    double height() => t.getSize(find.byType(FoldList)).height;
    await show(t, page('ABC'));
    await show(t, page('AC'));
    await t.pump(soon);
    expect(top('B'), inInclusiveRange(top('A'), top('C')));
    expect(height(), inExclusiveRange(100, 150));
    await show(t, page('ABC'));
    await t.pump(later);
    expect((find.text('B').evaluate().length, height()), (1, 150));
    await show(t, page('CD'));
    await t.pump();
    await t.pump(later);
    await t.pump();
    expect(find.text('A'), findsNothing);
    expect(height(), 100);
    expect(t.takeException(), isNull);
  });

  testWidgets('Sollen Animationen aus sein, ist alles sofort fertig', (t) async {
    t.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAccessibilityFeaturesTestValue);
    Widget page(bool on) => Column(mainAxisSize: MainAxisSize.min, children: [
          Swap(child: on ? const Text('Alt') : const Icon(Icons.check)),
          Unfold(child: on ? const Text('Hinweis') : null),
          FoldList(builder: (l) => Column(children: l), children: [if (on) const Text(key: ValueKey(1), 'Teil')]),
        ]);
    await show(t, page(true));
    await show(t, page(false));
    expect(find.byType(Text), findsNothing);
    expect(t.hasRunningAnimations, isFalse);
  });
}
