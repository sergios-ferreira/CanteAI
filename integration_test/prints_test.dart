import 'dart:io';
import 'dart:ui' as ui;

import 'package:canteai/broken_links.dart';
import 'package:canteai/db.dart';
import 'package:canteai/main.dart';
import 'package:canteai/screens/player.dart';
import 'package:canteai/screens/result.dart';
import 'package:canteai/screens/round_summary.dart';
import 'package:canteai/video_card.dart';
import 'package:flutter/gestures.dart';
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

    final session = (await Db.instance.session('multi'))['id'] as int;
    final video = (await Db.instance.videos()).first['id'] as int;
    final ids = <int>[];
    for (final name in ['Ana', 'Bruno', 'Carla']) {
      await Db.instance.addSinger(session, name);
      ids.add((await Db.instance.singers(session)).last['id'] as int);
    }
    // Duas rodadas cantadas; a terceira está escolhida.
    for (final (i, scores) in [(0, [87, 41]), (1, [64, 93]), (2, [92, 70])]) {
      await Db.instance.addScore(ids[i], video, 1, scores[0]);
      await Db.instance.addScore(ids[i], video, 2, scores[1]);
      await Db.instance.pick(ids[i], video, 3);
    }
    // Duda chega na terceira rodada e ainda vai escolher.
    await Db.instance.addSinger(session, 'Duda');

    final solo = (await Db.instance.session('single'))['id'] as int;
    await Db.instance.addSinger(solo, 'Duda');
    final duda = (await Db.instance.singers(solo)).single['id'] as int;
    for (final score in [71, 95, 38]) {
      await Db.instance.addScore(duda, video, 1, score);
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

    await tester.tap(find.byType(VideoCard).first);
    await shot('12-musica');
    await tester.tap(find.byTooltip('Voltar ao destaque'));
    await settle();

    // Mouse sobre a fileira: aparecem as setas.
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.byType(VideoCard).at(1)));
    await settle();
    await tester.tap(find.byTooltip('Avançar').first);
    await shot('13-setas');
    await tester.tap(find.byTooltip('Voltar').first);
    await mouse.removePointer();
    await settle();

    await tester.tap(find.text('Ver todas').first);
    await shot('17-categoria');
    await tester.pageBack();
    await settle();

    // Busca: adiciona na fila sem sair da tela.
    await tester.tap(find.byIcon(Icons.search).first);
    await settle();
    await tester.tap(find.text('Adicionar à fila').first);
    await shot('14-busca-fila');
    await tester.pageBack();
    await settle();

    await tester.tap(find.text('Placar'));
    await shot('10-unico-cantor');
    await tester.tap(find.text('Vários Cantores'));
    await shot('8-placar');
    await tester.tap(find.text('Tela cheia'));
    await shot('15-placar-cheio');
    await tester.tap(find.text('Voltar'));
    await settle();
    await tester.tap(find.text('QR Code Músicas'));
    await shot('16-qrcode');
    await tester.tap(find.text('Placar'));
    await settle();
    await tester.tap(find.text('Vários Cantores'));
    await settle();
    // O cartão da Duda fica abaixo da dobra: rola a coluna da esquerda até ele.
    await tester.dragUntilVisible(
        find.textContaining('Escolher 1'), find.byType(ListView).first, const Offset(0, -200));
    await settle();
    await tester.tap(find.textContaining('Escolher 1'));
    await shot('9-escolher-musica');
    await tester.pageBack();
    await settle();

    await tester.tap(find.text('Gerenciar'));
    await shot('2-gerenciar-musicas');

    await tester.tap(find.text('Nova música'));
    await shot('3-nova-musica');
    await tester.tap(find.text('Cancelar'));
    await settle();

    await tester.tap(find.text('Frases'));
    await shot('4-frases');

    final navigator = tester.state<NavigatorState>(find.byType(Navigator).first);
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => RoundSummaryScreen(sessionId: session, round: 2)));
    await shot('11-fim-da-rodada');
    navigator.pop();
    await settle();

    var n = 5;
    for (final score in [93, 64, 18]) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => ResultScreen(score: score)));
      await shot('${n++}-nota-$score');
      navigator.pop();
      await settle();
    }
  });

  // Só informa no log: depende do YouTube, que pode barrar o computador do CI.
  testWidgets('teste escondido de vídeo', (tester) async {
    await tester.runAsync(() async {
      debugPrint('TESTE-VIDEO bom: ${await checkVideo('-1n_rHGiypE')}');
      debugPrint('TESTE-VIDEO bloqueado: ${await checkVideo(brokenLinks.first)}');
    });
  });
}
