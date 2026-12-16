import { Simulation, STEP } from '../core/Simulation';
import type { SimEvent } from '../core/events';
import type { AbilityId, EnemyId, MapDef, TargetPriority, Tower, TowerId, TowerStats } from '../core/types';
import { ENEMIES } from '../data/enemies';
import { TOWERS, towerStage } from '../data/towers';
import { summarizeWave, waveHasBoss } from '../data/waves';
import type { BattleModifiers } from '../data/upgrades';
import type { BattleSummary } from '../progression/progression';

export type Selection = { kind: 'slot'; slot: number } | { kind: 'tower'; uid: number } | null;
export type Targeting = { kind: 'ability'; id: AbilityId } | { kind: 'rally'; towerUid: number } | null;
export type Speed = 1 | 2 | 3;

export interface TowerInfo {
  uid: number;
  id: TowerId;
  name: string;
  stageName: string;
  tier: number;
  spec: number;
  stats: TowerStats;
  range: number;
  aura: { damageMult: number; rateMult: number; rangeMult: number };
  priority: TargetPriority;
  sellValue: number;
  nextCost: number | null;
  specCosts: [number, number] | null;
  disabled: number;
  kills: number;
  damageDealt: number;
  x: number;
  y: number;
}

export interface BattleSnapshot {
  mapId: string;
  survival: boolean;
  gold: number;
  lives: number;
  maxLives: number;
  wave: number;
  totalWaves: number;
  phase: Simulation['phase'];
  speed: Speed;
  paused: boolean;
  countdown: number;
  countdownMax: number;
  canCallWave: boolean;
  earlyBonus: number;
  nextWave: { enemies: { enemy: EnemyId; count: number; elite: boolean }[]; danger: number; boss: boolean; note?: string; bonus: boolean } | null;
  abilities: { id: AbilityId; cooldown: number; max: number }[];
  timePulse: number;
  boss: { uid: number; id: EnemyId; name: string; hp: number; maxHp: number; shield: number; maxShield: number; phase: number; burrowed: boolean } | null;
  selection: Selection;
  tower: TowerInfo | null;
  targeting: Targeting;
  available: TowerId[];
  costs: Record<string, number>;
  kills: number;
  time: number;
  alive: number;
}

type Listener = () => void;

/**
 * Controlador da batalha: dono da simulação e do relógio. A interface React envia
 * comandos tipados e recebe snapshots; a cena Phaser lê o estado e consome os eventos.
 */
export class GameController {
  readonly sim: Simulation;
  readonly map: MapDef;
  speed: Speed = 1;
  paused = false;
  selection: Selection = null;
  targeting: Targeting = null;
  previewTower: TowerId | null = null;
  private acc = 0;
  private listeners = new Set<Listener>();
  private eventListeners = new Set<(e: SimEvent) => void>();
  private snapshotCache: BattleSnapshot | null = null;
  private dirty = true;
  private sinceSnapshot = 0;
  private ended = false;
  onEnd?: (summary: BattleSummary) => void;
  /** feedback de erro (ex.: ouro insuficiente) para a interface */
  lastError: { msg: string; at: number } | null = null;

  constructor(map: MapDef, opts: { modifiers: BattleModifiers; survival: boolean; available: TowerId[] }) {
    this.map = map;
    this.sim = new Simulation({ map, modifiers: opts.modifiers, survival: opts.survival, seed: Date.now() & 0xffffff, unlockedTowers: opts.available });
  }

  // ───────────── relógio ─────────────

  /** Avança a simulação pelo tempo real decorrido (ms). Limita picos para evitar saltos. */
  tick(realMs: number) {
    if (this.paused || this.sim.phase === 'victory' || this.sim.phase === 'defeat') {
      this.flushEvents();
      this.maybeEnd();
      return;
    }
    // aba sem foco / queda forte de FPS: no máximo 100ms reais por quadro
    const dt = Math.min(realMs, 100) / 1000;
    this.acc += dt * this.speed;
    let steps = 0;
    while (this.acc >= STEP && steps < 24) {
      this.sim.step(STEP);
      this.acc -= STEP;
      steps++;
    }
    if (steps >= 24) this.acc = 0;
    this.flushEvents();
    this.sinceSnapshot += realMs;
    if (this.sinceSnapshot > 100) {
      this.sinceSnapshot = 0;
      this.dirty = true;
      this.notify();
    }
    this.maybeEnd();
  }

  private flushEvents() {
    const events = this.sim.drainEvents();
    if (!events.length) return;
    let important = false;
    for (const e of events) {
      if (e.t === 'build' || e.t === 'sell' || e.t === 'upgrade' || e.t === 'waveStart' || e.t === 'bossSpawn' || e.t === 'victory' || e.t === 'defeat' || e.t === 'leak' || e.t === 'towerDisabled') important = true;
      if (e.t === 'sell' && this.selection?.kind === 'tower' && this.selection.uid === e.towerUid) this.selection = null;
      for (const l of this.eventListeners) l(e);
    }
    if (important) {
      this.dirty = true;
      this.notify();
    }
  }

  private maybeEnd() {
    if (this.ended || (this.sim.phase !== 'victory' && this.sim.phase !== 'defeat')) return;
    this.ended = true;
    this.selection = null;
    this.targeting = null;
    this.dirty = true;
    this.notify();
    this.onEnd?.(this.summary());
  }

  summary(): BattleSummary {
    const s = this.sim;
    return {
      mapId: this.map.id,
      survival: s.survival,
      victory: s.phase === 'victory',
      stars: s.starsEarned(),
      score: s.score(),
      lives: s.lives,
      maxLives: s.maxLives,
      wavesCompleted: s.wavesCompleted(),
      time: s.time,
      stats: s.stats,
      seenEnemies: [...s.seenEnemies].filter((e) => !ENEMIES[e].hidden),
      towerCount: s.towers.length,
    };
  }

  // ───────────── assinaturas ─────────────

  subscribe(l: Listener) {
    this.listeners.add(l);
    return () => void this.listeners.delete(l);
  }

  onEvent(l: (e: SimEvent) => void) {
    this.eventListeners.add(l);
    return () => void this.eventListeners.delete(l);
  }

  private notify() {
    for (const l of this.listeners) l();
  }

  invalidate() {
    this.dirty = true;
    this.notify();
  }

  private fail(msg: string) {
    this.lastError = { msg, at: performance.now() };
    this.invalidate();
  }

  // ───────────── comandos ─────────────

  select(sel: Selection) {
    this.selection = sel;
    this.previewTower = null;
    if (sel === null && this.targeting?.kind === 'rally') this.targeting = null;
    this.invalidate();
  }

  build(id: TowerId) {
    if (this.selection?.kind !== 'slot') return;
    const slot = this.selection.slot;
    const r = this.sim.build(slot, id);
    if (!r.ok) return this.fail(r.reason);
    const t = this.sim.towers.find((x) => x.slot === slot);
    this.selection = t ? { kind: 'tower', uid: t.uid } : null;
    this.previewTower = null;
    this.flushEvents();
    this.invalidate();
  }

  upgrade(spec?: 0 | 1) {
    if (this.selection?.kind !== 'tower') return;
    const r = this.sim.upgrade(this.selection.uid, spec);
    if (!r.ok) return this.fail(r.reason);
    this.flushEvents();
    this.invalidate();
  }

  sell() {
    if (this.selection?.kind !== 'tower') return;
    const r = this.sim.sell(this.selection.uid);
    if (!r.ok) return this.fail(r.reason);
    this.selection = null;
    this.flushEvents();
    this.invalidate();
  }

  setPriority(p: TargetPriority) {
    if (this.selection?.kind !== 'tower') return;
    this.sim.setPriority(this.selection.uid, p);
    this.invalidate();
  }

  beginRally() {
    if (this.selection?.kind !== 'tower') return;
    this.targeting = { kind: 'rally', towerUid: this.selection.uid };
    this.invalidate();
  }

  beginAbility(id: AbilityId) {
    if (this.sim.phase !== 'running') return this.fail('Disponível durante as ondas');
    if (this.sim.abilities[id].cooldown > 0) return this.fail('Recarregando');
    if (id === 'timePulse') {
      const r = this.sim.useAbility('timePulse');
      if (!r.ok) this.fail(r.reason);
      this.flushEvents();
      this.invalidate();
      return;
    }
    this.targeting = this.targeting?.kind === 'ability' && this.targeting.id === id ? null : { kind: 'ability', id };
    this.selection = null;
    this.invalidate();
  }

  cancelTargeting() {
    this.targeting = null;
    this.invalidate();
  }

  /** Clique/toque no mundo durante a mira de habilidade ou reunião. */
  confirmTarget(x: number, y: number) {
    const t = this.targeting;
    if (!t) return;
    if (t.kind === 'ability') {
      const r = this.sim.useAbility(t.id, x, y);
      if (!r.ok) this.fail(r.reason);
    } else {
      const r = this.sim.setRally(t.towerUid, x, y);
      if (!r.ok) {
        this.fail(r.reason);
        return;
      }
    }
    this.targeting = null;
    this.flushEvents();
    this.invalidate();
  }

  callWave() {
    const r = this.sim.callNextWave();
    if (!r.ok) return this.fail(r.reason);
    this.flushEvents();
    this.invalidate();
  }

  setSpeed(s: Speed) {
    this.speed = s;
    this.invalidate();
  }

  cycleSpeed() {
    this.setSpeed(this.speed === 1 ? 2 : this.speed === 2 ? 3 : 1);
  }

  setPaused(p: boolean) {
    this.paused = p;
    this.invalidate();
  }

  // ───────────── leitura ─────────────

  towerInfo(t: Tower): TowerInfo {
    const st = this.sim.towerStats(t);
    const aura = this.sim.auraFor(t);
    const stage = towerStage(t.def, t.tier, t.spec);
    return {
      uid: t.uid,
      id: t.def.id,
      name: t.def.name,
      stageName: stage.name,
      tier: t.tier,
      spec: t.spec,
      stats: st,
      range: this.sim.effectiveRange(t, aura),
      aura,
      priority: t.priority,
      sellValue: this.sim.sellValue(t),
      nextCost: t.spec < 0 && t.tier < 3 ? t.def.tiers[t.tier + 1].cost : null,
      specCosts: t.spec < 0 && t.tier === 3 ? [t.def.specs[0].cost, t.def.specs[1].cost] : null,
      disabled: t.disabledTime,
      kills: t.kills,
      damageDealt: Math.round(t.damageDealt),
      x: t.x,
      y: t.y,
    };
  }

  snapshot(): BattleSnapshot {
    if (!this.dirty && this.snapshotCache) return this.snapshotCache;
    const s = this.sim;
    const next = s.getWave(s.nextWave);
    const boss = s.enemies.find((e) => e.alive && e.def.boss);
    const sel = this.selection;
    const tower = sel?.kind === 'tower' ? s.towers.find((t) => t.uid === sel.uid) : undefined;
    const costs: Record<string, number> = {};
    for (const id of s.unlockedTowers) costs[id] = s.buildCost(id);
    this.snapshotCache = {
      mapId: this.map.id,
      survival: s.survival,
      gold: s.gold,
      lives: s.lives,
      maxLives: s.maxLives,
      wave: s.nextWave,
      totalWaves: s.survival ? Infinity : s.map.waves.length,
      phase: s.phase,
      speed: this.speed,
      paused: this.paused,
      countdown: s.waveCountdown,
      countdownMax: s.waveCountdownMax,
      canCallWave: s.canCallWave(),
      earlyBonus: s.earlyBonusPreview(),
      nextWave: next
        ? { enemies: summarizeWave(next).filter((x) => !ENEMIES[x.enemy].hidden), danger: next.danger, boss: waveHasBoss(next), note: next.note, bonus: !!next.bonusWave }
        : null,
      abilities: (['meteor', 'timePulse', 'reinforcements'] as AbilityId[]).map((id) => ({ id, cooldown: s.abilities[id].cooldown, max: s.abilities[id].maxCooldown })),
      timePulse: s.timePulse,
      boss: boss
        ? { uid: boss.uid, id: boss.def.id, name: boss.def.name, hp: boss.hp, maxHp: boss.maxHp, shield: boss.shield, maxShield: boss.maxShield, phase: boss.phase, burrowed: boss.burrowed }
        : null,
      selection: tower || sel?.kind === 'slot' ? sel : null,
      tower: tower ? this.towerInfo(tower) : null,
      targeting: this.targeting,
      available: s.unlockedTowers,
      costs,
      kills: s.stats.kills,
      time: s.time,
      alive: s.enemies.filter((e) => e.alive).length,
    };
    this.dirty = false;
    return this.snapshotCache;
  }

  towerDef(id: TowerId) {
    return TOWERS[id];
  }
}
