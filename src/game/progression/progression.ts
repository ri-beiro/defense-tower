import type { BattleStats } from '../core/Simulation';
import type { EnemyId, TowerId } from '../core/types';
import { MAPS } from '../data/maps';
import { ENEMY_ORDER } from '../data/enemies';
import { TOWER_ORDER } from '../data/towers';
import { PERMANENT_UPGRADES, canBuyUpgrade } from '../data/upgrades';
import type { SaveData } from '../persistence/save';

export interface BattleSummary {
  mapId: string;
  survival: boolean;
  victory: boolean;
  stars: number;
  score: number;
  lives: number;
  maxLives: number;
  wavesCompleted: number;
  time: number;
  stats: BattleStats;
  seenEnemies: EnemyId[];
  towerCount: number;
}

export interface BattleRewards {
  crystals: number;
  newStars: number;
  newRecord: boolean;
  firstClear: boolean;
  unlockedTowers: TowerId[];
  unlockedMap: string | null;
  achievements: string[];
  achievementCrystals: number;
}

export function isMapUnlocked(save: SaveData, mapId: string): boolean {
  const idx = MAPS.findIndex((m) => m.id === mapId);
  if (idx <= 0) return idx === 0;
  return !!save.maps[MAPS[idx - 1].id]?.completed;
}

export function unlockedTowers(save: SaveData): TowerId[] {
  const set = new Set<TowerId>(MAPS[0].availableTowers);
  for (const m of MAPS) if (save.maps[m.id]?.completed) m.unlocksTowers.forEach((t) => set.add(t));
  return [...set];
}

export function towersForMap(save: SaveData, mapId: string): TowerId[] {
  const map = MAPS.find((m) => m.id === mapId)!;
  // torres liberadas pela campanha + as que a própria fase oferece, na ordem do catálogo
  const set = new Set<TowerId>([...unlockedTowers(save), ...map.availableTowers]);
  return TOWER_ORDER.filter((t) => set.has(t));
}

export function survivalUnlocked(save: SaveData): boolean {
  return MAPS.every((m) => save.maps[m.id]?.completed);
}

export function totalStars(save: SaveData): number {
  return MAPS.reduce((acc, m) => acc + (save.maps[m.id]?.stars ?? 0), 0);
}

// ───────────────────────────── conquistas ─────────────────────────────

export interface AchievementDef {
  id: string;
  name: string;
  description: string;
  reward: number;
  check: (s: SaveData, b?: BattleSummary) => boolean;
  progress?: (s: SaveData) => [number, number];
}

export const ACHIEVEMENTS: AchievementDef[] = [
  { id: 'first_blood', name: 'Primeiro Combate', description: 'Derrote sua primeira criatura do Vazio.', reward: 1, check: (s) => s.stats.totalKills >= 1, progress: (s) => [Math.min(1, s.stats.totalKills), 1] },
  { id: 'first_win', name: 'Guardião da Clareira', description: 'Vença sua primeira batalha.', reward: 1, check: (s) => s.stats.wins >= 1, progress: (s) => [Math.min(1, s.stats.wins), 1] },
  { id: 'slayer', name: 'Caçador da Fenda', description: 'Derrote 500 criaturas.', reward: 2, check: (s) => s.stats.totalKills >= 500, progress: (s) => [Math.min(500, s.stats.totalKills), 500] },
  { id: 'legion', name: 'Flagelo do Vazio', description: 'Derrote 2.500 criaturas.', reward: 3, check: (s) => s.stats.totalKills >= 2500, progress: (s) => [Math.min(2500, s.stats.totalKills), 2500] },
  { id: 'builder', name: 'Mestre Construtor', description: 'Construa 60 torres.', reward: 1, check: (s) => s.stats.towersBuilt >= 60, progress: (s) => [Math.min(60, s.stats.towersBuilt), 60] },
  { id: 'specialist', name: 'Especialista', description: 'Escolha 10 especializações de torre.', reward: 2, check: (s) => s.stats.specs >= 10, progress: (s) => [Math.min(10, s.stats.specs), 10] },
  { id: 'boss_roots', name: 'Poda Ancestral', description: 'Derrote a Mãe das Raízes.', reward: 2, check: (s) => (s.stats.killsByEnemy.rootMother ?? 0) >= 1 },
  { id: 'boss_worm', name: 'Caçador de Vermes', description: 'Derrote o Verme das Cinzas.', reward: 2, check: (s) => (s.stats.killsByEnemy.ashWorm ?? 0) >= 1 },
  { id: 'boss_void', name: 'Selador da Fenda', description: 'Derrote o Colosso do Vazio.', reward: 3, check: (s) => (s.stats.killsByEnemy.voidColossus ?? 0) >= 1 },
  { id: 'flawless', name: 'Defesa Impecável', description: 'Vença uma fase sem perder nenhuma vida.', reward: 2, check: (_s, b) => !!b && b.victory && b.lives >= b.maxLives },
  { id: 'all_stars', name: 'Constelação Completa', description: 'Conquiste todas as 9 estrelas da campanha.', reward: 3, check: (s) => totalStars(s) >= 9, progress: (s) => [totalStars(s), 9] },
  { id: 'daredevil', name: 'Sem Tempo a Perder', description: 'Antecipe 25 ondas.', reward: 1, check: (s) => s.stats.earlyCalls >= 25, progress: (s) => [Math.min(25, s.stats.earlyCalls), 25] },
  { id: 'arcanist', name: 'Mão do Guardião', description: 'Use habilidades especiais 40 vezes.', reward: 1, check: (s) => s.stats.abilitiesUsed >= 40, progress: (s) => [Math.min(40, s.stats.abilitiesUsed), 40] },
  { id: 'minimalist', name: 'Minimalista', description: 'Vença uma fase com no máximo 6 torres.', reward: 2, check: (_s, b) => !!b && b.victory && !b.survival && b.towerCount <= 6 && b.stats.towersBuilt <= 6 },
  { id: 'tycoon', name: 'Tesouro do Reino', description: 'Acumule 25.000 de ouro ganho em batalhas.', reward: 2, check: (s) => s.stats.goldEarned >= 25000, progress: (s) => [Math.min(25000, s.stats.goldEarned), 25000] },
  { id: 'survivor', name: 'Sobrevivente', description: 'Alcance a onda 15 no modo sobrevivência.', reward: 3, check: (s) => Object.values(s.stats.survivalBest).some((v) => v >= 15) },
  { id: 'bestiary', name: 'Estudioso do Vazio', description: 'Encontre todos os 10 tipos de criaturas comuns.', reward: 1, check: (s) => ENEMY_ORDER.every((e) => s.seenEnemies.includes(e)), progress: (s) => [ENEMY_ORDER.filter((e) => s.seenEnemies.includes(e)).length, ENEMY_ORDER.length] },
  { id: 'scholar', name: 'Sabedoria Ancestral', description: 'Compre 8 melhorias permanentes.', reward: 2, check: (s) => s.upgrades.length >= 8, progress: (s) => [Math.min(8, s.upgrades.length), 8] },
];

/** Avalia conquistas e devolve as recém-desbloqueadas (já gravadas em `save`). */
export function evaluateAchievements(save: SaveData, battle?: BattleSummary): string[] {
  const unlocked: string[] = [];
  for (const a of ACHIEVEMENTS) {
    if (save.achievements[a.id]) continue;
    if (a.check(save, battle)) {
      save.achievements[a.id] = Date.now();
      save.crystals += a.reward;
      unlocked.push(a.id);
    }
  }
  return unlocked;
}

/**
 * Aplica o resultado de uma batalha ao progresso salvo. As recompensas premiam
 * melhorar o desempenho (novas estrelas e recordes), não apenas repetir fases.
 */
export function applyBattleResult(save: SaveData, b: BattleSummary): BattleRewards {
  const before = { towers: unlockedTowers(save), completed: MAPS.filter((m) => save.maps[m.id]?.completed).map((m) => m.id) };
  const prog = (save.maps[b.mapId] ??= { stars: 0, completed: false, bestScore: 0, bestLives: 0, plays: 0, wins: 0 });
  let crystals = 0;
  let newStars = 0;
  let newRecord = false;
  let firstClear = false;
  const st = save.stats;
  st.totalKills += b.stats.kills;
  st.bossKills += b.stats.bossKills;
  st.towersBuilt += b.stats.towersBuilt;
  st.specs += b.stats.specs;
  st.abilitiesUsed += b.stats.abilitiesUsed;
  st.earlyCalls += b.stats.earlyCalls;
  st.goldEarned += b.stats.goldEarned;
  st.playTimeSec += Math.round(b.time);
  for (const [k, v] of Object.entries(b.stats.killsByEnemy)) st.killsByEnemy[k] = (st.killsByEnemy[k] ?? 0) + (v ?? 0);
  for (const e of b.seenEnemies) if (!save.seenEnemies.includes(e)) save.seenEnemies.push(e);
  save.lastMap = b.mapId;

  if (b.survival) {
    const prev = st.survivalBest[b.mapId] ?? 0;
    if (b.wavesCompleted > prev) {
      st.survivalBest[b.mapId] = b.wavesCompleted;
      newRecord = true;
      crystals += Math.floor(b.wavesCompleted / 5) - Math.floor(prev / 5);
    }
    st.losses += b.victory ? 0 : 1;
  } else {
    prog.plays++;
    if (b.victory) {
      st.wins++;
      prog.wins++;
      if (!prog.completed) {
        firstClear = true;
        prog.completed = true;
        crystals += 2;
      }
      if (b.stars > prog.stars) {
        newStars = b.stars - prog.stars;
        crystals += newStars * 3;
        prog.stars = b.stars;
      }
      if (b.lives >= b.maxLives) st.flawless++;
      prog.bestLives = Math.max(prog.bestLives, b.lives);
    } else {
      st.losses++;
    }
    if (b.score > prog.bestScore) {
      if (prog.bestScore > 0 && b.victory) crystals += 1;
      prog.bestScore = b.score;
      newRecord = true;
    }
  }
  save.crystals += crystals;
  const ach = evaluateAchievements(save, b);
  const achievementCrystals = ach.reduce((acc, id) => acc + (ACHIEVEMENTS.find((a) => a.id === id)?.reward ?? 0), 0);
  const unlockedTowersNow = unlockedTowers(save).filter((t) => !before.towers.includes(t));
  const nextMap = MAPS.find((m) => isMapUnlocked(save, m.id) && !before.completed.includes(m.id) && !save.maps[m.id]?.completed);
  return {
    crystals,
    newStars,
    newRecord,
    firstClear,
    unlockedTowers: unlockedTowersNow,
    unlockedMap: firstClear && nextMap ? nextMap.id : null,
    achievements: ach,
    achievementCrystals,
  };
}

export function buyUpgrade(save: SaveData, id: string): boolean {
  const u = PERMANENT_UPGRADES.find((x) => x.id === id);
  if (!u || !canBuyUpgrade(id, save.upgrades, save.crystals)) return false;
  save.crystals -= u.cost;
  save.upgrades.push(id);
  evaluateAchievements(save);
  return true;
}

/** Devolve todos os cristais gastos e limpa as melhorias (redistribuição livre). */
export function refundUpgrades(save: SaveData) {
  for (const id of save.upgrades) save.crystals += PERMANENT_UPGRADES.find((u) => u.id === id)?.cost ?? 0;
  save.upgrades = [];
}
