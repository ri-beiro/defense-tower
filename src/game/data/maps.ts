import type { MapDef, SpawnGroup, WaveDef } from '../core/types';

/** Mundo lógico: 1600 x 900 unidades. */
export const WORLD_W = 1600;
export const WORLD_H = 900;

const g = (enemy: SpawnGroup['enemy'], count: number, interval: number, delay = 0, path = 0, elite = false): SpawnGroup => ({ enemy, count, interval, delay, path, elite });
const w = (danger: number, reward: number, groups: SpawnGroup[], extra: Partial<WaveDef> = {}): WaveDef => ({ danger, reward, groups, ...extra });

// ───────────────────────── Região 1 — Bosque de Âmbar ─────────────────────────
const amberGrove: MapDef = {
  id: 'amber-grove',
  index: 0,
  name: 'Clareira do Rio Âmbar',
  region: 'Bosque de Âmbar',
  theme: 'forest',
  description: 'Uma trilha antiga cruza o rio e as ruínas élficas até o Núcleo da Clareira.',
  startGold: 400,
  startLives: 20,
  hpScale: 1,
  core: { x: 1530, y: 690 },
  paths: [
    {
      points: [
        { x: -60, y: 210 }, { x: 180, y: 205 }, { x: 330, y: 240 }, { x: 410, y: 330 }, { x: 410, y: 460 },
        { x: 340, y: 570 }, { x: 350, y: 690 }, { x: 470, y: 770 }, { x: 640, y: 770 }, { x: 760, y: 690 },
        { x: 790, y: 540 }, { x: 760, y: 400 }, { x: 800, y: 260 }, { x: 930, y: 180 }, { x: 1080, y: 190 },
        { x: 1180, y: 270 }, { x: 1210, y: 410 }, { x: 1160, y: 540 }, { x: 1190, y: 660 }, { x: 1310, y: 720 },
        { x: 1450, y: 700 }, { x: 1530, y: 690 },
      ],
    },
  ],
  slots: [
    { x: 250, y: 300 }, { x: 510, y: 380 }, { x: 250, y: 470 }, { x: 460, y: 600 }, { x: 240, y: 660 },
    { x: 560, y: 680 }, { x: 560, y: 850 }, { x: 670, y: 500 }, { x: 880, y: 430 }, { x: 660, y: 300 },
    { x: 900, y: 290 }, { x: 1010, y: 90 }, { x: 1050, y: 330 }, { x: 1300, y: 380 }, { x: 1060, y: 590 },
    { x: 1290, y: 580 }, { x: 1300, y: 830 },
  ],
  water: [
    [
      { x: 560, y: -40 }, { x: 640, y: -40 }, { x: 650, y: 120 }, { x: 610, y: 260 }, { x: 600, y: 420 },
      { x: 640, y: 560 }, { x: 700, y: 700 }, { x: 680, y: 940 }, { x: 580, y: 940 }, { x: 600, y: 720 },
      { x: 540, y: 560 }, { x: 520, y: 420 }, { x: 530, y: 250 }, { x: 570, y: 110 },
    ],
  ],
  bridges: [{ x: 612, y: 770, angle: 0, length: 170 }],
  decor: [
    { kind: 'ruinArch', x: 1000, y: 470, scale: 1.1 },
    { kind: 'ruinPillar', x: 120, y: 380 }, { kind: 'ruinPillar', x: 150, y: 560, scale: 0.8 },
    { kind: 'bigTree', x: 80, y: 90, scale: 1.2 }, { kind: 'bigTree', x: 1420, y: 120, scale: 1.3 },
    { kind: 'bigTree', x: 1500, y: 420, scale: 1.1 }, { kind: 'bigTree', x: 90, y: 820, scale: 1.2 },
    { kind: 'bigTree', x: 940, y: 820, scale: 1.1 }, { kind: 'statue', x: 1390, y: 560 },
    { kind: 'mossRock', x: 470, y: 160, scale: 1.2 }, { kind: 'mossRock', x: 840, y: 830 },
    { kind: 'mossRock', x: 1370, y: 260 }, { kind: 'crystal', x: 1110, y: 90, scale: 0.8 },
    { kind: 'mushrooms', x: 300, y: 830 }, { kind: 'mushrooms', x: 990, y: 680 },
  ],
  bossId: 'rootMother',
  availableTowers: ['archer', 'bombard', 'arcane', 'barracks'],
  unlocksTowers: ['frost', 'druid', 'tesla'],
  waves: [
    w(1, 50, [g('raider', 6, 1.7)], { note: 'Saqueadores exploram a trilha.' }),
    w(1, 55, [g('raider', 9, 1.25), g('raider', 3, 0.8, 13)]),
    w(2, 60, [g('runner', 8, 0.9), g('raider', 5, 1.4, 6)], { note: 'Corredores! Rápidos e frágeis.' }),
    w(2, 65, [g('raider', 6, 1.3), g('brute', 2, 5, 4)], { note: 'Brutamontes: muita armadura física.' }),
    w(3, 70, [g('raider', 8, 1), g('runner', 6, 0.8, 5), g('brute', 2, 4, 10)]),
    w(3, 75, [g('larva', 18, 0.35), g('runeguard', 3, 3, 6)], { note: 'Enxame de larvas e Escudeiros Rúnicos.' }),
    w(2, 160, [g('raider', 8, 1.2)], { bonusWave: true, note: 'Calmaria: recompensa extra!' }),
    w(4, 90, [g('raider', 10, 0.9), g('shaman', 2, 6, 4), g('brute', 3, 4, 8)], { note: 'Xamãs curam os aliados. Elimine-os primeiro.' }),
    w(5, 110, [g('raider', 8, 0.8, 0, 0, true), g('runeguard', 4, 2.5, 4), g('brute', 3, 4, 9, 0, true)], { note: 'Elites: mais vida e resistência.' }),
    w(5, 0, [g('rootMother', 1, 1, 6), g('larva', 14, 0.4), g('raider', 8, 1.6, 10)], { note: 'A Mãe das Raízes desperta!' }),
  ],
};

// ───────────────────────── Região 2 — Desfiladeiro Rubro ─────────────────────────
const crimsonGorge: MapDef = {
  id: 'crimson-gorge',
  index: 1,
  name: 'Passagem do Desfiladeiro',
  region: 'Desfiladeiro Rubro',
  theme: 'canyon',
  description: 'Duas trilhas descem dos cânions e se encontram na ponte de pedra sobre o abismo de lava.',
  startGold: 500,
  startLives: 20,
  hpScale: 1.32,
  core: { x: 1540, y: 170 },
  paths: [
    {
      points: [
        { x: -60, y: 170 }, { x: 200, y: 170 }, { x: 340, y: 230 }, { x: 470, y: 320 }, { x: 620, y: 420 },
        { x: 800, y: 450 }, { x: 930, y: 560 }, { x: 970, y: 710 }, { x: 1120, y: 780 }, { x: 1280, y: 720 },
        { x: 1340, y: 560 }, { x: 1300, y: 400 }, { x: 1330, y: 260 }, { x: 1440, y: 180 }, { x: 1540, y: 170 },
      ],
    },
    {
      points: [
        { x: -60, y: 760 }, { x: 200, y: 750 }, { x: 360, y: 660 }, { x: 500, y: 520 }, { x: 620, y: 420 },
        { x: 800, y: 450 }, { x: 930, y: 560 }, { x: 970, y: 710 }, { x: 1120, y: 780 }, { x: 1280, y: 720 },
        { x: 1340, y: 560 }, { x: 1300, y: 400 }, { x: 1330, y: 260 }, { x: 1440, y: 180 }, { x: 1540, y: 170 },
      ],
    },
  ],
  slots: [
    { x: 270, y: 290 }, { x: 160, y: 640 }, { x: 330, y: 470 }, { x: 470, y: 220 }, { x: 540, y: 640 },
    { x: 640, y: 320 }, { x: 720, y: 550 }, { x: 860, y: 350 }, { x: 830, y: 660 }, { x: 1060, y: 640 },
    { x: 1080, y: 880 }, { x: 1210, y: 590 }, { x: 1440, y: 650 }, { x: 1180, y: 380 }, { x: 1430, y: 400 },
    { x: 1200, y: 190 }, { x: 1410, y: 70 },
  ],
  water: [
    [
      { x: 1040, y: -40 }, { x: 1150, y: -40 }, { x: 1170, y: 160 }, { x: 1120, y: 300 }, { x: 1080, y: 450 },
      { x: 1020, y: 470 }, { x: 990, y: 330 }, { x: 1020, y: 160 },
    ],
  ],
  bridges: [{ x: 1355, y: 480, angle: 90, length: 150 }],
  decor: [
    { kind: 'mesa', x: 110, y: 450, scale: 1.2 }, { kind: 'mesa', x: 1520, y: 820, scale: 1.3 },
    { kind: 'mesa', x: 640, y: 90, scale: 1.1 }, { kind: 'volcano', x: 860, y: 70, scale: 1.4 },
    { kind: 'deadTree', x: 410, y: 820 }, { kind: 'deadTree', x: 760, y: 820, scale: 1.1 },
    { kind: 'deadTree', x: 1530, y: 520 }, { kind: 'redRock', x: 560, y: 790 }, { kind: 'redRock', x: 1000, y: 260 },
    { kind: 'redRock', x: 230, y: 70 }, { kind: 'skull', x: 1170, y: 470 }, { kind: 'brazier', x: 1460, y: 280 },
    { kind: 'brazier', x: 1460, y: 60 }, { kind: 'crystal', x: 30, y: 300, scale: 0.7 },
  ],
  bossId: 'ashWorm',
  availableTowers: ['archer', 'bombard', 'arcane', 'barracks', 'frost', 'druid', 'tesla'],
  unlocksTowers: ['ballista', 'obelisk'],
  waves: [
    w(1, 60, [g('raider', 8, 1.3, 0, 0), g('raider', 6, 1.5, 3, 1)]),
    w(2, 65, [g('runner', 10, 0.75, 0, 1), g('raider', 6, 1.2, 5, 0)]),
    w(2, 70, [g('runner', 12, 0.6, 0, 0), g('larva', 14, 0.35, 6, 1)], { note: 'Velocidade nas duas trilhas.' }),
    w(3, 80, [g('brute', 4, 3.5, 0, 0), g('runeguard', 4, 2.5, 2, 1), g('raider', 6, 1, 8, 1)]),
    w(3, 85, [g('specter', 6, 2, 0, 0), g('raider', 10, 0.9, 3, 1)], { note: 'Espectros voadores: Guardiões e Bombardas não os atingem.' }),
    w(4, 95, [g('saboteur', 4, 3, 2, 0), g('brute', 2, 5, 0, 1), g('raider', 10, 0.8, 4, 1)], { note: 'Sabotadores desativam torres!' }),
    w(2, 190, [g('larva', 24, 0.3, 0, 0), g('larva', 12, 0.3, 4, 1)], { bonusWave: true, note: 'Enxame dócil — recompensa extra.' }),
    w(4, 110, [g('shaman', 3, 4, 2, 0), g('brute', 4, 3, 0, 1), g('shatterer', 3, 4, 6, 0), g('raider', 8, 0.8, 3, 1)]),
    w(5, 130, [g('brute', 4, 3, 0, 0, true), g('runeguard', 4, 2.5, 0, 1, true), g('specter', 8, 1.2, 6, 0), g('runner', 10, 0.5, 10, 1)], { note: 'Elites nas duas trilhas.' }),
    w(5, 0, [g('ashWorm', 1, 1, 5, 0), g('burrower', 4, 3, 0, 1), g('larva', 16, 0.35, 10, 0), g('raider', 10, 0.9, 14, 1)], { note: 'O Verme das Cinzas emerge!' }),
  ],
};

// ───────────────────────── Região 3 — Ruínas Celestes ─────────────────────────
const celestialRuins: MapDef = {
  id: 'celestial-ruins',
  index: 2,
  name: 'Santuário das Ilhas Flutuantes',
  region: 'Ruínas Celestes',
  theme: 'sky',
  description: 'Pontes etéreas ligam ilhas flutuantes. O Vazio ataca por duas frentes rumo ao Santuário.',
  startGold: 600,
  startLives: 20,
  hpScale: 1.3,
  core: { x: 110, y: 560 },
  paths: [
    {
      points: [
        { x: 1660, y: 150 }, { x: 1400, y: 150 }, { x: 1270, y: 240 }, { x: 1290, y: 380 }, { x: 1150, y: 480 },
        { x: 960, y: 440 }, { x: 800, y: 330 }, { x: 640, y: 290 }, { x: 510, y: 360 }, { x: 470, y: 500 },
        { x: 360, y: 580 }, { x: 230, y: 570 }, { x: 110, y: 560 },
      ],
    },
    {
      points: [
        { x: 1660, y: 770 }, { x: 1430, y: 780 }, { x: 1250, y: 700 }, { x: 1200, y: 560 }, { x: 1150, y: 480 },
        { x: 960, y: 440 }, { x: 800, y: 330 }, { x: 640, y: 290 }, { x: 510, y: 360 }, { x: 470, y: 500 },
        { x: 360, y: 580 }, { x: 230, y: 570 }, { x: 110, y: 560 },
      ],
    },
  ],
  slots: [
    { x: 1460, y: 250 }, { x: 1170, y: 170 }, { x: 1390, y: 420 }, { x: 1380, y: 660 }, { x: 1110, y: 640 },
    { x: 1060, y: 340 }, { x: 900, y: 560 }, { x: 860, y: 210 }, { x: 700, y: 430 }, { x: 600, y: 170 },
    { x: 380, y: 400 }, { x: 590, y: 560 }, { x: 420, y: 720 }, { x: 260, y: 450 }, { x: 250, y: 690 },
    { x: 1290, y: 840 }, { x: 980, y: 760 },
  ],
  bridges: [
    { x: 1215, y: 620, angle: 70, length: 130 },
    { x: 720, y: 305, angle: 15, length: 140 },
  ],
  decor: [
    { kind: 'floatIsland', x: 160, y: 140, scale: 1.2 }, { kind: 'floatIsland', x: 760, y: 820, scale: 0.9 },
    { kind: 'floatIsland', x: 1540, y: 470, scale: 0.8 }, { kind: 'crystal', x: 980, y: 140, scale: 1.3 },
    { kind: 'crystal', x: 300, y: 300, scale: 1.1 }, { kind: 'crystal', x: 1560, y: 600 },
    { kind: 'skyPillar', x: 560, y: 650 }, { kind: 'skyPillar', x: 1480, y: 860, scale: 0.9 },
    { kind: 'skyPillar', x: 840, y: 90 }, { kind: 'ruinArch', x: 1000, y: 610, scale: 0.9 },
    { kind: 'statue', x: 640, y: 420, scale: 0.9 }, { kind: 'runeStone', x: 1320, y: 520 },
    { kind: 'runeStone', x: 140, y: 790 },
  ],
  bossId: 'voidColossus',
  availableTowers: ['archer', 'bombard', 'arcane', 'barracks', 'frost', 'druid', 'tesla', 'ballista', 'obelisk'],
  unlocksTowers: [],
  waves: [
    w(2, 70, [g('raider', 10, 1, 0, 0), g('runner', 8, 0.7, 4, 1)]),
    w(2, 75, [g('burrower', 5, 2.5, 0, 1), g('raider', 8, 1, 2, 0)], { note: 'Escavadores surgem sob o solo.' }),
    w(3, 85, [g('specter', 10, 1.2, 0, 0), g('runner', 12, 0.5, 4, 1)]),
    w(3, 90, [g('shatterer', 5, 2.6, 0, 1), g('brute', 3, 4, 3, 0)]),
    w(4, 100, [g('saboteur', 5, 2.5, 0, 0), g('runeguard', 5, 2, 2, 1), g('shaman', 2, 6, 6, 0)]),
    w(4, 110, [g('burrower', 6, 2, 0, 0), g('specter', 8, 1.2, 3, 1), g('larva', 24, 0.28, 6, 0)]),
    w(2, 220, [g('raider', 14, 0.8, 0, 1)], { bonusWave: true, note: 'Calmaria antes da tempestade.' }),
    w(5, 130, [g('shaman', 4, 3, 2, 0), g('shatterer', 5, 2.5, 0, 1), g('brute', 5, 2.5, 6, 0), g('saboteur', 3, 3, 8, 1)]),
    w(5, 150, [g('brute', 5, 2.5, 0, 0, true), g('runeguard', 5, 2.5, 0, 1, true), g('specter', 8, 1, 6, 0), g('shatterer', 4, 3, 9, 1, true)], { note: 'A elite do Vazio avança.' }),
    w(5, 0, [g('voidColossus', 1, 1, 6, 0), g('specter', 8, 1.5, 0, 1), g('brute', 4, 3, 12, 1), g('shaman', 2, 5, 16, 0)], { note: 'O Colosso do Vazio atravessa a Fenda!' }),
  ],
};

export const MAPS: MapDef[] = [amberGrove, crimsonGorge, celestialRuins];

export function getMap(id: string): MapDef {
  const m = MAPS.find((x) => x.id === id);
  if (!m) throw new Error(`Mapa desconhecido: ${id}`);
  return m;
}
