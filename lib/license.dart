import 'db.dart';
import 'machine.dart';
import 'online.dart';

/// Sem chave VIP: 1 cantor e 3 músicas por dia.
const demoSongsPerDay = 3;
const demoSingers = 1;
const contactWhatsApp = '(92) 99115-6376';
const contactEmail = 'sergio@linuxmail.org';
const whatsAppUrl = 'https://wa.me/5592991156376';

/// Nome de quem ativou a chave neste computador; nulo na demonstração.
Future<String?> vipName() => Db.instance.setting('vip');

/// Pergunta à VPS se a máquina é a da licença; nulo se não der para saber.
Future<bool?> Function(String machine) askServer = (machine) => Online().authorized(machine);

/// A pasta veio de outra máquina?
Future<bool> _copied(String? machine) async {
  final saved = await Db.instance.setting('vip_machine');
  return saved != null && machine != null && saved != machine;
}

Future<bool> isVip() async =>
    await vipName() != null &&
    await Db.instance.setting('blocked') != '1' &&
    !await _copied(await readMachine());

/// A conferência de cada música. Falso = tem licença gravada, mas não vale aqui.
/// Sem internet vale o que foi conferido antes.
Future<bool> authorized() async {
  if (await vipName() == null) return true; // demonstração
  final machine = await readMachine();
  if (await _copied(machine)) return false;
  final answer = machine == null ? null : await askServer(machine);
  if (answer == null) return await Db.instance.setting('blocked') != '1';
  await Db.instance.setSetting('blocked', answer ? '0' : '1');
  if (answer) await Db.instance.setSetting('vip_machine', machine!);
  return answer;
}

/// Grava a licença que a VPS acabou de aceitar.
Future<void> saveLicense(String name, String machine) async {
  await Db.instance.setSetting('vip', name);
  await Db.instance.setSetting('vip_machine', machine);
  await Db.instance.setSetting('blocked', '0');
}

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
