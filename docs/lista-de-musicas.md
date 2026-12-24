# Tarefa: montar uma lista de músicas de karaokê para o CanteAí

Você vai pesquisar vídeos de **karaokê** no YouTube e devolver uma lista pronta para cadastro.

## Pedido (preencha antes de enviar)

- Categoria: `Sertanejo`, `Rock Nacional`, `Infantil`, `Festa de Fim de Ano` ou outra
- Quantidade: 10
- Preferências (artistas, época, idioma): sem preferência

## Regras

1. Só vale vídeo de karaokê: letra na tela e **sem a voz do cantor original**.
2. O título do vídeo no YouTube precisa conter "karaoke" ou "karaokê". Clipe oficial, ao vivo e "lyric video" não servem.
3. Confirme que cada link existe e permite incorporação. Acesse
   `https://www.youtube.com/oembed?url=https://www.youtube.com/watch?v=ID&format=json`
   e só aceite resposta 200.
4. **Não invente links nem IDs.** Se você não consegue abrir páginas da web, diga isso e pare.
5. Se achar menos músicas do que o pedido, entregue só as confirmadas e avise quantas faltaram.
6. Uma versão por música, sem repetir as que já estão cadastradas (lista no fim).

## Como escrever os campos

- `titulo`: só o nome da música, em MAIÚSCULAS, sem "karaokê", "versão", "playback", "cover" ou emojis.
- `artista`: nome do artista original, em MAIÚSCULAS.
- Mantenha os acentos.
- `youtube_id`: os 11 caracteres do vídeo.

## Formato da resposta

Uma tabela para conferência:

| titulo | artista | categoria | link |
|--------|---------|-----------|------|
| EPITÁFIO | TITÃS | Rock Nacional | https://www.youtube.com/watch?v=d7df_KFy3Ng |

E, depois dela, o mesmo conteúdo em JSON:

```json
[
  {"titulo": "EPITÁFIO", "artista": "TITÃS", "categoria": "Rock Nacional", "youtube_id": "d7df_KFy3Ng"}
]
```

## Já cadastradas (não repetir)

| titulo | artista | youtube_id |
|--------|---------|------------|
| TEMPO PERDIDO | LEGIÃO URBANA | oPEsF8Rj0w8 |
| PRIMEIROS ERROS | CAPITAL INICIAL | TDsQiQuxo_o |
| PRO DIA NASCER FELIZ | BARÃO VERMELHO | Iet7jp851ME |
| MEU ERRO | PARALAMAS DO SUCESSO E ZIZI POSSI | 4FEj_v_Ab0g |
| EPITÁFIO | TITÃS | d7df_KFy3Ng |
| VOU DEIXAR | SKANK | J4q7vD5X8lQ |
| INFINITA HIGHWAY | ENGENHEIROS DO HAWAII | jwA8PXvn004 |
| EXAGERADO | CAZUZA | 0sXPSndsfWs |
| SÓ OS LOUCOS SABEM | CHARLIE BROWN JR. | pcupYEPKs8c |
| MALUCO BELEZA | RAUL SEIXAS | -1iqy6KDb6E |
