"""Gera os 24 circuitos originais do APEX RUSH 3D em data/circuits.json.

Cada traçado é um laço fechado definido por pontos de controle (x, z, altura) suavizados
com Catmull-Rom (o jogo converte para Curve3D com as mesmas alças). O gerador procura,
por semente, um traçado que:
  * não se cruza e não passa a menos de 55 m de outra parte da pista;
  * tem raio mínimo de curva compatível com o estilo;
  * tem comprimento dentro da faixa do estilo.
A largada é posicionada no meio da maior reta.

Uso: python3 tools/tracks/gen_circuits.py data/circuits.json
"""
import json
import math
import random
import sys

OUT = sys.argv[1] if len(sys.argv) > 1 else "data/circuits.json"

STYLES = {
    # n pontos, raio base, amplitude radial, alongamento, altura, raio mín., comprimento (m)
    "urbano": dict(n=(10, 13), r=(240, 300), amp=0.3, stretch=(1.2, 1.6), h=2, rmin=30, length=(1700, 2400), sq=0.55),
    "costeiro": dict(n=(8, 11), r=(300, 380), amp=0.26, stretch=(1.3, 1.8), h=7, rmin=45, length=(2100, 2900), sq=0.2),
    "montanha": dict(n=(9, 12), r=(270, 340), amp=0.3, stretch=(1.1, 1.5), h=26, rmin=38, length=(2000, 2700), sq=0.15),
    "deserto": dict(n=(7, 10), r=(320, 400), amp=0.24, stretch=(1.3, 1.9), h=4, rmin=50, length=(2200, 3000), sq=0.1),
    "moderno": dict(n=(9, 12), r=(270, 340), amp=0.28, stretch=(1.2, 1.6), h=3, rmin=36, length=(1900, 2600), sq=0.35),
    "noturno": dict(n=(9, 12), r=(260, 330), amp=0.28, stretch=(1.2, 1.7), h=3, rmin=34, length=(1900, 2600), sq=0.45),
    "tecnico": dict(n=(12, 15), r=(250, 300), amp=0.34, stretch=(1.0, 1.4), h=6, rmin=28, length=(1800, 2500), sq=0.3),
    "velocidade": dict(n=(6, 8), r=(360, 440), amp=0.14, stretch=(1.6, 2.2), h=2, rmin=70, length=(2400, 3200), sq=0.05),
}

CIRCUITS = [
    # id, nome, estilo, iluminação
    ("porto_rubro", "Urbano de Porto Rubro", "urbano", "tarde"),
    ("costa_azulina", "Costa Azulina", "costeiro", "manha"),
    ("serra_condor", "Serra do Condor", "montanha", "manha"),
    ("dunas_sahrim", "Dunas de Sahrim", "deserto", "meio_dia"),
    ("arena_horizonte", "Arena Horizonte", "moderno", "tarde"),
    ("noturno_lumen", "Noturno de Lúmen", "noturno", "noite"),
    ("labirinto_kessel", "Labirinto de Kessel", "tecnico", "nublado"),
    ("reta_trovao", "Reta do Trovão", "velocidade", "meio_dia"),
    ("avenida_solaris", "Avenida Solaris", "urbano", "por_do_sol"),
    ("baia_ventos", "Baía dos Ventos", "costeiro", "tarde"),
    ("passo_nevado", "Passo Nevado", "montanha", "nublado"),
    ("canion_ferrugem", "Cânion Ferrugem", "deserto", "por_do_sol"),
    ("complexo_vortice", "Complexo Vórtice", "moderno", "manha"),
    ("marina_estelar", "Marina Estelar", "noturno", "noite"),
    ("circuito_relojoeiro", "Circuito Relojoeiro", "tecnico", "tarde"),
    ("velodromo_celeste", "Velódromo Celeste", "velocidade", "manha"),
    ("centro_nova_albia", "Centro de Nova Albia", "urbano", "noite"),
    ("falesias_mare", "Falésias de Maré Alta", "costeiro", "por_do_sol"),
    ("vale_aguias", "Vale das Águias", "montanha", "por_do_sol"),
    ("oasis_miragem", "Oásis Miragem", "deserto", "manha"),
    ("autodromo_prisma", "Autódromo Prisma", "moderno", "noite"),
    ("rota_meia_noite", "Rota Meia-Noite", "noturno", "noite"),
    ("grampo_moinho", "Grampo do Moinho", "tecnico", "manha"),
    ("anel_mach", "Anel de Mach", "velocidade", "por_do_sol"),
]


def catmull_bezier(pts):
    """Converte pontos (laço) em segmentos Bézier com alças Catmull-Rom (igual ao jogo)."""
    n = len(pts)
    segs = []
    for i in range(n):
        p0, p1, p2, p3 = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        t1 = [(p2[k] - p0[k]) / 6 for k in range(3)]
        t2 = [(p3[k] - p1[k]) / 6 for k in range(3)]
        segs.append((p1, [p1[k] + t1[k] for k in range(3)], [p2[k] - t2[k] for k in range(3)], p2))
    return segs


def sample(segs, step=4.0):
    out = []
    for a, b, c, d in segs:
        est = math.dist(a, d)
        m = max(8, int(est / step))
        for j in range(m):
            t = j / m
            u = 1 - t
            out.append([u ** 3 * a[k] + 3 * u * u * t * b[k] + 3 * u * t * t * c[k] + t ** 3 * d[k] for k in range(3)])
    return out


def resample(poly, step=5.0):
    """Reamostra por comprimento de arco (2D + altura)."""
    pts = poly + [poly[0]]
    L = [0.0]
    for p, q in zip(pts, pts[1:]):
        L.append(L[-1] + math.dist(p, q))
    total = L[-1]
    out = []
    j = 0
    s = 0.0
    while s < total:
        while L[j + 1] < s:
            j += 1
        t = (s - L[j]) / max(1e-6, L[j + 1] - L[j])
        out.append([pts[j][k] + (pts[j + 1][k] - pts[j][k]) * t for k in range(3)])
        s += step
    return out, total


def curvature(pts):
    n = len(pts)
    ks = []
    for i in range(n):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
        ax, az = b[0] - a[0], b[2] - a[2]
        bx, bz = c[0] - b[0], c[2] - b[2]
        cross = ax * bz - az * bx
        la, lb, lc = math.hypot(ax, az), math.hypot(bx, bz), math.hypot(c[0] - a[0], c[2] - a[2])
        k = 2 * cross / max(1e-6, la * lb * lc)
        ks.append(k)
    return ks


def seg_intersect(p1, p2, p3, p4):
    def ccw(a, b, c):
        return (c[1] - a[1]) * (b[0] - a[0]) > (b[1] - a[1]) * (c[0] - a[0])
    return ccw(p1, p3, p4) != ccw(p2, p3, p4) and ccw(p1, p2, p3) != ccw(p1, p2, p4)


def valid(pts, min_clear=55.0):
    n = len(pts)
    xz = [(p[0], p[2]) for p in pts]
    # proximidade entre partes não adjacentes (grade espacial simples)
    cell = 40.0
    grid = {}
    for i, (x, z) in enumerate(xz):
        grid.setdefault((int(x // cell), int(z // cell)), []).append(i)
    for i, (x, z) in enumerate(xz):
        cx, cz = int(x // cell), int(z // cell)
        for dx in (-2, -1, 0, 1, 2):
            for dz in (-2, -1, 0, 1, 2):
                for j in grid.get((cx + dx, cz + dz), []):
                    gap = min(abs(i - j), n - abs(i - j))
                    if gap * 5.0 > 160 and math.hypot(x - xz[j][0], z - xz[j][1]) < min_clear:
                        return False
    return True


def generate(cid, style, seed):
    st = STYLES[style]
    rng = random.Random(seed)
    n = rng.randint(*st["n"])
    r0 = rng.uniform(*st["r"])
    stretch = rng.uniform(*st["stretch"])
    rot = rng.uniform(0, math.pi)
    pts = []
    phase = rng.uniform(0, 6.28)
    for i in range(n):
        a = 2 * math.pi * i / n + rng.uniform(-0.18, 0.18) * (2 * math.pi / n)
        rr = r0 * (1 + rng.uniform(-st["amp"], st["amp"]))
        # quadratura: cantos mais retos (circuitos urbanos)
        c, s = math.cos(a), math.sin(a)
        if st["sq"]:
            m = max(abs(c), abs(s))
            c, s = c * (1 - st["sq"]) + st["sq"] * c / m, s * (1 - st["sq"]) + st["sq"] * s / m
        x, z = rr * c * stretch, rr * s
        x, z = x * math.cos(rot) - z * math.sin(rot), x * math.sin(rot) + z * math.cos(rot)
        h = st["h"] * (math.sin(a * 2 + phase) * 0.6 + math.sin(a * 3 + phase * 1.7) * 0.4)
        pts.append([round(x, 1), round(h, 1), round(z, 1)])
    # converter (x, h, z) -> (x, y, z) já está na ordem Godot
    segs = catmull_bezier(pts)
    poly, _ = resample(sample(segs), 5.0)
    poly2, total = resample(poly, 5.0)
    ks = curvature(poly2)
    kmax = max(abs(k) for k in ks)
    if 1 / max(kmax, 1e-6) < st["rmin"]:
        return None
    if not (st["length"][0] <= total <= st["length"][1]):
        return None
    if not valid(poly2):
        return None
    # maior reta (janela de 220 m com menor curvatura) -> largada
    w = 44
    best, best_i = 1e9, 0
    for i in range(len(ks)):
        acc = sum(abs(ks[(i + j) % len(ks)]) for j in range(w))
        if acc < best:
            best, best_i = acc, i
    start = (best_i + w // 2) * 5.0
    # curvas: trechos contínuos com raio < 220 m
    corners = 0
    inside = False
    for k in ks:
        if abs(k) > 1 / 220 and not inside:
            corners += 1
            inside = True
        elif abs(k) < 1 / 400:
            inside = False
    tight = sum(1 for k in ks if abs(k) > 1 / 70) * 5.0
    return dict(points=pts, length=round(total), start_offset=round(start, 1), corners=corners,
                min_radius=round(1 / kmax), tight_meters=round(tight))


def main():
    out = []
    for idx, (cid, name, style, light) in enumerate(CIRCUITS):
        for seed in range(idx * 1000, idx * 1000 + 6000):
            g = generate(cid, style, seed)
            if g:
                break
        else:
            raise SystemExit(f"sem traçado válido para {cid}")
        diff = {"velocidade": 1, "deserto": 2, "costeiro": 2, "moderno": 3, "urbano": 3, "noturno": 3, "montanha": 4, "tecnico": 5}[style]
        out.append(dict(id=cid, name=name, style=style, lighting=light, seed=seed, difficulty=diff, **g))
        print(f"{cid:22s} {style:10s} {g['length']:5d} m  curvas {g['corners']:2d}  raio mín {g['min_radius']:3d} m  seed {seed}")
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "circuits": out}, f, ensure_ascii=False, indent=1)


if __name__ == "__main__":
    main()
