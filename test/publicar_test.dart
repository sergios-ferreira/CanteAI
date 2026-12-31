import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('o publicar-vps.bat manda o script inteiro para a VPS', () async {
    final made = await Process.run('python', ['tools/montar_publicacao.py']);
    expect(made.exitCode, 0, reason: '${made.stderr}');
    final folder = await Directory.systemTemp.createTemp('publicar');
    addTearDown(() => folder.delete(recursive: true));

    // No lugar do ssh, guarda o que iria para a VPS.
    final lines = (await File('publicar-vps.bat').readAsString()).split('\r\n');
    final ssh = lines.indexWhere((l) => l.startsWith('ssh '));
    lines[ssh] = 'copy /b envio.tmp enviado.sh >nul';
    lines.removeAt(lines.indexOf('pause'));
    lines.insert(1, 'set "ALVO=teste@exemplo"');
    final bat = File('${folder.path}\\publicar-vps.bat');
    await bat.writeAsString(lines.join('\r\n').replaceFirst('set "ALVO="', 'rem'));
    await Process.run('cmd', ['/c', bat.path]);

    final sent = (await File('${folder.path}\\enviado.sh').readAsString()).replaceAll('\r', '');
    final script = await File('publicar-vps.sh').readAsString();
    expect(sent, endsWith(script));
  }, skip: !Platform.isWindows);
}
