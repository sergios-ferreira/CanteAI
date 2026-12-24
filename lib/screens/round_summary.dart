import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:window_manager/window_manager.dart';

import '../covers.dart';
import '../db.dart';
import '../movement.dart';
import '../ranking_table.dart';
import '../scaled.dart';
import '../theme.dart';

/// Mostrada quando a última pessoa da rodada canta. Sem [round], é o placar
/// da noite em tela cheia.
class RoundSummaryScreen extends StatefulWidget {
  const RoundSummaryScreen({super.key, required this.sessionId, this.round});

  final int sessionId;
  final int? round;

  @override
  State<RoundSummaryScreen> createState() => _RoundSummaryScreenState();
}

class _RoundSummaryScreenState extends State<RoundSummaryScreen> {
  RankingTable? _table;
  bool _finished = false;

  bool _wasFullScreen = false;

  bool get _night => widget.round == null;

  @override
  void initState() {
    super.initState();
    if (_night) _fill();
    _load();
  }

  Future<void> _fill() async {
    _wasFullScreen = await windowManager.isFullScreen();
    if (mounted) await windowManager.setFullScreen(true);
  }

  @override
  void dispose() {
    if (_night && !_wasFullScreen) windowManager.setFullScreen(false);
    super.dispose();
  }

  Future<void> _load() async {
    final db = Db.instance;
    final session = await db.session('multi');
    final total = session['total_rounds'] as int;
    final next = widget.round == null
        ? await db.currentRound(widget.sessionId)
        : widget.round! + 1;
    final table = RankingTable(
      ranking: await db.ranking(widget.sessionId, maxRound: widget.round),
      before: await db.ranking(widget.sessionId,
          maxRound: widget.round == null ? next - 1 : widget.round! - 1),
      plan: await db.plan(widget.sessionId),
      totalRounds: total,
      currentRound: next,
    );
    if (!mounted) return;
    setState(() {
      _table = table;
      _finished = next > total;
    });
  }

  static const _medals = [Color(0xFFFFC94A), Color(0xFFD5DCE6), Color(0xFFE29A63)];

  Widget _row(RankingTable table, int i) {
    final singer = table.ranking[i];
    final id = singer['id'] as int;
    final medal = i < _medals.length ? _medals[i] : AppColors.muted;
    final move = table.before.isEmpty
        ? ''
        : movementText(movement(table.before, table.ranking, id));
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
      decoration: BoxDecoration(
        color: const Color(0xD91A1426),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
            color: i == 0 ? medal : const Color(0x33FFFFFF), width: i == 0 ? 3 : 1),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: medal,
            child: Text('${i + 1}º',
                style: const TextStyle(
                    fontSize: 30, fontWeight: FontWeight.w800, color: AppColors.stage)),
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(singer['name'] as String,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontFamily: displayFont, fontSize: 44, fontWeight: FontWeight.w800)),
                if (move.isNotEmpty)
                  Text(move, style: const TextStyle(fontSize: 20, color: AppColors.cyan)),
              ],
            ),
          ),
          Flexible(
            child: Wrap(
              spacing: 20,
              alignment: WrapAlignment.end,
              children: [
                for (var r = 1; r <= table.totalRounds; r++)
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('R$r', style: const TextStyle(fontSize: 16, color: AppColors.muted)),
                      Text(table.cell(id, r), style: const TextStyle(fontSize: 30)),
                    ],
                  ),
              ],
            ),
          ),
          SizedBox(
            width: 210,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                const Text('Média', style: TextStyle(fontSize: 16, color: AppColors.muted)),
                Text((singer['average'] as num).toStringAsFixed(1),
                    style: TextStyle(
                        fontFamily: displayFont,
                        fontSize: 64,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: i == 0 ? medal : AppColors.light)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Palco com a marca e um microfone no canto.
  Widget _background() => const Stack(
        fit: StackFit.expand,
        children: [
          StageArt(seed: 1, mic: false),
          ColoredBox(color: Color(0x660B0910)),
          Positioned(
            right: -40,
            bottom: -40,
            child: Icon(Icons.mic_external_on, size: 380, color: Color(0x22FFFFFF)),
          ),
          Positioned(
            left: 48,
            top: 32,
            child: Text('CanteAí',
                style: TextStyle(
                    fontFamily: displayFont,
                    fontSize: 40,
                    fontWeight: FontWeight.w800,
                    color: AppColors.neon)),
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final table = _table;
    final winner = table?.ranking.firstOrNull?['name'];
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.maybePop(context)
      },
      child: Scaled(
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            _background(),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(48, 96, 48, 32),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1060),
                  child: Column(
                    children: [
                      Text(
                          _finished
                              ? 'Fim de jogo! Vitória de $winner'
                              : _night
                                  ? 'Placar da noite'
                                  : 'Fim da rodada ${widget.round}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              fontFamily: displayFont,
                              fontSize: 68,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 32),
                      if (table != null)
                        for (var i = 0; i < table.ranking.length; i++) _row(table, i),
                      const SizedBox(height: 24),
                      FilledButton(
                        autofocus: true,
                        onPressed: () => Navigator.pop(context),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 6),
                          child: Text(_night ? 'Voltar' : 'Continuar',
                              style: const TextStyle(fontSize: 28)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
    );
  }
}
