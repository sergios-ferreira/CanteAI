import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import 'theme.dart';
import 'update.dart';

/// Fica na barra do topo; o ponto no ícone avisa que há versão mais nova.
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

  /// Sem versão conhecida, procura na hora e diz o que achou.
  Future<void> _tap() async {
    if (_update == null) {
      String? message;
      try {
        final found = await checkUpdate();
        if (found == null) message = 'Você já está na versão mais nova.';
        if (mounted) setState(() => _update = found);
      } catch (_) {
        message = 'Não consegui conferir. Veja a internet.';
      }
      if (!mounted) return;
      if (message != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
        return;
      }
    }
    await _apply();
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
    return TextButton.icon(
        onPressed: _tap,
        style: actionStyle(),
        icon: Badge(
            isLabelVisible: _update != null,
            backgroundColor: AppColors.cyan,
            child: const Icon(Icons.system_update_alt)),
        label: const Text('Atualizar'));
  }
}
