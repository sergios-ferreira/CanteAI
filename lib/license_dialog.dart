import 'dart:io';

import 'package:flutter/material.dart';

import 'license.dart';
import 'machine.dart';
import 'online.dart';
import 'theme.dart';

/// Abre a conversa no navegador (ou no WhatsApp instalado).
Future<void> _openWhatsApp() async {
  await Process.start('rundll32', ['url.dll,FileProtocolHandler', whatsAppUrl]);
}

/// Texto, o WhatsApp clicável e o e-mail.
class _Contact extends StatelessWidget {
  const _Contact(this.intro);

  final String intro;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(intro),
          const SizedBox(height: 8),
          TextButton.icon(
              onPressed: _openWhatsApp,
              icon: const Icon(Icons.chat),
              label: const Text('WhatsApp $contactWhatsApp',
                  style: TextStyle(decoration: TextDecoration.underline))),
          const SizedBox(height: 4),
          const SelectableText('E-mail $contactEmail'),
        ],
      );
}

/// Aviso de bloqueio da demonstração, com o contato para comprar.
Future<void> showDemoLimit(BuildContext context, String reason) async {
  final activate = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Versão de demonstração'),
      content: _Contact('$reason\n\nPara comprar a versão completa, fale comigo:'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Fechar')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true), child: const Text('Já tenho a chave')),
      ],
    ),
  );
  if (activate == true && context.mounted) await showActivation(context);
}

/// Licença que não é desta máquina: nada toca até resolver.
Future<void> showNotAuthorized(BuildContext context) async {
  final activate = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Máquina não autorizada'),
      content: const _Contact('Esta máquina não está autorizada para utilizar o software.\n\n'
          'Para adquirir uma licença, fale comigo:'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Fechar')),
        FilledButton(
            onPressed: () => Navigator.pop(context, true), child: const Text('Tenho uma chave')),
      ],
    ),
  );
  if (activate == true && context.mounted) await showActivation(context);
}

/// Pede nome e chave. Devolve true se ativou.
Future<bool> showActivation(BuildContext context) async =>
    await showDialog<bool>(context: context, builder: (_) => const _Activation()) ?? false;

class _Activation extends StatefulWidget {
  const _Activation();

  @override
  State<_Activation> createState() => _ActivationState();
}

class _ActivationState extends State<_Activation> {
  final _name = TextEditingController();
  final _key = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _activate() async {
    final name = _name.text.trim();
    final key = _key.text.trim().toUpperCase();
    if (name.isEmpty || key.isEmpty) {
      setState(() => _error = 'Preencha o nome e a chave.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final machine = await readMachine();
      if (machine == null) throw Refusal('Não consegui identificar este computador.');
      await Online().activate(name, key, machine);
      await saveLicense(name, machine);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is Refusal ? e.message : 'Sem resposta do servidor. Confira a internet.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Ativar o CanteAí'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'Seu nome'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _key,
                decoration: const InputDecoration(labelText: 'Chave (VIP-XXXX-XXXX)'),
                onSubmitted: (_) => _activate(),
              ),
              const SizedBox(height: 12),
              if (_error != null) ...[Text(_error!), const SizedBox(height: 8)],
              const _Contact('Não tem chave? Fale comigo:'),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(
              onPressed: _busy ? null : _activate, child: Text(_busy ? 'Ativando...' : 'Ativar')),
        ],
      );
}

/// "Ativar" na barra do topo, enquanto for demonstração.
class ActivateButton extends StatefulWidget {
  const ActivateButton({super.key});

  @override
  State<ActivateButton> createState() => _ActivateButtonState();
}

class _ActivateButtonState extends State<ActivateButton> {
  bool _vip = true;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final vip = await isVip();
    if (mounted) setState(() => _vip = vip);
  }

  @override
  Widget build(BuildContext context) {
    if (_vip) return const SizedBox.shrink();
    return TextButton.icon(
        onPressed: () async {
          await showActivation(context);
          await _check();
        },
        style: actionStyle(),
        icon: const Icon(Icons.key),
        label: const Text('Ativar'));
  }
}
