/// Padrão dos cadastros: sem "karaokê", "playback" e "cover", tudo em maiúsculas.
/// Se não sobrar nada, mantém o texto digitado.
String cleanTitle(String text) {
  var s = text.replaceAll(_noise, ' ').replaceAll(_emoji, ' ');
  s = s
      .replaceAll(RegExp(r'\(\s*\)|\[\s*\]'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      // Separadores que ficaram sobrando no meio ou nas pontas.
      .replaceAll(RegExp(r'([-|/:])(\s*[-|/:])+'), r'$1')
      .replaceAll(RegExp(r'^[\s\-|/:,!"]+|[\s\-|/:,!"]+$'), '');
  return (s.isEmpty ? text.trim() : s).toUpperCase();
}

const _karaoke = 'karaok[eêÊ]';

final _noise = RegExp(
    '(vers[aãÃ]o\\s+(em\\s+)?$_karaoke|$_karaoke\\s+version|$_karaoke|playback'
    '|\\(\\s*cover\\s*\\)|\\[\\s*cover\\s*\\])',
    caseSensitive: false);

final _emoji = RegExp(r'[\u2600-\u27BF\u2B00-\u2BFF\uFE0F\u{1F000}-\u{1FAFF}]', unicode: true);
