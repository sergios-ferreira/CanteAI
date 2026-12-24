import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../score.dart';
import '../titles.dart';
import '../youtube.dart';

/// Cadastro de músicas, categorias e frases.
class ManageScreen extends StatefulWidget {
  const ManageScreen({super.key});

  @override
  State<ManageScreen> createState() => _ManageScreenState();
}

class _ManageScreenState extends State<ManageScreen> {
  List<DbRow> _categories = [];
  List<DbRow> _videos = [];
  Map<Band, List<DbRow>> _phrases = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final categories = await Db.instance.categories();
    final videos = await Db.instance.videos();
    final phrases = {for (final b in Band.values) b: await Db.instance.phrases(b)};
    if (!mounted) return;
    setState(() {
      _categories = categories;
      _videos = videos;
      _phrases = phrases;
    });
  }

  Future<void> _delete(String table, DbRow row, String what) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Apagar $what?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apagar')),
        ],
      ),
    );
    if (ok != true) return;
    await Db.instance.delete(table, row['id'] as int);
    await _load();
  }

  Future<void> _editText(String table, String label,
      {DbRow? row, required String column, DbRow extra = const {}}) async {
    var text = row?[column] as String? ?? '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: SizedBox(
          width: 480,
          child: TextFormField(
            initialValue: text,
            autofocus: true,
            onChanged: (v) => text = v,
            onFieldSubmitted: (_) => Navigator.pop(context, true),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Salvar')),
        ],
      ),
    );
    if (ok != true || text.trim().isEmpty) return;
    await Db.instance.save(table, {...extra, column: text.trim()}, row?['id'] as int?);
    await _load();
  }

  Future<void> _editVideo([DbRow? video]) async {
    if (_categories.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Crie uma categoria primeiro.')));
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (_) => _VideoDialog(categories: _categories, video: video),
    );
    await _load();
  }

  Widget _tile(String title, String? subtitle, VoidCallback onEdit, VoidCallback onDelete) {
    return ListTile(
      title: Text(title),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: _ItemActions(onEdit: onEdit, onDelete: onDelete),
    );
  }

  Widget _tab(String addLabel, VoidCallback onAdd, List<Widget> children) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
              onPressed: onAdd, icon: const Icon(Icons.add), label: Text(addLabel)),
        ),
        ...children,
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final names = {for (final c in _categories) c['id']: c['name'] as String};
    return Scaled(child: DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gerenciar'),
          bottom: const TabBar(
              tabs: [Tab(text: 'Músicas'), Tab(text: 'Categorias'), Tab(text: 'Frases')]),
        ),
        body: TabBarView(
          children: [
            _tab('Nova música', _editVideo, [
              for (final v in _videos)
                _tile(
                  v['title'] as String,
                  '${v['artist']} · ${names[v['category_id']] ?? ''}',
                  () => _editVideo(v),
                  () => _delete('videos', v, 'a música'),
                ),
            ]),
            _tab('Nova categoria',
                () => _editText('categories', 'Nova categoria', column: 'name'), [
              for (final c in _categories)
                _tile(
                  c['name'] as String,
                  null,
                  () => _editText('categories', 'Editar categoria', row: c, column: 'name'),
                  () => _delete('categories', c, 'a categoria e todas as músicas dela'),
                ),
            ]),
            ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final band in Band.values) ...[
                  ListTile(
                    title: Text(band.label,
                        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                    trailing: IconButton(
                      icon: const Icon(Icons.add),
                      tooltip: 'Nova frase',
                      onPressed: () => _editText('phrases', 'Nova frase',
                          column: 'text', extra: {'band': band.name}),
                    ),
                  ),
                  for (final ph in _phrases[band] ?? <DbRow>[])
                    _tile(
                      ph['text'] as String,
                      null,
                      () => _editText('phrases', 'Editar frase', row: ph, column: 'text'),
                      () => _delete('phrases', ph, 'a frase'),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    ));
  }
}

class _ItemActions extends StatelessWidget {
  const _ItemActions({required this.onEdit, required this.onDelete});

  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      children: [
        IconButton(icon: const Icon(Icons.edit), tooltip: 'Editar', onPressed: onEdit),
        IconButton(icon: const Icon(Icons.delete), tooltip: 'Apagar', onPressed: onDelete),
      ],
    );
  }
}

class _VideoDialog extends StatefulWidget {
  const _VideoDialog({required this.categories, this.video});

  final List<DbRow> categories;
  final DbRow? video;

  @override
  State<_VideoDialog> createState() => _VideoDialogState();
}

class _VideoDialogState extends State<_VideoDialog> {
  late final _link = TextEditingController(
      text: widget.video == null
          ? ''
          : 'https://www.youtube.com/watch?v=${widget.video!['youtube_id']}');
  late final _title = TextEditingController(text: widget.video?['title'] as String? ?? '');
  late final _artist = TextEditingController(text: widget.video?['artist'] as String? ?? '');
  late int _category =
      widget.video?['category_id'] as int? ?? widget.categories.first['id'] as int;
  String? _error;
  bool _busy = false;

  Future<void> _fetch() async {
    final id = youtubeId(_link.text);
    if (id == null) {
      setState(() => _error = 'Link do YouTube inválido.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final info = await fetchVideoInfo(id);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (info == null) {
        _error = 'Não achei os dados. Preencha à mão.';
      } else {
        _title.text = cleanTitle(info.title);
        _artist.text = cleanTitle(info.artist);
      }
    });
  }

  Future<void> _save() async {
    final id = youtubeId(_link.text);
    if (id == null || _title.text.trim().isEmpty) {
      setState(() => _error = 'Informe um link válido e o título.');
      return;
    }
    final title = cleanTitle(_title.text);
    final artist = cleanTitle(_artist.text);
    final same = await Db.instance.duplicate(
        youtubeId: id, title: title, artist: artist, id: widget.video?['id'] as int?);
    if (!mounted) return;
    if (same != null) {
      final category = widget.categories
          .where((c) => c['id'] == same['category_id'])
          .firstOrNull?['name'];
      setState(() => _error =
          'Essa música já está cadastrada: ${same['title']}, ${same['artist']} ($category).');
      return;
    }
    await Db.instance.save('videos', {
      'category_id': _category,
      'title': title,
      'artist': artist,
      'youtube_id': id,
    }, widget.video?['id'] as int?);
    if (mounted) Navigator.pop(context);
  }

  @override
  void dispose() {
    _link.dispose();
    _title.dispose();
    _artist.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.video == null ? 'Nova música' : 'Editar música'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _link,
              autofocus: true,
              onSubmitted: (_) => _fetch(),
              decoration: InputDecoration(
                labelText: 'Link do YouTube',
                errorText: _error,
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  tooltip: 'Buscar dados',
                  onPressed: _busy ? null : _fetch,
                ),
              ),
            ),
            if (_busy) const LinearProgressIndicator(),
            TextField(controller: _title, decoration: const InputDecoration(labelText: 'Título')),
            TextField(
                controller: _artist, decoration: const InputDecoration(labelText: 'Artista')),
            DropdownButton<int>(
              value: _category,
              isExpanded: true,
              items: [
                for (final c in widget.categories)
                  DropdownMenuItem(value: c['id'] as int, child: Text(c['name'] as String)),
              ],
              onChanged: (v) => setState(() => _category = v!),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _save, child: const Text('Salvar')),
      ],
    );
  }
}
