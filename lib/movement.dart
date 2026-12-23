/// Posições ganhas (positivo) ou perdidas (negativo). Null se não estava no placar.
int? movement(List<Map<String, Object?>> before, List<Map<String, Object?>> after, int singerId) {
  final old = before.indexWhere((r) => r['id'] == singerId);
  final now = after.indexWhere((r) => r['id'] == singerId);
  if (old < 0 || now < 0) return null;
  return old - now;
}

String movementText(int? delta) {
  if (delta == null) return 'entrou no ranking';
  if (delta > 0) return 'subiu $delta ▲';
  if (delta < 0) return 'desceu ${-delta} ▼';
  return 'manteve a posição';
}
