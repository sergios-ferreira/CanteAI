; Instalador do CanteAí (Inno Setup). Instala só para o usuário, sem pedir
; administrador, para o botão "Atualizar" conseguir trocar os arquivos depois.
#ifndef Versao
  #define Versao "0"
#endif
#define Nome "CanteAí"
#define Exe "CanteAí.exe"

[Setup]
AppId={{7C4E2B1A-93D5-4F0B-9E2C-CA27EA1C0001}
AppName={#Nome}
AppVersion={#Versao}
AppPublisher=Sérgio Ferreira
AppContact=sergio@linuxmail.org
DefaultDirName={localappdata}\Programs\CanteAI
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..
OutputBaseFilename=CanteAI-Instalar
SetupIconFile=..\assets\icone\canteai.ico
UninstallDisplayIcon={app}\{#Exe}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes

[Languages]
Name: "pt"; MessagesFile: "compiler:Languages\BrazilianPortuguese.isl"

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs
; O player de vídeo precisa do WebView2; só roda em quem não tem.
Source: "..\MicrosoftEdgeWebview2Setup.exe"; DestDir: "{tmp}"; Flags: deleteafterinstall; Check: SemWebView2

[Icons]
Name: "{autoprograms}\{#Nome}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#Nome}"; Filename: "{app}\{#Exe}"

[Run]
Filename: "{tmp}\MicrosoftEdgeWebview2Setup.exe"; Parameters: "/silent /install"; StatusMsg: "Instalando o componente de vídeo (WebView2)..."; Check: SemWebView2
Filename: "{app}\{#Exe}"; Description: "Abrir o {#Nome}"; Flags: nowait postinstall skipifsilent

[Code]
function SemWebView2: Boolean;
var
  Versao: String;
  Chave: String;
begin
  Chave := 'Microsoft\EdgeUpdate\Clients\{F3017226-FE2A-4295-8BDF-00C3A9A7E4C5}';
  Result := not (RegQueryStringValue(HKLM32, 'SOFTWARE\' + Chave, 'pv', Versao) or
                 RegQueryStringValue(HKCU, 'Software\' + Chave, 'pv', Versao));
end;
