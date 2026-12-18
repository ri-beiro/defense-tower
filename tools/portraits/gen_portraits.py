#!/usr/bin/env python3
"""Gera os retratos dos 16 pilotos (SVG vetorial, arte original do projeto).

Estilo: desenho animado espacial — contorno escuro grosso, cores chapadas com uma camada de
sombra/brilho, cabeças grandes. Elenco variado e ORIGINAL (não são réplicas de personagens de
terceiros): humanos de vários tipos, alienígenas, robô, ciborgue, gosma de um olho, lobo e gato
espaciais. Saída: assets/portraits/<id>.svg (300x400).

Uso: python3 tools/portraits/gen_portraits.py
"""
import json
import os

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "portraits")
INK = "#1b1630"
SW = 5  # espessura do contorno

# ───────────────────────── helpers ─────────────────────────


def st(fill, extra=""):
    return f'fill="{fill}" stroke="{INK}" stroke-width="{SW}" stroke-linejoin="round" stroke-linecap="round" {extra}'


def shade(hexcol, k):
    """Escurece (k<0) ou clareia (k>0) uma cor hex."""
    hexcol = hexcol.lstrip("#")
    r, g, b = (int(hexcol[i:i + 2], 16) for i in (0, 2, 4))
    if k >= 0:
        r, g, b = (int(c + (255 - c) * k) for c in (r, g, b))
    else:
        r, g, b = (int(c * (1 + k)) for c in (r, g, b))
    return "#%02x%02x%02x" % (r, g, b)


def background(team):
    return f'''<defs>
<radialGradient id="bg" cx="50%" cy="38%" r="75%">
<stop offset="0" stop-color="{shade(team, 0.25)}"/><stop offset="0.55" stop-color="{shade(team, -0.35)}"/>
<stop offset="1" stop-color="{shade(team, -0.72)}"/></radialGradient>
<radialGradient id="glow" cx="50%" cy="50%" r="50%"><stop offset="0" stop-color="#ffffff" stop-opacity="0.35"/>
<stop offset="1" stop-color="#ffffff" stop-opacity="0"/></radialGradient></defs>
<rect width="300" height="400" fill="url(#bg)"/>
<circle cx="150" cy="185" r="150" fill="url(#glow)"/>
<g fill="#ffffff" opacity="0.75"><circle cx="38" cy="52" r="2.5"/><circle cx="262" cy="80" r="2"/><circle cx="246" cy="34" r="3"/>
<circle cx="58" cy="128" r="1.8"/><circle cx="272" cy="150" r="2.2"/><circle cx="28" cy="210" r="2"/></g>
<path d="M 250 56 l 4 10 l 10 4 l -10 4 l -4 10 l -4 -10 l -10 -4 l 10 -4 z" fill="#ffffff" opacity="0.8"/>'''


def torso(team, accent, kind="jacket"):
    body = f'<path d="M 14 400 C 18 330 66 298 150 294 C 234 298 282 330 286 400 Z" {st(team)}/>'
    hl = f'<path d="M 40 400 C 44 345 80 318 130 310" fill="none" stroke="{shade(team, 0.35)}" stroke-width="8" stroke-linecap="round" opacity="0.6"/>'
    if kind == "jacket":
        collar = (f'<path d="M 108 300 L 150 352 L 192 300" fill="none" stroke="{accent}" stroke-width="14" stroke-linejoin="round"/>'
                  f'<path d="M 108 300 L 150 352 L 192 300" fill="none" stroke="{INK}" stroke-width="3" stroke-linejoin="round"/>'
                  f'<rect x="196" y="330" width="40" height="26" rx="6" {st(accent)}/>')
    elif kind == "suit":
        collar = (f'<path d="M 112 298 L 150 336 L 188 298 L 176 296 L 150 318 L 124 296 Z" {st(accent)}/>'
                  f'<circle cx="150" cy="372" r="7" {st(accent)}/>')
    elif kind == "robot":
        collar = (f'<rect x="96" y="318" width="108" height="50" rx="12" {st(shade(team, -0.25))}/>'
                  f'<circle cx="122" cy="343" r="8" fill="#4dffb0" stroke="{INK}" stroke-width="3"/>'
                  f'<circle cx="150" cy="343" r="8" fill="#ffd23a" stroke="{INK}" stroke-width="3"/>'
                  f'<circle cx="178" cy="343" r="8" fill="#ff5a6e" stroke="{INK}" stroke-width="3"/>')
    else:
        collar = f'<path d="M 104 298 C 120 330 180 330 196 298" fill="none" stroke="{accent}" stroke-width="12" stroke-linecap="round"/>'
    return body + hl + collar


def neck(skin):
    return (f'<path d="M 124 238 L 124 302 C 140 312 160 312 176 302 L 176 238 Z" {st(skin)}/>'
            f'<path d="M 126 262 C 140 274 160 274 174 262" fill="none" stroke="{shade(skin, -0.25)}" stroke-width="8" opacity="0.7"/>')


HEAD = "M 80 178 C 80 106 220 106 220 178 C 220 236 190 272 150 272 C 110 272 80 236 80 178 Z"


def head(skin, ears=True):
    out = ""
    if ears:
        out += f'<circle cx="80" cy="190" r="15" {st(skin)}/><circle cx="220" cy="190" r="15" {st(skin)}/>'
    out += f'<path d="{HEAD}" {st(skin)}/>'
    out += f'<path d="M 92 200 C 96 240 124 262 150 264" fill="none" stroke="{shade(skin, -0.18)}" stroke-width="9" opacity="0.55" stroke-linecap="round"/>'
    out += f'<ellipse cx="112" cy="222" rx="14" ry="8" fill="#ff7a8a" opacity="0.35"/><ellipse cx="188" cy="222" rx="14" ry="8" fill="#ff7a8a" opacity="0.35"/>'
    return out


def eyes(iris="#4a2c1a", y=192, dx=28, rx=15, ry=18, look=0):
    out = ""
    for sx in (-1, 1):
        cx = 150 + sx * dx
        out += f'<ellipse cx="{cx}" cy="{y}" rx="{rx}" ry="{ry}" {st("#ffffff", "")}/>'
        out += f'<circle cx="{cx + look}" cy="{y + 2}" r="{rx * 0.66:.1f}" fill="{iris}"/>'
        out += f'<circle cx="{cx + look}" cy="{y + 2}" r="{rx * 0.34:.1f}" fill="{INK}"/>'
        out += f'<circle cx="{cx + look - 4}" cy="{y - 4}" r="4" fill="#ffffff"/>'
    return out


def brows(col, y=166, angry=False, thick=9):
    a = 6 if angry else -3
    return (f'<path d="M 108 {y + a} Q 122 {y - 6} 138 {y}" fill="none" stroke="{col}" stroke-width="{thick}" stroke-linecap="round"/>'
            f'<path d="M 162 {y} Q 178 {y - 6} 192 {y + a}" fill="none" stroke="{col}" stroke-width="{thick}" stroke-linecap="round"/>')


def nose(skin):
    return f'<path d="M 152 200 C 160 212 158 220 146 220" fill="none" stroke="{shade(skin, -0.35)}" stroke-width="4" stroke-linecap="round"/>'


def mouth(kind="smile"):
    if kind == "grin":
        return (f'<path d="M 124 230 Q 150 262 176 230 Z" {st("#6a1f2b")}/>'
                f'<path d="M 130 233 Q 150 240 170 233 L 168 238 Q 150 244 132 238 Z" fill="#ffffff"/>')
    if kind == "smirk":
        return f'<path d="M 132 238 Q 152 246 172 230" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'
    if kind == "open":
        return (f'<ellipse cx="150" cy="238" rx="16" ry="12" {st("#6a1f2b")}/>'
                f'<ellipse cx="150" cy="244" rx="9" ry="5" fill="#ff6f86"/>')
    return f'<path d="M 130 234 Q 150 250 170 234" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>'


def freckles(col="#c26a3a"):
    out = ""
    for (x, y) in [(110, 212), (118, 218), (104, 220), (190, 212), (182, 218), (196, 220)]:
        out += f'<circle cx="{x}" cy="{y}" r="2.4" fill="{col}" opacity="0.8"/>'
    return out


def goggles(y, col="#ffb020", lens="#7fe8ff"):
    return (f'<rect x="88" y="{y - 6}" width="124" height="12" fill="{INK}"/>'
            f'<circle cx="122" cy="{y}" r="22" {st(col)}/><circle cx="178" cy="{y}" r="22" {st(col)}/>'
            f'<circle cx="122" cy="{y}" r="14" fill="{lens}" stroke="{INK}" stroke-width="3"/>'
            f'<circle cx="178" cy="{y}" r="14" fill="{lens}" stroke="{INK}" stroke-width="3"/>'
            f'<circle cx="116" cy="{y - 5}" r="4" fill="#ffffff"/><circle cx="172" cy="{y - 5}" r="4" fill="#ffffff"/>')


# ───────────────────────── personagens ─────────────────────────


def rafa(c):
    hair = "#5a3220"
    return (torso(c["team"], "#ffd23a") + neck("#e0a878") + head("#e0a878") +
            f'<path d="M 78 176 C 70 110 120 88 160 96 C 196 100 232 124 222 176 C 214 150 204 140 196 132 L 188 152 L 176 128 L 164 150 L 150 124 L 140 150 L 124 128 L 116 156 C 104 150 92 158 78 176 Z" {st(hair)}/>' +
            eyes("#5b3a1e") + brows(hair) + nose("#e0a878") + mouth("grin") +
            f'<rect x="186" y="214" width="24" height="10" rx="3" {st("#f7f1e3")} transform="rotate(-18 198 219)"/>')


def lena(c):
    hair = "#ffd86b"
    return (f'<path d="M 206 150 C 262 160 270 230 236 270 C 252 220 236 188 206 180 Z" {st(hair)}/>' +
            torso(c["team"], "#e8e8e8", "suit") + neck("#f6d7c3") + head("#f6d7c3") +
            f'<path d="M 80 180 C 72 108 132 92 166 100 C 206 108 228 140 220 172 C 196 150 160 140 130 150 C 110 156 94 168 80 180 Z" {st(hair)}/>' +
            f'<circle cx="212" cy="150" r="12" {st("#ff5a8a")}/>' +
            eyes("#3a8bff") + brows(shade(hair, -0.3), 168, False, 6) + nose("#f6d7c3") + mouth("smile") +
            f'<path d="M 74 168 C 66 200 70 214 80 224" fill="none" stroke="#2a2f3a" stroke-width="7" stroke-linecap="round"/>' +
            f'<rect x="64" y="172" width="22" height="40" rx="10" {st("#3b6fd8")}/>' +
            f'<path d="M 80 224 Q 100 244 120 238" fill="none" stroke="#2a2f3a" stroke-width="4"/><circle cx="122" cy="238" r="5" fill="#2a2f3a"/>')


def diego(c):
    hair = "#1e1410"
    curls = "".join(f'<circle cx="{x}" cy="{y}" r="{r}" {st(hair)}/>' for (x, y, r) in
                    [(92, 150, 24), (112, 122, 26), (142, 108, 28), (174, 110, 27), (202, 128, 25), (214, 156, 20), (86, 176, 16), (214, 178, 15)])
    return (torso(c["team"], "#22b14c") + neck("#a8683f") + head("#a8683f") + curls +
            eyes("#3a2412") + brows(hair, 166, False, 10) + nose("#a8683f") +
            f'<path d="M 122 226 C 132 216 146 220 150 226 C 154 220 168 216 178 226 C 168 232 158 230 150 228 C 142 230 132 232 122 226 Z" {st(hair)}/>' +
            mouth("smirk") +
            f'<path d="M 92 300 C 120 318 180 318 208 300 L 214 324 C 180 340 120 340 86 324 Z" {st("#22b14c")}/>')


def mika(c):
    hair = "#ff7a2f"
    return (f'<circle cx="94" cy="110" r="30" {st(hair)}/><circle cx="206" cy="110" r="30" {st(hair)}/>' +
            torso(c["team"], "#ffd23a") + neck("#f7d3b5") + head("#f7d3b5") +
            f'<path d="M 80 178 C 76 116 124 98 150 100 C 184 100 226 118 220 178 C 210 150 184 138 160 150 C 150 132 120 136 104 152 C 96 160 86 168 80 178 Z" {st(hair)}/>' +
            goggles(132, "#ffb020") + eyes("#2e9b5a") + brows(shade(hair, -0.3), 170, False, 6) +
            freckles() + nose("#f7d3b5") + mouth("open"))


def bruno(c):
    hair = "#6b4226"
    return (torso(c["team"], "#4fc3f7", "plain") + neck("#f0c8a0") +
            f'<path d="M 74 186 C 70 120 230 120 226 186 C 228 246 196 284 150 284 C 104 284 72 246 74 186 Z" {st("#f0c8a0")}/>' +
            f'<circle cx="74" cy="196" r="15" {st("#f0c8a0")}/><circle cx="226" cy="196" r="15" {st("#f0c8a0")}/>' +
            f'<path d="M 80 200 C 84 270 122 292 150 292 C 178 292 216 270 220 200 C 206 238 186 226 150 230 C 114 226 94 238 80 200 Z" {st(hair)}/>' +
            f'<path d="M 82 150 C 86 96 214 96 218 150 Z" {st(c["team"])}/>' +
            f'<path d="M 82 150 L 218 150 L 250 162 L 82 162 Z" {st(shade(c["team"], -0.3))}/>' +
            f'<circle cx="150" cy="106" r="7" {st("#ffffff")}/>' +
            eyes("#3a5a8a", 190, 28, 13, 15) + brows(hair, 170, True, 11) + nose("#f0c8a0") +
            f'<path d="M 132 240 Q 150 252 168 240" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>')


def iris(c):
    skin = "#b58cf0"
    hair = "#5ad6c8"
    return (torso(c["team"], "#c39bd3", "suit") + neck(skin) +
            f'<path d="M 120 118 C 104 82 90 64 74 52" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>'
            f'<path d="M 120 118 C 104 82 90 64 74 52" fill="none" stroke="{skin}" stroke-width="4" stroke-linecap="round"/>'
            f'<path d="M 180 118 C 196 82 210 64 226 52" fill="none" stroke="{INK}" stroke-width="9" stroke-linecap="round"/>'
            f'<path d="M 180 118 C 196 82 210 64 226 52" fill="none" stroke="{skin}" stroke-width="4" stroke-linecap="round"/>'
            f'<circle cx="72" cy="50" r="12" {st("#fff16a")}/><circle cx="228" cy="50" r="12" {st("#fff16a")}/>' +
            head(skin, ears=False) +
            f'<path d="M 80 186 C 70 118 120 96 150 98 C 186 98 232 120 220 186 L 206 186 C 206 150 188 132 150 132 C 116 132 96 150 94 186 Z" {st(hair)}/>' +
            eyes("#ff3da6", 194, 30, 20, 23) +
            f'<path d="M 140 226 Q 150 234 160 226" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>' +
            f'<circle cx="150" cy="162" r="5" fill="#fff16a" stroke="{INK}" stroke-width="2"/>')


def jonas(c):
    metal = "#ffd23a"
    return (torso("#8a93ad", "#ffd23a", "robot") +
            f'<rect x="132" y="240" width="36" height="60" {st("#6a7390")}/>' +
            f'<line x1="150" y1="100" x2="150" y2="62" stroke="{INK}" stroke-width="7"/>'
            f'<circle cx="150" cy="56" r="11" {st("#ff5a6e")}/>' +
            f'<rect x="64" y="160" width="24" height="56" rx="8" {st("#8a93ad")}/><rect x="212" y="160" width="24" height="56" rx="8" {st("#8a93ad")}/>' +
            f'<rect x="78" y="98" width="144" height="160" rx="34" {st(metal)}/>' +
            f'<rect x="90" y="110" width="120" height="20" rx="10" fill="{shade(metal, 0.45)}" opacity="0.7"/>' +
            f'<rect x="96" y="140" width="108" height="92" rx="20" {st("#102030")}/>' +
            f'<rect x="114" y="164" width="22" height="26" rx="6" fill="#4dfcff"/><rect x="164" y="164" width="22" height="26" rx="6" fill="#4dfcff"/>' +
            f'<path d="M 122 208 L 130 216 L 138 208 L 146 216 L 154 208 L 162 216 L 170 208 L 178 216" fill="none" stroke="#4dfcff" stroke-width="5" stroke-linejoin="round"/>' +
            "".join(f'<circle cx="{x}" cy="{y}" r="5" fill="{shade(metal, -0.35)}"/>' for (x, y) in [(92, 112), (208, 112), (92, 244), (208, 244)]))


def nadia(c):
    hair = "#1a1214"
    skin = "#6b3e26"
    return (f'<circle cx="86" cy="112" r="36" {st(hair)}/><circle cx="214" cy="112" r="36" {st(hair)}/>' +
            torso(c["team"], "#ef5350") + neck(skin) + head(skin) +
            f'<path d="M 80 176 C 78 120 120 104 150 104 C 180 104 222 120 220 176 C 200 150 176 140 150 142 C 124 140 100 150 80 176 Z" {st(hair)}/>' +
            f'<path d="M 86 176 L 214 176 L 206 210 C 184 216 166 210 150 198 C 134 210 116 216 94 210 Z" {st("#ff3b4f")}/>' +
            f'<path d="M 100 184 L 140 184" stroke="#ffffff" stroke-width="5" stroke-linecap="round" opacity="0.8"/>' +
            nose(skin) + mouth("smirk") +
            f'<circle cx="78" cy="214" r="6" {st("#ffd23a")}/><circle cx="222" cy="214" r="6" {st("#ffd23a")}/>')


def kofi(c):
    skin = "#7a4a2c"
    return (torso("#f2f2f2", c["team"], "suit") + neck(skin) + head(skin) +
            f'<path d="M 82 160 C 70 150 70 128 86 120 M 218 160 C 230 150 230 128 214 120" fill="none" stroke="#f4f4f4" stroke-width="16" stroke-linecap="round"/>' +
            f'<path d="M 96 214 C 100 290 130 310 150 312 C 170 310 200 290 204 214 C 188 236 168 232 150 236 C 132 232 112 236 96 214 Z" {st("#f4f4f4")}/>' +
            goggles(122, "#c9a227", "#ffb35c") +
            eyes("#3a2412", 188, 28, 13, 14) + brows("#f4f4f4", 168, False, 9) + nose(skin) +
            f'<path d="M 126 226 C 136 218 146 222 150 226 C 154 222 164 218 174 226" fill="none" stroke="#f4f4f4" stroke-width="10" stroke-linecap="round"/>' +
            f'<path d="M 138 246 Q 150 254 162 246" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>')


def valentina(c):
    hair = "#d6247a"
    skin = "#f0c09c"
    return (f'<path d="M 82 160 C 60 230 56 320 90 360 L 210 360 C 244 320 240 230 218 160 Z" {st(hair)}/>' +
            torso(c["team"], "#ec407a") + neck(skin) + head(skin) +
            f'<path d="M 78 190 C 70 112 120 94 156 96 C 200 98 232 126 222 196 C 214 160 196 132 170 128 C 150 150 114 152 92 150 C 84 162 80 176 78 190 Z" {st(hair)}/>' +
            eyes("#2a8a6a", 192, 28, 15, 18) +
            f'<path d="M 108 176 L 102 170 M 116 174 L 112 166 M 184 174 L 188 166 M 192 176 L 198 170" stroke="{INK}" stroke-width="3" stroke-linecap="round"/>' +
            brows(shade(hair, -0.4), 162, False, 6) + nose(skin) + mouth("smile") +
            f'<circle cx="176" cy="226" r="3" fill="{INK}"/>' +
            f'<path d="M 74 206 l 5 10 l 11 1 l -8 7 l 3 11 l -11 -6 l -10 6 l 3 -11 l -8 -7 l 11 -1 z" {st("#ffd23a")} transform="translate(0 4) scale(0.9) translate(8 20)"/>' +
            f'<path d="M 226 206 l 5 10 l 11 1 l -8 7 l 3 11 l -11 -6 l -10 6 l 3 -11 l -8 -7 l 11 -1 z" {st("#ffd23a")} transform="translate(-2 4) scale(0.9) translate(24 20)"/>')


def elias(c):
    skin = "#a9b7c2"
    return (torso(c["team"], "#90a4ae", "suit") +
            f'<path d="M 132 240 L 132 302 C 142 310 158 310 168 302 L 168 240 Z" {st(skin)}/>' +
            f'<path d="M 64 150 C 60 70 240 70 236 150 C 232 210 190 270 150 280 C 110 270 68 210 64 150 Z" {st(skin)}/>' +
            f'<path d="M 80 120 C 100 92 140 84 170 88" fill="none" stroke="{shade(skin, 0.4)}" stroke-width="10" stroke-linecap="round" opacity="0.7"/>' +
            f'<path d="M 92 168 C 96 140 132 150 140 176 C 142 196 120 210 100 196 C 92 190 90 178 92 168 Z" {st("#0c0c18")} />' +
            f'<path d="M 208 168 C 204 140 168 150 160 176 C 158 196 180 210 200 196 C 208 190 210 178 208 168 Z" {st("#0c0c18")} />' +
            f'<ellipse cx="110" cy="168" rx="7" ry="5" fill="#ffffff" opacity="0.9"/><ellipse cx="174" cy="168" rx="7" ry="5" fill="#ffffff" opacity="0.9"/>' +
            f'<path d="M 140 238 Q 150 244 160 238" fill="none" stroke="{INK}" stroke-width="4" stroke-linecap="round"/>' +
            f'<circle cx="144" cy="214" r="2.5" fill="{INK}"/><circle cx="156" cy="214" r="2.5" fill="{INK}"/>')


def yuki(c):
    hair = "#dfe6f2"
    skin = "#f7dcc8"
    return (torso(c["team"], "#ffffff") + neck(skin) + head(skin) +
            f'<path d="M 76 196 C 64 112 124 92 158 96 C 206 100 232 136 222 186 L 210 166 L 200 182 L 190 150 C 170 150 140 138 128 128 C 116 150 100 160 90 168 Z" {st(hair)}/>' +
            f'<path d="M 160 160 L 214 156 L 222 220 L 168 224 Z" {st("#8a93ad")}/>' +
            f'<circle cx="182" cy="192" r="15" fill="#0c1424" stroke="{INK}" stroke-width="4"/><circle cx="182" cy="192" r="8" fill="#38f0ff"/><circle cx="179" cy="189" r="3" fill="#ffffff"/>' +
            f'<circle cx="208" cy="166" r="3.5" fill="#ff4a5a"/><circle cx="208" cy="212" r="3" fill="{INK}"/>' +
            f'<ellipse cx="122" cy="192" rx="15" ry="18" {st("#ffffff")}/><circle cx="124" cy="194" r="10" fill="#6a4ab0"/><circle cx="124" cy="194" r="5" fill="{INK}"/><circle cx="119" cy="188" r="4" fill="#ffffff"/>' +
            f'<path d="M 106 168 Q 120 162 136 168" fill="none" stroke="#9aa3b5" stroke-width="7" stroke-linecap="round"/>' +
            nose(skin) + mouth("smirk"))


def vex(c):
    goo = "#5fe36b"
    return (f'<path d="M 30 400 C 30 330 80 296 150 296 C 220 296 270 330 270 400 Z" {st(c["team"])}/>' +
            f'<path d="M 100 296 C 110 320 190 320 200 296" fill="none" stroke="{shade(c["team"], 0.4)}" stroke-width="10"/>' +
            f'<path d="M 66 270 C 40 220 56 140 92 112 C 112 72 190 70 210 112 C 246 140 262 220 236 270 C 226 292 214 286 206 300 C 196 316 182 296 176 306 C 164 322 146 300 134 308 C 120 318 112 296 100 300 C 84 304 74 290 66 270 Z" {st(goo)}/>' +
            f'<path d="M 96 128 C 116 96 160 90 186 104" fill="none" stroke="{shade(goo, 0.5)}" stroke-width="12" stroke-linecap="round" opacity="0.8"/>' +
            f'<circle cx="104" cy="226" r="8" fill="{shade(goo, 0.4)}" opacity="0.7"/><circle cx="206" cy="160" r="6" fill="{shade(goo, 0.4)}" opacity="0.7"/><circle cx="214" cy="240" r="10" fill="{shade(goo, 0.4)}" opacity="0.6"/>' +
            f'<circle cx="150" cy="178" r="44" {st("#ffffff")}/><circle cx="156" cy="182" r="26" fill="#ff8a1f"/><circle cx="156" cy="182" r="13" fill="{INK}"/><circle cx="146" cy="170" r="8" fill="#ffffff"/>' +
            f'<path d="M 120 142 Q 150 124 180 142" fill="none" stroke="{shade(goo, -0.5)}" stroke-width="7" stroke-linecap="round"/>' +
            f'<path d="M 116 248 Q 150 274 184 248 Q 150 262 116 248 Z" {st("#2a5a2e")}/>' +
            f'<path d="M 140 256 L 146 266 L 152 257 Z" fill="#ffffff"/>')


def aiyana(c):
    hair = "#15111a"
    skin = "#b5754a"
    braid = "".join(f'<ellipse cx="{224 + i * 2}" cy="{214 + i * 26}" rx="14" ry="16" {st(hair)}/>' for i in range(6))
    return (f'<path d="M 84 160 C 60 240 62 330 92 370 L 150 370 L 150 160 Z" {st(hair)}/>' +
            torso(c["team"], "#36d6c3") + braid + neck(skin) + head(skin) +
            f'<path d="M 78 196 C 70 110 124 92 154 94 C 198 96 232 124 222 190 C 210 150 180 132 152 130 C 128 132 100 150 88 176 Z" {st(hair)}/>' +
            f'<path d="M 92 150 C 120 136 180 134 214 150" fill="none" stroke="#36d6c3" stroke-width="8" stroke-linecap="round"/>' +
            eyes("#3a2412", 192, 28, 14, 16) + brows(hair, 166, True, 8) + nose(skin) + mouth("smirk") +
            f'<path d="M 74 206 L 70 232 L 80 232 Z" {st("#36d6c3")}/>')


def lobo(c):
    fur = "#8f98a8"
    muzzle = "#dfe3ea"
    return (torso(c["team"], "#b0bec5", "jacket") +
            f'<path d="M 120 236 L 120 304 C 140 314 160 314 180 304 L 180 236 Z" {st(fur)}/>' +
            f'<path d="M 86 140 L 70 52 L 132 108 Z" {st(fur)}/><path d="M 214 140 L 230 52 L 168 108 Z" {st(fur)}/>' +
            f'<path d="M 92 128 L 82 76 L 118 108 Z" fill="#ff9aaa"/><path d="M 208 128 L 218 76 L 182 108 Z" fill="#ff9aaa"/>' +
            f'<path d="M 74 182 C 70 108 230 108 226 182 C 230 214 222 238 206 256 L 214 270 L 190 268 L 196 284 L 170 276 C 160 282 140 282 130 276 L 104 284 L 110 268 L 86 270 L 94 256 C 78 238 70 214 74 182 Z" {st(fur)}/>' +
            f'<path d="M 112 214 C 112 190 188 190 188 214 C 188 250 168 268 150 268 C 132 268 112 250 112 214 Z" {st(muzzle)}/>' +
            f'<path d="M 136 206 C 136 196 164 196 164 206 C 164 216 156 222 150 222 C 144 222 136 216 136 206 Z" {st(INK)}/>' +
            f'<path d="M 150 222 L 150 238 M 134 244 Q 150 256 166 244" fill="none" stroke="{INK}" stroke-width="5" stroke-linecap="round"/>' +
            f'<ellipse cx="118" cy="176" rx="14" ry="12" {st("#ffd23a")}/><ellipse cx="182" cy="176" rx="14" ry="12" {st("#ffd23a")}/>' +
            f'<ellipse cx="118" cy="177" rx="4" ry="9" fill="{INK}"/><ellipse cx="182" cy="177" rx="4" ry="9" fill="{INK}"/>' +
            f'<path d="M 100 160 L 136 168 M 200 160 L 164 168" stroke="{INK}" stroke-width="7" stroke-linecap="round"/>' +
            f'<path d="M 190 150 L 202 196" stroke="#ff6a7a" stroke-width="5" stroke-linecap="round"/>')


def cometa(c):
    fur = "#ff8a2a"
    return (torso(c["team"], "#ffd23a") + neck(fur) +
            f'<path d="M 88 140 L 84 66 L 136 112 Z" {st(fur)}/><path d="M 212 140 L 216 66 L 164 112 Z" {st(fur)}/>' +
            f'<path d="M 96 126 L 94 86 L 122 110 Z" fill="#ff9aaa"/><path d="M 204 126 L 206 86 L 178 110 Z" fill="#ff9aaa"/>' +
            f'<path d="M 132 108 C 128 80 148 60 140 40 C 170 58 176 84 168 108 Z" {st("#ffd23a")}/>' +
            f'<path d="M 142 106 C 142 90 152 80 150 66 C 162 80 164 92 160 106 Z" fill="#ff5a1f"/>' +
            f'<path d="M 78 186 C 74 112 226 112 222 186 C 222 244 188 272 150 272 C 112 272 78 244 78 186 Z" {st(fur)}/>' +
            f'<path d="M 112 218 C 112 200 188 200 188 218 C 188 248 170 262 150 262 C 130 262 112 248 112 218 Z" fill="#fff1dc"/>' +
            f'<path d="M 84 170 L 100 176 M 82 186 L 100 186 M 216 170 L 200 176 M 218 186 L 200 186" stroke="#c4561a" stroke-width="5" stroke-linecap="round"/>' +
            f'<ellipse cx="120" cy="184" rx="18" ry="20" {st("#b8ff5a")}/><ellipse cx="180" cy="184" rx="18" ry="20" {st("#b8ff5a")}/>' +
            f'<ellipse cx="122" cy="186" rx="5" ry="14" fill="{INK}"/><ellipse cx="182" cy="186" rx="5" ry="14" fill="{INK}"/>' +
            f'<circle cx="114" cy="176" r="4" fill="#ffffff"/><circle cx="174" cy="176" r="4" fill="#ffffff"/>' +
            f'<path d="M 142 214 L 158 214 L 150 224 Z" {st("#ff6f9a")}/>' +
            f'<path d="M 150 224 Q 140 238 130 232 M 150 224 Q 160 238 170 232" fill="none" stroke="{INK}" stroke-width="4" stroke-linecap="round"/>' +
            f'<path d="M 108 222 L 70 214 M 108 230 L 72 236 M 192 222 L 230 214 M 192 230 L 228 236" stroke="{INK}" stroke-width="3" stroke-linecap="round"/>')


CHARS = {"rafa": rafa, "lena": lena, "diego": diego, "mika": mika, "bruno": bruno, "iris": iris,
         "jonas": jonas, "nadia": nadia, "kofi": kofi, "valentina": valentina, "elias": elias,
         "yuki": yuki, "vex": vex, "aiyana": aiyana, "lobo": lobo, "cometa": cometa}


def main():
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(ROOT, "data", "drivers.json"), encoding="utf-8") as f:
        data = json.load(f)
    drivers = data if isinstance(data, list) else data["drivers"]
    for d in drivers:
        fn = CHARS[d["id"]]
        body = fn({"team": d["team_color"]})
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="300" height="400" viewBox="0 0 300 400">'
               f'{background(d["team_color"])}{body}</svg>\n')
        with open(os.path.join(OUT, d["id"] + ".svg"), "w", encoding="utf-8") as f:
            f.write(svg)
    print("ok", len(drivers), "retratos")


if __name__ == "__main__":
    main()
