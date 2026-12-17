// Inimigos e soldados: 4 quadros de animação cada.
const OUT = process.env.OUT || 'out/art3d';
const PX = 3;
const FR = [0, 0.25, 0.5, 0.75];
export const ART = {
  raider: [92, 76, 8], runner: [92, 68, 8], brute: [124, 104, 8], runeguard: [84, 88, 8], larva: [60, 44, 6], specter: [80, 88, 6],
  shaman: [80, 88, 8], shatterer: [104, 104, 8], shard: [48, 48, 6], saboteur: [76, 72, 8], burrower: [96, 72, 8],
  rootMother: [260, 260, 14], ashWorm: [240, 220, 14], voidColossus: [300, 260, 14],
};
const SWORD = { file: 'single_knight_pack/Sword.glb', bone: 'PalmR', size: 0.42, rot: [0, 0, 0], pos: [0, 0.02, 0], metalMat: [['.', 0.8, 0.3]], metal: 1, env: 1.1 };
const METAL = [['^(Grey|DarkGrey|Steel|LightSteel|Golden|Gold|Metal)$', 0.75, 0.32]];
const HELM = (n, extra = {}) => ({ file: `single_knight_pack/Helmet${n}.glb`, bone: 'Head', size: 0.3, rot: [90, 0, 0], pos: [0, 0.18, 0], metalMat: METAL, metal: 1, env: 1, ...extra });
const SHIELD = (f, extra = {}) => ({ file: `medieval_weapons_pack/${f}`, bone: 'PalmL', size: 0.34, rot: [90, 0, 0], pos: [0, 0.03, 0], metalMat: METAL, metal: 1, env: 1, ...extra });
const SP = 'ultimate_space_pack/';
const E = {
  raider: { file: 'dinosaurs_pack/Velociraptor.glb', anim: 'Velociraptor_Run', atk: 'Velociraptor_Attack', die: 'Velociraptor_Death', tint: '#b9a2e6' },
  runner: { file: 'animals_pack/Wolf.glb', anim: 'Gallop', atk: 'AnimalArmature\\|Attack$', die: 'AnimalArmature\\|Death$', tint: '#a99cc8' },
  brute: { file: 'dinosaurs_pack/Stegosaurus.glb', anim: 'Stegosaurus_Walk', atk: 'Stegosaurus_Attack', die: 'Stegosaurus_Death', tint: '#c49a86' },
  runeguard: { file: 'single_knight_pack/KnightCharacter.glb', anim: 'Walking', atk: 'swordAttackJump', die: 'HumanArmature\\|Death$', attach: [HELM(3, { recolor: [['Grey', '#3a2a4a'], ['Golden', '#9a5cff']], emissive: [['Golden', '#7a3cff', 0.6]] }), SHIELD('Shield_Celtic_Golden.glb', { recolor: [['Golden|Gold', '#7a4ad0']], emissive: [['Golden|Gold', '#5a20c0', 0.4]] }), SWORD], recolor: [['^Armor$', '#4a3168'], ['^Skin$', '#b8a6c8']], emissive: [['^Armor$', '#3a1a7a', 0.15]] },
  larva: { file: 'easy_enemies_pack/Spider.glb', anim: 'Spider_Walk', atk: 'Spider_Attack', die: 'Spider_Death', tint: '#c9a2ff' },
  specter: { file: SP + 'Enemy_Flying-transformed.glb', anim: 'Fast_Flying', atk: 'Headbutt', die: '^Death$', tint: '#bfe8ff', emissiveAll: ['#5fbfff', 0.25] },
  shaman: { file: SP + 'Enemy_Small-transformed.glb', anim: 'Flying_Idle', atk: 'Punch', die: '^Death$', tint: '#ffe0a0' },
  shatterer: { file: SP + 'Enemy_Large-transformed.glb', anim: '^Walk$', atk: '^Punch$', die: '^Death$', tint: '#d0a8ff', emissiveAll: ['#7a3cff', 0.18] },
  shard: { file: 'rpg_items_pack/Crystal2.glb', spin: true, recolor: [['.', '#c77dff']], emissiveAll: ['#8a3cff', 0.3] },
  saboteur: { file: 'platformer_game_pack/Enemy.glb', anim: 'MonsterArmature\\|Walk$', atk: 'Bite_InPlace', die: 'MonsterArmature\\|Death$', recolor: [['^Main$', '#8a9a3a'], ['Main_Dark', '#5a6420']] },
  burrower: { file: 'easy_enemies_pack/Rat.glb', anim: 'Rat_Run', atk: 'Rat_Attack', die: 'Rat_Death', tint: '#d8b090' },
  rootMother: { file: 'animals_pack/Stag.glb', anim: '^AnimalArmature\\|Walk$', atk: 'Attack_Headbutt', die: 'AnimalArmature\\|Death$', tint: '#9fc080', emissiveAll: ['#2a5a10', 0.15] },
  ashWorm: { file: 'easy_enemies_pack/Snake_angry.glb', anim: 'Snake_Walk', atk: 'Snake_Attack', tint: '#b08070', emissiveAll: ['#ff4a10', 0.12] },
  voidColossus: { file: 'dinosaurs_pack/Trex.glb', anim: 'TRex_Walk', atk: 'TRex_Attack', die: 'TRex_Death', tint: '#a08ad8', emissiveAll: ['#5a20c0', 0.18] },
};
const SOLD = {
  guard: { recolor: [['^Armor$', '#3f66a8'], ['^Boots$', '#4a3424']], attach: [HELM(1), SHIELD('Shield_Heater.glb', { recolor: [['^Steel$', '#2f5aa0']] }), SWORD] },
  wall: { recolor: [['^Armor$', '#2b4f8a'], ['^Boots$', '#3a2a20']], attach: [HELM(3), SHIELD('Shield_Round.glb'), SWORD] },
  blade: { recolor: [['^Armor$', '#b8402f'], ['^Boots$', '#3a2420']], attach: [HELM(2), { ...SWORD, file: 'single_knight_pack/Katana.glb' }, { ...SWORD, bone: 'PalmL', file: 'single_knight_pack/ShortSword.glb', size: 0.34 }] },
  knight: { recolor: [['^Armor$', '#e0b040']], emissive: [['^Armor$', '#ffb020', 0.2]], attach: [HELM(3), SHIELD('Shield_Celtic_Golden.glb'), { ...SWORD, file: 'medieval_weapons_pack/Sword_Golden.glb' }] },
};

function part(d, t) {
  const p = { file: d.file, norm: 10, rot: [0, d.spin ? t * 360 : d.rot ?? 50, 0], anim: d.anim, tint: d.tint, recolor: d.recolor, emissive: d.emissive, attach: d.attach };
  if (d.emissiveAll) p.emissive = [['.', d.emissiveAll[0], d.emissiveAll[1]]];
  return p;
}

// Ciclos: andar (6 quadros, loop), ataque (4, loop), morte (4, mantém a pose final).
const WT = [0, 1 / 6, 2 / 6, 3 / 6, 4 / 6, 5 / 6];
const AT = [0, 0.25, 0.5, 0.75];
const DT = [0.12, 0.38, 0.66, 0.97];
export const CLIPS = {};
/** Ataque e morte ganham folga (saltos, quedas): tela 1.6× mais larga, 1.5× mais alta, 0.2·h abaixo do chão.
 *  A mesma regra está em src/game/rendering/textures.ts (clipBox). */
function pad(w, h, foot) {
  const W = Math.round(w * 1.6), H = Math.round(h * 1.5);
  return { w: W, h: H, ax: W / 2, ay: Math.round(H - foot - h * 0.2) };
}

export default function () {
  const jobs = [];
  for (const [id, d] of Object.entries(E)) {
    const [w, h, foot] = ART[id];
    const base = { w, h, ax: w / 2, ay: h - foot, px: PX, elev: 30, yaw: 0, outline: 1, margin: 0.95, format: 'image/webp' };
    const fit = { parts: [part(d, 0)], fitT: WT, w, h, ay: h - foot };
    const clips = { w: [d.anim, WT], a: d.atk ? [d.atk, AT] : null, d: d.die ? [d.die, DT] : null };
    if (d.spin) clips.a = null;
    CLIPS[id] = {};
    for (const [c, v] of Object.entries(clips)) {
      if (!v) continue;
      CLIPS[id][c] = v[1].length;
      v[1].forEach((t, f) => {
        const key = `enemy-${id}-${c}${f}`;
        const p = { ...part(d, t), anim: v[0] };
        jobs.push({ key, meta: { w, h, foot }, out: `${OUT}/${key}.webp`, spec: { ...base, ...(c === 'w' ? {} : pad(w, h, foot)), parts: [p], fit, t } });
      });
    }
  }
  for (const [k, d] of Object.entries(SOLD)) {
    const mk = (anim) => ({ file: 'single_knight_pack/KnightCharacter.glb', norm: 10, rot: [0, 55, 0], anim, recolor: d.recolor, emissive: d.emissive, attach: d.attach });
    const base = { w: 48, h: 56, ax: 24, ay: 51.5, px: PX, elev: 30, yaw: 0, outline: 0.8, margin: 0.95, format: 'image/webp' };
    const fit = { parts: [mk('Run_swordRight')], fitT: WT, w: 48, h: 56, ay: 51.5 };
    const clips = { r: ['Run_swordRight', WT], a: ['swordAttackJump', AT], i: ['Idle_swordRight', AT], d: ['HumanArmature\\|Death$', DT] };
    for (const [c, v] of Object.entries(clips)) {
      v[1].forEach((t, f) => {
        const key = `soldier-${k}-${c}${f}`;
        jobs.push({ key, out: `${OUT}/${key}.webp`, spec: { ...base, ...(c === 'r' || c === 'i' ? {} : pad(48, 56, 4.5)), parts: [mk(v[0])], fit, t } });
      });
    }
  }
  if (process.env.ONLY) return jobs.filter((j) => new RegExp(process.env.ONLY).test(j.key));
  return jobs;
}
