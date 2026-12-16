import { Simulation } from '../src/game/core/Simulation';
import type { MapDef, TowerId } from '../src/game/core/types';
import { TOWERS } from '../src/game/data/towers';
import type { BattleModifiers } from '../src/game/data/upgrades';

/** Cobertura de caminho de um ponto: quantos trechos do caminho estão ao alcance. */
export function slotCoverage(sim: Simulation, x: number, y: number, range: number): number {
  let n = 0;
  for (const p of sim.paths) {
    for (let d = 0; d < p.length; d += 12) {
      const s = p.sample(d, { x: 0, y: 0, dx: 0, dy: 0 });
      if ((s.x - x) ** 2 + (s.y - y) ** 2 <= range * range) n++;
    }
  }
  return n;
}

export interface BotResult {
  sim: Simulation;
  phase: string;
  stars: number;
  time: number;
}

/**
 * Jogador automatizado simples: constrói nas posições de maior cobertura,
 * alterna tipos de torre, evolui com o ouro excedente e usa habilidades.
 */
export function autoPlay(map: MapDef, opts: { plan?: TowerId[]; mods?: BattleModifiers; maxTime?: number; survival?: boolean; seed?: number; trace?: (s: string) => void; maxTowers?: number } = {}): BotResult {
  const sim = new Simulation({ map, modifiers: opts.mods, survival: opts.survival, seed: opts.seed });
  const avail = map.availableTowers;
  const plan = (opts.plan ?? ['archer', 'barracks', 'bombard', 'arcane', 'tesla', 'frost', 'archer', 'ballista', 'druid', 'arcane', 'obelisk', 'bombard', 'tesla', 'archer', 'ballista', 'arcane', 'archer']).filter((t) => avail.includes(t));
  const slots = map.slots.map((s, i) => ({ i, cov: slotCoverage(sim, s.x, s.y, 170) })).sort((a, b) => b.cov - a.cov);
  let planIdx = 0;
  let thinkTimer = 0;
  let specToggle = 0;
  sim.callNextWave();
  const maxTime = opts.maxTime ?? 1500;
  while (sim.phase === 'running' && sim.time < maxTime) {
    sim.step();
    if (opts.trace) for (const ev of sim.drainEvents()) { if (ev.t === 'waveStart' || ev.t === 'bossPhase' || ev.t==='victory'||ev.t==='defeat' || ev.t==='leak') opts.trace(`${sim.time.toFixed(0)}s ${ev.t} ${'wave' in ev ? ev.wave + 1 : ''}${'enemy' in ev ? ev.enemy : ''} lives=${sim.lives} gold=${sim.gold} towers=${sim.towers.map((t) => t.def.id.slice(0, 3) + t.tier + (t.spec >= 0 ? 's' + t.spec : '')).join(',')}`); } else sim.drainEvents();
    thinkTimer -= 1 / 60;
    if (thinkTimer > 0) continue;
    thinkTimer = 0.5;
    // habilidades no inimigo mais avançado
    const lead = [...sim.enemies].filter((e) => e.alive && !e.burrowed).sort((a, b) => sim.enemyRemaining(a) - sim.enemyRemaining(b))[0];
    if (lead) {
      if (sim.abilities.meteor.cooldown <= 0) sim.useAbility('meteor', lead.x, lead.y);
      if (sim.abilities.reinforcements.cooldown <= 0) sim.useAbility('reinforcements', lead.x, lead.y);
      if (sim.abilities.timePulse.cooldown <= 0 && (lead.def.boss || sim.enemyRemaining(lead) < 400)) sim.useAbility('timePulse');
    }
    const boss = sim.enemies.some((e) => e.alive && e.def.boss);
    for (const t of sim.towers) if (['archer', 'arcane', 'ballista'].includes(t.def.id)) t.priority = boss ? 'strong' : 'first';
    // construir
    const free = slots.find((s) => !sim.towers.some((t) => t.slot === s.i));
    if (free && planIdx < plan.length && (sim.towers.length < (opts.maxTowers ?? 7) || sim.towers.every((t) => t.tier >= 2))) {
      const id = plan[planIdx];
      if (sim.gold >= sim.buildCost(id)) {
        if (sim.build(free.i, id).ok) planIdx++;
        continue;
      }
      if (sim.towers.length < 4) continue;
    }
    // evoluir a torre mais barata de evoluir
    const options = sim.towers
      .map((t) => {
        if (t.def.id === 'obelisk' && t.tier >= 1 && sim.towers.length < 8) return null;
        if (t.tier < 3) return { t, cost: TOWERS[t.def.id].tiers[t.tier + 1].cost, spec: undefined as 0 | 1 | undefined };
        if (t.spec < 0) return { t, cost: t.def.specs[specToggle % 2].cost, spec: (specToggle % 2) as 0 | 1 };
        return null;
      })
      .filter((x): x is NonNullable<typeof x> => !!x)
      .sort((a, b) => a.cost - b.cost);
    const o = options[0];
    if (o && sim.gold >= o.cost) {
      if (sim.upgrade(o.t.uid, o.spec).ok && o.spec !== undefined) specToggle++;
    }
    if (sim.gold < 0) throw new Error('Ouro negativo!');
  }
  return { sim, phase: sim.phase, stars: sim.starsEarned(), time: sim.time };
}
