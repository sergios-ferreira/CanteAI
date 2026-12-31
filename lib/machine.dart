import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

String? _cached;

/// Código desta máquina: ID da instalação do Windows mais o UUID da BIOS,
/// embaralhados. Nulo se não der para ler os dois. Os testes trocam a leitura.
Future<String?> Function() readMachine = () async => _cached ??= await _read();

Future<String?> _read() async {
  if (!Platform.isWindows) return null;
  final id = RegExp(r'[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}');
  Future<String?> find(String command, List<String> args) async {
    final result = await Process.run(command, args).timeout(const Duration(seconds: 10));
    return id.firstMatch('${result.stdout}')?[0]?.toUpperCase();
  }

  try {
    final windows = await find('reg',
        ['query', r'HKLM\SOFTWARE\Microsoft\Cryptography', '/v', 'MachineGuid', '/reg:64']);
    final bios = await find('powershell', [
      '-NoProfile',
      '-NonInteractive',
      '-Command',
      '(Get-CimInstance Win32_ComputerSystemProduct).UUID'
    ]);
    if (windows == null || bios == null) return null;
    return sha256.convert(utf8.encode('canteai|$windows|$bios')).toString();
  } catch (_) {
    return null;
  }
}
