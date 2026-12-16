import type { EnemyId, TowerId } from '../core/types';
import { ENEMIES } from '../data/enemies';
import { TOWER_ORDER } from '../data/towers';
import { ENEMY_ART as SVG_ENEMY_ART, enemySvg, type EnemyArt } from './art/enemies';
import { ANIM_FRAMES, ART3D_KEYS, ENEMY_BOX, art3dUrl } from './art3d';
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

/** Tamanho lógico de cada sprite 3D (deve bater com o enquadramento da renderização). */
function art3dSize(key: string): { w: number; h: number } {
  if (key.startsWith('tower-')) return { w: TOWER_W, h: TOWER_H };
  if (key.startsWith('turret-bombard')) return { w: 80, h: 64 };
  if (key.startsWith('turret-ballista')) return { w: 96, h: 64 };
  if (key.startsWith('turret-')) return { w: 64, h: 64 };
  if (key.startsWith('soldier-')) return { w: 48, h: 56 };
  const a = ENEMY_ART[key.split('-')[1] as EnemyId];
  return { w: a.w, h: a.h };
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
export const enemyKey = (id: EnemyId, frame: number) => `enemy-${id}-${frame}`;
export const soldierKey = (kind: string, frame: number) => `soldier-${kind}-${frame}`;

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
    for (let f = 0; f < ANIM_FRAMES; f++) add(enemyKey(id, f), () => enemySvg(id, f % 2));
  }
  for (const k of ['guard', 'wall', 'blade', 'knight'] as const) {
    for (let f = 0; f < ANIM_FRAMES; f++) add(soldierKey(k, f), () => D.soldierSvg(k, f % 2));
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
      out.push([`pine-${p}-${v}`, () => D.pineTree(v, p)]);
      out.push([`round-${p}-${v}`, () => D.roundTree(v, p)]);
    }
    out.push([`core-${p}`, () => D.coreShrine(p)]);
  }
  for (let v = 0; v < 3; v++) {
    out.push([`bush-${v}`, () => D.bush(v)]);
    out.push([`rock-${v}`, () => D.rock(v)]);
    out.push([`redRock-${v}`, () => D.redRock(v)]);
    out.push([`flowers-${v}`, () => D.flowers(v)]);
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
  for (const [k, fn] of Object.entries(single)) out.push([k, fn]);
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
    const results = await Promise.all(slice.map(([, fn]) => rasterize(fn(), scale)));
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

export { TOWER_W, TOWER_H, ANIM_FRAMES };
