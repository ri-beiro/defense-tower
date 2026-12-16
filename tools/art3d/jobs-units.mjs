// Inimigos e soldados: 4 quadros de animação cada.
const OUT = process.env.OUT || 'out/art3d';
const PX = 3;
const FR = [0, 0.25, 0.5, 0.75];
const ART = {
  raider: [92, 76, 8], runner: [92, 68, 8], brute: [124, 104, 8], runeguard: [84, 88, 8], larva: [60, 44, 6], specter: [80, 88, 6],
  shaman: [80, 88, 8], shatterer: [104, 104, 8], shard: [48, 48, 6], saboteur: [76, 72, 8], burrower: [96, 72, 8],
  rootMother: [260, 260, 14], ashWorm: [240, 220, 14], voidColossus: [300, 260, 14],
};
const SWORD = { file: 'single_knight_pack/Sword.glb', bone: 'PalmR', size: 0.42, rot: [0, 0, 0], pos: [0, 0.02, 0] };
const HELM = (n) => ({ file: `single_knight_pack/Helmet${n}.glb`, bone: 'Head', size: 0.3, rot: [90, 0, 0], pos: [0, 0.18, 0] });
const SHIELD = (f) => ({ file: `medieval_weapons_pack/${f}`, bone: 'PalmL', size: 0.3, rot: [90, 0, 0], pos: [0, 0.03, 0] });
const SP = 'ultimate_space_pack/';
const E = {
  raider: { file: 'dinosaurs_pack/Velociraptor.glb', anim: 'Velociraptor_Run', tint: '#b9a2e6' },
  runner: { file: 'animals_pack/Wolf.glb', anim: 'Gallop', tint: '#a99cc8' },
  brute: { file: 'dinosaurs_pack/Stegosaurus.glb', anim: 'Stegosaurus_Walk', tint: '#c49a86' },
  runeguard: { file: 'single_knight_pack/KnightCharacter.glb', anim: 'Walking', attach: [HELM(3), SHIELD('Shield_Celtic_Golden.glb'), SWORD], recolor: [['^Armor$', '#3f6fb0']], emissive: [['^Armor$', '#2a6aff', 0.12]] },
  larva: { file: 'easy_enemies_pack/Spider.glb', anim: 'Spider_Walk', tint: '#c9a2ff' },
  specter: { file: SP + 'Enemy_Flying-transformed.glb', anim: 'Fast_Flying', tint: '#bfe8ff', emissiveAll: ['#5fbfff', 0.25] },
  shaman: { file: SP + 'Enemy_Small-transformed.glb', anim: 'Flying_Idle', tint: '#ffe0a0' },
  shatterer: { file: SP + 'Enemy_Large-transformed.glb', anim: 'Walk', tint: '#d0a8ff', emissiveAll: ['#7a3cff', 0.18] },
  shard: { file: 'rpg_items_pack/Crystal2.glb', spin: true, recolor: [['.', '#c77dff']], emissiveAll: ['#8a3cff', 0.3] },
  saboteur: { file: 'platformer_game_pack/Enemy.glb', anim: 'Walk', recolor: [['^Main$', '#8a9a3a'], ['Main_Dark', '#5a6420']] },
  burrower: { file: 'easy_enemies_pack/Rat.glb', anim: 'Rat_Run', tint: '#d8b090' },
  rootMother: { file: 'animals_pack/Stag.glb', anim: '^AnimalArmature\\|Walk$', tint: '#9fc080', emissiveAll: ['#2a5a10', 0.15] },
  ashWorm: { file: 'easy_enemies_pack/Snake_angry.glb', anim: 'Snake_Walk', tint: '#b08070', emissiveAll: ['#ff4a10', 0.12] },
  voidColossus: { file: 'dinosaurs_pack/Trex.glb', anim: 'TRex_Walk', tint: '#a08ad8', emissiveAll: ['#5a20c0', 0.18] },
};
const SOLD = {
  guard: { recolor: [['^Armor$', '#9aa5b1']], attach: [HELM(1), SHIELD('Shield_Heater.glb'), SWORD] },
  wall: { recolor: [['^Armor$', '#5d7fb8']], attach: [HELM(3), SHIELD('Shield_Round.glb'), SWORD] },
  blade: { recolor: [['^Armor$', '#b8402f']], attach: [HELM(2), { ...SWORD, file: 'single_knight_pack/Katana.glb' }, { ...SWORD, bone: 'PalmL', file: 'single_knight_pack/ShortSword.glb', size: 0.34 }] },
  knight: { recolor: [['^Armor$', '#e0b040']], emissive: [['^Armor$', '#ffb020', 0.2]], attach: [HELM(3), SHIELD('Shield_Celtic_Golden.glb'), { ...SWORD, file: 'medieval_weapons_pack/Sword_Golden.glb' }] },
};

function part(d, t) {
  const p = { file: d.file, norm: 10, rot: [0, d.spin ? t * 360 : d.rot ?? 50, 0], anim: d.anim, tint: d.tint, recolor: d.recolor, emissive: d.emissive, attach: d.attach };
  if (d.emissiveAll) p.emissive = [['.', d.emissiveAll[0], d.emissiveAll[1]]];
  return p;
}

export default function () {
  const jobs = [];
  for (const [id, d] of Object.entries(E)) {
    const [w, h, foot] = ART[id];
    for (let f = 0; f < 4; f++) {
      const key = `enemy-${id}-${f}`;
      jobs.push({ key, meta: { w, h, foot }, out: `${OUT}/${key}.webp`, spec: { parts: [part(d, FR[f])], fitT: FR, t: FR[f], w, h, ax: w / 2, ay: h - foot, px: PX, elev: 30, yaw: 0, outline: 1, margin: 0.95, format: 'image/webp' } });
    }
  }
  for (const [k, d] of Object.entries(SOLD)) {
    for (let f = 0; f < 4; f++) {
      const key = `soldier-${k}-${f}`;
      const p = { file: 'single_knight_pack/KnightCharacter.glb', norm: 10, rot: [0, 55, 0], anim: "Run_swordAttack", recolor: d.recolor, emissive: d.emissive, attach: d.attach };
      jobs.push({ key, out: `${OUT}/${key}.webp`, spec: { parts: [p], fitT: FR, t: FR[f], w: 48, h: 56, ax: 24, ay: 51.5, px: PX, elev: 30, yaw: 0, outline: 0.8, margin: 0.95, format: 'image/webp' } });
    }
  }
  if (process.env.ONLY) return jobs.filter((j) => new RegExp(process.env.ONLY).test(j.key));
  return jobs;
}
