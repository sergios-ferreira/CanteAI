import 'dart:io';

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

Future<void> main() async {
  for (final variant in ['cmd']) {
    final root = await Directory.systemTemp.createTemp('canteai teste');
    final s = Platform.pathSeparator;
    final app = await Directory('${root.path}${s}app').create();
    final content = await Directory('${root.path}${s}novo').create();
    await File('${app.path}${s}versao.txt').writeAsString('antiga');
    await File('${content.path}${s}versao.txt').writeAsString('nova');
    await File('${content.path}${s}Cante Aí.cmd')
        .writeAsString('@echo off\r\necho ok> abriu.txt\r\nexit\r\n');
    final zip = '${root.path}${s}pacote.zip';
    await Process.run('powershell', ['-NoProfile', '-Command',
      "Compress-Archive -Path '${content.path}\\*' -DestinationPath '$zip'"]);
    final script = File('${root.path}${s}instalar.ps1');
    await script.writeAsString(_script);
    final ps = ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', script.path,
      '-WaitFor', '999999', '-Zip', zip, '-App', app.path, '-Exe', 'Cante Aí.cmd'];
    if (variant == 'direct') {
      final r = await Process.run('powershell', ps);
      print('exit ${r.exitCode} ${r.stdout} ${r.stderr}');
    } else if (variant == 'direct-detached') {
      await Process.start('powershell', ps, mode: ProcessStartMode.detached);
    } else {
      final args = ['/c', 'start', 'Cante Ai', '/min', 'powershell', ...ps];
      if (variant == 'cmd') {
        await Process.start('cmd', args, mode: ProcessStartMode.detached);
      } else {
        final r = await Process.run('cmd', args);
        print('cmd exit ${r.exitCode} ${r.stdout} ${r.stderr}');
      }
    }
    await Future<void>.delayed(const Duration(seconds: 15));
    print('== $variant: abriu=${File('${app.path}${s}abriu.txt').existsSync()} '
        'versao=${File('${app.path}${s}versao.txt').readAsStringSync()}');
    final error = File('${app.path}${s}atualizacao-erro.txt');
    if (error.existsSync()) print(await error.readAsString(encoding: systemEncoding));
    print([for (final f in root.listSync(recursive: true)) f.path.substring(root.path.length)]);
  }
  exit(0);
}
