import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../sing.dart';
import '../song_queue.dart';
import 'picker.dart';

class QueueScreen extends StatelessWidget {
  const QueueScreen({super.key});

  Future<void> _add(BuildContext context) async {
    final video = await pickSong(context, title: 'Adicionar à fila');
    if (video != null) enqueueSong(video);
  }

  /// Toca em sequência. Voltar no meio de uma música para a fila.
  Future<void> _playAll(BuildContext context) async {
    while (context.mounted && songQueue.value.isNotEmpty) {
      final DbRow video = songQueue.value.first;
      final next = songQueue.value.length > 1 ? songQueue.value[1] : null;
      var ended = false;
      await sing(context, video, upNext: next == null ? null : 'A seguir: ${next['title']}',
          onScore: (_) async {
        ended = true;
        removeFromQueue(0);
        return null;
      });
      if (!ended) break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaled(child: Scaffold(
      appBar: AppBar(title: const Text('Fila de músicas')),
      body: ValueListenableBuilder<List<DbRow>>(
        valueListenable: songQueue,
        builder: (context, queue, _) => ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Wrap(
              spacing: 16,
              children: [
                FilledButton.icon(
                    onPressed: queue.isEmpty ? null : () => _playAll(context),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('Tocar a fila')),
                OutlinedButton.icon(
                    onPressed: () => _add(context),
                    icon: const Icon(Icons.add),
                    label: const Text('Adicionar música')),
              ],
            ),
            for (var i = 0; i < queue.length; i++)
              ListTile(
                leading: CircleAvatar(child: Text('${i + 1}')),
                title: Text(queue[i]['title'] as String),
                subtitle: Text(queue[i]['artist'] as String),
                trailing: IconButton(
                    icon: const Icon(Icons.delete),
                    tooltip: 'Tirar da fila',
                    onPressed: () => removeFromQueue(i)),
              ),
          ],
        ),
      ),
    ));
  }
}
