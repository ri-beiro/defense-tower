import type { Vec } from './types';

export const dist2 = (ax: number, ay: number, bx: number, by: number) => {
  const dx = ax - bx;
  const dy = ay - by;
  return dx * dx + dy * dy;
};

export const dist = (ax: number, ay: number, bx: number, by: number) => Math.sqrt(dist2(ax, ay, bx, by));

export const clamp = (v: number, min: number, max: number) => (v < min ? min : v > max ? max : v);

export const lerp = (a: number, b: number, t: number) => a + (b - a) * t;

/** Caminho pré-processado: comprimentos acumulados permitem amostragem O(log n). */
export class PathSampler {
  readonly points: Vec[];
  readonly cumulative: number[];
  readonly length: number;

  constructor(points: Vec[]) {
    if (points.length < 2) throw new Error('Caminho precisa de pelo menos 2 pontos');
    this.points = points;
    this.cumulative = [0];
    let total = 0;
    for (let i = 1; i < points.length; i++) {
      total += dist(points[i - 1].x, points[i - 1].y, points[i].x, points[i].y);
      this.cumulative.push(total);
    }
    this.length = total;
  }

  private segmentAt(d: number) {
    const c = this.cumulative;
    let lo = 0;
    let hi = c.length - 1;
    while (lo < hi - 1) {
      const mid = (lo + hi) >> 1;
      if (c[mid] <= d) lo = mid;
      else hi = mid;
    }
    return lo;
  }

  /** Posição + direção normalizada a uma distância d do início. */
  sample(d: number, out: { x: number; y: number; dx: number; dy: number }) {
    const dd = clamp(d, 0, this.length);
    const i = this.segmentAt(dd);
    const a = this.points[i];
    const b = this.points[Math.min(i + 1, this.points.length - 1)];
    const segLen = this.cumulative[Math.min(i + 1, this.cumulative.length - 1)] - this.cumulative[i] || 1;
    const t = (dd - this.cumulative[i]) / segLen;
    out.x = a.x + (b.x - a.x) * t;
    out.y = a.y + (b.y - a.y) * t;
    out.dx = (b.x - a.x) / segLen;
    out.dy = (b.y - a.y) / segLen;
    return out;
  }

  /** Distância ao longo do caminho do ponto mais próximo de (x, y). */
  closestDistance(x: number, y: number): { d: number; px: number; py: number; gap: number } {
    let best = { d: 0, px: this.points[0].x, py: this.points[0].y, gap: Infinity };
    for (let i = 0; i < this.points.length - 1; i++) {
      const a = this.points[i];
      const b = this.points[i + 1];
      const abx = b.x - a.x;
      const aby = b.y - a.y;
      const len2 = abx * abx + aby * aby || 1;
      const t = clamp(((x - a.x) * abx + (y - a.y) * aby) / len2, 0, 1);
      const px = a.x + abx * t;
      const py = a.y + aby * t;
      const g = dist(px, py, x, y);
      if (g < best.gap) {
        best = { d: this.cumulative[i] + Math.sqrt(len2) * t, px, py, gap: g };
      }
    }
    return best;
  }
}

/** Gerador pseudo-aleatório determinístico (mulberry32) — permite testes reprodutíveis. */
export class Rng {
  private s: number;
  constructor(seed = 1234567) {
    this.s = seed >>> 0;
  }
  next() {
    let t = (this.s += 0x6d2b79f5);
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  }
  range(min: number, max: number) {
    return min + (max - min) * this.next();
  }
  chance(p: number) {
    return this.next() < p;
  }
}
