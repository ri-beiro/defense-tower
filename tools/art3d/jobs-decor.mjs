// Cenário 3D: árvores, rochas, arbustos, ruínas e cristais (modelos CC0 de Quaternius).
// As chaves coincidem com as da arte vetorial, que vira apenas reserva.
const OUT = process.env.OUT || 'out/decor';
const PX = 3;
const N = 'nature_pack/';
const DG = 'modular_dungeon_1/';
const DP = 'modular_dungeon_pack/';
export const BOX = {};
const jobs = [];
function add(key, w, h, parts, extra = {}) {
  BOX[key] = [w, h];
  jobs.push({ key, meta: { w, h }, out: `${OUT}/${key}.webp`, spec: { parts, w, h, ax: w / 2, ay: Math.round(h * 0.97 * 10) / 10, px: PX, elev: 34, yaw: 0, outline: 0.8, outlineAlpha: 0.75, margin: 0.97, format: 'image/webp', ...extra } });
}
const m = (file, o = {}) => ({ file, norm: 10, rot: [0, o.ry ?? 25, 0], ...o });
const pal = { forest: ['PineTree_', 'CommonTree_'], canyon: ['PineTree_Autumn_', 'CommonTree_Autumn_'], sky: ['PineTree_Snow_', 'BirchTree_'] };
for (const [p, [pine, round]] of Object.entries(pal)) {
  for (let v = 0; v < 3; v++) {
    add(`pine-${p}-${v}`, 80, 100 + v * 8, [m(`${N}${pine}${v + 1}.glb`, { ry: 20 + v * 70 })]);
    add(`round-${p}-${v}`, 90, 110, [m(`${N}${round}${v + 1}.glb`, { ry: 30 + v * 80 })]);
  }
}
const bushes = ['Bush_1', 'Bush_2', 'BushBerries_1'];
for (let v = 0; v < 3; v++) {
  add(`bush-${v}`, 60, 40, [m(`${N}${bushes[v]}.glb`, { ry: v * 90 })]);
  add(`rock-${v}`, 64, 46, [m(`${N}Rock_${v + 1}.glb`, { ry: v * 60 })]);
  add(`redRock-${v}`, 64, 46, [m(`${N}Rock_${v + 4}.glb`, { ry: v * 60, tint: '#e8865e' })]);
  add(`flowers-${v}`, 48, 32, [m(v === 2 ? `${N}Plant_1.glb` : `${N}Flowers.glb`, { ry: v * 140 })], { outline: 0.5 });
}
add('bigTree', 170, 190, [m(`${N}CommonTree_1.glb`, { ry: 140 }), m(`${N}CommonTree_3.glb`, { norm: 7, pos: [4.5, 0, -2], ry: 60 })]);
add('mossRock', 110, 70, [m(`${N}Rock_Moss_2.glb`, { ry: 30 })]);
add('deadTree', 100, 130, [m(`${N}CommonTree_Dead_2.glb`, { ry: 30, tint: '#d8b8a0' })]);
add('ruinPillar', 60, 120, [m(`${DP}Column_Broken2.glb`, { ry: 20, tint: '#e8e0c8' })]);
add('ruinArch', 170, 140, [m(`${DG}Arch.glb`, { ry: 15, tint: '#e0d8c0' })]);
add('statue', 110, 130, [m(`${DG}Statue_Horse.glb`, { ry: 35 })]);
add('skull', 80, 60, [m(`${DG}Skull.glb`, { ry: 30 })]);
add('brazier', 50, 80, [m(`${DG}Woodfire.glb`, { ry: 0 })]);
add('skyPillar', 70, 150, [m(`${DG}Column.glb`, { ry: 20, recolor: [['.', '#c9c6e6']] })]);
add('mesa', 200, 130, [m('real_time_strategy_pack/Mountain_Single.glb', { ry: 20, tint: '#e09070' })]);
const cluster = (hex, glow) => {
  const c = { recolor: [['.', hex]], emissive: [['.', glow, 0.28]], env: 1 };
  return [
    m('rpg_items_pack/Crystal2.glb', { ...c, pos: [0, -1.4, 0], ry: 10 }),
    m('rpg_items_pack/Crystal2.glb', { ...c, norm: 6.5, pos: [2.6, -1.1, 1.2], rot: [0, 40, -26] }),
    m('rpg_items_pack/Crystal2.glb', { ...c, norm: 5, pos: [-2.6, -0.9, 1.4], rot: [0, -30, 24] }),
    m(`${N}Rock_2.glb`, { norm: 2.6, pos: [0.4, 0, 2.4], ry: 10 }),
    m(`${N}Rock_3.glb`, { norm: 2.2, pos: [-1.8, 0, -1.2], ry: 70 }),
  ];
};
add('crystal', 90, 110, cluster('#8f62f0', '#5a20d0'));
add('crystalBlue', 90, 110, cluster('#5fb8f0', '#1a70d0'));

export default function () {
  if (process.env.ONLY) return jobs.filter((j) => new RegExp(process.env.ONLY).test(j.key));
  return jobs;
}
