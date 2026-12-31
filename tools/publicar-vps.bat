@echo off
chcp 65001 >nul
cd /d "%~dp0"
echo Publica a lista de musicas do CanteAi na VPS, no caminho /canteai.
echo.
set "ALVO="
for %%E in ("C:\Workspace_Pessoal\CanteAI\lib\.env" "C:\Workspace_Pessoal\CanteAI\.env") do (
  if exist %%E if not defined ALVO for /f "usebackq tokens=1,* delims= " %%A in (%%E) do (
    if not defined ALVO if /i "%%A"=="ssh" set "ALVO=%%B"
  )
)
if not defined ALVO set /p ALVO=Digite usuario@endereco da VPS: 
echo Conectando em: %ALVO%
echo.
echo Digite a SENHA quando pedir e aperte Enter. Ela nao aparece na tela.
echo Depois espere ate um minuto.
rem As chaves da busca saem do seu .env e vao junto, sem aparecer na tela.
type nul > chaves.tmp
for %%E in ("C:\Workspace_Pessoal\CanteAI\lib\.env" "C:\Workspace_Pessoal\CanteAI\.env") do (
  if exist %%E findstr /b /c:"YOUTUBE_API_KEY=" /c:"NVIDIA_API_KEY=" /c:"NVIDIA_MODEL=" %%E >> chaves.tmp
)
echo.>> chaves.tmp
rem O script da VPS vem no fim deste arquivo, depois da marca.
set "EU=%~f0"
powershell -NoProfile -Command "$t=[IO.File]::ReadAllText($env:EU); $m='#__'+'SCRIPT__'; [IO.File]::WriteAllText((Join-Path (Get-Location) 'script.tmp'), $t.Substring($t.LastIndexOf($m)+$m.Length))"
copy /b chaves.tmp+script.tmp envio.tmp >nul
ssh %ALVO% "tr -d '\r' | bash -s" < envio.tmp > publicar-resultado.txt 2>&1
del chaves.tmp script.tmp envio.tmp
echo.
type publicar-resultado.txt
echo.
findstr /c:"---PUBLICADO---" publicar-resultado.txt >nul && echo Pronto. Volte na conversa e diga "publicou". || echo Nao deu certo. Volte na conversa e diga "deu erro".
pause
exit /b
