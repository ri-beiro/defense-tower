import * as D from '../../game/rendering/art/decor';
import { svgUrl } from '../../game/rendering/art/svg';
import { towerSvg } from '../../game/rendering/art/towers';
import { enemySvg } from '../../game/rendering/art/enemies';
import { ART3D_KEYS, ENEMY_BOX, art3dUrl } from '../../game/rendering/art3d';

/**
 * Cenas ilustradas da interface (menu e mapa-múndi) compostas com a mesma arte
 * vetorial original usada na batalha.
 */

const cache = new Map<string, string>();
function url(key: string, make: () => string) {
  let u = cache.get(key);
  if (!u) {
    u = svgUrl(make());
    cache.set(key, u);
  }
  return u;
}

function sizeOf(s: string) {
  const m = /width="([\d.]+)" height="([\d.]+)"/.exec(s);
  return m ? { w: parseFloat(m[1]), h: parseFloat(m[2]) } : { w: 64, h: 64 };
}

/** Posiciona um sprite 3D pré-renderizado pela âncora (x = centro, y = pé). */
function place3d(key: string, w: number, h: number, foot: number, x: number, y: number, scale = 1, extra = '') {
  return `<image href="${art3dUrl(key)}" x="${x - (w * scale) / 2}" y="${y - (h - foot) * scale}" width="${w * scale}" height="${h * scale}" ${extra}/>`;
}

/** Torre: sprite 3D quando existir, senão a arte vetorial. */
function placeTower(id: Parameters<typeof towerSvg>[0], tier: number, spec: number, x: number, y: number, scale: number) {
  const key = `tower-${id}-${tier}-${spec}`;
  return ART3D_KEYS.has(key) ? place3d(key, 120, 160, 20, x, y, scale) : place(`t-${id}`, () => towerSvg(id, tier, spec), x, y, scale);
}

/** Posiciona um SVG pela base (x = centro, y = pé). */
function place(key: string, make: () => string, x: number, y: number, scale = 1, extra = '') {
  const s = make();
  const { w, h } = sizeOf(s);
  return `<image href="${url(key, () => s)}" x="${x - (w * scale) / 2}" y="${y - h * scale}" width="${w * scale}" height="${h * scale}" ${extra}/>`;
}

function rng(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function ridge(r: () => number, baseY: number, amp: number, step: number, w = 1600) {
  let d = `M0 900 L0 ${baseY}`;
  for (let x = 0; x <= w; x += step) d += ` L${x} ${baseY - r() * amp}`;
  return d + ` L${w} 900 Z`;
}

export function menuScene(): string {
  const r = rng(7);
  let stars = '';
  for (let i = 0; i < 90; i++) {
    const x = r() * 1600;
    const y = r() * 420;
    const s = 0.6 + r() * 1.6;
    stars += `<circle class="twinkle" style="animation-delay:${(r() * 4).toFixed(2)}s" cx="${x.toFixed(0)}" cy="${y.toFixed(0)}" r="${s.toFixed(1)}" fill="#fff6dc" opacity="${(0.3 + r() * 0.6).toFixed(2)}"/>`;
  }
  let trees = '';
  for (let i = 0; i < 26; i++) {
    const x = (i / 25) * 1700 - 50 + (r() - 0.5) * 50;
    if (x > 560 && x < 1040) continue;
    const y = 880 + r() * 40;
    trees += place(`pine-f-${i % 4}`, () => D.pineTree(i % 4, 'forest'), x, y, 1.6 + r() * 0.8, 'class="sway"');
  }
  let mid = '';
  for (let i = 0; i < 14; i++) {
    const x = 120 + r() * 1360;
    if (x > 600 && x < 1000) continue;
    mid += place(`round-f-${i % 3}`, () => D.roundTree(i % 3, 'forest'), x, 760 + r() * 40, 1 + r() * 0.4);
  }
  let motes = '';
  for (let i = 0; i < 40; i++) {
    motes += `<circle class="mote" style="animation-delay:${(-r() * 12).toFixed(2)}s;animation-duration:${(9 + r() * 8).toFixed(1)}s" cx="${(r() * 1600).toFixed(0)}" cy="${(600 + r() * 300).toFixed(0)}" r="${(1.5 + r() * 2.5).toFixed(1)}" fill="${r() > 0.5 ? '#ffe38a' : '#c9b6ff'}"/>`;
  }
  const islands = [
    place('isl', D.floatIsland, 230, 330, 1.4, 'class="bob"'),
    place('isl', D.floatIsland, 1380, 290, 1.1, 'class="bob bob2"'),
    place('isl', D.floatIsland, 1180, 420, 0.7, 'class="bob bob3"'),
  ].join('');
  const towers =
    placeTower('arcane', 3, 0, 330, 790, 1.6) +
    placeTower('archer', 3, -1, 1290, 795, 1.55) +
    placeTower('obelisk', 3, 1, 180, 840, 1.3) +
    placeTower('ballista', 2, -1, 1440, 840, 1.35);
  const core = place('core-sky', () => D.coreShrine('sky'), 800, 860, 1.6);
  const vb = ENEMY_BOX.voidColossus;
  const colossus = ART3D_KEYS.has('enemy-voidColossus-w0')
    ? place3d('enemy-voidColossus-w0', vb[0], vb[1], vb[2], 800, 360, 1.25, 'class="rift-boss" opacity="0.3"')
    : place('boss-v', () => enemySvg('voidColossus', 0), 800, 330, 1.25, 'class="rift-boss" opacity="0.3"');
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
<defs>
<linearGradient id="msky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#0b0820"/><stop offset="0.45" stop-color="#2a1a4a"/><stop offset="0.75" stop-color="#7a3d5c"/><stop offset="1" stop-color="#e0915a"/></linearGradient>
<radialGradient id="mrift" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#f4e0ff" stop-opacity="0.95"/><stop offset="0.25" stop-color="#b47cff" stop-opacity="0.8"/><stop offset="0.6" stop-color="#5a2ab0" stop-opacity="0.35"/><stop offset="1" stop-color="#2a0f5a" stop-opacity="0"/></radialGradient>
<radialGradient id="mglow" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#9ff0ff" stop-opacity="0.7"/><stop offset="1" stop-color="#9ff0ff" stop-opacity="0"/></radialGradient>
<radialGradient id="mshade" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#0c0a14" stop-opacity="0.55"/><stop offset="1" stop-color="#0c0a14" stop-opacity="0"/></radialGradient>
<linearGradient id="mfog" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#2a1a3a" stop-opacity="0"/><stop offset="1" stop-color="#140c1e" stop-opacity="0.9"/></linearGradient>
</defs>
<rect width="1600" height="900" fill="url(#msky)"/>
${stars}
<g class="rift"><ellipse cx="800" cy="260" rx="330" ry="210" fill="url(#mrift)"/>
<g class="rift-spin" style="transform-origin:800px 260px"><path d="M800 120 C900 150 950 230 920 300 C890 360 780 380 720 330 C660 280 690 200 760 190 C830 180 860 250 820 280" fill="none" stroke="#e7d2ff" stroke-width="5" opacity="0.7"/>
<path d="M800 400 C700 370 650 290 680 220 C710 160 820 140 880 190" fill="none" stroke="#c39bff" stroke-width="4" opacity="0.6"/></g></g>
${colossus}
<path d="${ridge(r, 560, 120, 80)}" fill="#3a2550" opacity="0.85"/>
${islands}
<path d="${ridge(r, 650, 90, 60)}" fill="#2a1c3c"/>
<path d="M0 900 L0 760 C300 700 520 690 800 700 C1080 690 1300 700 1600 760 L1600 900 Z" fill="#1c2a2a"/>
<ellipse cx="800" cy="660" rx="280" ry="140" fill="url(#mglow)" class="pulse"/>
${mid}
${core}
${towers}
<path d="M0 900 L0 820 C400 790 1200 790 1600 820 L1600 900 Z" fill="#132020"/>
${trees}
<rect y="600" width="1600" height="300" fill="url(#mfog)"/>
<ellipse cx="800" cy="560" rx="420" ry="330" fill="url(#mshade)"/>
${motes}
</svg>`;
}

export interface WorldNode {
  mapId: string;
  x: number;
  y: number;
}

/** O conteúdo do mapa é deslocado para a esquerda para liberar espaço ao painel lateral. */
const WT = { x: -60, y: 40, s: 0.86 };
const wt = (x: number, y: number) => ({ x: WT.x + x * WT.s, y: WT.y + y * WT.s });

export const WORLD_NODES: WorldNode[] = [
  { mapId: 'amber-grove', ...wt(300, 640) },
  { mapId: 'crimson-gorge', ...wt(820, 500) },
  { mapId: 'celestial-ruins', ...wt(1310, 270) },
];

export function worldScene(): string {
  const r = rng(21);
  let forest = '';
  for (let i = 0; i < 46; i++) {
    const x = 20 + r() * 560;
    const y = 520 + r() * 360;
    if (Math.hypot(x - 300, y - 640) < 90) continue;
    forest += place(`wpine-${i % 4}`, () => D.pineTree(i % 4, 'forest'), x, y, 0.7 + r() * 0.3);
  }
  let canyon = '';
  for (let i = 0; i < 9; i++) {
    const x = 560 + r() * 520;
    const y = 360 + r() * 400;
    if (Math.hypot(x - 820, y - 500) < 110) continue;
    canyon += place('wmesa', D.mesa, x, y, 0.6 + r() * 0.35);
  }
  for (let i = 0; i < 8; i++) {
    const x = 600 + r() * 460;
    const y = 640 + r() * 220;
    canyon += place(`wred-${i % 3}`, () => D.redRock(i % 3), x, y, 1);
  }
  let sky = '';
  const isl = [
    [1120, 220, 0.9],
    [1460, 160, 0.8],
    [1500, 420, 0.75],
    [1080, 410, 0.6],
    [1310, 330, 1.5],
  ];
  isl.forEach(([x, y, s], i) => (sky += place('wisl', D.floatIsland, x, y, s, `class="bob${i % 3 ? ' bob' + (i % 3 + 1) : ''}"`)));
  let clouds = '';
  for (let i = 0; i < 7; i++) clouds += place('wcloud', D.cloud, 1000 + r() * 600, 80 + r() * 500, 0.9 + r() * 0.8, 'class="drift" opacity="0.75"');
  let seaWaves = '';
  for (let i = 0; i < 70; i++) {
    const x = r() * 1600;
    const y = r() * 900;
    const w = 14 + r() * 16;
    seaWaves += `<path d="M${x.toFixed(0)} ${y.toFixed(0)} q${(w / 2).toFixed(0)} -7 ${w.toFixed(0)} 0 t${w.toFixed(0)} 0"/>`;
  }
  const route = 'M300 640 C420 600 520 640 600 600 C700 550 740 520 820 500 C930 470 980 420 1060 380 C1140 340 1220 300 1310 270';
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900" preserveAspectRatio="xMidYMid slice">
<defs>
<linearGradient id="wsea" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#173040"/><stop offset="1" stop-color="#0c1a28"/></linearGradient>
<radialGradient id="wforest" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#4f8f3a"/><stop offset="0.8" stop-color="#2f5f2a"/><stop offset="1" stop-color="#2f5f2a" stop-opacity="0"/></radialGradient>
<radialGradient id="wcanyon" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#c0673a"/><stop offset="0.8" stop-color="#7a3324"/><stop offset="1" stop-color="#7a3324" stop-opacity="0"/></radialGradient>
<radialGradient id="wsky" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#bfe2ff"/><stop offset="0.7" stop-color="#6a8fd8"/><stop offset="1" stop-color="#3a3f8a" stop-opacity="0"/></radialGradient>
<radialGradient id="wrift" cx="0.5" cy="0.5" r="0.5"><stop offset="0" stop-color="#e9d6ff"/><stop offset="0.35" stop-color="#9d63ff" stop-opacity="0.8"/><stop offset="1" stop-color="#3a1070" stop-opacity="0"/></radialGradient>
<radialGradient id="wvig" cx="0.5" cy="0.5" r="0.75"><stop offset="0.55" stop-color="#05080e" stop-opacity="0"/><stop offset="1" stop-color="#05080e" stop-opacity="0.7"/></radialGradient>
<filter id="wblur"><feGaussianBlur stdDeviation="18"/></filter>
</defs>
<rect width="1600" height="900" fill="url(#wsea)"/>
<g stroke="#4f8aa3" stroke-width="1" opacity="0.18">${Array.from({ length: 17 }, (_, i) => `<path d="M${i * 100} 0 V900"/>`).join('')}${Array.from({ length: 10 }, (_, i) => `<path d="M0 ${i * 100} H1600"/>`).join('')}</g>
<g fill="none" stroke="#8cc4d8" stroke-width="2" stroke-linecap="round" opacity="0.28">${seaWaves}</g>
<g transform="translate(150 190)" opacity="0.75">
<circle r="62" fill="none" stroke="#c9a85a" stroke-width="1.5" opacity="0.6"/>
<circle r="50" fill="none" stroke="#c9a85a" stroke-width="1" stroke-dasharray="2 5" opacity="0.6"/>
<path d="M0 -76 L9 -9 L0 0 L-9 -9 Z M0 76 L-9 9 L0 0 L9 9 Z" fill="#e8c25a" stroke="#3a2508" stroke-width="1.2"/>
<path d="M-76 0 L-9 -9 L0 0 L-9 9 Z M76 0 L9 9 L0 0 L9 -9 Z" fill="#a37a24" stroke="#3a2508" stroke-width="1.2"/>
<path d="M0 -76 L9 -9 L0 0 Z M0 76 L-9 9 L0 0 Z M-76 0 L-9 9 L0 0 Z M76 0 L9 -9 L0 0 Z" fill="#fff0b0" opacity="0.55"/>
<text y="-84" text-anchor="middle" font-family="Cinzel, serif" font-weight="700" font-size="20" fill="#e8c25a">N</text>
</g>
<g transform="translate(${WT.x} ${WT.y}) scale(${WT.s})">
<g opacity="0.25" stroke="#7fb3c8" stroke-width="2" fill="none">${Array.from({ length: 14 }, (_, i) => `<path d="M${-50 + i * 130} ${820 - (i % 3) * 20} q30 -10 60 0 t60 0"/>`).join('')}</g>
<ellipse cx="300" cy="680" rx="360" ry="260" fill="url(#wforest)" filter="url(#wblur)"/>
<ellipse cx="820" cy="560" rx="340" ry="280" fill="url(#wcanyon)" filter="url(#wblur)"/>
<ellipse cx="1320" cy="300" rx="360" ry="260" fill="url(#wsky)" filter="url(#wblur)" opacity="0.8"/>
<path d="M120 560 C200 480 420 470 560 520 C640 560 600 700 560 800 C450 880 220 880 120 820 C60 760 60 620 120 560 Z" fill="#3f7a35" stroke="#1a1210" stroke-width="4"/>
<path d="M140 580 C260 510 400 510 520 545" fill="none" stroke="#6fae4f" stroke-width="6" opacity="0.6"/>
<path d="M250 860 C290 760 360 720 420 700 C480 680 520 620 560 600" fill="none" stroke="#4fa6c8" stroke-width="10" stroke-linecap="round" opacity="0.9"/>
<path d="M580 420 C680 340 900 330 1020 380 C1100 420 1100 560 1060 700 C960 820 720 840 620 760 C540 680 520 500 580 420 Z" fill="#9a4a2e" stroke="#1a1210" stroke-width="4"/>
<path d="M640 520 C720 560 820 560 900 620 C960 660 1000 700 1040 760" fill="none" stroke="#ff7a2a" stroke-width="8" opacity="0.8" class="pulse"/>
${forest}
${canyon}
${clouds}
${sky}
<ellipse cx="1500" cy="110" rx="160" ry="110" fill="url(#wrift)" class="pulse"/>
<path d="${route}" fill="none" stroke="#1a1210" stroke-width="10" stroke-linecap="round" opacity="0.5"/>
<path d="${route}" fill="none" stroke="#f4e6c0" stroke-width="5" stroke-dasharray="2 16" stroke-linecap="round"/>
</g>
<rect width="1600" height="900" fill="url(#wvig)" pointer-events="none"/>
</svg>`;
}
