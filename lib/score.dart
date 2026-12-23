/// Faixas de pontuação: alta (80-100), média (50-79) e baixa (0-49).
enum Band {
  high('Alta (80 a 100)', 'sounds/alta.wav'),
  mid('Média (50 a 79)', 'sounds/media.wav'),
  low('Baixa (0 a 49)', 'sounds/baixa.wav');

  const Band(this.label, this.sound);

  final String label;
  final String sound;

  static Band of(int score) {
    if (score >= 80) return high;
    if (score >= 50) return mid;
    return low;
  }
}
