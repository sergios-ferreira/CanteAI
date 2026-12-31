import 'db.dart';

/// Sem chave VIP: 1 cantor e 3 músicas por dia.
const demoSongsPerDay = 3;
const demoSingers = 1;
const contactWhatsApp = '(92) 99115-6376';
const contactEmail = 'sergio@linuxmail.org';

/// Nome de quem ativou a chave neste computador; nulo na demonstração.
Future<String?> vipName() => Db.instance.setting('vip');

Future<bool> isVip() async => await vipName() != null;

/// Dia da contagem e quantas já foram. Voltar o relógio não zera.
Future<(String, int)> _today([DateTime? now]) async {
  final date = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
  final saved = (await Db.instance.setting('demo') ?? '').split(' ');
  if (saved.length == 2 && saved[0].compareTo(date) >= 0) {
    return (saved[0], int.tryParse(saved[1]) ?? 0);
  }
  return (date, 0);
}

Future<bool> canSing([DateTime? now]) async =>
    await isVip() || (await _today(now)).$2 < demoSongsPerDay;

Future<void> countSong([DateTime? now]) async {
  if (await isVip()) return;
  final (day, used) = await _today(now);
  await Db.instance.setSetting('demo', '$day ${used + 1}');
}
