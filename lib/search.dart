const _accents = 'áàâãäéèêëíìîïóòôõöúùûüç';
const _plain = 'aaaaaeeeeiiiiooooouuuuc';

/// Minúsculas e sem acentos, para "evidencias" achar "Evidências".
String normalize(String text) {
  var result = text.toLowerCase();
  for (var i = 0; i < _accents.length; i++) {
    result = result.replaceAll(_accents[i], _plain[i]);
  }
  return result;
}

bool matchesQuery(String query, Iterable<String> fields) =>
    normalize(fields.join(' ')).contains(normalize(query.trim()));
