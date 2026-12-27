import 'package:a11chats/chats/swipe.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<List<DismissDirection>> setUp(WidgetTester t) async {
    final hits = <DismissDirection>[];
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ListView(children: [
          for (var i = 0; i < 30; i++)
            Swipe(
              key: ValueKey(i),
              onSwipe: (d) async => hits.add(d),
              background: const ColoredBox(color: Colors.green),
              secondaryBackground: const ColoredBox(color: Colors.red),
              child: SizedBox(height: 72, child: Text('Zeile $i')),
            ),
        ]),
      ),
    ));
    return hits;
  }

  testWidgets('Schräges Scrollen löst kein Wischen aus', (t) async {
    final hits = await setUp(t);
    await t.drag(find.text('Zeile 2'), const Offset(40, -300));
    await t.pumpAndSettle();
    expect(hits, isEmpty);
  });

  testWidgets('Kurzes Schnipsen löst kein Wischen aus', (t) async {
    final hits = await setUp(t);
    await t.fling(find.text('Zeile 2'), const Offset(-90, 0), 2000);
    await t.pumpAndSettle();
    expect(hits, isEmpty);
  });

  testWidgets('Weit genug gezogen löst aus', (t) async {
    final hits = await setUp(t);
    await t.timedDrag(find.text('Zeile 2'), const Offset(-500, 0), const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(hits, [DismissDirection.endToStart]);
    await t.timedDrag(find.text('Zeile 3'), const Offset(500, 0), const Duration(milliseconds: 600));
    await t.pumpAndSettle();
    expect(hits, [DismissDirection.endToStart, DismissDirection.startToEnd]);
  });
}
