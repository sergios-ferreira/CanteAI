import 'dart:io';
import 'dart:ui' as ui;

import 'package:canteai/db.dart';
import 'package:canteai/main.dart';
import 'package:canteai/screens/result.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:window_manager/window_manager.dart';

/// Abre o app de verdade no Windows e grava as telas em prints/.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('prints das telas', (tester) async {
    await windowManager.ensureInitialized();
    await windowManager.setSize(const Size(1280, 800));
    await Db.open(path: inMemoryDatabasePath);

    // Músicas de exemplo, sem vídeo real: a capa mostra o microfone.
    final categories = await Db.instance.categories();
    for (final c in categories) {
      for (var i = 1; i <= 4; i++) {
        await Db.instance.save('videos', {
          'category_id': c['id'],
          'title': 'Música de exemplo $i',
          'artist': 'Artista ${c['name']}',
          'youtube_id': 'exemplo0000',
        });
      }
    }

    final key = GlobalKey();
    await tester.pumpWidget(RepaintBoundary(key: key, child: const CanteAiApp()));

    Future<void> settle() async {
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> shot(String name) async {
      await settle();
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 1.5);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('prints/$name.png');
      await file.create(recursive: true);
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    }

    await shot('1-inicio');

    await tester.tap(find.text('Gerenciar'));
    await shot('2-gerenciar-musicas');

    await tester.tap(find.text('Nova música'));
    await shot('3-nova-musica');
    await tester.tap(find.text('Cancelar'));
    await settle();

    await tester.tap(find.text('Frases'));
    await shot('4-frases');

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    var n = 5;
    for (final score in [93, 64, 18]) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => ResultScreen(score: score)));
      await shot('${n++}-nota-$score');
      navigator.pop();
      await settle();
    }
  });
}
