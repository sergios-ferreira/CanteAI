# CanteAí

Karaokê para Windows: escolha uma música por categoria, cante e receba uma nota.

## Rodar

Precisa do Flutter com suporte a Windows (Visual Studio com "Desktop development with C++")
e do WebView2, que já vem no Windows 10 e 11.

No PowerShell:

```powershell
# necessário com o Visual Studio novo, por causa do plugin webview_windows
$env:CL = "/D_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS"
flutter create --platforms=windows --project-name canteai .
copy /y assets\icone\canteai.ico windows\runner\resources\app_icon.ico
flutter pub get
flutter run -d windows
```

O primeiro comando gera a pasta `windows/`.

## Como usar

- **Gerenciar**: cadastra categorias, músicas (cole o link e clique na lupa) e frases.
- **Buscar**: acha a música por título, artista ou categoria.
- **Placar**: modo **Único Cantor** (seu nome e uma fila de músicas) ou **Vários Cantores** (cada um escolhe as músicas antes e todos cantam alternados por rodada). Regras em `docs/regras.md`.
- **Fila**: músicas em sequência, sem placar (some ao fechar o app).
- **F11**: tela cheia, para o projetor.
- **Tela cheia** (no player): só o vídeo na tela; sai pelo botão no canto.
- **Setas e Enter**: navegam pela lista.

## Prints

A cada push na `main`, o GitHub compila, testa e publica as telas no branch `prints`.

## O que fica salvo

Categorias, título, artista, ID do vídeo, frases, nomes e notas da noite, em um SQLite local.
O vídeo toca online pelo player oficial do YouTube.

## Notas

| Nota | Faixa |
|------|-------|
| 80 a 100 | Alta |
| 50 a 79 | Média |
| 0 a 49 | Baixa |

A nota é sorteada. Os sons são gerados por `tool/gerar_sons.py`.
