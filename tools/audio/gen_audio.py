"""Sintetiza todos os efeitos e músicas do COSMO RACERS (áudio 100% original, gerado por código).

Uso: python3 tools/audio/gen_audio.py   → assets/audio/*.wav (mono 16 bits, 22.05/32 kHz)
"""
import os
import wave

import numpy as np

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "audio")
SR = 32000
rng = np.random.default_rng(7)


def t_(d, sr=SR):
    return np.arange(int(d * sr)) / sr


def env(n, a=0.005, r=0.1, sr=SR, curve=2.0):
    e = np.ones(n)
    na = max(1, int(a * sr))
    nr = max(1, int(r * sr))
    e[:na] = np.linspace(0, 1, na)
    e[-nr:] *= np.linspace(1, 0, nr) ** curve
    return e


def lowpass(x, fc, sr=SR):
    """Filtro de um polo (fc pode ser array)."""
    fc = np.broadcast_to(np.asarray(fc, dtype=float), x.shape)
    a = 1.0 - np.exp(-2 * np.pi * fc / sr)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):
        acc += a[i] * (x[i] - acc)
        y[i] = acc
    return y


def highpass(x, fc, sr=SR):
    return x - lowpass(x, fc, sr)


def saw(f, t):
    ph = np.cumsum(np.broadcast_to(f, t.shape) / SR)
    return 2 * (ph % 1.0) - 1


def sq(f, t, duty=0.5):
    ph = np.cumsum(np.broadcast_to(f, t.shape) / SR)
    return np.where(ph % 1.0 < duty, 1.0, -1.0)


def sine(f, t):
    ph = np.cumsum(np.broadcast_to(f, t.shape) / SR)
    return np.sin(2 * np.pi * ph)


def noise(n):
    return rng.uniform(-1, 1, n)


def save(name, x, sr=SR, peak=0.89, loop=False):
    x = np.asarray(x, dtype=float)
    if loop:
        # cruzamento suave do fim com o começo para loop sem clique
        n = int(0.02 * sr)
        x[:n] = x[:n] * np.linspace(0, 1, n) + x[-n:] * np.linspace(1, 0, n)
        x = x[:-n]
    m = np.max(np.abs(x)) or 1.0
    x = x / m * peak
    data = (x * 32767).astype(np.int16)
    os.makedirs(OUT, exist_ok=True)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes(data.tobytes())
    print(name, f"{len(x) / sr:.2f}s")


def engine(f0, dur, grit):
    """Propulsor de nave cartoon: zumbido suave (fundamental + quinta + oitava, coro leve) e sopro de jato.
    Frequências inteiras para o loop de 1 s fechar sem clique."""
    t = t_(dur)
    x = (np.sin(2 * np.pi * f0 * t) + 0.45 * np.sin(2 * np.pi * (f0 + 1) * t)
         + 0.4 * np.sin(2 * np.pi * f0 * 1.5 * t) + 0.3 * np.sin(2 * np.pi * f0 * 2 * t + 0.4)
         + 0.12 * np.sin(2 * np.pi * f0 * 4 * t))
    x = x * (0.85 + 0.15 * np.sin(2 * np.pi * 6 * t))
    jet = lowpass(highpass(noise(len(t)), 400), 2600) * grit
    return np.tanh((x * 0.6 + jet) * 1.2)


def main():
    # motor: loop de 1 s em fundamental exata (o jogo varia pitch_scale com a rotação)
    save("engine_loop", engine(80.0, 1.02, 0.35), loop=True)
    save("engine_idle", engine(42.0, 1.02, 0.25) * 0.9, loop=True)
    # turbo (assobio + ar)
    t = t_(1.3)
    whine = sine(900 + 1800 * (t / 1.3) ** 1.5, t) * 0.25
    air = lowpass(noise(len(t)), 600 + 4000 * (t / 1.3)) * 0.9
    save("turbo", (whine + air) * env(len(t), 0.05, 0.5))
    # carga da largada (zumbido crescente, loop curto) e superaquecimento
    t = t_(0.6)
    save("charge", (saw(220, t) * 0.4 + sine(440, t) * 0.6) * 0.8, loop=True)
    t = t_(0.7)
    save("overheat", lowpass(noise(len(t)), 1800) * env(len(t), 0.01, 0.6) + sq(70, t) * 0.4 * env(len(t), 0.01, 0.4))
    # troca de faixa
    t = t_(0.32)
    sw = highpass(lowpass(noise(len(t)), 300 + 3500 * np.sin(np.pi * t / 0.32)), 200)
    save("lane", sw * env(len(t), 0.02, 0.18), peak=0.6)
    # ultrapassagem (dois tons ascendentes)
    t = t_(0.45)
    f = np.where(t < 0.12, 880, 1320)
    save("overtake", (sine(f, t) + 0.4 * sine(f * 2, t)) * env(len(t), 0.004, 0.3), peak=0.65)
    # ser ultrapassado (descendente, discreto)
    save("overtaken", (sine(np.where(t < 0.12, 660, 440), t)) * env(len(t), 0.004, 0.3), peak=0.45)
    # colisão
    t = t_(0.5)
    thud = sine(70 * np.exp(-t * 6), t) * np.exp(-t * 9)
    clank = lowpass(noise(len(t)), 3000) * np.exp(-t * 14) + 0.5 * sine(1730, t) * np.exp(-t * 18) + 0.3 * sine(2460, t) * np.exp(-t * 22)
    save("collision", thud * 1.2 + clank)
    # batida leve (traseira)
    save("bump", (thud * 0.8 + 0.4 * clank) * env(len(t), 0.001, 0.2))
    # contagem e largada
    t = t_(0.18)
    save("count", (sq(880, t, 0.5) * 0.4 + sine(880, t)) * env(len(t), 0.002, 0.06), peak=0.6)
    t = t_(0.6)
    save("go", (sq(1320, t, 0.5) * 0.35 + sine(1320, t) + 0.5 * sine(1760, t)) * env(len(t), 0.002, 0.35), peak=0.7)
    # portão / carta
    t = t_(0.7)
    gate = highpass(lowpass(noise(len(t)), 5000), 1500) * env(len(t), 0.01, 0.6) * 0.5
    for i, fr in enumerate((784, 988, 1175, 1568)):
        gate = gate + sine(fr, t) * np.where(t > i * 0.06, 1, 0) * np.exp(-np.maximum(0, t - i * 0.06) * 6) * 0.5
    save("gate", gate, peak=0.7)
    t = t_(0.45)
    card = sine(1046 * (1 + 0.5 * t), t) * np.exp(-t * 7) + 0.5 * sine(1568, t) * np.exp(-t * 9)
    save("card", card, peak=0.7)
    # ataque (zap) e escudo
    t = t_(0.4)
    save("attack", sq(600 * np.exp(-t * 4), t, 0.3) * env(len(t), 0.002, 0.25) * 0.8 + lowpass(noise(len(t)), 4000) * np.exp(-t * 10) * 0.5, peak=0.7)
    save("shield", (sine(520, t) + sine(780, t) + 0.5 * sine(1040, t)) * env(len(t), 0.01, 0.3) * (0.7 + 0.3 * np.sin(2 * np.pi * 18 * t)), peak=0.6)
    # fusão
    t = t_(1.1)
    sweep = sine(300 + 900 * (t / 1.1) ** 2, t) * env(len(t), 0.02, 0.2) * 0.6
    chord = sum(sine(f, t) for f in (523, 659, 784, 1046)) * np.where(t > 0.7, 1, 0) * np.exp(-np.maximum(0, t - 0.7) * 4) * 0.4
    save("merge", sweep + chord + highpass(noise(len(t)), 6000) * np.where(t > 0.7, 1, 0) * np.exp(-np.maximum(0, t - 0.7) * 10) * 0.3, peak=0.75)
    # vitória e derrota
    t = t_(2.2)
    win = np.zeros(len(t))
    for st, fr, d in ((0, 523, .18), (.18, 659, .18), (.36, 784, .18), (.54, 1046, 1.5)):
        m = (t >= st) & (t < st + d + 0.6)
        tt = t[m] - st
        win[m] += (saw(fr, tt) * 0.25 + sine(fr, tt)) * np.exp(-tt * (1.5 if d > 1 else 5))
    save("win", lowpass(win, 6000), peak=0.75)
    t = t_(1.4)
    lose = np.zeros(len(t))
    for st, fr in ((0, 392), (.25, 349), (.5, 311), (.75, 262)):
        m = t >= st
        tt = t[m] - st
        lose[m] += sine(fr, tt) * np.exp(-tt * 4)
    save("lose", lose, peak=0.6)
    # interface
    t = t_(0.06)
    save("click", sine(1800, t) * np.exp(-t * 80) + 0.3 * noise(len(t)) * np.exp(-t * 120), peak=0.5)
    t = t_(0.12)
    save("back", sine(900 * np.exp(-t * 5), t) * np.exp(-t * 30), peak=0.45)
    t = t_(0.5)
    save("reward", sum(sine(f, t) * np.exp(-t * 5) for f in (1318, 1760, 2093)) + highpass(noise(len(t)), 7000) * np.exp(-t * 12) * 0.3, peak=0.6)
    save("error", sq(180, t_(0.22), 0.5) * env(int(0.22 * SR), 0.003, 0.1), peak=0.4)

    # ── músicas (loops) ──
    def drum_kit(bpm, bars, pattern_k, pattern_s, pattern_h):
        spb = 60 / bpm
        dur = bars * 4 * spb
        n = int(dur * SR)
        out = np.zeros(n)
        steps = bars * 16
        sl = spb / 4
        for s in range(steps):
            i0 = int(s * sl * SR)
            if pattern_k[s % 16]:
                tt = t_(0.35)
                k = sine(150 * np.exp(-tt * 18) + 45, tt) * np.exp(-tt * 7)
                out[i0:i0 + len(k)] += k[: n - i0]
            if pattern_s[s % 16]:
                tt = t_(0.25)
                sn = highpass(noise(len(tt)), 1200) * np.exp(-tt * 16) * 0.6 + sine(200, tt) * np.exp(-tt * 20) * 0.4
                out[i0:i0 + len(sn)] += sn[: n - i0]
            if pattern_h[s % 16]:
                tt = t_(0.06)
                hh = highpass(noise(len(tt)), 7000) * np.exp(-tt * 60) * 0.25
                out[i0:i0 + len(hh)] += hh[: n - i0]
        return out, dur

    def bassline(bpm, bars, notes, dur):
        spb = 60 / bpm
        n = int(dur * SR)
        out = np.zeros(n)
        for b in range(bars):
            root = notes[b % len(notes)]
            for e in range(8):
                i0 = int((b * 4 + e * 0.5) * spb * SR)
                tt = t_(spb * 0.45)
                f = root * (2 if e % 4 == 3 else 1)
                x = lowpass(saw(f, tt), 900) * env(len(tt), 0.005, 0.08)
                out[i0:i0 + len(x)] += x[: n - i0]
        return out

    def pad(bpm, bars, chords, dur):
        spb = 60 / bpm
        n = int(dur * SR)
        out = np.zeros(n)
        for b in range(bars):
            ch = chords[b % len(chords)]
            i0 = int(b * 4 * spb * SR)
            tt = t_(4 * spb)
            x = sum(saw(f, tt) + saw(f * 1.006, tt) for f in ch) * 0.12
            x = lowpass(x, 1400) * env(len(tt), 0.3, 0.6, curve=1)
            out[i0:i0 + len(x)] += x[: n - i0]
        return out

    def arp(bpm, bars, chords, dur, oct_=2):
        spb = 60 / bpm
        n = int(dur * SR)
        out = np.zeros(n)
        for b in range(bars):
            ch = chords[b % len(chords)]
            for s in range(16):
                f = ch[s % len(ch)] * oct_ * (2 if s % 8 >= 6 else 1)
                i0 = int((b * 4 + s * 0.25) * spb * SR)
                tt = t_(spb * 0.22)
                x = sq(f, tt, 0.25) * env(len(tt), 0.002, 0.08) * 0.18
                out[i0:i0 + len(x)] += x[: n - i0]
        return lowpass(out, 3500)

    Am, F, C, G = (220, 261.6, 329.6), (174.6, 220, 261.6), (196, 261.6, 329.6), (196, 246.9, 293.7)
    K1 = [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0]
    S1 = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]
    H1 = [0, 0, 1, 0] * 4
    bpm, bars = 100, 8
    dr, dur = drum_kit(bpm, bars, K1, S1, H1)
    menu = dr * 0.55 + bassline(bpm, bars, [55, 43.65, 65.4, 49], dur) * 0.5 + pad(bpm, bars, [Am, F, C, G], dur) * 0.9 + arp(bpm, bars, [Am, F, C, G], dur) * 0.6
    save("music_menu", menu, peak=0.6)
    K2 = [1, 0, 0, 0, 1, 0, 0, 1, 1, 0, 0, 0, 1, 0, 1, 0]
    H2 = [1, 0, 1, 1] * 4
    bpm, bars = 128, 8
    dr, dur = drum_kit(bpm, bars, K2, S1, H2)
    Em, Cm, D, Bm = (164.8, 196, 246.9), (130.8, 164.8, 196), (146.8, 185, 220), (123.5, 146.8, 185)
    race = dr * 0.7 + bassline(bpm, bars, [41.2, 32.7, 36.7, 30.9], dur) * 0.6 + arp(bpm, bars, [Em, Cm, D, Bm], dur, 4) * 0.7 + pad(bpm, bars, [Em, Cm, D, Bm], dur) * 0.5
    save("music_race", race, peak=0.6)


if __name__ == "__main__":
    main()
