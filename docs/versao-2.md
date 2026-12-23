# CanteAí versão 2: placar e modos de jogo

Arquitetura combinada, **ainda não implementada**. A versão 1 precisa antes ser testada no projetor.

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

A versão 1 não cria essas tabelas. Na versão 2 o banco sobe para a versão 2 do schema, com `onUpgrade`, sem perder músicas e frases.

```sql
CREATE TABLE sessions (
  id INTEGER PRIMARY KEY,
  mode TEXT NOT NULL CHECK (mode IN ('single', 'multi')),
  started_at TEXT NOT NULL
);
CREATE TABLE singers (
  id INTEGER PRIMARY KEY,
  session_id INTEGER NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  active INTEGER NOT NULL DEFAULT 1
);
CREATE TABLE performances (
  id INTEGER PRIMARY KEY,
  singer_id INTEGER NOT NULL REFERENCES singers(id) ON DELETE CASCADE,
  video_id INTEGER REFERENCES videos(id) ON DELETE SET NULL,
  round INTEGER NOT NULL,
  position INTEGER NOT NULL,
  score INTEGER CHECK (score BETWEEN 0 AND 100) -- NULL enquanto está na fila
);

-- Placar da noite
SELECT s.name, ROUND(AVG(p.score), 1) AS media, COUNT(p.score) AS musicas
FROM singers s JOIN performances p ON p.singer_id = s.id
WHERE s.session_id = ? AND p.score IS NOT NULL
GROUP BY s.id ORDER BY media DESC;
```
