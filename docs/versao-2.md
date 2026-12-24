# CanteAí versão 2: placar e modos de jogo

**Implementada** e rodando no Windows. Falta testar com projetor.

## Modos

- **Single player**: uma pessoa informa o nome e monta a própria fila de músicas. Canta a noite inteira.
- **Multiplayer**: várias pessoas, em rodadas, com placar no estilo boliche.

## Fluxo do multiplayer

1. Cadastrar quem vai cantar na noite.
2. Começar a rodada. O app chama um nome por vez.
3. A pessoa escolhe a música na home (estilo Netflix), com busca por título mostrando capa e categoria.
4. Canta, recebe a nota e o app passa para o próximo nome.
5. Terminada a lista, fecha a rodada e mostra o placar.

Entre rodadas dá para incluir ou tirar pessoas. Quem chega depois não tem nota nas rodadas anteriores.

## Placar

- O ranking é pela **média** das músicas cantadas, para não prejudicar quem chegou tarde.
- Botão **Resetar pontuação da noite**: zera as notas e recomeça.

## Banco

O schema está em `lib/db.dart` (`_createGame`). Um banco da versão 1 é atualizado por `onUpgrade`, sem perder músicas e frases. Há uma noite por modo.
