/** Utilitários para compor a arte vetorial original do jogo. */

export const OUTLINE = '#1a1210';

export function svg(w: number, h: number, body: string, defs = ''): string {
  return `<svg xmlns="http://www.w3.org/2000/svg" width="${w}" height="${h}" viewBox="0 0 ${w} ${h}"><defs>${defs}</defs>${body}</svg>`;
}

let gid = 0;
/** Gradiente linear vertical com id único. Retorna [defs, url]. */
export function lg(stops: [number, string][], x1 = 0, y1 = 0, x2 = 0, y2 = 1): [string, string] {
  const id = `g${gid++}`;
  const s = stops.map(([o, c]) => `<stop offset="${o}" stop-color="${c}"/>`).join('');
  return [`<linearGradient id="${id}" x1="${x1}" y1="${y1}" x2="${x2}" y2="${y2}">${s}</linearGradient>`, `url(#${id})`];
}

export function rg(stops: [number, string, number?][], cx = 0.5, cy = 0.5, r = 0.5, fx?: number, fy?: number): [string, string] {
  const id = `r${gid++}`;
  const s = stops.map(([o, c, a]) => `<stop offset="${o}" stop-color="${c}" stop-opacity="${a ?? 1}"/>`).join('');
  return [`<radialGradient id="${id}" cx="${cx}" cy="${cy}" r="${r}"${fx !== undefined ? ` fx="${fx}" fy="${fy}"` : ''}>${s}</radialGradient>`, `url(#${id})`];
}

export function blurFilter(std: number): [string, string] {
  const id = `f${gid++}`;
  return [`<filter id="${id}" x="-50%" y="-50%" width="200%" height="200%"><feGaussianBlur stdDeviation="${std}"/></filter>`, `url(#${id})`];
}

/** Clareia/escurece uma cor hex. */
export function shade(hex: string, amt: number): string {
  const n = parseInt(hex.slice(1), 16);
  let r = (n >> 16) & 255;
  let g = (n >> 8) & 255;
  let b = n & 255;
  if (amt >= 0) {
    r += (255 - r) * amt;
    g += (255 - g) * amt;
    b += (255 - b) * amt;
  } else {
    r *= 1 + amt;
    g *= 1 + amt;
    b *= 1 + amt;
  }
  const h = (v: number) => Math.round(Math.max(0, Math.min(255, v))).toString(16).padStart(2, '0');
  return `#${h(r)}${h(g)}${h(b)}`;
}

export const hex = (n: number) => '#' + n.toString(16).padStart(6, '0');

/** Sombra elíptica suave no chão. */
export function groundShadow(cx: number, cy: number, rx: number, ry: number, opacity = 0.35): string {
  return `<ellipse cx="${cx}" cy="${cy}" rx="${rx}" ry="${ry}" fill="#000" opacity="${opacity}"/>`;
}

/** Bloco de pedra com topo iluminado (para muralhas). */
export function stoneBricks(x: number, y: number, w: number, h: number, rows: number, color: string): string {
  let out = '';
  const rh = h / rows;
  for (let r = 0; r < rows; r++) {
    const off = r % 2 ? rh * 0.9 : 0;
    for (let bx = x - off; bx < x + w; bx += rh * 1.8) {
      const bw = Math.min(rh * 1.8, x + w - Math.max(bx, x));
      const sx = Math.max(bx, x);
      if (bw <= 1) continue;
      out += `<rect x="${sx + 0.8}" y="${y + r * rh + 0.8}" width="${bw - 1.6}" height="${rh - 1.6}" rx="1.5" fill="${shade(color, ((r * 7 + Math.round(bx)) % 5) * 0.03 - 0.05)}"/>`;
    }
  }
  return out;
}

/** Converte SVG em data URL (usado pela interface React e pelo carregador de texturas). */
export function svgUrl(s: string): string {
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(s);
}
