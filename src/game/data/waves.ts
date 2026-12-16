import type { EnemyId, MapDef, SpawnGroup, WaveDef } from '../core/types';
import { ENEMIES } from './enemies';

/** Resumo de uma onda para a prévia da interface. */
export function summarizeWave(wave: WaveDef): { enemy: EnemyId; count: number; elite: boolean }[] {
  const map = new Map<string, { enemy: EnemyId; count: number; elite: boolean }>();
  for (const g of wave.groups) {
    const key = g.enemy + (g.elite ? '*' : '');
    const cur = map.get(key);
    if (cur) cur.count += g.count;
    else map.set(key, { enemy: g.enemy, count: g.count, elite: !!g.elite });
  }
  return [...map.values()];
}

export function waveHasBoss(wave: WaveDef): boolean {
  return wave.groups.some((g) => ENEMIES[g.enemy].boss);
}

export function waveDuration(wave: WaveDef): number {
  let end = 0;
  for (const g of wave.groups) end = Math.max(end, g.delay + g.interval * (g.count - 1));
  return end;
}

const SURVIVAL_POOL: EnemyId[] = ['raider', 'runner', 'brute', 'runeguard', 'larva', 'specter', 'shaman', 'shatterer', 'saboteur', 'burrower'];
const BOSSES: EnemyId[] = ['rootMother', 'ashWorm', 'voidColossus'];

/**
 * Modo sobrevivência: ondas geradas proceduralmente, com dificuldade crescente
 * e um chefe a cada 10 ondas. Determinístico para a mesma onda/mapa.
 */
export function generateSurvivalWave(index: number, map: MapDef): WaveDef {
  let seed = (index + 1) * 9301 + map.index * 49297;
  const rnd = () => {
    seed = (seed * 233280 + 49297) % 2147483647;
    return (seed % 10000) / 10000;
  };
  const n = index + 1;
  const groups: SpawnGroup[] = [];
  const paths = map.paths.length;
  const unlocked = Math.min(SURVIVAL_POOL.length, 3 + Math.floor(n / 2));
  const groupCount = 2 + Math.min(4, Math.floor(n / 4));
  let delay = 0;
  for (let i = 0; i < groupCount; i++) {
    const enemy = SURVIVAL_POOL[Math.floor(rnd() * unlocked)];
    const def = ENEMIES[enemy];
    const base = enemy === 'larva' ? 14 : def.hp > 300 ? 3 : 7;
    const count = Math.round(base * (1 + n * 0.12));
    const interval = enemy === 'larva' ? 0.3 : Math.max(0.4, 1.4 - n * 0.02);
    groups.push({ enemy, count, interval, delay, path: Math.floor(rnd() * paths), elite: n > 12 && rnd() < Math.min(0.6, (n - 12) * 0.04) });
    delay += 2 + rnd() * 4;
  }
  if (n % 10 === 0) {
    groups.push({ enemy: BOSSES[(n / 10 - 1) % 3], count: 1, interval: 1, delay: 4, path: 0 });
  }
  return { groups, reward: 60 + n * 8, danger: Math.min(5, 1 + Math.floor(n / 5)), note: n % 10 === 0 ? 'Um chefe se aproxima!' : undefined };
}

/** Multiplicador de vida no modo sobrevivência. */
export function survivalHpScale(index: number, map: MapDef): number {
  return map.hpScale * (1 + index * 0.085 + Math.pow(index, 1.6) * 0.008);
}
