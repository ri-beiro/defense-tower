#!/usr/bin/env python3
"""Gera os retratos dos 16 pilotos (SVG vetorial, arte original do projeto).

Estilo anime/cartão colecionável: busto com cabeça grande, olhos grandes com íris em degradê e
brilhos, cabelo em mechas com contorno único, sombra chapada sob a franja, reflexo no cabelo,
blush e roupas com sombra de cel. Todos os personagens são ORIGINAIS (não copiam personagens nem
ilustrações de terceiros); alguns têm um toque espacial (antenas, orelhas pontudas, androide,
olho cibernético, capuz de lobo, orelhas de gata).

Saída: assets/portraits/<id>.svg (300x400). Uso: python3 tools/portraits/gen_portraits.py
"""
import json
import math
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "portraits")
LINE = "#2b1d2e"   # contorno
LW = 2.6           # espessura do contorno
CX = 150
EYE_Y = 212
EYE_DX = 33


def shade(hexcol, k):
    """Escurece (k<0) ou clareia (k>0) uma cor hex."""
    hexcol = hexcol.lstrip("#")
    r, g, b = (int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
    if k >= 0:
        r, g, b = (int(c + (255 - c) * k) for c in (r, g, b))
    else:
        r, g, b = (int(c * (1 + k)) for c in (r, g, b))
    return "#%02x%02x%02x" % (r, g, b)


def f(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


def P(*pts):
    """Formata pontos 'x,y'."""
    return " ".join(f"{f(x)},{f(y)}" for x, y in pts)


# ───────────────────────── geometria do cabelo ─────────────────────────

def hairline_y(x):
    return 134 + ((x - CX) / 76.0) ** 2 * 66


def lock(rx, w, tx, ty, curl=0.0, ry=None):
    """Mecha pontuda: raiz centrada em rx (largura w) até a ponta (tx, ty); curl curva a mecha."""
    if ry is None:
        ry = hairline_y(rx) - 16
    lx, rgt = rx - w / 2, rx + w / 2
    dx, dy = tx - rx, ty - ry
    ln = math.hypot(dx, dy) or 1
    px, py = -dy / ln, dx / ln  # perpendicular
    mx, my = (rx + tx) / 2 + px * curl, (ry + ty) / 2 + py * curl
    c1 = (mx + px * w * 0.55 + (lx - rx) * 0.3, my + py * w * 0.55)
    c2 = (mx - px * w * 0.55 + (rgt - rx) * 0.3, my - py * w * 0.55)
    return (f"M {P((lx, ry))} Q {P(c1)} {P((tx, ty))} Q {P(c2)} {P((rgt, ry))} Z",
            (rx, ry, tx, ty, curl))


def cap_path(top=64, side=78, hl=134, low=204):
    """Calota do cabelo: contorno do crânio até as têmporas, com a linha do cabelo por baixo."""
    l, r = CX - side, CX + side
    return (f"M {P((l - 4, low))} C {P((l - 14, 118), (CX - 52, top), (CX, top))} "
            f"C {P((CX + 52, top), (r + 14, 118), (r + 4, low))} "
            f"C {P((r - 6, 166), (CX + 50, hl), (CX, hl))} C {P((CX - 50, hl), (l + 6, 166), (l - 4, low))} Z")


def spiky_cap(n=7, amp=30, lean=8, side=80, seed=0.0):
    """Calota espetada (cabelo arrepiado): pontas saindo do contorno do crânio."""
    cx, cy, rx, ry = CX, 168, side + 2, 104
    a0, a1 = math.radians(196), math.radians(344)
    pts = []
    for i in range(n * 2 + 1):
        a = a0 + (a1 - a0) * i / (n * 2)
        rr = 1.0 if i % 2 == 0 else 1.0 + amp / 100.0 * (0.8 + 0.35 * math.sin(i * 1.7 + seed))
        x = cx + math.cos(a) * rx * rr
        y = cy + math.sin(a) * ry * rr
        if i % 2 == 1:
            x += lean
        pts.append((x, y))
    d = f"M {P((CX - side - 4, 204))} L {P(pts[0])} "
    for i in range(1, len(pts), 2):
        a, b = pts[i], pts[i + 1]
        d += f"Q {P(((pts[i - 1][0] + a[0]) / 2 - 3, (pts[i - 1][1] + a[1]) / 2))} {P(a)} "
        d += f"Q {P(((a[0] + b[0]) / 2 + 3, (a[1] + b[1]) / 2 + 4))} {P(b)} "
    d += (f"L {P((CX + side + 4, 204))} C {P((CX + side - 6, 166), (CX + 50, 134), (CX, 134))} "
          f"C {P((CX - 50, 134), (CX - side + 6, 166), (CX - side - 4, 204))} Z")
    return d


def star(x, y, r, rot=0):
    pts = []
    for i in range(10):
        a = math.radians(-90 + rot + i * 36)
        rr = r if i % 2 == 0 else r * 0.45
        pts.append((x + math.cos(a) * rr, y + math.sin(a) * rr))
    return "M " + " L ".join(P(p) for p in pts) + " Z"


# ───────────────────────── personagem ─────────────────────────

class Char:
    def __init__(self, cid, team):
        self.id = cid
        self.team = team
        self.defs = []
        self.L = {k: [] for k in ("back", "hood", "body", "head", "face", "hair", "acc", "top")}
        self.skin = "#ffe0cc"
        self.hair = "#5a3a2a"
        self.eye = "#4a6cff"

    # ---------- utilidades ----------
    def add(self, layer, svg):
        self.L[layer].append(svg)

    def grad(self, gid, stops, user=False, x1=0, y1=0, x2=0, y2=1):
        units = ' gradientUnits="userSpaceOnUse"' if user else ""
        s = "".join(f'<stop offset="{o}" stop-color="{c}"/>' for o, c in stops)
        self.defs.append(f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}"{units}>{s}</linearGradient>')

    def inked(self, layer, paths, fill, lw=LW):
        """Formas com contorno único da união: traço grosso por baixo, preenchimento por cima."""
        d = "".join(f'<path d="{p}"/>' for p in paths)
        self.add(layer, f'<g fill="{LINE}" stroke="{LINE}" stroke-width="{lw * 2}" stroke-linejoin="round">{d}</g>')
        self.add(layer, f'<g fill="{fill}">{d}</g>')

    # ---------- fundo ----------
    def background(self):
        t = self.team
        self.grad("bg", [(0, shade(t, 0.86)), (0.55, shade(t, 0.68)), (1, shade(t, 0.44))])
        self.defs.append('<radialGradient id="glow" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#ffffff" stop-opacity="0.8"/>'
                         '<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient>')
        out = ['<rect width="300" height="400" fill="url(#bg)"/>', '<circle cx="150" cy="190" r="150" fill="url(#glow)"/>']
        dots = []
        for gy in range(7):
            for gx in range(7):
                r = 3.2 - (gx + gy) * 0.45
                if r > 0.3:
                    dots.append(f'<circle cx="{14 + gx * 14}" cy="{386 - gy * 14}" r="{f(r)}"/>')
                    dots.append(f'<circle cx="{286 - gx * 14}" cy="{14 + gy * 14}" r="{f(r)}"/>')
        out.append(f'<g fill="{shade(t, 0.2)}" opacity="0.35">{"".join(dots)}</g>')

        def sparkle(x, y, s, col, op):
            return (f'<path d="M {x} {y - s} Q {x + s * 0.18} {y - s * 0.18} {x + s} {y} Q {x + s * 0.18} {y + s * 0.18} {x} {y + s} '
                    f'Q {x - s * 0.18} {y + s * 0.18} {x - s} {y} Q {x - s * 0.18} {y - s * 0.18} {x} {y - s} Z" fill="{col}" opacity="{op}"/>')
        out.append(sparkle(42, 70, 11, "#ffffff", 0.95))
        out.append(sparkle(258, 118, 8, "#ffffff", 0.9))
        out.append(sparkle(34, 262, 6, shade(t, 0.15), 0.7))
        out.append(sparkle(268, 250, 10, "#fff3a8", 0.95))
        out.append(sparkle(238, 52, 5, shade(t, 0.1), 0.7))
        out.append('<g fill="#ffffff" opacity="0.9"><circle cx="70" cy="112" r="2.6"/><circle cx="252" cy="182" r="2.2"/>'
                   '<circle cx="26" cy="168" r="1.8"/><circle cx="276" cy="300" r="2.4"/><circle cx="58" cy="34" r="1.6"/></g>')
        return "".join(out)

    # ---------- corpo ----------
    def neck(self):
        s, sd = self.skin, shade(self.skin, -0.16)
        self.add("body", f'<path d="M 128 236 L 127 316 Q 150 324 173 316 L 172 236 Z" fill="{s}" stroke="{LINE}" stroke-width="{LW}"/>'
                         f'<path d="M 128 250 Q 150 290 172 250 L 172 290 Q 150 304 128 290 Z" fill="{sd}"/>')

    SH = "M 8,402 C 14,340 70,314 126,306 L 174,306 C 230,314 286,340 292,402 Z"

    def cloth_base(self, col):
        self.grad("cloth", [(0, shade(col, 0.12)), (1, shade(col, -0.12))])
        self.add("body", f'<path d="{self.SH}" fill="url(#cloth)" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>')
        self.add("body", f'<path d="M 276,402 C 272,352 246,330 210,316 C 228,344 238,372 240,402 Z" fill="{shade(col, -0.38)}" opacity="0.55"/>'
                         f'<path d="M 72,402 C 74,376 82,356 96,342" fill="none" stroke="{shade(col, -0.35)}" stroke-width="2" opacity="0.7"/>')

    def outfit_racer(self, col, stripe="#ffffff", badge="#ffd23a"):
        self.cloth_base(col)
        for s in (-1, 1):
            d = f"M {CX + s * 30},312 C {CX + s * 60},320 {CX + s * 92},334 {CX + s * 116},356"
            self.add("body", f'<path d="{d}" fill="none" stroke="{LINE}" stroke-width="13" stroke-linecap="round"/>'
                             f'<path d="{d}" fill="none" stroke="{stripe}" stroke-width="8" stroke-linecap="round"/>')
        c2 = shade(col, -0.2)
        self.add("body", f'<path d="M 124,294 L 121,322 Q 150,334 179,322 L 176,294 Q 150,304 124,294 Z" fill="{c2}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                         f'<path d="M 124,300 Q 150,310 176,300" fill="none" stroke="{stripe}" stroke-width="3"/>')
        self.add("body", f'<path d="M 150,330 L 150,402" stroke="{LINE}" stroke-width="2.4"/>'
                         f'<rect x="145" y="330" width="10" height="16" rx="3" fill="#e9ecf4" stroke="{LINE}" stroke-width="2"/>'
                         f'<rect x="182" y="350" width="34" height="22" rx="6" fill="{badge}" stroke="{LINE}" stroke-width="2.2"/>'
                         f'<path d="{star(199, 361, 8)}" fill="#ffffff" opacity="0.95"/>')

    def outfit_hoodie(self, col, strings="#ffffff", hood=True):
        if hood:
            self.add("hood", f'<path d="M 84,330 C 84,280 216,280 216,330 C 200,316 100,316 84,330 Z" fill="{shade(col, -0.3)}" stroke="{LINE}" stroke-width="{LW}"/>')
        self.cloth_base(col)
        self.add("body", f'<path d="M 124,306 Q 150,334 176,306" fill="{shade(col, -0.25)}" stroke="{LINE}" stroke-width="{LW}"/>'
                         f'<path d="M 140,326 L 136,374 M 160,326 L 164,374" stroke="{LINE}" stroke-width="5" stroke-linecap="round"/>'
                         f'<path d="M 140,326 L 136,374 M 160,326 L 164,374" stroke="{strings}" stroke-width="2.6" stroke-linecap="round"/>'
                         f'<rect x="132" y="372" width="8" height="12" rx="3" fill="{strings}" stroke="{LINE}" stroke-width="2"/>'
                         f'<rect x="160" y="372" width="8" height="12" rx="3" fill="{strings}" stroke="{LINE}" stroke-width="2"/>')

    def outfit_coat(self, coat, inner, collar=True):
        self.cloth_base(coat)
        self.add("body", f'<path d="M 128,306 L 150,402 L 172,306 Z" fill="{inner}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                         f'<path d="M 128,306 L 106,336 L 124,346 Z M 172,306 L 194,336 L 176,346 Z" fill="{shade(coat, 0.15)}"/>'
                         f'<path d="M 128,306 L 106,336 L 124,346 L 150,402 M 172,306 L 194,336 L 176,346 L 150,402" fill="none" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>')
        if collar:
            self.add("body", f'<path d="M 128,282 L 128,316 Q 150,326 172,316 L 172,282 Q 150,292 128,282 Z" fill="{inner}" stroke="{LINE}" stroke-width="{LW}"/>'
                             f'<path d="M 132,296 Q 150,304 168,296 M 132,306 Q 150,314 168,306" fill="none" stroke="{shade(inner, -0.3)}" stroke-width="1.8"/>')

    def outfit_tee(self, jacket, tee, graphic="#ff5a8a"):
        self.cloth_base(jacket)
        self.add("body", f'<path d="M 122,308 Q 150,336 178,308 L 186,402 L 114,402 Z" fill="{tee}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                         f'<path d="M 128,310 Q 150,330 172,310" fill="none" stroke="{shade(tee, -0.2)}" stroke-width="4"/>'
                         f'<path d="{star(150, 372, 17)}" fill="{graphic}" stroke="{LINE}" stroke-width="2" stroke-linejoin="round"/>'
                         f'<path d="M 122,308 L 112,402 M 178,308 L 188,402" stroke="{LINE}" stroke-width="{LW}"/>')

    def scarf(self, col, stripe=None):
        st = stripe or shade(col, 0.3)
        self.add("acc", f'<path d="M 112,292 C 130,312 170,312 188,292 L 196,320 C 172,344 128,344 104,320 Z" fill="{col}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                        f'<path d="M 168,324 L 176,380 L 156,382 L 152,330 Z" fill="{shade(col, -0.12)}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                        f'<path d="M 110,306 C 132,324 168,324 190,306" fill="none" stroke="{st}" stroke-width="3"/>'
                        f'<path d="M 158,356 L 174,354 M 160,368 L 175,366" stroke="{st}" stroke-width="3"/>')

    # ---------- cabeça ----------
    HEAD = "M 80,172 C 80,98 220,98 220,172 C 220,216 192,252 150,268 C 108,252 80,216 80,172 Z"

    def head(self, ears="human"):
        s, sd = self.skin, shade(self.skin, -0.14)
        if ears == "human":
            for sx in (-1, 1):
                x = CX + sx * 68
                self.add("head", f'<ellipse cx="{x}" cy="212" rx="10" ry="15" fill="{s}" stroke="{LINE}" stroke-width="{LW}"/>'
                                 f'<path d="M {x + sx * 1},204 Q {x + sx * 5},212 {x},220" fill="none" stroke="{sd}" stroke-width="2.4"/>')
        elif ears == "elf":
            for sx in (-1, 1):
                x = CX + sx * 66
                self.add("head", f'<path d="M {x},198 L {x + sx * 34},168 Q {x + sx * 22},206 {x + sx * 4},228 Z" fill="{s}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                                 f'<path d="M {x + sx * 4},204 L {x + sx * 24},182 Q {x + sx * 16},206 {x + sx * 5},218" fill="{sd}"/>')
        self.defs.append(f'<clipPath id="face"><path d="{self.HEAD}"/></clipPath>')
        self.add("head", f'<path d="{self.HEAD}" fill="{s}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                         f'<path d="M 214,186 C 212,222 190,250 152,264 C 186,244 204,220 206,190 Z" fill="{sd}" opacity="0.7"/>')

    def blush(self, op=0.4, lines=True):
        out = ""
        for sx in (-1, 1):
            x = CX + sx * 40
            out += f'<ellipse cx="{x}" cy="240" rx="15" ry="6.5" fill="#ff6f91" opacity="{op}"/>'
            if lines:
                out += "".join(f'<path d="M {x - 7 + k * 6},243 l 3,-6" stroke="#ff5a80" stroke-width="1.6" stroke-linecap="round" opacity="0.6"/>' for k in range(3))
        self.add("face", out)

    def nose(self):
        self.add("face", f'<path d="M 152,234 Q 148,240 151,242" fill="none" stroke="{shade(self.skin, -0.35)}" stroke-width="2" stroke-linecap="round"/>')

    def mouth(self, kind="smile"):
        dark = "#7a2636"
        line = f'fill="none" stroke="{LINE}" stroke-width="2.4" stroke-linecap="round" stroke-linejoin="round"'
        if kind == "smile":
            m = f'<path d="M 140,252 Q 150,260 160,252" {line}/>'
        elif kind == "smirk":
            m = f'<path d="M 141,255 Q 152,258 161,249" {line}/>'
        elif kind == "neutral":
            m = f'<path d="M 144,254 Q 150,256 156,254" {line}/>'
        elif kind == "cat":
            m = f'<path d="M 140,250 Q 145,257 150,251 Q 155,257 160,250" {line}/>'
        else:  # open / grin / fang
            w = 13 if kind == "open" else 15
            top = 248
            m = (f'<path d="M {CX - w},{top} Q {CX},{top + 3} {CX + w},{top} Q {CX + w * 0.7},{top + 17} {CX},{top + 18} Q {CX - w * 0.7},{top + 17} {CX - w},{top} Z" '
                 f'fill="{dark}" stroke="{LINE}" stroke-width="2.2" stroke-linejoin="round"/>'
                 f'<path d="M {CX - 7},{top + 15} Q {CX},{top + 8} {CX + 7},{top + 15} Q {CX},{top + 18.5} {CX - 7},{top + 15} Z" fill="#ff8a9a"/>')
            if kind == "grin":
                m += f'<path d="M {CX - w + 2},{top + 1} Q {CX},{top + 4} {CX + w - 2},{top + 1} L {CX + w - 4},{top + 5} Q {CX},{top + 7} {CX - w + 4},{top + 5} Z" fill="#ffffff"/>'
            if kind == "fang":
                m += f'<path d="M {CX + 4},{top + 2} L {CX + 10},{top + 1.5} L {CX + 7},{top + 8} Z" fill="#ffffff" stroke="{LINE}" stroke-width="1"/>'
        self.add("face", m)

    def brows(self, col=None, angle=0, y=None):
        col = col or shade(self.hair, -0.35)
        y = y or EYE_Y - 34
        out = ""
        for o in (-1, 1):
            ex = CX + o * EYE_DX
            out += (f'<path d="M {ex - o * 14},{y + 2 - angle} Q {ex + o * 2},{y - 7} {ex + o * 18},{y - 1 + angle}" '
                    f'fill="none" stroke="{col}" stroke-width="3.4" stroke-linecap="round"/>')
        self.add("face", out)

    def eyes(self, kind="open", col=None, look=0, sy=1.0, pupil="round", lash=None, right_kind=None, cyber_right=False):
        col = col or self.eye
        lash = lash or "#2a1626"
        self.grad("irisg", [(0, shade(col, -0.62)), (0.45, shade(col, -0.1)), (1, shade(col, 0.55))])
        for o in (-1, 1):
            k = right_kind if (o == 1 and right_kind) else kind
            ex, ey = CX + o * EYE_DX, EYE_Y
            if o == 1 and cyber_right:
                self.add("face", self._cyber_eye(ex, ey))
            else:
                self.add("face", self._eye(ex, ey, o, k, col, look, sy, pupil, lash))

    def _eye(self, ex, ey, o, kind, col, look, sy, pupil, lash):
        if kind in ("happy", "wink"):
            return (f'<path d="M {ex - 17},{ey + 4} Q {ex},{ey - 14} {ex + 17},{ey + 4}" fill="none" stroke="{lash}" stroke-width="4.6" stroke-linecap="round"/>'
                    f'<path d="M {ex + o * 15},{ey} l {o * 6},-5" stroke="{lash}" stroke-width="3" stroke-linecap="round"/>')
        tr = f' transform="translate(0 {f(ey * (1 - sy))}) scale(1 {sy})"' if sy != 1.0 else ""
        cid = f"eye{o + 1}"
        sclera = (f"M {ex - 20},{ey - 8} C {ex - 14},{ey - 23} {ex + 14},{ey - 23} {ex + 20},{ey - 9} "
                  f"C {ex + 21},{ey + 12} {ex + 10},{ey + 23} {ex},{ey + 23} C {ex - 11},{ey + 23} {ex - 21},{ey + 12} {ex - 20},{ey - 8} Z")
        self.defs.append(f'<clipPath id="{cid}"><path d="{sclera}"/></clipPath>')
        ix, iy = ex + look, ey + 3
        dk = shade(col, -0.72)
        if pupil == "slit":
            pup = f'<path d="M {ix},{iy - 13} Q {ix + 4},{iy} {ix},{iy + 13} Q {ix - 4},{iy} {ix},{iy - 13} Z" fill="{dk}"/>'
        elif pupil == "ring":
            pup = (f'<ellipse cx="{ix}" cy="{iy + 1}" rx="8" ry="10" fill="none" stroke="{shade(col, 0.75)}" stroke-width="2.2"/>'
                   f'<ellipse cx="{ix}" cy="{iy + 1}" rx="3.5" ry="4.5" fill="{shade(col, 0.85)}"/>')
        elif pupil == "star":
            pup = f'<path d="{star(ix, iy + 1, 9)}" fill="{dk}"/>'
        else:
            pup = f'<ellipse cx="{ix}" cy="{iy + 1}" rx="6.5" ry="9" fill="{dk}"/>'
        inner = (f'<path d="{sclera}" fill="#fdfbff"/>'
                 f'<g clip-path="url(#{cid})">'
                 f'<ellipse cx="{ix}" cy="{iy}" rx="15.5" ry="20" fill="url(#irisg)" stroke="{shade(col, -0.6)}" stroke-width="1.6"/>'
                 f'{pup}'
                 f'<ellipse cx="{ix}" cy="{iy + 12}" rx="10" ry="5" fill="{shade(col, 0.7)}" opacity="0.65"/>'
                 f'<rect x="{ex - 24}" y="{ey - 30}" width="48" height="19" fill="{shade(col, -0.7)}" opacity="0.38"/>'
                 f'</g>'
                 f'<ellipse cx="{ix - 6}" cy="{iy - 7}" rx="5.6" ry="7.2" fill="#ffffff"/>'
                 f'<circle cx="{ix + 6}" cy="{iy + 8}" r="2.6" fill="#ffffff"/>'
                 f'<circle cx="{ix + 7}" cy="{iy - 9}" r="1.4" fill="#ffffff" opacity="0.9"/>')
        ix0, iy0 = ex - o * 19, ey - 6
        lash_d = (f"M {ix0},{iy0} C {ex - o * 10},{ey - 25} {ex + o * 12},{ey - 26} {ex + o * 22},{ey - 12} "
                  f"L {ex + o * 28},{ey - 18} L {ex + o * 23},{ey - 6} "
                  f"C {ex + o * 13},{ey - 20} {ex - o * 10},{ey - 19} {ix0},{iy0 + 2.5} Z")
        lower = f'<path d="M {ex + o * 17},{ey + 11} Q {ex + o * 9},{ey + 22} {ex - o * 3},{ey + 23}" fill="none" stroke="{lash}" stroke-width="2" stroke-linecap="round" opacity="0.85"/>'
        return f'<g{tr}>{inner}<path d="{lash_d}" fill="{lash}" stroke="{lash}" stroke-width="1.2" stroke-linejoin="round"/>{lower}</g>'

    def _cyber_eye(self, ex, ey):
        return (f'<path d="M {ex - 24},{ey - 22} L {ex + 26},{ey - 24} L {ex + 30},{ey + 18} L {ex - 20},{ey + 24} Z" fill="#3a3f52" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                f'<circle cx="{ex + 2}" cy="{ey}" r="15" fill="#151827" stroke="#9aa3b8" stroke-width="3"/>'
                f'<circle cx="{ex + 2}" cy="{ey}" r="9" fill="#ff2e4d"/><circle cx="{ex + 2}" cy="{ey}" r="4" fill="#ffd0d8"/>'
                f'<circle cx="{ex - 3}" cy="{ey - 5}" r="2.6" fill="#ffffff"/>'
                f'<path d="M {ex - 20},{ey + 14} L {ex - 30},{ey + 30} M {ex + 26},{ey - 20} L {ex + 40},{ey - 30}" stroke="#ff2e4d" stroke-width="2"/>')

    # ---------- cabelo ----------
    def hair_grads(self):
        h = self.hair
        self.grad("hairg", [(0, shade(h, 0.28)), (0.42, h), (1, shade(h, -0.28))], user=True, x1=0, y1=60, x2=0, y2=290)
        self.grad("hairb", [(0, shade(h, -0.18)), (1, shade(h, -0.42))], user=True, x1=0, y1=80, x2=0, y2=400)

    def back(self, paths):
        self.inked("back", paths, "url(#hairb)")

    def front(self, cap, bangs, extra=(), strands=True, shine=True, shadow=True, flare=1.0):
        """cap: caminho da calota; bangs: lista de lock(...); extra: mechas laterais etc.
        flare: volume das mechas que abrem para fora nas têmporas (0 = nenhum)."""
        side = []
        if flare > 0:
            k = flare
            side = [lock(90, 36, 90 - 30 * k, 200 + 40 * k, -8, ry=140)[0], lock(210, 36, 210 + 30 * k, 200 + 40 * k, 8, ry=140)[0],
                    lock(96, 28, 96 - 26 * k, 176 + 18 * k, -4, ry=130)[0], lock(204, 28, 204 + 26 * k, 176 + 18 * k, 4, ry=130)[0]]
        paths = side + [cap] + [b[0] for b in bangs] + list(extra)
        if shadow:
            sd = shade(self.skin, -0.2)
            sh = "".join(f'<path d="{b[0]}"/>' for b in bangs)
            self.add("face", f'<g clip-path="url(#face)" fill="{sd}" transform="translate(3 9)"><path d="{cap}"/>{sh}</g>')
        self.inked("hair", paths, "url(#hairg)")
        if strands:
            dk = shade(self.hair, -0.38)
            out = ""
            for _, (rx, ry, tx, ty, curl) in bangs:
                mx, my = (rx + tx) / 2 + curl * 0.6, (ry + ty) / 2
                ex, ey = rx + (tx - rx) * 0.78, ry + (ty - ry) * 0.78
                out += f'<path d="M {f(rx)},{f(ry + 6)} Q {f(mx)},{f(my)} {f(ex)},{f(ey)}" fill="none" stroke="{dk}" stroke-width="1.8" stroke-linecap="round" opacity="0.8"/>'
            self.add("hair", out)
        if shine:
            # "anel de luz": lascas brancas ao longo da curva da cabeça
            out = ""
            for i, x in enumerate(range(112, 200, 19)):
                y = 108 + ((x - CX) / 52.0) ** 2 * 18
                h = 14 if i % 2 == 0 else 9
                out += f'<path d="M {x - 3},{f(y - 3)} Q {x + 5},{f(y + h * 0.3)} {x + 1},{f(y + h)} Q {x - 4},{f(y + h * 0.4)} {x - 3},{f(y - 3)} Z"/>'
            out += '<path d="M 102,110 Q 150,86 198,110 Q 150,96 102,110 Z"/>'
            self.add("hair", f'<g fill="#ffffff" opacity="0.5">{out}</g>')

    # ---------- acessórios ----------
    def headset_mic(self, col="#2f3550"):
        self.add("acc", f'<path d="M 72,226 Q 86,262 118,262" fill="none" stroke="{LINE}" stroke-width="6" stroke-linecap="round"/>'
                        f'<path d="M 72,226 Q 86,262 118,262" fill="none" stroke="{col}" stroke-width="3" stroke-linecap="round"/>'
                        f'<rect x="114" y="256" width="13" height="10" rx="5" fill="#ff5a8a" stroke="{LINE}" stroke-width="2"/>')

    def goggles(self, y=132, col="#ffb020", lens="#7fe8ff"):
        self.add("acc", f'<path d="M 74,{y + 14} C 100,{y - 4} 200,{y - 4} 226,{y + 14}" fill="none" stroke="{LINE}" stroke-width="12" stroke-linecap="round"/>'
                        f'<path d="M 74,{y + 14} C 100,{y - 4} 200,{y - 4} 226,{y + 14}" fill="none" stroke="#4a3a4a" stroke-width="7" stroke-linecap="round"/>')
        for x in (124, 176):
            self.add("acc", f'<circle cx="{x}" cy="{y}" r="20" fill="{col}" stroke="{LINE}" stroke-width="{LW}"/>'
                            f'<circle cx="{x}" cy="{y}" r="13" fill="{lens}" stroke="{LINE}" stroke-width="2"/>'
                            f'<path d="M {x - 7},{y - 3} Q {x - 4},{y - 8} {x + 1},{y - 9}" stroke="#ffffff" stroke-width="3" fill="none" stroke-linecap="round"/>')

    def glasses(self, col="#3a2a40"):
        self.add("acc", "".join(f'<circle cx="{CX + o * EYE_DX}" cy="{EYE_Y + 1}" r="24" fill="#ffffff" fill-opacity="0.12" stroke="{col}" stroke-width="3"/>' for o in (-1, 1)) +
                 f'<path d="M 141,{EYE_Y - 2} Q 150,{EYE_Y - 8} 159,{EYE_Y - 2}" fill="none" stroke="{col}" stroke-width="3"/>'
                 f'<path d="M 93,{EYE_Y - 4} L 80,{EYE_Y - 8} M 207,{EYE_Y - 4} L 220,{EYE_Y - 8}" stroke="{col}" stroke-width="3"/>')

    def headband(self, col, y=146):
        self.add("acc", f'<path d="M 72,{y + 22} C 96,{y - 6} 204,{y - 6} 228,{y + 22}" fill="none" stroke="{LINE}" stroke-width="17" stroke-linecap="round"/>'
                        f'<path d="M 72,{y + 22} C 96,{y - 6} 204,{y - 6} 228,{y + 22}" fill="none" stroke="{col}" stroke-width="11" stroke-linecap="round"/>'
                        f'<path d="M 80,{y + 13} C 104,{y - 8} 196,{y - 8} 220,{y + 13}" fill="none" stroke="{shade(col, 0.45)}" stroke-width="2.4"/>')

    def clip(self, x, y, col, is_star=False, rot=-20):
        if is_star:
            self.add("acc", f'<path d="{star(x, y, 11, rot)}" fill="{col}" stroke="{LINE}" stroke-width="2" stroke-linejoin="round"/>')
        else:
            self.add("acc", f'<rect transform="translate({x} {y}) rotate({rot})" x="-13" y="-4" width="26" height="8" rx="4" fill="{col}" stroke="{LINE}" stroke-width="2"/>')

    def earrings(self, col="#ffd23a", is_star=True):
        for o in (-1, 1):
            x = CX + o * 68
            if is_star:
                self.add("acc", f'<path d="{star(x, 236, 7)}" fill="{col}" stroke="{LINE}" stroke-width="1.6" stroke-linejoin="round"/>')
            else:
                self.add("acc", f'<circle cx="{x}" cy="234" r="4" fill="{col}" stroke="{LINE}" stroke-width="1.6"/>')

    def choker(self, col="#2a2030", gem="#ff3d6e"):
        self.add("body", f'<path d="M 131,282 Q 150,292 169,282" fill="none" stroke="{col}" stroke-width="7"/>'
                         f'<circle cx="150" cy="293" r="5" fill="{gem}" stroke="{LINE}" stroke-width="1.8"/>')

    def freckles(self):
        out = ""
        for o in (-1, 1):
            for dx, dy in ((-6, 0), (2, -3), (7, 3), (-1, 5)):
                out += f'<circle cx="{CX + o * 40 + dx}" cy="{236 + dy}" r="1.6"/>'
        self.add("face", f'<g fill="{shade(self.skin, -0.42)}" opacity="0.7">{out}</g>')

    def bandage(self, x=188, y=246, rot=-18):
        self.add("face", f'<g transform="translate({x} {y}) rotate({rot})"><rect x="-14" y="-6" width="28" height="12" rx="4" fill="#fff1dc" stroke="{LINE}" stroke-width="2"/>'
                         f'<rect x="-5" y="-6" width="10" height="12" fill="#f1d4b4"/><path d="M -2,-2 h 4 M -2,2 h 4" stroke="#d0a888" stroke-width="1.2"/></g>')

    def antenna(self, tip="#7fffd4", col=None):
        col = col or self.skin
        for o in (-1, 1):
            x0 = CX + o * 30
            d = f"M {x0},100 C {x0 + o * 6},70 {x0 + o * 26},58 {x0 + o * 40},46"
            self.add("back", f'<path d="{d}" fill="none" stroke="{LINE}" stroke-width="8" stroke-linecap="round"/>'
                             f'<path d="{d}" fill="none" stroke="{col}" stroke-width="3.6" stroke-linecap="round"/>')
            self.add("top", f'<circle cx="{x0 + o * 40}" cy="46" r="16" fill="{tip}" opacity="0.25"/>'
                            f'<circle cx="{x0 + o * 40}" cy="46" r="9" fill="{tip}" stroke="{LINE}" stroke-width="{LW}"/>'
                            f'<circle cx="{x0 + o * 40 - 3}" cy="43" r="3" fill="#ffffff"/>')

    def animal_ears(self, col, inner="#ffb3c6", y=0, spread=62, h=58, layer="top"):
        for o in (-1, 1):
            bx = CX + o * spread
            d = f"M {bx - o * 26},{116 + y} L {bx + o * 8},{116 + y - h} L {bx + o * 26},{120 + y} Z"
            di = f"M {bx - o * 14},{112 + y} L {bx + o * 6},{116 + y - h + 18} L {bx + o * 16},{116 + y} Z"
            self.add(layer, f'<path d="{d}" fill="{col}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                            f'<path d="{di}" fill="{inner}"/>')

    def svg(self):
        parts = [self.background()]
        for k in ("back", "hood", "body", "head", "face", "hair", "acc", "top"):
            if k == "hood":
                parts.append('<g transform="translate(0 -8)">')
            parts += self.L[k]
            if k == "body":
                parts.append('</g>')
        return (f'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="400" viewBox="0 0 300 400">'
                f'<defs>{"".join(self.defs)}</defs>{"".join(parts)}</svg>\n')


# ───────────────────────── franjas prontas ─────────────────────────

def bangs_soft(dx=0, length=0):
    return [lock(100, 34, 92 + dx, 194 + length, -6), lock(124, 36, 118 + dx, 184 + length, -4),
            lock(150, 40, 148 + dx, 196 + length, 2), lock(176, 36, 182 + dx, 184 + length, 5),
            lock(200, 34, 208 + dx, 192 + length, 7)]


def side_locks(length=262, w=26, flare=0):
    return [lock(84, w, 80 - flare, length, -5, ry=168)[0], lock(216, w, 220 + flare, length, 5, ry=168)[0]]


def long_back(bottom=392, width=104, wave=0):
    l, r = CX - width, CX + width
    return (f"M {CX},70 C {CX - 70},70 {l + 4},120 {l},200 C {l - 6},280 {l - 10},340 {l + 4},{bottom} "
            f"L {l + 26},{bottom - 18 - wave} L {l + 44},{bottom + 4} L {CX - 30},{bottom - 30} L {CX},{bottom - 40} L {CX + 30},{bottom - 30} "
            f"L {r - 44},{bottom + 4} L {r - 26},{bottom - 18 - wave} L {r - 4},{bottom} "
            f"C {r + 10},340 {r + 6},280 {r},200 C {r - 4},120 {CX + 70},70 {CX},70 Z")


def short_back(bottom=258, width=86):
    l, r = CX - width, CX + width
    return (f"M {CX},70 C {CX - 64},70 {l},112 {l},180 C {l},220 {l + 6},246 {l + 14},{bottom} "
            f"L {CX},{bottom - 30} L {r - 14},{bottom} C {r - 6},246 {r},220 {r},180 C {r},112 {CX + 64},70 {CX},70 Z")


def circle_path(x, y, r, ry=None):
    ry = ry or r
    return f"M {x - r},{y} A {r},{ry} 0 1 1 {x + r},{y} A {r},{ry} 0 1 1 {x - r},{y} Z"


# ───────────────────────── elenco ─────────────────────────

def rafa(c):  # cabelo arrepiado castanho, curativo, sorriso aberto
    c.skin, c.hair, c.eye = "#f5c9a8", "#6b3b22", "#e08a1e"
    c.hair_grads()
    c.back([short_back(250, 88)])
    c.outfit_racer(c.team, "#ffffff", "#ffd23a")
    c.neck()
    c.head()
    c.blush(0.3, False)
    c.nose()
    c.mouth("grin")
    c.brows(angle=3, y=EYE_Y - 36)
    c.eyes("open", look=1, sy=0.92)
    c.bandage(190, 246, -16)
    bangs = [lock(96, 34, 86, 196, -10), lock(122, 36, 112, 186, -8), lock(146, 38, 140, 200, -4),
             lock(172, 36, 178, 184, 4), lock(198, 34, 212, 196, 10)]
    c.front(spiky_cap(7, amp=34, lean=6, seed=1.2), bangs)


def lena(c):  # rabo de cavalo loiro, headset de piloto
    c.skin, c.hair, c.eye = "#ffe3d3", "#f3d68a", "#3a8bff"
    c.hair_grads()
    pony = ("M 196,118 C 262,112 284,190 262,262 C 252,300 236,330 246,370 L 228,344 L 220,372 "
            "C 206,320 236,280 236,236 C 238,190 220,160 196,150 Z")
    c.back([pony])
    c.outfit_racer(c.team, "#ffffff", "#ff5a8a")
    c.neck()
    c.head()
    c.blush(0.38)
    c.nose()
    c.mouth("smile")
    c.brows()
    c.eyes("open", look=-1)
    c.front(cap_path(), bangs_soft(-2), side_locks(250, 24))
    c.add("acc", f'<circle cx="208" cy="112" r="11" fill="#ff5a8a" stroke="{LINE}" stroke-width="{LW}"/><circle cx="205" cy="109" r="3" fill="#ffffff"/>')
    c.clip(98, 150, "#7fd0ff", rot=-30)
    c.headset_mic()


def diego(c):  # cachos escuros, óculos redondos, cachecol
    c.skin, c.hair, c.eye = "#b9784c", "#2a1c14", "#6a3e1c"
    c.hair_grads()
    c.back([circle_path(x, y, r) for (x, y, r) in [(84, 176, 20), (90, 140, 24), (112, 110, 26), (142, 94, 28),
                                                   (174, 96, 27), (202, 112, 26), (218, 144, 23), (216, 178, 19)]])
    c.outfit_hoodie(c.team, "#ffffff")
    c.neck()
    c.head()
    c.blush(0.28, False)
    c.nose()
    c.mouth("open")
    c.brows(angle=-1)
    c.eyes("open")
    curls = [circle_path(x, y, r) for (x, y, r) in [(96, 150, 18), (118, 132, 20), (142, 126, 21), (166, 128, 21), (190, 136, 20), (208, 156, 16)]]
    c.front(cap_path(top=74, hl=128), [lock(126, 20, 122, 172, -6), lock(170, 20, 176, 170, 6)], curls, strands=False, flare=0)
    c.add("hair", f'<g fill="none" stroke="{shade(c.hair, 0.45)}" stroke-width="2.4" stroke-linecap="round" opacity="0.8">'
                  '<path d="M 108,128 q 8,-8 16,0"/><path d="M 136,118 q 8,-8 16,0"/><path d="M 162,120 q 8,-8 16,0"/><path d="M 186,128 q 8,-8 14,0"/></g>')
    c.glasses("#5a3a20")
    c.scarf("#ff9a2e", "#ffd23a")


def mika(c):  # coques laranja, óculos de voo, rindo
    c.skin, c.hair, c.eye = "#ffe0c8", "#ff7d36", "#2ea86a"
    c.hair_grads()
    c.back([circle_path(88, 104, 30), circle_path(212, 104, 30), short_back(262, 86)])
    c.add("back", "".join(f'<path d="M {x - 18},{106} C {x - 16},{84} {x + 16},{82} {x + 18},{100} M {x - 8},{110} C {x - 6},{96} {x + 10},{94} {x + 12},{106}" '
                          f'fill="none" stroke="{shade(c.hair, -0.45)}" stroke-width="2.2" stroke-linecap="round"/>' for x in (88, 212)))
    c.outfit_hoodie(c.team, "#ffd23a")
    c.neck()
    c.head()
    c.blush(0.45)
    c.freckles()
    c.nose()
    c.mouth("open")
    c.brows(y=EYE_Y - 38)
    c.eyes("happy")
    c.front(cap_path(), bangs_soft(2, -2), side_locks(258, 22, 4))
    c.goggles(128, "#ffb020", "#8ff3ff")


def bruno(c):  # boné, cabelo preto, olhar descolado
    c.skin, c.hair, c.eye = "#f3cfae", "#1d2230", "#4a78c8"
    c.hair_grads()
    c.back([short_back(252, 86)])
    c.outfit_hoodie("#7f8aa3", "#ffd23a")
    c.neck()
    c.head()
    c.blush(0.22, False)
    c.nose()
    c.mouth("smirk")
    c.brows(angle=-4, y=EYE_Y - 30)
    c.eyes("open", look=2, sy=0.78)
    bangs = [lock(102, 30, 96, 186, -4, ry=144), lock(126, 32, 124, 180, -2, ry=144), lock(152, 34, 156, 188, 3, ry=144),
             lock(178, 32, 184, 180, 5, ry=144), lock(200, 30, 208, 188, 6, ry=144)]
    c.front(cap_path(), bangs, side_locks(236, 20), shine=False, flare=0)
    t = c.team
    c.add("acc", f'<path d="M 72,156 C 70,78 230,78 228,156 Z" fill="{t}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                 f'<path d="M 150,84 L 150,154 M 108,98 Q 124,120 122,154 M 192,98 Q 176,120 178,154" fill="none" stroke="{shade(t, -0.35)}" stroke-width="2"/>'
                 f'<circle cx="150" cy="84" r="6" fill="{shade(t, 0.4)}" stroke="{LINE}" stroke-width="2"/>'
                 f'<path d="M 72,152 C 110,140 200,140 240,156 C 270,166 268,180 240,178 C 200,170 110,166 74,170 Z" fill="{shade(t, -0.25)}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                 f'<path d="M 128,116 a 22,14 0 1 1 44,0 a 22,14 0 1 1 -44,0 Z" fill="#ffffff" stroke="{LINE}" stroke-width="2"/>'
                 f'<path d="M 140,116 l 10,-8 10,8 -10,8 z" fill="{t}"/>')


def iris(c):  # alienígena lilás de antenas, cabelo longo
    c.skin, c.hair, c.eye = "#ecdcff", "#b59cff", "#e2489a"
    c.hair_grads()
    c.antenna("#7fffd4", "#d0b8ff")
    c.back([long_back(380, 104, 6)])
    c.outfit_hoodie("#c8b4ff", "#ffffff")
    c.neck()
    c.head()
    c.blush(0.42)
    c.nose()
    c.mouth("cat")
    c.brows()
    c.eyes("open", pupil="star")
    c.front(cap_path(), bangs_soft(0, 2), side_locks(300, 30, 8))
    c.clip(204, 140, "#7fffd4", is_star=True)


def jonas(c):  # androide de cabelo azul-prateado, íris em anel
    c.skin, c.hair, c.eye = "#f2e6dc", "#8fb3d9", "#26d6ff"
    c.hair_grads()
    c.back([short_back(246, 84)])
    c.outfit_coat("#2c3446", "#c9a227")
    c.neck()
    c.head()
    c.blush(0.18, False)
    c.nose()
    c.mouth("neutral")
    c.brows(angle=-1)
    c.eyes("open", pupil="ring", sy=0.9)
    c.add("face", f'<path d="M 92,236 L 108,236 L 114,246 M 208,236 L 192,236 L 186,246" fill="none" stroke="{shade(c.skin, -0.3)}" stroke-width="1.6"/>'
                  '<circle cx="114" cy="246" r="2" fill="#26d6ff"/><circle cx="186" cy="246" r="2" fill="#26d6ff"/>')
    bangs = [lock(104, 40, 136, 178, 8), lock(140, 42, 170, 184, 8), lock(178, 40, 204, 186, 8), lock(206, 28, 220, 200, 6)]
    c.front(cap_path(), bangs, side_locks(236, 20), flare=1.0)
    for o in (-1, 1):
        x = CX + o * 70
        c.add("acc", f'<rect x="{x - 9}" y="196" width="18" height="34" rx="6" fill="#e8ecf4" stroke="{LINE}" stroke-width="{LW}"/>'
                     f'<rect x="{x - 4}" y="204" width="8" height="18" rx="3" fill="#26d6ff"/>')


def nadia(c):  # cabelo vermelho longo, viseira na cabeça, gargantilha
    c.skin, c.hair, c.eye = "#f7d2bd", "#c3223e", "#ff8a3a"
    c.hair_grads()
    c.back([long_back(388, 110, 10)])
    c.outfit_racer(c.team, "#ffd23a", "#2a2030")
    c.neck()
    c.choker()
    c.head()
    c.blush(0.32, False)
    c.nose()
    c.mouth("smirk")
    c.brows(angle=-3)
    c.eyes("open", look=2, sy=0.86)
    bangs = [lock(98, 36, 84, 200, -10), lock(124, 38, 114, 190, -8), lock(150, 40, 142, 194, -6),
             lock(176, 36, 176, 182, 2), lock(200, 34, 212, 198, 8)]
    c.front(cap_path(), bangs, side_locks(296, 30, 10))
    c.add("acc", f'<path d="M 82,128 C 110,96 190,96 218,128 L 212,146 C 186,122 114,122 88,146 Z" fill="#ff3d6e" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                 '<path d="M 100,124 C 124,108 176,108 200,124" fill="none" stroke="#ffffff" stroke-width="3" opacity="0.7"/>')
    c.earrings("#ffd23a", is_star=False)


def kofi(c):  # mentor inventor: cabelo branco, barba curta, óculos de solda
    c.skin, c.hair, c.eye = "#8a5232", "#eef0f6", "#e0a020"
    c.hair_grads()
    c.back([short_back(244, 84)])
    c.outfit_tee("#6b4a2e", "#f4efe6", "#e07b00")
    c.neck()
    c.head()
    c.add("face", f'<path d="M 140,262 Q 150,276 160,262 Q 150,268 140,262 Z" fill="#d9dce6" stroke="{LINE}" stroke-width="1.6"/>'
                  f'<path d="M 136,246 Q 150,240 164,246 Q 150,244 136,246 Z" fill="#d9dce6" stroke="{LINE}" stroke-width="1.6"/>')
    c.nose()
    c.mouth("smile")
    c.brows("#d9dce6", angle=2)
    c.eyes("open", look=-1, sy=0.84)
    bangs = [lock(108, 40, 96, 170, -6), lock(146, 46, 136, 164, -4), lock(186, 42, 200, 168, 6)]
    c.front(spiky_cap(7, amp=14, lean=3, seed=0.7), bangs, flare=0.5)
    c.goggles(112, "#c08a3a", "#ffcc66")


def valentina(c):  # cabelo rosa longo, piscadinha, brincos de estrela
    c.skin, c.hair, c.eye = "#ffe2d6", "#ff6fae", "#c2187a"
    c.hair_grads()
    c.back([long_back(392, 108, 4)])
    c.outfit_tee("#3a2a5a", "#ffffff", "#ff4f9a")
    c.neck()
    c.head()
    c.blush(0.45)
    c.nose()
    c.mouth("open")
    c.brows()
    c.eyes("open", right_kind="wink", look=-1)
    c.front(cap_path(), bangs_soft(0, 4), side_locks(304, 32, 6))
    c.clip(100, 146, "#ffd23a", is_star=True)
    c.clip(120, 134, "#7fe8ff", is_star=True, rot=10)
    c.earrings("#ffd23a")


def elias(c):  # elfo estelar: orelhas pontudas, cabelo prateado cobrindo um olho
    c.skin, c.hair, c.eye = "#e3ecff", "#dfe6f5", "#8a5cff"
    c.hair_grads()
    c.back([short_back(270, 90)])
    c.outfit_coat("#2c3a48", "#1c2430")
    c.neck()
    c.head(ears="elf")
    c.blush(0.2, False)
    c.nose()
    c.mouth("neutral")
    c.brows("#9aa3c0", angle=-1)
    c.eyes("open", look=-1, sy=0.84)
    bangs = [lock(96, 36, 104, 196, 6), lock(128, 44, 166, 236, 12), lock(160, 46, 202, 238, 10),
             lock(196, 36, 214, 222, 6)]
    c.front(cap_path(), bangs, side_locks(256, 22))
    c.add("acc", f'<path d="M 120,322 l 10,-10 10,10 -10,10 z" fill="#8a5cff" stroke="{LINE}" stroke-width="2"/>'
                 '<circle cx="130" cy="322" r="14" fill="#8a5cff" opacity="0.25"/>')


def yuki(c):  # ciborgue: cabelo branco com mecha vermelha, olho cibernético
    c.skin, c.hair, c.eye = "#fde6dc", "#eef0f8", "#e53935"
    c.hair_grads()
    c.back([short_back(276, 92)])
    c.outfit_racer("#2a2d3a", c.team, "#e53935")
    c.neck()
    c.head()
    c.blush(0.28, False)
    c.nose()
    c.mouth("smirk")
    c.brows("#b0b6c8", angle=-3)
    c.eyes("open", look=1, sy=0.86, cyber_right=True)
    bangs = [lock(98, 34, 86, 200, -8), lock(122, 36, 112, 194, -6), lock(146, 34, 142, 196, -3),
             lock(170, 30, 168, 172, 2), lock(196, 30, 204, 170, 4)]
    c.front(cap_path(), bangs, side_locks(270, 30, 6))
    c.add("hair", f'<path d="{lock(122, 14, 112, 192, -6)[0]}" fill="#e53935" opacity="0.9"/>')


def vex(c):  # alienígena menta de chifrinhos, cabelo branco arrepiado, caninos
    c.skin, c.hair, c.eye = "#bff3e0", "#f4f7ff", "#ffbf1f"
    c.hair_grads()
    c.back([short_back(250, 88)])
    c.outfit_hoodie(c.team, "#ffd23a")
    c.neck()
    c.head()
    c.blush(0.25, False)
    c.nose()
    c.mouth("fang")
    c.brows("#6fb8a0", angle=4)
    c.eyes("open", look=2, sy=0.8, pupil="slit")
    c.add("face", "".join(f'<circle cx="{CX + o * 52}" cy="252" r="2.2" fill="#5fc9a6"/><circle cx="{CX + o * 58}" cy="246" r="1.6" fill="#5fc9a6"/>' for o in (-1, 1)))
    bangs = [lock(98, 34, 88, 190, -8), lock(124, 36, 116, 180, -6), lock(150, 38, 154, 192, 2),
             lock(176, 36, 186, 180, 6), lock(200, 34, 214, 192, 10)]
    c.front(spiky_cap(6, amp=40, lean=10, seed=2.5), bangs)
    for o in (-1, 1):
        x = CX + o * 46
        c.add("top", f'<path d="M {x - 10},96 Q {x + o * 4},54 {x + o * 22},48 Q {x + o * 10},70 {x + 10},100 Z" fill="#3a3f5c" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>')


def aiyana(c):  # cabelo preto longo com trança, faixa turquesa, cachecol
    c.skin, c.hair, c.eye = "#d9a07a", "#1c1830", "#1fb5a8"
    c.hair_grads()
    c.back([long_back(380, 100, 2)])
    c.outfit_coat("#3b2f7a", "#e8e2d4", collar=False)
    c.neck()
    c.head()
    c.blush(0.32)
    c.nose()
    c.mouth("smile")
    c.brows()
    c.eyes("open", look=-1)
    c.front(cap_path(), bangs_soft(-3, 0), side_locks(270, 26, 4))
    braid = [circle_path(224 - i * 4, 250 + i * 24, 15, 13) for i in range(6)]
    c.scarf("#ffb020", "#ff6a2b")
    c.inked("acc", braid, "url(#hairg)")
    c.add("acc", f'<rect x="196" y="384" width="18" height="10" rx="4" fill="#1fb5a8" stroke="{LINE}" stroke-width="2"/>')
    c.headband("#1fb5a8", y=140)
    c.add("acc", f'<path d="{star(150, 146, 8)}" fill="#ffffff"/>')


def lobo(c):  # capuz de lobo, cicatriz, olhar afiado
    c.skin, c.hair, c.eye = "#efcfb4", "#3c4652", "#ffc21a"
    c.hair_grads()
    hood = shade(c.team, 0.15)
    c.animal_ears(hood, "#9aa6b2", y=-8, spread=58, h=64, layer="back")
    c.add("back", f'<path d="M 60,250 C 40,120 100,58 150,58 C 200,58 260,120 240,250 C 250,300 230,330 220,340 L 80,340 C 70,330 50,300 60,250 Z" '
                  f'fill="{hood}" stroke="{LINE}" stroke-width="{LW}"/>')
    c.outfit_hoodie(c.team, "#cfd8dc", hood=False)
    c.neck()
    c.head()
    c.nose()
    c.mouth("fang")
    c.brows(angle=-5, y=EYE_Y - 30)
    c.eyes("open", look=2, sy=0.72, pupil="slit")
    c.add("face", '<path d="M 172,186 L 196,240" stroke="#c0505a" stroke-width="2.6" stroke-linecap="round"/>'
                  '<path d="M 178,200 l 9,-3 M 184,214 l 9,-3 M 190,228 l 9,-3" stroke="#c0505a" stroke-width="2" stroke-linecap="round"/>')
    bangs = [lock(96, 36, 90, 194, -8), lock(122, 38, 114, 186, -8), lock(148, 40, 146, 196, -2),
             lock(174, 36, 182, 182, 6), lock(200, 32, 210, 192, 8)]
    c.front(spiky_cap(6, amp=22, lean=4, seed=0.4), bangs, flare=0.4)
    c.add("acc", f'<path d="M 66,200 C 60,110 120,74 150,74 C 180,74 240,110 234,200 C 230,150 200,104 150,102 C 100,104 70,150 66,200 Z" '
                 f'fill="{hood}" stroke="{LINE}" stroke-width="{LW}" stroke-linejoin="round"/>'
                 f'<path d="M 92,128 l 8,14 6,-16 8,12 6,-14 M 186,124 l 6,14 8,-12 6,16 8,-14" fill="#ffffff" stroke="{LINE}" stroke-width="1.8" stroke-linejoin="round"/>')
    c.add("top", '<circle cx="122" cy="88" r="3" fill="#ffc21a"/><circle cx="178" cy="88" r="3" fill="#ffc21a"/>')


def cometa(c):  # orelhas de gata, cabelo flamejante, pupilas de gato
    c.skin, c.hair, c.eye = "#ffe1cc", "#ff5a1f", "#3fd46a"
    c.hair_grads()
    c.back([short_back(272, 92)])
    c.outfit_racer(c.team, "#ffd23a", "#2a2030")
    c.neck()
    c.head()
    c.blush(0.45)
    c.freckles()
    c.nose()
    c.mouth("cat")
    c.brows(angle=2)
    c.eyes("open", look=-1, pupil="slit")
    bangs = [lock(98, 34, 88, 196, -10), lock(124, 36, 116, 186, -8), lock(150, 38, 150, 198, 0),
             lock(176, 36, 186, 186, 8), lock(202, 34, 214, 196, 10)]
    c.front(spiky_cap(7, amp=26, lean=-6, seed=3.1), bangs, side_locks(262, 24, 4))
    c.add("acc", f'<path d="M 78,134 C 100,100 200,100 222,134" fill="none" stroke="{LINE}" stroke-width="9" stroke-linecap="round"/>'
                 '<path d="M 78,134 C 100,100 200,100 222,134" fill="none" stroke="#2a2030" stroke-width="5" stroke-linecap="round"/>')
    c.animal_ears("#2a2030", "#ff8ab0", y=-2, spread=54, h=56, layer="acc")


CHARS = {fn.__name__: fn for fn in (rafa, lena, diego, mika, bruno, iris, jonas, nadia, kofi, valentina,
                                    elias, yuki, vex, aiyana, lobo, cometa)}


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(ROOT, "data", "drivers.json"), encoding="utf-8") as fh:
        data = json.load(fh)
    drivers = data if isinstance(data, list) else data["drivers"]
    for d in drivers:
        c = Char(d["id"], d["team_color"])
        CHARS[d["id"]](c)
        with open(os.path.join(OUT, d["id"] + ".svg"), "w", encoding="utf-8") as fh:
            fh.write(c.svg())
    print("ok", len(drivers), "retratos")


if __name__ == "__main__":
    main()
