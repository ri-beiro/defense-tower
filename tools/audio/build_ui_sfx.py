"""Monta os sons de interface e de manobra (camadas, tom e envelope).

Fontes: Kenney Interface Sounds e Impact Sounds (CC0 1.0) + ruído filtrado gerado aqui (original).
Uso:
  python3 -I tools/audio/build_ui_sfx.py <pasta_ogg> <pasta_saida>
  <pasta_ogg> tem os sons (.ogg ou .wav) com prefixo do pacote: interface__click_001, impact__impact_glass_light_000...
Gera: confirm, tab, swipe, toggle_on, toggle_off, open, tick, coins, star, turn (.ogg) e wind (.wav, loop sem emenda).
"""
import glob
import subprocess
import sys
import wave

import numpy as np

SR = 44100
rng = np.random.default_rng(11)


def rd(src, name):
    r = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", glob.glob(f"{src}/{name}.*")[0], "-ac", "1", "-ar", str(SR), "-f", "s16le", "-"],
                       check=True, capture_output=True)
    a = np.frombuffer(r.stdout, np.int16).astype(float) / 32768
    a = a / max(np.abs(a).max(), 1e-6)
    on = np.argmax(np.abs(a) > 0.02)      # tira o silêncio do começo (resposta imediata)
    return a[on:]


def pitch(a, r):
    pos = np.arange(0, len(a) - 1, r)
    return np.interp(pos, np.arange(len(a)), a)


def fade(a, dur, att=0.002):
    n = min(len(a), int(dur * SR))
    a = a[:n].copy()
    k = max(1, int(att * SR))
    a[:k] *= np.linspace(0, 1, k)
    return a * np.linspace(1, 0, n) ** 1.5


def mix(*parts):
    out = np.zeros(max(int(o * SR) + len(p) for p, _, o in parts))
    for p, g, o in parts:
        i = int(o * SR)
        out[i:i + len(p)] += p * g
    return out


def noise(n, f0, f1, tilt=0.5):
    """Ruído com banda f0..f1 Hz; periódico em n amostras (serve de loop)."""
    f = np.fft.rfftfreq(n, 1 / SR)
    lo = 1 / (1 + (f0 / np.maximum(f, 1)) ** 4)
    hi = 1 / (1 + (f / f1) ** 4)
    amp = lo * hi * np.maximum(f, 20) ** -tilt
    a = np.fft.irfft(amp * np.exp(2j * np.pi * rng.random(len(f))), n)
    return a / np.abs(a).max()


def whoosh(dur, bands, peak=0.4):
    """Sopro: bandas de ruído que se sucedem, com envelope em sino assimétrico."""
    n = int(dur * SR)
    t = np.linspace(0, 1, n)
    out = np.zeros(n)
    for i, (f0, f1) in enumerate(bands):
        c = (i + 0.5) / len(bands)
        out += noise(n, f0, f1) * np.exp(-((t - c) / (0.75 / len(bands))) ** 2)
    e = np.where(t < peak, np.sin(t / peak * np.pi / 2) ** 2, np.cos((t - peak) / (1 - peak) * np.pi / 2) ** 2)
    return out * e


def save(dst, name, a, peak_db, loop=False):
    a = a / np.abs(a).max() * 10 ** (peak_db / 20)
    sr = SR
    if loop:                      # loops em 22 kHz (menores); reamostra no domínio da frequência
        A = np.fft.rfft(a)
        a = np.fft.irfft(A[:len(a) // 4 + 1], len(a) // 2) / 2
        sr = SR // 2
    pcm = (np.clip(a, -1, 1) * 32767).astype(np.int16).tobytes()
    if loop:
        with wave.open(f"{dst}/{name}.wav", "wb") as w:
            w.setnchannels(1), w.setsampwidth(2), w.setframerate(sr)
            w.writeframes(pcm)
        return
    subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-y", "-f", "s16le", "-ar", str(sr), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", f"{dst}/{name}.ogg"], input=pcm, check=True)


def main(src, dst):
    I = lambda n: rd(src, "interface__" + n)
    G = lambda n: rd(src, "impact__impact_" + n)
    # ação principal: toque seco + duas notas de vidro subindo (quinta)
    g = G("glass_light_002")
    save(dst, "confirm", mix((fade(I("click_004"), 0.09), 0.9, 0), (fade(pitch(g, 1.0), 0.22), 0.42, 0.015), (fade(pitch(g, 1.5), 0.30), 0.40, 0.075)), -4)
    # troca de aba: clique macio + estalo mais agudo
    save(dst, "tab", mix((fade(I("select_001"), 0.12), 0.8, 0), (fade(pitch(I("click_002"), 1.25), 0.07), 0.5, 0.03)), -5)
    # tela deslizando
    save(dst, "swipe", whoosh(0.34, [(300, 1400), (600, 2800), (900, 5200)], 0.42), -7)
    # chave
    sw = I("switch_002")
    save(dst, "toggle_on", mix((fade(sw, 0.10), 0.9, 0), (fade(pitch(g, 1.26), 0.20), 0.45, 0.04)), -5)
    save(dst, "toggle_off", mix((fade(pitch(sw, 0.85), 0.11), 0.9, 0), (fade(pitch(g, 0.84), 0.18), 0.38, 0.04)), -6)
    # janela abrindo
    save(dst, "open", mix((fade(I("maximize_003"), 0.26), 0.8, 0), (whoosh(0.22, [(500, 2500), (900, 5000)], 0.35), 0.35, 0)), -6)
    save(dst, "tick", fade(I("tick_001"), 0.05), -6)
    # moedas: cinco batidas agudas de metal/vidro, escadinha
    m = G("glass_light_000")
    t = G("metal_light_000")
    parts = []
    for i, r in enumerate([1.5, 1.68, 1.89, 2.0, 2.25]):
        parts += [(fade(pitch(m, r), 0.16), 0.6 - i * 0.03, i * 0.055), (fade(pitch(t, r * 1.2), 0.08), 0.3, i * 0.055)]
    save(dst, "coins", mix(*parts), -5)
    # estrela do resultado
    b = G("bell_heavy_002")
    save(dst, "star", mix((fade(pitch(b, 2.4), 0.55), 0.7, 0), (fade(pitch(g, 1.9), 0.3), 0.5, 0.0), (whoosh(0.2, [(1500, 7000)], 0.2), 0.25, 0)), -4)
    # manobra: sopro rápido ao virar / inverter o lado
    save(dst, "turn", whoosh(0.30, [(260, 900), (420, 1900), (300, 1100)], 0.28), -5)
    # vento lateral em loop (volume e tom seguem a velocidade lateral da nave)
    n = SR * 2
    w = noise(n, 350, 2200, 0.7) * (1 + 0.22 * np.sin(2 * np.pi * 3 * np.arange(n) / n))
    save(dst, "wind", w, -6, loop=True)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
