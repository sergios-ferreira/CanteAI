import 'package:canteai/screens/history.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rows = [
    for (var i = 0; i < 40; i++)
      <String, Object?>{
        'singer': 'Cantor $i',
        'title': 'UMA MÚSICA COM O NOME BEM COMPRIDO PARA NÃO QUEBRAR A LINHA DE JEITO NENHUM',
        'score': i,
        'mode': i.isEven ? 'multi' : 'single',
        'sung_at': '2026-12-${i < 3 ? 26 : 25} 20:00:00',
      }
  ];

  test('cada página cabe na altura e começa pelo dia', () {
    const height = 500.0;
    final pages = paginate(rows, height);
    for (final page in pages) {
      expect(page.first, isA<String>());
      final used = page.fold<double>(0, (sum, item) => sum + (item is String ? 56 : 72));
      expect(used, lessThanOrEqualTo(height));
    }
    expect(pages.expand((page) => page.whereType<Map>()), rows);
  });

  testWidgets('passa as páginas pelos botões e pelas setas', (tester) async {
    for (final size in const [Size(1920, 1000), Size(1280, 680)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(home: HistoryScreen(key: ValueKey(size), rows: rows)));
      await tester.pumpAndSettle();
      expect(find.textContaining('Página 1 de'), findsOneWidget);
      expect(find.textContaining('Cantor 0 •'), findsOneWidget);
      expect(find.textContaining('Cantor 39 •'), findsNothing);

      await tester.tap(find.text('Próxima'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Página 2 de'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.textContaining('Página 1 de'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
