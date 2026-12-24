import 'package:flutter/material.dart';

import '../scaled.dart';
import '../db.dart';
import '../ranking_table.dart';

/// Mostrada quando a última pessoa da rodada canta.
class RoundSummaryScreen extends StatefulWidget {
  const RoundSummaryScreen({super.key, required this.sessionId, required this.round});

  final int sessionId;
  final int round;

  @override
  State<RoundSummaryScreen> createState() => _RoundSummaryScreenState();
}

class _RoundSummaryScreenState extends State<RoundSummaryScreen> {
  RankingTable? _table;
  bool _finished = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final db = Db.instance;
    final session = await db.session('multi');
    final total = session['total_rounds'] as int;
    final table = RankingTable(
      ranking: await db.ranking(widget.sessionId, maxRound: widget.round),
      before: await db.ranking(widget.sessionId, maxRound: widget.round - 1),
      plan: await db.plan(widget.sessionId),
      totalRounds: total,
      currentRound: widget.round + 1,
    );
    if (!mounted) return;
    setState(() {
      _table = table;
      _finished = widget.round >= total;
    });
  }

  @override
  Widget build(BuildContext context) {
    final winner = _table?.ranking.firstOrNull?['name'];
    return Scaled(child: Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: Column(
            children: [
              Text(
                  _finished ? 'Fim de jogo! Vitória de $winner' : 'Fim da rodada ${widget.round}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              const SizedBox(height: 24),
              if (_table != null) _table!,
              const SizedBox(height: 32),
              FilledButton(
                autofocus: true,
                onPressed: () => Navigator.pop(context),
                child: const Text('Continuar', style: TextStyle(fontSize: 22)),
              ),
            ],
          ),
        ),
      ),
    ));
  }
}
