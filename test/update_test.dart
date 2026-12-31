import 'dart:io';

import 'package:canteai/update.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  Map<String, dynamic> release(String tag, String url) => {
        'tag_name': tag,
        'assets': [
          {'name': 'canteai-windows.zip', 'browser_download_url': url}
        ]
      };
  const ours = 'https://github.com/sergios-ferreira/CanteAI-publico/releases/download/build-9/x.zip';

  test('só oferece versão mais nova e do próprio repositório', () {
    expect(newer(release('build-9', ours), 8)?.number, 9);
    expect(newer(release('build-9', ours), 9), isNull);
    expect(newer(release('build-9', 'https://example.com/x.zip'), 1), isNull);
    expect(newer({'message': 'Not Found'}, 0), isNull);
  });

  test('espera o app fechar, troca os arquivos e abre de novo', () async {
    final root = await Directory.systemTemp.createTemp('canteai teste');
    final app = await Directory(p.join(root.path, 'app')).create();
    final content = await Directory(p.join(root.path, 'novo')).create();
    final opened = File(p.join(app.path, 'abriu.txt'));
    await File(p.join(app.path, 'versao.txt')).writeAsString('antiga');
    await File(p.join(content.path, 'versao.txt')).writeAsString('nova');
    // O "executável" de mentira só registra que foi aberto.
    await File(p.join(content.path, 'Cante Aí.cmd'))
        .writeAsString('@echo off\r\necho ok> abriu.txt\r\nexit\r\n');
    final zip = p.join(root.path, 'pacote.zip');
    final made = await Process.run('powershell', [
      '-NoProfile',
      '-Command',
      "Compress-Archive -Path '${content.path}\\*' -DestinationPath '$zip'"
    ]);
    expect(made.exitCode, 0, reason: '${made.stderr}');

    final running = await Process.start('ping', ['-n', '4', '127.0.0.1']);
    running.stdout.drain<void>();
    await install(File(zip), app: app.path, exe: 'Cante Aí.cmd', waitFor: running.pid);
    for (var i = 0; i < 120 && !opened.existsSync(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 500));
    }
    expect(opened.existsSync(), isTrue);
    expect(await File(p.join(app.path, 'versao.txt')).readAsString(), 'nova');
  }, skip: !Platform.isWindows, timeout: const Timeout(Duration(minutes: 3)));
}
