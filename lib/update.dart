import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;

/// Número da compilação do GitHub. Zero em quem compilou no próprio computador.
const buildNumber = int.fromEnvironment('BUILD');

/// Só o instalador e as versões ficam aqui; o código fica em outro repositório.
const _repository = 'sergios-ferreira/CanteAI-publico';
const _asset = 'canteai-windows.zip';

class Update {
  Update(this.number, this.url);
  final int number;
  final Uri url;
}

/// Lê a resposta de "releases/latest". Null se não houver versão mais nova que [current].
/// Só aceita arquivo publicado no repositório do app.
Update? newer(Map<String, dynamic> release, int current) {
  final number = int.tryParse('${release['tag_name']}'.replaceFirst('build-', ''));
  if (number == null || number <= current) return null;
  for (final asset in (release['assets'] as List? ?? const [])) {
    final url = '${asset['browser_download_url']}';
    if (asset['name'] == _asset &&
        url.startsWith('https://github.com/$_repository/releases/download/')) {
      return Update(number, Uri.parse(url));
    }
  }
  return null;
}

Future<Update?> checkUpdate() async {
  final response = await http.get(
      Uri.https('api.github.com', '/repos/$_repository/releases/latest'),
      headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 10));
  if (response.statusCode != 200) return null;
  return newer(jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>, buildNumber);
}

/// Baixa o pacote, informando o andamento de 0 a 1.
Future<File> download(Update update, void Function(double) progress) async {
  final folder = await Directory.systemTemp.createTemp('canteai-atualizacao');
  final file = File(p.join(folder.path, _asset));
  final client = http.Client();
  try {
    final response = await client
        .send(http.Request('GET', update.url))
        .timeout(const Duration(seconds: 30));
    if (response.statusCode != 200) throw Exception('GitHub respondeu ${response.statusCode}');
    final total = response.contentLength ?? 0;
    var received = 0;
    final out = file.openWrite();
    try {
      await for (final chunk in response.stream.timeout(const Duration(seconds: 60))) {
        out.add(chunk);
        received += chunk.length;
        if (total > 0) progress(received / total);
      }
    } finally {
      await out.close();
    }
    if (total > 0 && received != total) throw Exception('O download veio incompleto.');
    return file;
  } finally {
    client.close();
  }
}

// Roda depois que o app fecha: só então os arquivos dele podem ser trocados.
// Só ASCII, porque o PowerShell do Windows lê o arquivo sem saber a codificação.
const _script = r'''
param([int]$WaitFor, [string]$Zip, [string]$App, [string]$Exe)
$ErrorActionPreference = 'Stop'
Wait-Process -Id $WaitFor -Timeout 60 -ErrorAction SilentlyContinue
$stage = Join-Path (Split-Path $Zip) 'arquivos'
try {
    # Direto pelo .NET: o Expand-Archive falha quando o PowerShell 7 esta instalado junto.
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $stage) { Remove-Item -LiteralPath $stage -Recurse -Force }
    [System.IO.Compression.ZipFile]::ExtractToDirectory($Zip, $stage)
    for ($i = 1; $i -le 10; $i++) {
        try {
            Copy-Item -Path (Join-Path $stage '*') -Destination $App -Recurse -Force
            break
        } catch {
            if ($i -eq 10) { throw }
            Start-Sleep -Seconds 1
        }
    }
} catch {
    $_ | Out-File (Join-Path $App 'atualizacao-erro.txt')
}
Start-Process -FilePath (Join-Path $App $Exe) -WorkingDirectory $App
''';

/// Deixa um script esperando o processo [waitFor] acabar para instalar [zip] em
/// [app] e abrir [exe] de novo. Quem chama deve fechar o app em seguida.
Future<void> install(File zip, {String? app, String? exe, int? waitFor}) async {
  final script = File(p.join(zip.parent.path, 'instalar.ps1'));
  await script.writeAsString(_script);
  await Process.start(
      'cmd',
      [
        // O primeiro texto entre aspas e o titulo da janela: o espaco garante as aspas.
        '/c', 'start', 'Cante Ai', '/min',
        'powershell', '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script.path,
        '-WaitFor', '${waitFor ?? pid}',
        '-Zip', zip.path,
        '-App', app ?? p.dirname(Platform.resolvedExecutable),
        '-Exe', exe ?? p.basename(Platform.resolvedExecutable),
      ],
      mode: ProcessStartMode.detached);
}
