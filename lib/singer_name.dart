import 'package:flutter/material.dart';

import 'db.dart';

/// Pergunta quem vai cantar, para a nota ficar no nome certo. Nulo = desistiu.
Future<String?> askSingerName(BuildContext context) async {
  final recent = await Db.instance.recentSingers();
  if (!context.mounted) return null;
  return showDialog<String>(context: context, builder: (_) => _NameDialog(recent));
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.recent);

  final List<String> recent;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done([String? name]) {
    final chosen = (name ?? _name.text).trim();
    if (chosen.isNotEmpty) Navigator.pop(context, chosen);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Quem vai cantar?'),
        content: SizedBox(
          width: 460,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _name,
                autofocus: true,
                maxLength: 24,
                decoration: const InputDecoration(labelText: 'Nome', counterText: ''),
                onSubmitted: (_) => _done(),
              ),
              if (widget.recent.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final name in widget.recent)
                      ActionChip(label: Text(name), onPressed: () => _done(name)),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
          FilledButton(onPressed: _done, child: const Text('Cantar')),
        ],
      );
}
