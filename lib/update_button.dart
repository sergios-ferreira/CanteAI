import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'theme.dart';
import 'update.dart';

/// Aparece na barra do topo quando o GitHub tem uma versão mais nova.
class UpdateButton extends StatefulWidget {
  const UpdateButton({super.key});

  @override
  State<UpdateButton> createState() => _UpdateButtonState();
}

class _UpdateButtonState extends State<UpdateButton> {
  Update? _update;
  double? _progress;
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _check();
    _timer = Timer.periodic(const Duration(minutes: 15), (_) => _check());
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    // Testes e telas de exemplo não consultam a internet.
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final update = await checkUpdate();
      if (mounted && update != null) setState(() => _update = update);
    } catch (_) {
      // Sem internet: tenta de novo depois.
    }
  }

  Future<void> _apply() async {
    final update = _update!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Atualizar o CanteAí?'),
        content: const Text('O app baixa a versão nova, fecha e abre de novo. '
            'Suas músicas e o placar continuam.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Depois')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true), child: const Text('Atualizar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _progress = 0);
    try {
      final zip = await download(update, (value) {
        if (mounted) setState(() => _progress = value);
      });
      await install(zip);
      exit(0);
    } catch (e) {
      if (!mounted) return;
      setState(() => _progress = null);
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não consegui atualizar. Confira a internet.')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    if (progress != null) {
      return Text('Baixando ${(progress * 100).round()}%',
          style: const TextStyle(fontSize: 16, color: AppColors.cyan));
    }
    if (_update == null) return const SizedBox.shrink();
    // No mesmo estilo do "Ativar", sem se destacar na barra.
    return TextButton.icon(
        onPressed: _apply,
        icon: const Icon(Icons.system_update_alt),
        label: const Text('Atualizar'));
  }
}
