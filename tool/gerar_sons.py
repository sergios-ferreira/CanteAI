"""Gera os três sons de resultado (sintetizados, sem material de terceiros)."""
import math
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"


def tone(freqs, secs, slide=1.0, vibrato=0.0):
    n = int(RATE * secs)
    phases = [0.0] * len(freqs)
    out = []
    for i in range(n):
        t = i / n
        env = min(1.0, i / (RATE * 0.01)) * min(1.0, (n - i) / (RATE * 0.08))
        bend = (1 + (slide - 1) * t) * (1 + vibrato * math.sin(2 * math.pi * 6 * i / RATE))
        s = 0.0
        for k, f in enumerate(freqs):
            phases[k] += 2 * math.pi * f * bend / RATE
            s += sum(math.sin(phases[k] * h) / h for h in (1, 2, 3))
        out.append(0.3 * env * s / len(freqs))
    return out


def save(name, samples):
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in samples))


OUT.mkdir(parents=True, exist_ok=True)
# Fanfarra de vitória
save("alta.wav", tone([523], .14) + tone([659], .14) + tone([784], .14)
     + tone([1047], .22) + tone([784], .12) + tone([523, 659, 1047], 1.1))
# Morno
save("media.wav", tone([440], .25) + tone([494], .25) + tone([440, 554], .7))
# Trombone triste
save("baixa.wav", tone([311], .45) + tone([294], .45) + tone([277], .45)
     + tone([262], 1.3, slide=.85, vibrato=.03))
