import type { EnemyId, TowerId } from '../core/types';
import { ENEMIES } from '../data/enemies';
import { TOWER_ORDER } from '../data/towers';
import { ENEMY_ART as SVG_ENEMY_ART, enemySvg, type EnemyArt } from './art/enemies';
import { ART3D_KEYS, DECOR_BOX, ENEMY_BOX, ENEMY_CLIPS, SOLDIER_CLIPS, art3dUrl } from './art3d';
import * as D from './art/decor';
import { svgUrl } from './art/svg';
import { TOWER_H, TOWER_W, towerSvg, turretSvg } from './art/towers';

/**
 * Banco de texturas: carrega os sprites 3D pré-renderizados (modelos texturizados)
 * e rasteriza a arte SVG restante em canvases uma única vez por sessão. A cena
 * Phaser registra os canvases como texturas.
 */

export interface TexEntry {
  key: string;
  canvas: HTMLCanvasElement;
  /** tamanho lógico (unidades do mundo) */
  w: number;
  h: number;
}

const bank = new Map<string, TexEntry>();
let bankScale = 0;

function parseSize(svgStr: string): { w: number; h: number } {
  const m = /width="([\d.]+)" height="([\d.]+)"/.exec(svgStr);
  return m ? { w: parseFloat(m[1]), h: parseFloat(m[2]) } : { w: 64, h: 64 };
}

/** Caixas lógicas dos inimigos: as dos sprites 3D quando existirem. */
export const ENEMY_ART: Record<EnemyId, EnemyArt> = Object.fromEntries(
  (Object.keys(SVG_ENEMY_ART) as EnemyId[]).map((id) => {
    const b = ENEMY_BOX[id];
    return [id, b ? { w: b[0], h: b[1], foot: b[2] } : SVG_ENEMY_ART[id]];
  }),
) as Record<EnemyId, EnemyArt>;

/** Ciclos de animação: andar/correr, ataque, parado e morte. */
export type Clip = 'w' | 'a' | 'd' | 'r' | 'i';
export const SOLDIER_BOX = { w: 48, h: 56, foot: 4.5 };

/**
 * Caixa lógica de um quadro e a origem (ponto de chão) normalizada.
 * Ataque e morte são renderizados numa tela com folga (saltos e quedas) — mesma
 * regra de tools/art3d/jobs-units.mjs: 1.6× a largura, 1.5× a altura, 0.2·h abaixo do chão.
 */
export function clipBox(w: number, h: number, foot: number, clip: Clip): { w: number; h: number; ox: number; oy: number } {
  if (clip !== 'a' && clip !== 'd') return { w, h, ox: 0.5, oy: (h - foot) / h };
  const W = Math.round(w * 1.6);
  const H = Math.round(h * 1.5);
  return { w: W, h: H, ox: 0.5, oy: Math.round(H - foot - h * 0.2) / H };
}

const KEY_RE = /^(enemy|soldier)-(\w+)-([wadri])(\d+)$/;

/** Caixa do quadro a partir da chave (enemy-raider-a2, soldier-guard-r0 …). */
export function frameBox(key: string) {
  const m = KEY_RE.exec(key);
  if (!m) return null;
  const clip = m[3] as Clip;
  if (m[1] === 'soldier') return clipBox(SOLDIER_BOX.w, SOLDIER_BOX.h, SOLDIER_BOX.foot, clip);
  const a = ENEMY_ART[m[2] as EnemyId];
  return clipBox(a.w, a.h, a.foot, clip);
}

/** Tamanho lógico de cada sprite 3D (deve bater com o enquadramento da renderização). */
function art3dSize(key: string): { w: number; h: number } {
  if (key.startsWith('tower-')) return { w: TOWER_W, h: TOWER_H };
  if (key.startsWith('turret-bombard')) return { w: 80, h: 64 };
  if (key.startsWith('turret-ballista')) return { w: 96, h: 64 };
  if (key.startsWith('turret-')) return { w: 64, h: 64 };
  const d = DECOR_BOX[key];
  if (d) return { w: d[0], h: d[1] };
  const b = frameBox(key);
  return b ? { w: b.w, h: b.h } : { w: 64, h: 64 };
}

async function rasterize(src: string, scale: number): Promise<{ canvas: HTMLCanvasElement; w: number; h: number }> {
  const is3d = ART3D_KEYS.has(src);
  const { w, h } = is3d ? art3dSize(src) : parseSize(src);
  const img = new Image();
  img.decoding = 'async';
  img.src = is3d ? art3dUrl(src) : svgUrl(src);
  try {
    await img.decode();
  } catch {
    await new Promise<void>((res) => {
      if (img.complete) res();
      else {
        img.onload = () => res();
        img.onerror = () => res();
      }
    });
  }
  const canvas = document.createElement('canvas');
  canvas.width = Math.max(1, Math.ceil(w * scale));
  canvas.height = Math.max(1, Math.ceil(h * scale));
  const ctx = canvas.getContext('2d')!;
  ctx.imageSmoothingQuality = 'high';
  ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
  return { canvas, w, h };
}

export const towerKey = (id: TowerId, tier: number, spec: number) => `tower-${id}-${tier}-${spec}`;
export const turretKey = (id: TowerId, tier: number, spec: number) => `turret-${id}-${Math.min(tier, 3)}-${spec}`;
export const enemyKey = (id: EnemyId, clip: Clip, frame: number) => `enemy-${id}-${clip}${frame}`;
export const soldierKey = (kind: string, clip: Clip, frame: number) => `soldier-${kind}-${clip}${frame}`;

/** Número de quadros de um ciclo (0 = ciclo ausente; o andar sempre existe). */
export function enemyClipFrames(id: EnemyId, clip: Clip): number {
  const c = ENEMY_CLIPS[id];
  if (!c) return clip === 'w' ? 2 : 0;
  return c[clip as 'w' | 'a' | 'd'] ?? 0;
}
export function soldierClipFrames(clip: Clip): number {
  if (!ART3D_KEYS.has('soldier-guard-r0')) return clip === 'r' ? 2 : 0;
  return SOLDIER_CLIPS[clip as keyof typeof SOLDIER_CLIPS] ?? 0;
}

/** Chefes são enormes: rasterizados com teto de escala para poupar memória de vídeo no celular. */
const BOSS_IDS = new Set(Object.values(ENEMIES).filter((e) => e.boss).map((e) => e.id as string));
function texScaleFor(key: string, scale: number) {
  const m = KEY_RE.exec(key);
  return m && m[1] === 'enemy' && BOSS_IDS.has(m[2]) ? Math.min(scale, 1.2) : scale;
}

type Job = [string, () => string];

function jobs(): Job[] {
  const out: Job[] = [];
  /** Usa o sprite 3D quando houver; senão, a arte SVG. */
  const add = (key: string, svgFn: () => string) => out.push([key, ART3D_KEYS.has(key) ? () => key : svgFn]);
  const variants: [number, number][] = [[0, -1], [1, -1], [2, -1], [3, -1], [3, 0], [3, 1]];
  for (const id of TOWER_ORDER) {
    for (const [t, s] of variants) {
      add(towerKey(id, t, s), () => towerSvg(id, t, s));
      const tk = turretKey(id, t, s);
      // torres 3D sem parte giratória própria (ex.: arqueiros) não recebem a torreta SVG
      if (ART3D_KEYS.has(tk)) add(tk, () => '');
      else if (!ART3D_KEYS.has(towerKey(id, t, s)) && turretSvg(id, t, s)) out.push([tk, () => turretSvg(id, t, s)!]);
    }
  }
  for (const id of Object.keys(ENEMIES) as EnemyId[]) {
    for (const c of ['w', 'a', 'd'] as const) {
      const n = enemyClipFrames(id, c);
      for (let f = 0; f < n; f++) add(enemyKey(id, c, f), () => enemySvg(id, f % 2));
    }
  }
  for (const k of ['guard', 'wall', 'blade', 'knight'] as const) {
    for (const c of ['r', 'a', 'i', 'd'] as const) {
      const n = soldierClipFrames(c);
      for (let f = 0; f < n; f++) add(soldierKey(k, c, f), () => D.soldierSvg(k, f % 2));
    }
  }
  for (const [k, s] of Object.entries(D.PROJECTILES)) out.push([`proj-${k}`, () => s]);
  out.push(['proj-arcane', () => D.orbSvg('#b48cff', 8)]);
  out.push(['proj-arcane1', () => D.orbSvg('#e07dff', 9)]);
  out.push(['proj-ruby', () => D.orbSvg('#ff4fa3', 10)]);
  out.push(['proj-spore', () => D.orbSvg('#a6e83c', 7)]);
  out.push(['proj-spore1', () => D.orbSvg('#d26bff', 8)]);
  for (const [k, s] of Object.entries(D.PARTICLES)) out.push([`fx-${k}`, () => s]);
  const palettes = ['forest', 'canyon', 'sky'] as const;
  for (const p of palettes) {
    for (let v = 0; v < 3; v++) {
      add(`pine-${p}-${v}`, () => D.pineTree(v, p));
      add(`round-${p}-${v}`, () => D.roundTree(v, p));
    }
    out.push([`core-${p}`, () => D.coreShrine(p)]);
  }
  for (let v = 0; v < 3; v++) {
    add(`bush-${v}`, () => D.bush(v));
    add(`rock-${v}`, () => D.rock(v));
    add(`redRock-${v}`, () => D.redRock(v));
    add(`flowers-${v}`, () => D.flowers(v));
  }
  const single: Record<string, () => string> = {
    bigTree: D.bigTree,
    mossRock: D.mossRock,
    mushrooms: D.mushrooms,
    ruinPillar: D.ruinPillar,
    ruinArch: D.ruinArch,
    statue: D.statue,
    crystal: () => D.crystal('#9d7bff'),
    crystalBlue: () => D.crystal('#5fc8ff'),
    mesa: D.mesa,
    volcano: D.volcano,
    deadTree: D.deadTree,
    skull: D.skull,
    brazier: D.brazier,
    floatIsland: D.floatIsland,
    skyPillar: D.skyPillar,
    runeStone: D.runeStone,
    cloud: D.cloud,
    slot: D.buildSlot,
    bridge120: () => D.bridge(120),
    bridge150: () => D.bridge(150),
    bridge170: () => D.bridge(170),
  };
  for (const [k, fn] of Object.entries(single)) add(k, fn);
  return out;
}

/** Rasteriza todas as texturas, reportando o progresso (0..1). */
export async function buildTextureBank(scale: number, onProgress?: (p: number) => void): Promise<Map<string, TexEntry>> {
  if (bank.size && Math.abs(bankScale - scale) < 0.01) {
    onProgress?.(1);
    return bank;
  }
  bank.clear();
  bankScale = scale;
  const list = jobs();
  let done = 0;
  const BATCH = 12;
  for (let i = 0; i < list.length; i += BATCH) {
    const slice = list.slice(i, i + BATCH);
    const results = await Promise.all(slice.map(([key, fn]) => rasterize(fn(), texScaleFor(key, scale))));
    slice.forEach(([key], j) => bank.set(key, { key, canvas: results[j].canvas, w: results[j].w, h: results[j].h }));
    done += slice.length;
    onProgress?.(done / list.length);
  }
  return bank;
}

export function textureBank() {
  return bank;
}

export function rasterScale() {
  return bankScale || 1;
}

export { TOWER_W, TOWER_H };
