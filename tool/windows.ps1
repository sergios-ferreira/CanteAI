# Ajustes do app no Windows. Rode na raiz do projeto.
#   powershell -ExecutionPolicy Bypass -File tool\windows.ps1 preparar   (depois do flutter create)
#   powershell -ExecutionPolicy Bypass -File tool\windows.ps1 renomear   (depois do flutter build)
# Este arquivo fica só em ASCII: o "i" com acento entra pelo codigo.
param([ValidateSet('preparar', 'renomear')][string]$passo)
$ErrorActionPreference = 'Stop'
$nome = 'CanteA' + [char]0x00ED
$utf8 = New-Object System.Text.UTF8Encoding($false)

function Trocar($arquivo, $de, $para) {
    $caminho = Join-Path (Get-Location) $arquivo
    $texto = [IO.File]::ReadAllText($caminho, $utf8)
    [IO.File]::WriteAllText($caminho, ($texto -replace $de, $para), $utf8)
}

if ($passo -eq 'preparar') {
    Copy-Item assets\icone\canteai.ico windows\runner\resources\app_icon.ico -Force
    # Titulo da janela e nome que aparece na barra de tarefas.
    # O ProductName fica como esta: o banco de dados usa esse nome de pasta.
    Trocar 'windows\runner\main.cpp' 'L"canteai"' 'L"CanteA\u00ed"'
    Trocar 'windows\runner\Runner.rc' '("FileDescription", )"[^"]*"' ('$1"' + $nome + '"')
    if (Test-Path build\windows\x64\runner\Runner.dir) {
        Remove-Item build\windows\x64\runner\Runner.dir -Recurse -Force
    }
} else {
    $pasta = 'build\windows\x64\runner\Release'
    Move-Item (Join-Path $pasta 'canteai.exe') (Join-Path $pasta ($nome + '.exe')) -Force
    # Atalho na area de trabalho.
    $atalho = (New-Object -ComObject WScript.Shell).CreateShortcut(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) ($nome + '.lnk')))
    $atalho.TargetPath = (Resolve-Path (Join-Path $pasta ($nome + '.exe'))).Path
    $atalho.WorkingDirectory = (Resolve-Path $pasta).Path
    $atalho.Save()
}
