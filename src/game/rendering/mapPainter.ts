import type { MapDef, Vec } from '../core/types';
import { PathSampler, Rng } from '../core/math';
import { WORLD_H, WORLD_W } from '../data/maps';
import { textureBank } from './textures';

export const MARGIN_X = 260;
export const MARGIN_Y = 180;

export interface ScatterItem {
  key: string;
  x: number;
  y: number;
  scale: number;
  flip: boolean;
  sway: boolean;
}

interface Theme {
  ground: [string, string, string];
  blotches: string[];
  pathEdge: string;
  pathFill: string;
  pathLight: string;
  pebble: string;
  water: [string, string];
  waterEdge: string;
  light: string;
}

const THEMES: Record<MapDef['theme'], Theme> = {
  forest: {
    ground: ['#79a45b', '#5f8b4a', '#4a723f'],
    blotches: ['#86ad63', '#6a9550', '#557f45', '#93b86c', '#4a6e3d'],
    pathEdge: '#6b4a2b',
    pathFill: '#c9a26a',
    pathLight: '#e2c38c',
    pebble: '#9c8466',
    water: ['#4fc3d9', '#1f6f9a'],
    waterEdge: '#2b5a3a',
    light: 'rgba(255,236,170,0.22)',
  },
  canyon: {
    ground: ['#c58a5e', '#a86a45', '#844d34'],
    blotches: ['#cf9869', '#b47852', '#9c5f40', '#d8a87e', '#8a5236'],
    pathEdge: '#6e3b22',
    pathFill: '#e7c08a',
    pathLight: '#f3d7a8',
    pebble: '#9a6a48',
    water: ['#ffcf4a', '#d2401a'],
    waterEdge: '#3a160c',
    light: 'rgba(255,190,120,0.2)',
  },
  sky: {
    ground: ['#86bf8f', '#64a278', '#4a8768'],
    blotches: ['#97c99e', '#72ad84', '#58956f', '#a8d6ae', '#86b9a6'],
    pathEdge: '#5b5880',
    pathFill: '#d9d4ee',
    pathLight: '#f2efff',
    pebble: '#a8a2c8',
    water: ['#9fe7ff', '#4a8fd0'],
    waterEdge: '#3a4a7a',
    light: 'rgba(220,200,255,0.22)',
  },
};

function smoothPoly(ctx: CanvasRenderingContext2D, pts: Vec[]) {
  ctx.beginPath();
  const n = pts.length;
  const mid = (a: Vec, b: Vec) => ({ x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 });
  const start = mid(pts[n - 1], pts[0]);
  ctx.moveTo(start.x, start.y);
  for (let i = 0; i < n; i++) {
    const p = pts[i];
    const m = mid(p, pts[(i + 1) % n]);
    ctx.quadraticCurveTo(p.x, p.y, m.x, m.y);
  }
  ctx.closePath();
}

function strokePath(ctx: CanvasRenderingContext2D, pts: Vec[]) {
  ctx.beginPath();
  ctx.moveTo(pts[0].x, pts[0].y);
  for (let i = 1; i < pts.length - 1; i++) {
    const m = { x: (pts[i].x + pts[i + 1].x) / 2, y: (pts[i].y + pts[i + 1].y) / 2 };
    ctx.quadraticCurveTo(pts[i].x, pts[i].y, m.x, m.y);
  }
  const last = pts[pts.length - 1];
  ctx.lineTo(last.x, last.y);
}

/** Pontos suavizados do caminho para posicionar enfeites. */
function samplePoints(map: MapDef, step: number): Vec[] {
  const out: Vec[] = [];
  for (const p of map.paths) {
    const s = new PathSampler(p.points);
    const tmp = { x: 0, y: 0, dx: 0, dy: 0 };
    for (let d = 0; d < s.length; d += step) {
      s.sample(d, tmp);
      out.push({ x: tmp.x, y: tmp.y });
    }
  }
  return out;
}

export function isClear(map: MapDef, x: number, y: number, pathGap: number, slotGap: number, pathPts: Vec[]): boolean {
  for (const p of pathPts) if ((p.x - x) ** 2 + (p.y - y) ** 2 < pathGap * pathGap) return false;
  for (const s of map.slots) if ((s.x - x) ** 2 + (s.y - y) ** 2 < slotGap * slotGap) return false;
  if ((map.core.x - x) ** 2 + (map.core.y - y) ** 2 < 90 * 90) return false;
  for (const d of map.decor) if ((d.x - x) ** 2 + (d.y - y) ** 2 < 70 * 70) return false;
  return true;
}

function inWater(map: MapDef, x: number, y: number): boolean {
  for (const poly of map.water ?? []) {
    let inside = false;
    for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
      const a = poly[i];
      const b = poly[j];
      if (a.y > y !== b.y > y && x < ((b.x - a.x) * (y - a.y)) / (b.y - a.y) + a.x) inside = !inside;
    }
    if (inside) return true;
  }
  return false;
}

/** Ilhas flutuantes do tema celeste: blobs ao redor do caminho, slots e cenário. */
function skyIslands(map: MapDef, pathPts: Vec[]): { x: number; y: number; r: number }[] {
  const blobs: { x: number; y: number; r: number }[] = [];
  pathPts.forEach((p, i) => {
    if (i % 2 === 0) blobs.push({ x: p.x, y: p.y, r: 92 });
  });
  for (const s of map.slots) blobs.push({ x: s.x, y: s.y, r: 78 });
  blobs.push({ x: map.core.x, y: map.core.y, r: 120 });
  for (const d of map.decor) if (d.kind !== 'floatIsland') blobs.push({ x: d.x, y: d.y + 20, r: 70 });
  return blobs;
}

/**
 * Pinta o terreno do mapa em um canvas (perspectiva 3/4, aparência de diorama).
 * Retorna também a lista de enfeites dinâmicos (árvores com balanço etc.).
 */
export function paintMap(map: MapDef, scale: number): { canvas: HTMLCanvasElement; scatter: ScatterItem[] } {
  const theme = THEMES[map.theme];
  const W = WORLD_W + MARGIN_X * 2;
  const H = WORLD_H + MARGIN_Y * 2;
  const canvas = document.createElement('canvas');
  canvas.width = Math.round(W * scale);
  canvas.height = Math.round(H * scale);
  const ctx = canvas.getContext('2d')!;
  ctx.scale(scale, scale);
  ctx.translate(MARGIN_X, MARGIN_Y);
  const rng = new Rng(map.index * 7919 + 17);
  const pathPts = samplePoints(map, 14);
  const bank = textureBank();
  const stamp = (key: string, x: number, y: number, s = 1, flip = false, alpha = 1) => {
    const t = bank.get(key);
    if (!t) return;
    ctx.save();
    ctx.globalAlpha = alpha;
    ctx.translate(x, y);
    if (flip) ctx.scale(-1, 1);
    ctx.drawImage(t.canvas, (-t.w * s) / 2, -t.h * s, t.w * s, t.h * s);
    ctx.restore();
  };

  // 1. base
  if (map.theme === 'sky') {
    const sky = ctx.createLinearGradient(0, -MARGIN_Y, 0, WORLD_H + MARGIN_Y);
    sky.addColorStop(0, '#5aa8e8');
    sky.addColorStop(0.5, '#9ccff2');
    sky.addColorStop(1, '#d6c4ff');
    ctx.fillStyle = sky;
    ctx.fillRect(-MARGIN_X, -MARGIN_Y, W, H);
    // nuvens distantes
    for (let i = 0; i < 26; i++) {
      ctx.globalAlpha = 0.25 + rng.next() * 0.3;
      stamp('cloud', rng.range(-MARGIN_X, WORLD_W + MARGIN_X), rng.range(-MARGIN_Y + 80, WORLD_H + MARGIN_Y), rng.range(0.6, 1.4), rng.chance(0.5), 0.35 + rng.next() * 0.3);
    }
    ctx.globalAlpha = 1;
    const blobs = skyIslands(map, pathPts);
    // penhascos (sob as ilhas)
    ctx.fillStyle = '#6b4f3a';
    for (const b of blobs) {
      ctx.beginPath();
      ctx.ellipse(b.x, b.y + 44, b.r * 0.92, b.r * 0.9, 0, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.fillStyle = '#4a3526';
    for (const b of blobs) {
      ctx.beginPath();
      ctx.moveTo(b.x - b.r * 0.6, b.y + 60);
      ctx.lineTo(b.x - b.r * 0.1, b.y + b.r * 1.3 + rng.range(0, 40));
      ctx.lineTo(b.x + b.r * 0.5, b.y + 60);
      ctx.fill();
    }
    // gramado
    const g = ctx.createLinearGradient(0, 0, 0, WORLD_H);
    g.addColorStop(0, theme.ground[0]);
    g.addColorStop(1, theme.ground[2]);
    ctx.fillStyle = '#2f6a4a';
    for (const b of blobs) {
      ctx.beginPath();
      ctx.ellipse(b.x, b.y + 6, b.r + 4, b.r * 0.86 + 4, 0, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.fillStyle = g;
    for (const b of blobs) {
      ctx.beginPath();
      ctx.ellipse(b.x, b.y, b.r, b.r * 0.86, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  } else {
    const g = ctx.createLinearGradient(0, -MARGIN_Y, W * 0.3, WORLD_H + MARGIN_Y);
    g.addColorStop(0, theme.ground[0]);
    g.addColorStop(0.55, theme.ground[1]);
    g.addColorStop(1, theme.ground[2]);
    ctx.fillStyle = g;
    ctx.fillRect(-MARGIN_X, -MARGIN_Y, W, H);
  }

  // 2. manchas de textura
  const blobCount = map.theme === 'sky' ? 260 : 520;
  for (let i = 0; i < blobCount; i++) {
    const x = rng.range(-MARGIN_X, WORLD_W + MARGIN_X);
    const y = rng.range(-MARGIN_Y, WORLD_H + MARGIN_Y);
    if (map.theme === 'sky' && !isOnIsland(map, x, y, pathPts)) continue;
    ctx.globalAlpha = 0.12 + rng.next() * 0.18;
    ctx.fillStyle = theme.blotches[Math.floor(rng.next() * theme.blotches.length)];
    ctx.beginPath();
    ctx.ellipse(x, y, rng.range(20, 90), rng.range(10, 40), rng.range(0, Math.PI), 0, Math.PI * 2);
    ctx.fill();
  }
  ctx.globalAlpha = 1;
  if (map.theme === 'canyon') {
    // estratos e rachaduras
    ctx.strokeStyle = 'rgba(90,40,20,0.25)';
    ctx.lineWidth = 3;
    for (let i = 0; i < 40; i++) {
      const x = rng.range(-MARGIN_X, WORLD_W + MARGIN_X);
      const y = rng.range(-MARGIN_Y, WORLD_H + MARGIN_Y);
      ctx.beginPath();
      ctx.moveTo(x, y);
      for (let k = 0; k < 4; k++) ctx.lineTo(x + rng.range(-40, 40) * (k + 1) * 0.5, y + rng.range(5, 25) * (k + 1));
      ctx.stroke();
    }
  }

  // 3. água / lava
  for (const poly of map.water ?? []) {
    ctx.save();
    smoothPoly(ctx, poly.map((p) => ({ x: p.x, y: p.y + 8 })));
    ctx.fillStyle = theme.waterEdge;
    ctx.fill();
    smoothPoly(ctx, poly);
    const wg = ctx.createLinearGradient(0, 0, 80, WORLD_H);
    wg.addColorStop(0, theme.water[0]);
    wg.addColorStop(1, theme.water[1]);
    ctx.fillStyle = wg;
    ctx.fill();
    ctx.clip();
    ctx.strokeStyle = map.theme === 'canyon' ? 'rgba(255,240,160,0.55)' : 'rgba(255,255,255,0.45)';
    ctx.lineWidth = 2.5;
    for (let i = 0; i < 90; i++) {
      const x = rng.range(0, WORLD_W);
      const y = rng.range(-40, WORLD_H + 40);
      if (!inWater(map, x, y)) continue;
      ctx.beginPath();
      ctx.moveTo(x - 10, y);
      ctx.quadraticCurveTo(x, y - 5, x + 10, y);
      ctx.stroke();
    }
    ctx.restore();
    ctx.lineWidth = 5;
    ctx.strokeStyle = map.theme === 'canyon' ? 'rgba(60,20,10,0.8)' : 'rgba(40,80,50,0.6)';
    smoothPoly(ctx, poly);
    ctx.stroke();
  }

  // 4. caminho
  for (const p of map.paths) {
    const pts = p.points;
    ctx.lineJoin = 'round';
    ctx.lineCap = 'round';
    ctx.strokeStyle = 'rgba(0,0,0,0.22)';
    ctx.lineWidth = 86;
    ctx.save();
    ctx.translate(0, 8);
    strokePath(ctx, pts);
    ctx.stroke();
    ctx.restore();
    ctx.strokeStyle = theme.pathEdge;
    ctx.lineWidth = 78;
    strokePath(ctx, pts);
    ctx.stroke();
  }
  for (const p of map.paths) {
    ctx.strokeStyle = theme.pathFill;
    ctx.lineWidth = 66;
    strokePath(ctx, p.points);
    ctx.stroke();
  }
  for (const p of map.paths) {
    ctx.strokeStyle = theme.pathLight;
    ctx.globalAlpha = 0.55;
    ctx.lineWidth = 34;
    strokePath(ctx, p.points);
    ctx.stroke();
    ctx.globalAlpha = 1;
  }
  // pedrinhas e lajotas no caminho
  for (const pt of pathPts) {
    if (map.theme === 'sky' && rng.chance(0.55)) {
      ctx.save();
      ctx.translate(pt.x + rng.range(-20, 20), pt.y + rng.range(-16, 16));
      ctx.rotate(rng.range(-0.4, 0.4));
      ctx.fillStyle = rng.chance(0.5) ? '#c4bde2' : '#e8e4f8';
      ctx.strokeStyle = 'rgba(70,60,110,0.5)';
      ctx.lineWidth = 2;
      ctx.beginPath();
      ctx.rect(-10, -7, 20, 14);
      ctx.fill();
      ctx.stroke();
      ctx.restore();
    }
    for (let k = 0; k < 2; k++) {
      if (!rng.chance(0.6)) continue;
      ctx.fillStyle = theme.pebble;
      ctx.globalAlpha = 0.6;
      ctx.beginPath();
      ctx.ellipse(pt.x + rng.range(-28, 28), pt.y + rng.range(-24, 24), rng.range(2, 4.5), rng.range(1.5, 3), 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalAlpha = 1;
    }
  }

  // 5. pontes
  for (const b of map.bridges ?? []) {
    const key = b.length >= 165 ? 'bridge170' : b.length >= 140 ? 'bridge150' : 'bridge120';
    const t = bank.get(key);
    if (!t) continue;
    ctx.save();
    ctx.translate(b.x, b.y);
    ctx.rotate((b.angle * Math.PI) / 180);
    ctx.drawImage(t.canvas, -t.w / 2, -t.h / 2, t.w, t.h);
    ctx.restore();
  }

  // 6. pequenos enfeites pintados no chão
  const tuftColor = map.theme === 'canyon' ? '#a89a4a' : map.theme === 'sky' ? '#6fc49a' : '#4ba35f';
  for (let i = 0; i < 260; i++) {
    const x = rng.range(-MARGIN_X + 20, WORLD_W + MARGIN_X - 20);
    const y = rng.range(-MARGIN_Y + 30, WORLD_H + MARGIN_Y - 10);
    if (!isClear(map, x, y, 50, 44, pathPts) || inWater(map, x, y)) continue;
    if (map.theme === 'sky' && !isOnIsland(map, x, y, pathPts)) continue;
    const r = rng.next();
    if (map.theme !== 'canyon' && r < 0.18) stamp(`flowers-${i % 3}`, x, y, 0.9);
    else if (r < 0.32) stamp(map.theme === 'canyon' ? `redRock-${i % 3}` : `rock-${i % 3}`, x, y, rng.range(0.4, 0.7));
    else if (r < 0.5 && map.theme !== 'canyon') stamp(`bush-${i % 3}`, x, y, rng.range(0.6, 0.9));
    else {
      ctx.strokeStyle = tuftColor;
      ctx.lineWidth = 2;
      ctx.beginPath();
      for (let k = 0; k < 4; k++) {
        ctx.moveTo(x + k * 4 - 6, y);
        ctx.quadraticCurveTo(x + k * 4 - 6 + rng.range(-3, 3), y - 8, x + k * 4 - 6 + rng.range(-4, 4), y - rng.range(8, 14));
      }
      ctx.stroke();
    }
  }

  // 7. foco no caminho: o terreno longe da trilha recua um tom, a trilha ganha luz
  ctx.fillStyle = map.theme === 'canyon' ? 'rgba(40,14,8,0.16)' : map.theme === 'sky' ? 'rgba(20,24,50,0.12)' : 'rgba(10,22,16,0.17)';
  if (map.theme === 'sky') {
    for (const b of skyIslands(map, pathPts)) {
      ctx.beginPath();
      ctx.ellipse(b.x, b.y, b.r, b.r * 0.86, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  } else ctx.fillRect(-MARGIN_X, -MARGIN_Y, W, H);
  ctx.save();
  if (map.theme === 'sky') {
    // no céu a luz da trilha fica só sobre as ilhas (sem névoa sobre o vazio)
    ctx.beginPath();
    for (const b of skyIslands(map, pathPts)) {
      ctx.moveTo(b.x + b.r, b.y);
      ctx.ellipse(b.x, b.y, b.r, b.r * 0.86, 0, 0, Math.PI * 2);
    }
    ctx.clip();
  }
  ctx.filter = map.theme === 'sky' ? 'blur(22px)' : 'blur(34px)';
  ctx.globalCompositeOperation = 'soft-light';
  ctx.strokeStyle = map.theme === 'sky' ? 'rgba(255,248,230,0.45)' : 'rgba(255,244,214,0.75)';
  ctx.lineWidth = 230;
  ctx.lineJoin = 'round';
  ctx.lineCap = 'round';
  for (const p of map.paths) {
    strokePath(ctx, p.points);
    ctx.stroke();
  }
  ctx.restore();

  // 8. luz ambiente e vinheta
  const light = ctx.createRadialGradient(WORLD_W * 0.3, WORLD_H * 0.15, 40, WORLD_W * 0.3, WORLD_H * 0.15, WORLD_W * 0.9);
  light.addColorStop(0, theme.light);
  light.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = light;
  ctx.fillRect(-MARGIN_X, -MARGIN_Y, W, H);
  const vig = ctx.createRadialGradient(WORLD_W / 2, WORLD_H / 2, WORLD_H * 0.55, WORLD_W / 2, WORLD_H / 2, WORLD_W * 0.85);
  vig.addColorStop(0, 'rgba(0,0,0,0)');
  vig.addColorStop(1, 'rgba(8,10,20,0.55)');
  ctx.fillStyle = vig;
  ctx.fillRect(-MARGIN_X, -MARGIN_Y, W, H);

  // enfeites dinâmicos (árvores etc.) — viram sprites ordenados por profundidade
  const scatter: ScatterItem[] = [];
  const treeTarget = map.theme === 'forest' ? 70 : map.theme === 'sky' ? 26 : 22;
  let tries = 0;
  while (scatter.length < treeTarget && tries++ < 3000) {
    const x = rng.range(-MARGIN_X + 30, WORLD_W + MARGIN_X - 30);
    const y = rng.range(-MARGIN_Y + 60, WORLD_H + MARGIN_Y - 10);
    if (!isClear(map, x, y, 92, 76, pathPts) || inWater(map, x, y)) continue;
    if (map.theme === 'sky' && !isOnIsland(map, x, y, pathPts)) continue;
    if (scatter.some((s) => (s.x - x) ** 2 + (s.y - y) ** 2 < 42 * 42)) continue;
    const v = Math.floor(rng.next() * 3);
    let key: string;
    if (map.theme === 'canyon') key = rng.chance(0.5) ? 'deadTree' : `redRock-${v}`;
    else key = rng.chance(0.55) ? `pine-${map.theme}-${v}` : `round-${map.theme}-${v}`;
    scatter.push({ key, x, y, scale: rng.range(0.62, 0.92), flip: rng.chance(0.5), sway: !key.includes('Rock') && !key.includes('dead') });
  }
  return { canvas, scatter };
}

function isOnIsland(map: MapDef, x: number, y: number, pathPts: Vec[]): boolean {
  for (const p of pathPts) if ((p.x - x) ** 2 + ((p.y - y) / 0.86) ** 2 < 88 * 88) return true;
  for (const s of map.slots) if ((s.x - x) ** 2 + ((s.y - y) / 0.86) ** 2 < 74 * 74) return true;
  if ((map.core.x - x) ** 2 + (map.core.y - y) ** 2 < 110 * 110) return true;
  for (const d of map.decor) if (d.kind !== 'floatIsland' && (d.x - x) ** 2 + ((d.y + 20 - y) / 0.86) ** 2 < 66 * 66) return true;
  return false;
}
