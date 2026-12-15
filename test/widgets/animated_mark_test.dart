import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexora/shared/components/animated_mark.dart';

void main() {
  testWidgets('the mark paints at every stage of the animation', (tester) async {
    for (final p in [0.0, 0.1, 0.3, 0.5, 0.7, 0.85, 0.95, 1.0]) {
      await tester.pumpWidget(MaterialApp(home: Center(child: NexoraVectorMark(size: 120, progress: p))));
      expect(tester.takeException(), isNull, reason: 'progress $p');
    }
    expect(find.bySemanticsLabel('NEXORA'), findsOneWidget);
  });

  test('repaints only when progress changes', () {
    expect(NexoraMarkPainter(0.5).shouldRepaint(NexoraMarkPainter(0.5)), isFalse);
    expect(NexoraMarkPainter(0.5).shouldRepaint(NexoraMarkPainter(0.6)), isTrue);
  });
}
