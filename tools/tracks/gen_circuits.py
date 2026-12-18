"""Gera os 24 circuitos originais do COSMO RACERS em data/circuits.json.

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

# Cada estilo descreve uma "receita" de elementos de pista. O traçado é construído como
# uma tartaruga (reta, curva, reta, ...) e fechado ajustando o comprimento das retas.
#   el:    elementos possíveis e quantidade (mín, máx)
#   main:  reta principal (m)   straight: demais retas (m)   h: amplitude de altura (m)
#   length: comprimento aceito (m)   rmin: raio mínimo aceito (m)
STYLES = {
    "urbano": dict(el={"corner": (5, 8), "chicane": (1, 2), "hairpin": (0, 1), "kink": (0, 2), "reverse": (1, 2)},
                   main=(260, 380), straight=(50, 170), h=2, rmin=24, length=(1900, 2700)),
    "costeiro": dict(el={"sweeper": (3, 5), "esse": (1, 2), "hairpin": (1, 1), "corner": (1, 3)},
                     main=(320, 460), straight=(70, 220), h=7, rmin=28, length=(2200, 3000)),
    "montanha": dict(el={"hairpin": (2, 3), "esse": (1, 2), "corner": (2, 4), "sweeper": (1, 2), "reverse": (0, 1)},
                     main=(240, 340), straight=(50, 160), h=26, rmin=26, length=(2100, 2900)),
    "deserto": dict(el={"sweeper": (2, 4), "corner": (1, 2), "hairpin": (1, 1), "kink": (1, 3)},
                    main=(420, 600), straight=(120, 320), h=4, rmin=30, length=(2300, 3100)),
    "moderno": dict(el={"corner": (3, 5), "hairpin": (1, 1), "chicane": (1, 2), "sweeper": (1, 2), "reverse": (0, 1)},
                    main=(320, 440), straight=(60, 200), h=3, rmin=26, length=(2100, 2800)),
    "noturno": dict(el={"corner": (3, 5), "esse": (1, 2), "chicane": (1, 2), "kink": (1, 2)},
                    main=(300, 420), straight=(60, 190), h=3, rmin=26, length=(2000, 2800)),
    "tecnico": dict(el={"hairpin": (2, 3), "chicane": (1, 2), "esse": (1, 1), "corner": (3, 5), "reverse": (1, 2)},
                    main=(220, 320), straight=(40, 130), h=6, rmin=24, length=(2000, 2800)),
    "velocidade": dict(el={"hairpin": (1, 2), "sweeper": (2, 3), "kink": (1, 3), "chicane": (1, 1)},
                       main=(560, 760), straight=(200, 420), h=2, rmin=30, length=(2700, 3400)),
}

# elemento -> lista de arcos (ângulo em graus, raio em m, reta curta depois em m); ângulo > 0 gira
# no sentido do circuito, < 0 contra (cria trechos côncavos). "flex" = ângulo ajustável no fechamento.
ELEMENTS = {
    "corner": lambda r: [(r.uniform(65, 105), r.uniform(40, 70), 0)],
    "sweeper": lambda r: [(r.uniform(35, 80), r.uniform(110, 190), 0)],
    "kink": lambda r: [(r.choice((-1, 1)) * r.uniform(14, 28), r.uniform(120, 200), 0)],
    "hairpin": lambda r: [((1 if r.random() < 0.6 else -1) * r.uniform(160, 185), r.uniform(32, 42), 0)],
    "reverse": lambda r: [(-r.uniform(50, 95), r.uniform(45, 80), 0)],
    "chicane": lambda r: (lambda a, s: [(s * a, r.uniform(38, 55), r.uniform(18, 34)), (-s * a, r.uniform(38, 55), 0)])(
        r.uniform(35, 55), r.choice((-1, 1))),
    "esse": lambda r: (lambda a, s: [(s * a, r.uniform(60, 95), r.uniform(10, 40)), (-s * a * r.uniform(0.85, 1.15), r.uniform(60, 95), 0)])(
        r.uniform(50, 85), r.choice((-1, 1))),
}
FLEX = ("corner", "sweeper")

CIRCUITS = [
    # id, nome, estilo, iluminação
    ("porto_rubro", "Estação Rubra", "urbano", "tarde"),
    ("costa_azulina", "Anéis Azulinos", "costeiro", "manha"),
    ("serra_condor", "Cinturão Condor", "montanha", "manha"),
    ("dunas_sahrim", "Sol de Sahrim", "deserto", "meio_dia"),
    ("arena_horizonte", "Arena Nebulosa", "moderno", "tarde"),
    ("noturno_lumen", "Abismo de Lúmen", "noturno", "noite"),
    ("labirinto_kessel", "Labirinto de Cristal", "tecnico", "nublado"),
    ("reta_trovao", "Corredor do Trovão", "velocidade", "meio_dia"),
    ("avenida_solaris", "Anel Solaris", "urbano", "por_do_sol"),
    ("baia_ventos", "Baía dos Cometas", "costeiro", "tarde"),
    ("passo_nevado", "Passagem Gelada", "montanha", "nublado"),
    ("canion_ferrugem", "Cânion Ferrugem-7", "deserto", "por_do_sol"),
    ("complexo_vortice", "Vórtice Neon", "moderno", "manha"),
    ("marina_estelar", "Marina Estelar", "noturno", "noite"),
    ("circuito_relojoeiro", "Engrenagem Lunar", "tecnico", "tarde"),
    ("velodromo_celeste", "Velódromo Celeste", "velocidade", "manha"),
    ("centro_nova_albia", "Doca Nova Albia", "urbano", "noite"),
    ("falesias_mare", "Marés de Aquária", "costeiro", "por_do_sol"),
    ("vale_aguias", "Vale dos Meteoros", "montanha", "por_do_sol"),
    ("oasis_miragem", "Miragem Solar", "deserto", "manha"),
    ("autodromo_prisma", "Prisma Cósmico", "moderno", "noite"),
    ("rota_meia_noite", "Rota do Vazio", "noturno", "noite"),
    ("grampo_moinho", "Grampo de Quartzo", "tecnico", "manha"),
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


def _turtle(elements, straights, step=4.0):
    """Percorre retas e arcos; devolve pontos (x, z), direção final e posições de cada reta."""
    x = z = 0.0
    hd = 0.0
    pts = []
    for (arcs, L) in zip(elements, straights):
        for ang, rad, after in arcs:
            a = math.radians(ang)
            n = max(2, int(abs(a) * rad / step))
            for _ in range(n):
                hd += a / n
                x += math.cos(hd) * abs(a) * rad / n
                z += math.sin(hd) * abs(a) * rad / n
                pts.append((x, z))
            if after:
                m = max(1, int(after / step))
                for _ in range(m):
                    x += math.cos(hd) * after / m
                    z += math.sin(hd) * after / m
                    pts.append((x, z))
        m = max(1, int(L / step))
        for _ in range(m):
            x += math.cos(hd) * L / m
            z += math.sin(hd) * L / m
            pts.append((x, z))
    return pts, (x, z)


def _straight_dirs(elements):
    hd = 0.0
    dirs = []
    for arcs in elements:
        hd += sum(math.radians(a) for a, _, _ in arcs)
        dirs.append(hd)
    return dirs


def generate(cid, style, seed):
    st = STYLES[style]
    rng = random.Random(seed)
    kinds = []
    for k, (lo, hi) in st["el"].items():
        kinds += [k] * rng.randint(lo, hi)
    rng.shuffle(kinds)
    elements = [ELEMENTS[k](rng) for k in kinds]
    total = sum(a for arcs in elements for a, _, _ in arcs)
    flex = [i for i, k in enumerate(kinds) if k in FLEX]
    rest = 360.0 - total
    if flex:
        # distribui o que falta para 360° entre as curvas ajustáveis
        base = sum(elements[i][0][0] for i in flex)
        f = (base + rest) / base
        for i in flex:
            a, rr, af = elements[i][0]
            elements[i] = [(a * f, rr, af)]
        if not all(25 <= elements[i][0][0] <= 135 for i in flex):
            return None
    elif abs(rest) > 1:
        return None
    # retas: a primeira é a principal (largada)
    L0 = [rng.uniform(*st["main"])] + [rng.uniform(*st["straight"]) for _ in kinds[1:]]
    # o laço começa por uma reta: rodar a lista para que a reta principal venha antes do 1º elemento
    _, end = _turtle(elements, L0)
    dirs = _straight_dirs(elements)
    # fechamento: menor ajuste ponderado das retas que zera o erro de posição
    w = [l for l in L0]
    a11 = sum(wi * math.cos(d) ** 2 for wi, d in zip(w, dirs))
    a22 = sum(wi * math.sin(d) ** 2 for wi, d in zip(w, dirs))
    a12 = sum(wi * math.cos(d) * math.sin(d) for wi, d in zip(w, dirs))
    det = a11 * a22 - a12 * a12
    if abs(det) < 1e-6:
        return None
    ex, ez = end
    lx = (a22 * ex - a12 * ez) / det
    lz = (-a12 * ex + a11 * ez) / det
    L = [l - wi * (lx * math.cos(d) + lz * math.sin(d)) for l, wi, d in zip(L0, w, dirs)]
    if min(L) < 25 or L[0] < st["main"][0] * 0.8:
        return None
    path, end = _turtle(elements, L)
    if math.hypot(*end) > 1.0:
        return None
    # pontos de controle a cada ~18 m (Catmull-Rom no jogo), com altura suave
    poly, plen = resample([[p[0], 0.0, p[1]] for p in path], 18.0)
    phase, phase2 = rng.uniform(0, 6.28), rng.uniform(0, 6.28)
    rot = rng.uniform(0, 2 * math.pi)
    pts = []
    for i, p in enumerate(poly):
        s = i / len(poly) * 2 * math.pi
        h = st["h"] * (math.sin(s * 2 + phase) * 0.6 + math.sin(s * 3 + phase2) * 0.4)
        x, z = p[0] * math.cos(rot) - p[2] * math.sin(rot), p[0] * math.sin(rot) + p[2] * math.cos(rot)
        pts.append([round(x, 1), round(h, 1), round(z, 1)])
    segs = catmull_bezier(pts)
    poly2, total = resample(resample(sample(segs), 5.0)[0], 5.0)
    ks = curvature(poly2)
    kmax = max(abs(k) for k in ks)
    if 1 / max(kmax, 1e-6) < st["rmin"]:
        return None
    if not (st["length"][0] <= total <= st["length"][1]):
        return None
    if not valid(poly2):
        return None
    # largada: no meio da reta principal (o caminho começa pelo 1º elemento; a reta principal
    # é a primeira reta, logo após o 1º elemento)
    first_arc = sum(abs(math.radians(a)) * r + af for a, r, af in elements[0])
    start = (first_arc + L[0] * 0.45) * total / plen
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
        for seed in range(idx * 10000, idx * 10000 + 40000):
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
