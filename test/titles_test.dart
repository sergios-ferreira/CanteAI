import 'package:canteai/titles.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('tira "karaokê" e passa para maiúsculas', () {
    expect(cleanTitle('Skank - Vou Deixar (Versão Karaokê)'), 'SKANK - VOU DEIXAR');
    expect(cleanTitle('⭐ Só Os Loucos Sabem (Karaokê Version) (Cover)'), 'SÓ OS LOUCOS SABEM');
    expect(cleanTitle('Raul Seixas - Maluco Beleza - Karaoke'), 'RAUL SEIXAS - MALUCO BELEZA');
    expect(cleanTitle('Primeiros Erros / VERSÃO KARAOKÊ'), 'PRIMEIROS ERROS');
    expect(cleanTitle('KARAOKÊ - Epitáfio'), 'EPITÁFIO');
    expect(cleanTitle('Legião Urbana'), 'LEGIÃO URBANA');
    expect(cleanTitle('Karaoke'), 'KARAOKE');
  });
}
