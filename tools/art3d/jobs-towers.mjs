// Torres e torretas (sprites 3D pré-renderizados).
const OUT = process.env.OUT || 'out/art3d';
const PX = 3;
const RTS = 'real_time_strategy_pack/';
const MOD = 'modular_medieval_buildings_pack/';
const RPG = 'rpg_items_pack/';

const ice = [['LightRock', '#a9d6ee'], ['DarkRock', '#4f8fbf'], ['Black', '#16304a'], ['Celing', '#3f8fd0']];
const slate = [['LightRock', '#4a505c'], ['DarkRock', '#2a2e38'], ['Black', '#0e1016'], ['Celing', '#b8862f']];
const marble = [['LightRock', '#e2d6b4'], ['DarkRock', '#b8862f'], ['Black', '#4a3518'], ['Celing', '#e0a92a']];
const stone = [['LightRock', '#948a78'], ['DarkRock', '#5e574c'], ['Black', '#221e1a'], ['Celing', '#8b5a2b']];
const wood = [['LightWood', '#a8743f']];
const darkWood = [['LightWood', '#7a5230']];

const W = (n) => ({ fitW: n });
/** [arquivo, altura lógica, opções] por variante: t0,t1,t2,t3,s0,s1 */
const T = {
  archer: [
    [RTS + 'WatchTower_FirstAge_Level1.glb', 82, W(70)],
    [RTS + 'WatchTower_FirstAge_Level2.glb', 94, W(72)],
    [RTS + 'WatchTower_FirstAge_Level3.glb', 104, W(76)],
    [RTS + 'WatchTower_SecondAge_Level2.glb', 108, W(80)],
    [RTS + 'WatchTower_SecondAge_Level3.glb', 116, { ...W(86), recolor: [['^Main$', '#e9b949']] }],
    [RTS + 'WatchTower_SecondAge_Level1.glb', 112, { ...W(86), recolor: [['^Main$', '#59c96b']] }],
  ],
  bombard: [
    [RTS + 'TowerHouse_FirstAge.glb', 66, W(88)],
    [RTS + 'TowerHouse_FirstAge.glb', 72, { ...W(92), recolor: [['^Main$', '#e0783a']] }],
    [RTS + 'TowerHouse_SecondAge.glb', 76, W(96)],
    [RTS + 'TowerHouse_SecondAge.glb', 82, { ...W(100), recolor: [['^Main$', '#e0783a']] }],
    [RTS + 'TowerHouse_SecondAge.glb', 86, { ...W(104), recolor: [['^Main$', '#ff7a2f']], emissive: [['^Main$', '#ff5a1f', 0.35]] }],
    [RTS + 'TowerHouse_SecondAge.glb', 86, { ...W(104), recolor: [['^Main$', '#9aa3b5'], ['Stone', '#6e737d']] }],
  ],
  arcane: [
    [RTS + 'Temple_SecondAge_Level1.glb', 86, { ...W(70), recolor: [['^Main$', '#7d63d8']] }],
    [RTS + 'Temple_SecondAge_Level2.glb', 98, { ...W(76), recolor: [['^Main$', '#7d63d8']] }],
    [RTS + 'Temple_SecondAge_Level2.glb', 106, { ...W(80), recolor: [['^Main$', '#8a6cff']] }],
    [RTS + 'Temple_SecondAge_Level3.glb', 112, { ...W(86), recolor: [['^Main$', '#8a6cff']] }],
    [RTS + 'Temple_SecondAge_Level3.glb', 118, { ...W(90), recolor: [['^Main$', '#c77dff']], emissive: [['^Main$', '#8a3cff', 0.25]] }],
    [RTS + 'Temple_SecondAge_Level3.glb', 118, { ...W(90), recolor: [['^Main$', '#ff4fa3']], emissive: [['^Main$', '#ff2f83', 0.25]] }],
  ],
  frost: [
    [MOD + 'SmallTower.glb', 70, { recolor: ice, widen: 1.7 }],
    [MOD + 'SmallTower.glb', 82, { recolor: ice, widen: 1.85 }],
    [MOD + 'LargeTower.glb', 96, { recolor: ice, widen: 1.6 }],
    [MOD + 'LargeTower.glb', 104, { recolor: ice, widen: 1.75 }],
    [MOD + 'LargeTower.glb', 110, { recolor: [...ice.slice(0, 2), ['Black', '#0f3a52'], ['Celing', '#9be8ff']], widen: 1.85, emissive: [['Black', '#4ad0ff', 0.35]] }],
    [MOD + 'LargeTower.glb', 110, { recolor: [['LightRock', '#d6e2ff'], ['DarkRock', '#5f7dd6'], ['Black', '#1a2560'], ['Celing', '#5f8dff']], widen: 1.85, emissive: [['Black', '#5f8dff', 0.35]] }],
  ],
  druid: [
    [RTS + 'Temple_FirstAge_Level1.glb', 80, { ...W(78), recolor: [['^Main$', '#6fae2a']] }],
    [RTS + 'Temple_FirstAge_Level2.glb', 92, { ...W(80), recolor: [['^Main$', '#6fae2a']] }],
    [RTS + 'Temple_FirstAge_Level3.glb', 102, { ...W(82), recolor: [['^Main$', '#7fc23a']] }],
    [RTS + 'Temple_FirstAge_Level3.glb', 110, { ...W(86), recolor: [['^Main$', '#9bd23c'], ['^Wood$', '#5e4a2a']] }],
    [RTS + 'Temple_FirstAge_Level3.glb', 116, { ...W(90), recolor: [['^Main$', '#b6e85a'], ['^Wood$', '#5e4a2a']], emissive: [['^Main$', '#9bd23c', 0.3]] }],
    [RTS + 'Temple_FirstAge_Level3.glb', 116, { ...W(90), recolor: [['^Main$', '#3fa34d'], ['^Wood$', '#4a3a22'], ['Wood_Light', '#6e8a3a']] }],
  ],
  tesla: [
    [MOD + 'SmallSquareTowerBricks.glb', 72, { recolor: slate, widen: 1.5 }],
    [MOD + 'LargeSquareTowerBricks.glb', 86, { recolor: slate, widen: 1.55 }],
    [MOD + 'LargeSquareTowerBricks.glb', 96, { recolor: slate, widen: 1.6 }],
    [MOD + 'LargeSquareTowerBricks.glb', 104, { recolor: slate, widen: 1.7, emissive: [['Black', '#66e0ff', 0.45]] }],
    [MOD + 'LargeSquareTowerBricks.glb', 110, { recolor: [...slate.slice(0, 2), ['Black', '#3a2c00']], widen: 1.8, emissive: [['Black', '#ffe76a', 0.6]] }],
    [MOD + 'LargeSquareTowerBricks.glb', 110, { recolor: [...slate.slice(0, 2), ['Black', '#00303a']], widen: 1.8, emissive: [['Black', '#7fe3ff', 0.7]] }],
  ],
  barracks: [
    [RTS + 'Barracks_FirstAge_Level1.glb', 60, W(100)],
    [RTS + 'Barracks_FirstAge_Level2.glb', 70, W(104)],
    [RTS + 'Barracks_FirstAge_Level3.glb', 84, W(108)],
    [RTS + 'Barracks_SecondAge_Level2.glb', 90, W(110)],
    [RTS + 'Barracks_SecondAge_Level3.glb', 96, { ...W(112), recolor: [['^Main$', '#5d7fb8']] }],
    [RTS + 'Barracks_SecondAge_Level3.glb', 96, { ...W(112), recolor: [['^Main$', '#e05a4b']] }],
  ],
  ballista: [
    [MOD + 'Watchtower.glb', 66, { recolor: wood, widen: 1.5 }],
    [MOD + 'Watchtower.glb', 76, { recolor: darkWood, widen: 1.6 }],
    [MOD + 'SmallSquareTower.glb', 82, { recolor: stone, widen: 1.6 }],
    [MOD + 'LargeSquareTower.glb', 92, { recolor: stone, widen: 1.65 }],
    [MOD + 'LargeSquareTower.glb', 98, { recolor: [...stone.slice(0, 3), ['Celing', '#d4a373']], widen: 1.75 }],
    [MOD + 'LargeSquareTower.glb', 98, { recolor: [['LightRock', '#9a8f86'], ['DarkRock', '#5a3a34'], ['Black', '#2a1010'], ['Celing', '#e2483d']], widen: 1.75 }],
  ],
  obelisk: [
    [MOD + 'Simpletower.glb', 78, { recolor: marble, widen: 1.35 }],
    [MOD + 'SimpleTowerBricks.glb', 90, { recolor: marble, widen: 1.4 }],
    [MOD + 'PointyTower.glb', 100, { recolor: marble, widen: 1.3 }],
    [MOD + 'PointyTower.glb', 108, { recolor: marble, widen: 1.4, emissive: [['Black', '#ffd34a', 0.4]] }],
    [MOD + 'PointyTower.glb', 114, { recolor: [...marble.slice(0, 2), ['Black', '#0d3a52'], ['Celing', '#7ad7ff']], widen: 1.45, emissive: [['Black', '#7ad7ff', 0.6]] }],
    [MOD + 'PointyTower.glb', 114, { recolor: [...marble.slice(0, 2), ['Black', '#5a2a00'], ['Celing', '#ff9d2e']], widen: 1.45, emissive: [['Black', '#ff9d2e', 0.6]] }],
  ],
};
const VARIANTS = [[0, -1], [1, -1], [2, -1], [3, -1], [3, 0], [3, 1]];

const towerSpec = (file, norm, o) => ({
  parts: [{ file, norm, fitW: o.fitW, recolor: o.recolor, emissive: o.emissive, scaleV: o.widen ? [o.widen, 1, o.widen] : undefined }],
  w: 120, h: 160, ax: 60, ay: 140, px: PX, elev: 32, yaw: 38, fixedScale: PX, outline: 1.1, format: 'image/webp',
});

// torretas (apontando para a direita, pivô na origem)
const crystal = (file, color, emi, k = 1.2) => ({ parts: [{ file: RPG + file, norm: 26, center: true, recolor: [['.', color]], emissive: [['.', emi, k * 0.35]], env: 0.5 }], w: 64, h: 64, ax: 32, ay: 32, px: PX, elev: 20, yaw: 30, fixedScale: PX, outline: 0.8, format: 'image/webp' });
const turrets = {};
for (let t = 0; t <= 3; t++) for (const s of [-1, 0, 1]) {
  if (t < 3 && s >= 0) continue;
  const k = (id) => `turret-${id}-${t}-${s}`;
  const big = 1 + t * 0.06;
  turrets[k('arcane')] = crystal('Crystal1.glb', s === 1 ? '#ff2f8a' : s === 0 ? '#b04dff' : '#7a4dff', s === 1 ? '#ff2f83' : '#8a5cff', 0.9);
  turrets[k('frost')] = crystal('Crystal3.glb', s === 1 ? '#4f7dff' : '#4fc8ff', s === 1 ? '#5f8dff' : '#5fd0ff', 0.8);
  turrets[k('tesla')] = crystal('Crystal5.glb', s === 0 ? '#ffd83a' : '#3fd8ff', s === 0 ? '#ffe76a' : '#66e0ff', 1.1);
  turrets[k('obelisk')] = crystal('Crystal4.glb', s === 0 ? '#3ab8ff' : s === 1 ? '#ff7a1a' : '#ffc21a', s === 0 ? '#3ab0ff' : '#ff9a1a', 1.0);
  turrets[k('druid')] = crystal('Crystal3.glb', '#7fe02a', '#7fd22a', 1.1);
  for (const id of ['arcane', 'frost', 'tesla', 'obelisk', 'druid']) turrets[k(id)].parts[0].norm *= big;
  turrets[k('bombard')] = {
    parts: [{ file: 'platformer_game_pack/Cannon.glb', fitL: 46 + t * 3, center: true, hide: 'Wheels', rot: [0, 0, 0], recolor: s === 0 ? [['^Wood$', '#5a2a14']] : t >= 2 ? [['^Wood$', '#4a4f58']] : undefined }],
    w: 80, h: 64, ax: 22, ay: 32, px: PX, elev: 8, yaw: 0, fixedScale: PX, outline: 0.8, format: 'image/webp',
  };
  turrets[k('ballista')] = {
    parts: [
      { file: 'medieval_weapons_pack/' + (t >= 2 ? 'Bow_Golden.glb' : 'Bow_Wooden.glb'), fitL: 56, center: true, rot: [0, 0, 0] },
      { file: 'medieval_weapons_pack/Arrow.glb', fitL: 74, center: true, rot: [0, 90, 0], pos: [6, 0, 0] },
    ],
    w: 96, h: 64, ax: 44, ay: 32, px: PX, elev: 8, yaw: 0, fixedScale: PX, outline: 0.8, format: 'image/webp',
  };
}

export default function () {
  const jobs = [];
  for (const [id, list] of Object.entries(T)) {
    VARIANTS.forEach(([t, s], i) => {
      const [file, norm, o] = list[i];
      const key = `tower-${id}-${t}-${s}`;
      jobs.push({ key, out: `${OUT}/${key}.webp`, spec: towerSpec(file, norm, o) });
    });
  }
  for (const [key, spec] of Object.entries(turrets)) jobs.push({ key, out: `${OUT}/${key}.webp`, spec });
  if (process.env.ONLY) return jobs.filter((j) => new RegExp(process.env.ONLY).test(j.key));
  return jobs;
}
