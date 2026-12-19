"""Monta os sons dos poderes da corrida a partir dos pacotes CC0 da Kenney.

Fontes (CC0 1.0): Kenney Sci-Fi Sounds e Impact Sounds (repositórios Boyquotes/kenney-*-for-godot).
Uso:
  1. converta os .ogg dos pacotes para WAV mono 22050 Hz numa pasta (ffmpeg -ac 1 -ar 22050);
  2. python3 -I tools/audio/build_power_sfx.py <pasta_wav> <pasta_saida>
Gera: missile_launch, explosion, shield_up, shield_break, boost, exit_burst, lock_warn (.ogg).
"""
import subprocess
import sys
import wave

import numpy as np

SR = 22050


def rd(src, name):
    w = wave.open(f"{src}/{name}.wav")
    return np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(float) / 32768


def seg(a, t0, t1):
    return a[int(t0 * SR):int(t1 * SR)].copy()


def pitch(a, r0, r1=None):
    """Reamostra com taxa variando de r0 a r1 (sobe/desce o tom ao longo do som)."""
    r1 = r0 if r1 is None else r1
    pos = np.cumsum(np.linspace(r0, r1, len(a)))
    pos = pos[pos < len(a) - 1]
    return np.interp(pos, np.arange(len(a)), a)


def env(n, att, rel):
    e = np.ones(n)
    a, r = int(att * SR), int(rel * SR)
    if a:
        e[:a] = np.linspace(0, 1, a) ** 0.7
    if r:
        e[-r:] *= np.linspace(1, 0, r) ** 1.6
    return e


def cut(a, dur, att, rel):
    n = min(len(a), int(dur * SR))
    return a[:n] * env(n, att, rel)


def mix(*parts):
    """parts = (sinal, ganho, atraso_s)"""
    total = max(int(off * SR) + len(p) for p, _, off in parts)
    out = np.zeros(total)
    for p, g, off in parts:
        o = int(off * SR)
        out[o:o + len(p)] += p * g
    return out


def save(dst, name, a, peak_db=-1.0):
    a = a / np.abs(a).max() * 10 ** (peak_db / 20)
    w = wave.open(f"{dst}/{name}.wav", "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes((np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes())
    w.close()
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-i", f"{dst}/{name}.wav",
                    "-c:a", "libvorbis", "-q:a", "5", f"{dst}/{name}.ogg"], check=True)


def main(src, dst):
    # míssil: estalo laser + jato que sobe de tom e some
    jet = cut(pitch(seg(rd(src, "thruster_fire_001"), 0.4, 1.6), 0.85, 1.45), 0.95, 0.02, 0.55)
    las = pitch(rd(src, "laser_large_000"), 0.75)
    save(dst, "missile_launch", mix((jet, 1.0, 0), (las * env(len(las), 0, 0.3), 0.55, 0)))
    # explosão: estalo crocante + grave pesado
    cr = rd(src, "explosion_crunch_000")
    boom = rd(src, "low_frequency_explosion_001")
    save(dst, "explosion", mix((cr * env(len(cr), 0, 0.35), 0.9, 0), (boom * env(len(boom), 0, 0.5), 1.2, 0)))
    # escudo ligando: campo de força mais agudo e curto
    save(dst, "shield_up", cut(pitch(rd(src, "force_field_000"), 1.18), 0.7, 0.005, 0.4))
    # escudo quebrando: vidro em camadas + queda do campo
    fall = cut(pitch(rd(src, "force_field_003"), 0.7, 0.45), 0.5, 0, 0.4)
    save(dst, "shield_break", mix((rd(src, "impact_glass_heavy_001"), 1.0, 0),
                                  (pitch(rd(src, "impact_glass_heavy_004"), 1.25), 0.8, 0.06), (fall, 0.45, 0)))
    # impulso de ultrapassagem: whoosh que sobe
    save(dst, "boost", cut(pitch(seg(rd(src, "thruster_fire_003"), 1.0, 2.6), 0.8, 1.6), 1.05, 0.12, 0.6))
    # saída de curva: rajada curta
    save(dst, "exit_burst", cut(pitch(seg(rd(src, "thruster_fire_002"), 2.0, 3.0), 1.25, 1.05), 0.5, 0.01, 0.38))
    # alerta de míssil travado: dois bipes
    bp = cut(rd(src, "laser_retro_003"), 0.12, 0.002, 0.04)
    save(dst, "lock_warn", mix((bp, 1.0, 0), (bp, 1.0, 0.16)), -3.0)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
