import { ENEMIES } from '../data/enemies';
import { TOWERS, towerStage } from '../data/towers';
import { generateSurvivalWave, survivalHpScale } from '../data/waves';
import { ABILITIES, DEFAULT_MODIFIERS, type BattleModifiers } from '../data/upgrades';
import { applyDamageToEnemy, computeDamage } from './damage';
import type { SimEvent } from './events';
import { PathSampler, Rng, dist, dist2 } from './math';
import type {
  AbilityId,
  AbilityState,
  BattlePhase,
  DamageType,
  Enemy,
  EnemyId,
  GroundZone,
  MapDef,
  Projectile,
  Soldier,
  StatusState,
  TargetPriority,
  Tower,
  TowerId,
  TowerStats,
  WaveDef,
} from './types';
import { updateBoss } from './systems/bosses';
import { updateTowers } from './systems/towers';
import { updateProjectiles } from './systems/projectiles';
import { updateSoldiers } from './systems/soldiers';

export const STEP = 1 / 60;
export const EARLY_CALL_WINDOW = 24;
export const BOSS_CALL_WINDOW = 30;

export interface SimConfig {
  map: MapDef;
  modifiers?: BattleModifiers;
  survival?: boolean;
  seed?: number;
  unlockedTowers?: TowerId[];
}

export interface BattleStats {
  kills: number;
  bossKills: number;
  leaks: number;
  goldEarned: number;
  goldSpent: number;
  towersBuilt: number;
  upgrades: number;
  specs: number;
  abilitiesUsed: number;
  earlyCalls: number;
  earlyBonus: number;
  killsByEnemy: Partial<Record<EnemyId, number>>;
  towersByType: Partial<Record<TowerId, number>>;
  sold: number;
  maxSimultaneous: number;
}

interface ScheduledSpawn {
  at: number;
  enemy: EnemyId;
  path: number;
  elite: boolean;
  wave: number;
}

interface PendingMeteor {
  at: number;
  x: number;
  y: number;
}

const emptyStatus = (): StatusState => ({
  slowAmount: 0,
  slowTime: 0,
  freezeTime: 0,
  stunTime: 0,
  rootTime: 0,
  poisonDps: 0,
  poisonTime: 0,
  poisonSource: 0,
  shredAmount: 0,
  shredTime: 0,
  markAmount: 0,
  markTime: 0,
  vulnAmount: 0,
  burnDps: 0,
});

export type CommandResult = { ok: true } | { ok: false; reason: string };

/**
 * Motor da batalha. Toda regra de jogo vive aqui; a renderização apenas observa.
 * Avança em passos fixos (STEP) para ser determinístico e independente de FPS.
 */
export class Simulation {
  readonly map: MapDef;
  readonly paths: PathSampler[];
  readonly mods: BattleModifiers;
  readonly survival: boolean;
  readonly rng: Rng;
  readonly unlockedTowers: TowerId[];

  time = 0;
  gold: number;
  lives: number;
  maxLives: number;
  phase: BattlePhase = 'ready';

  enemies: Enemy[] = [];
  towers: Tower[] = [];
  projectiles: Projectile[] = [];
  soldiers: Soldier[] = [];
  zones: GroundZone[] = [];

  /** índice da próxima onda a iniciar (0-based) */
  nextWave = 0;
  /** contagem regressiva para a próxima onda (Infinity = aguardando o jogador) */
  waveCountdown = Infinity;
  waveCountdownMax = EARLY_CALL_WINDOW;
  private schedule: ScheduledSpawn[] = [];
  private waveRemaining = new Map<number, number>();
  private waveRewards = new Map<number, number>();
  private meteors: PendingMeteor[] = [];

  timePulse = 0;
  abilities: Record<AbilityId, AbilityState>;
  stats: BattleStats = {
    kills: 0,
    bossKills: 0,
    leaks: 0,
    goldEarned: 0,
    goldSpent: 0,
    towersBuilt: 0,
    upgrades: 0,
    specs: 0,
    abilitiesUsed: 0,
    earlyCalls: 0,
    earlyBonus: 0,
    killsByEnemy: {},
    towersByType: {},
    sold: 0,
    maxSimultaneous: 0,
  };
  seenEnemies = new Set<EnemyId>();

  private events: SimEvent[] = [];
  private nextUid = 1;
  private slotTaken: (number | 0)[];
  /** pool de projéteis inativos para reaproveitamento */
  private projectilePool: Projectile[] = [];

  constructor(cfg: SimConfig) {
    this.map = cfg.map;
    this.mods = cfg.modifiers ?? { ...DEFAULT_MODIFIERS };
    this.survival = !!cfg.survival;
    this.rng = new Rng(cfg.seed ?? 20260101);
    this.paths = cfg.map.paths.map((p) => new PathSampler(p.points));
    this.gold = cfg.map.startGold + this.mods.bonusGold;
    this.maxLives = cfg.map.startLives + this.mods.bonusLives;
    this.lives = this.maxLives;
    this.slotTaken = cfg.map.slots.map(() => 0);
    this.unlockedTowers = cfg.unlockedTowers ?? cfg.map.availableTowers;
    const ab = (id: AbilityId): AbilityState => ({ id, cooldown: 0, maxCooldown: ABILITIES[id].cooldown * this.mods.abilityCooldownMult });
    this.abilities = { meteor: ab('meteor'), timePulse: ab('timePulse'), reinforcements: ab('reinforcements') };
  }

  // ───────────────────────────── utilidades ─────────────────────────────

  uid() {
    return this.nextUid++;
  }

  emit(e: SimEvent) {
    this.events.push(e);
  }

  drainEvents(): SimEvent[] {
    const out = this.events;
    this.events = [];
    return out;
  }

  get totalWaves(): number {
    return this.survival ? Infinity : this.map.waves.length;
  }

  getWave(i: number): WaveDef | null {
    if (this.survival) return generateSurvivalWave(i, this.map);
    return this.map.waves[i] ?? null;
  }

  hpScaleForWave(i: number): number {
    return this.survival ? survivalHpScale(i, this.map) : this.map.hpScale;
  }

  addGold(amount: number, x?: number, y?: number) {
    if (amount <= 0) return;
    this.gold += amount;
    this.stats.goldEarned += amount;
    if (x !== undefined && y !== undefined) this.emit({ t: 'gold', amount, x, y });
  }

  private spend(amount: number): boolean {
    if (amount < 0 || this.gold < amount) return false;
    this.gold -= amount;
    this.stats.goldSpent += amount;
    return true;
  }

  enemyRemaining(e: Enemy): number {
    return this.paths[e.pathIndex].length - e.dist;
  }

  isTargetable(e: Enemy): boolean {
    return e.alive && !e.burrowed && e.spawnTime <= this.time;
  }

  // ───────────────────────────── comandos do jogador ─────────────────────────────

  buildCost(id: TowerId): number {
    return Math.round(TOWERS[id].tiers[0].cost * this.mods.buildCostMult);
  }

  build(slot: number, id: TowerId): CommandResult {
    if (this.phase === 'victory' || this.phase === 'defeat') return { ok: false, reason: 'Batalha encerrada' };
    if (slot < 0 || slot >= this.map.slots.length) return { ok: false, reason: 'Posição inválida' };
    if (this.slotTaken[slot]) return { ok: false, reason: 'Posição ocupada' };
    if (!this.unlockedTowers.includes(id)) return { ok: false, reason: 'Torre bloqueada' };
    const cost = this.buildCost(id);
    if (!this.spend(cost)) return { ok: false, reason: 'Ouro insuficiente' };
    const def = TOWERS[id];
    const s = this.map.slots[slot];
    const tower: Tower = {
      uid: this.uid(),
      def,
      slot,
      x: s.x,
      y: s.y,
      tier: 0,
      spec: -1,
      invested: cost,
      cooldown: 0.4,
      priority: 'first',
      disabledTime: 0,
      angle: -Math.PI / 2,
      pulseCount: 0,
      rally: { x: s.x, y: s.y },
      kills: 0,
      damageDealt: 0,
      buildTime: this.time,
      rootZoneTimer: 2,
    };
    if (def.style === 'barracks') tower.rally = this.defaultRally(tower);
    this.towers.push(tower);
    this.slotTaken[slot] = tower.uid;
    this.stats.towersBuilt++;
    this.stats.towersByType[id] = (this.stats.towersByType[id] ?? 0) + 1;
    if (def.style === 'barracks') this.syncSoldiers(tower);
    this.emit({ t: 'build', towerUid: tower.uid, tower: id, x: s.x, y: s.y });
    return { ok: true };
  }

  upgradeCost(t: Tower, spec?: 0 | 1): number | null {
    if (t.spec >= 0) return null;
    if (t.tier < 3) return spec === undefined ? t.def.tiers[t.tier + 1].cost : null;
    if (spec === undefined) return null;
    return t.def.specs[spec].cost;
  }

  upgrade(towerUid: number, spec?: 0 | 1): CommandResult {
    const t = this.towers.find((x) => x.uid === towerUid);
    if (!t) return { ok: false, reason: 'Torre inexistente' };
    if (this.phase === 'victory' || this.phase === 'defeat') return { ok: false, reason: 'Batalha encerrada' };
    const cost = this.upgradeCost(t, spec);
    if (cost === null) return { ok: false, reason: 'Evolução indisponível' };
    if (!this.spend(cost)) return { ok: false, reason: 'Ouro insuficiente' };
    t.invested += cost;
    if (spec === undefined) {
      t.tier++;
      this.stats.upgrades++;
    } else {
      t.spec = spec;
      this.stats.specs++;
    }
    if (t.def.style === 'barracks') this.syncSoldiers(t);
    this.emit({ t: 'upgrade', towerUid: t.uid, tower: t.def.id, x: t.x, y: t.y, tier: t.tier, spec: t.spec });
    return { ok: true };
  }

  sellValue(t: Tower): number {
    return Math.floor(t.invested * this.mods.sellRatio);
  }

  sell(towerUid: number): CommandResult {
    const idx = this.towers.findIndex((x) => x.uid === towerUid);
    if (idx < 0) return { ok: false, reason: 'Torre inexistente' };
    const t = this.towers[idx];
    const refund = this.sellValue(t);
    this.towers.splice(idx, 1);
    this.slotTaken[t.slot] = 0;
    for (const s of this.soldiers) {
      if (s.towerUid === t.uid) this.killSoldier(s, false);
    }
    this.soldiers = this.soldiers.filter((s) => s.towerUid !== t.uid);
    this.gold += refund;
    this.stats.sold++;
    this.emit({ t: 'sell', towerUid: t.uid, refund, x: t.x, y: t.y });
    return { ok: true };
  }

  setPriority(towerUid: number, p: TargetPriority): CommandResult {
    const t = this.towers.find((x) => x.uid === towerUid);
    if (!t) return { ok: false, reason: 'Torre inexistente' };
    t.priority = p;
    return { ok: true };
  }

  setRally(towerUid: number, x: number, y: number): CommandResult {
    const t = this.towers.find((tt) => tt.uid === towerUid);
    if (!t || t.def.style !== 'barracks') return { ok: false, reason: 'Apenas quartéis' };
    const stats = this.towerStats(t);
    if (dist(t.x, t.y, x, y) > stats.range) return { ok: false, reason: 'Fora do alcance' };
    const near = this.nearestPathPoint(x, y);
    if (near.gap > 70) return { ok: false, reason: 'Escolha um ponto no caminho' };
    t.rally = { x: near.px, y: near.py };
    for (const s of this.soldiers) if (s.towerUid === t.uid) this.assignHome(t, s);
    return { ok: true };
  }

  canCallWave(): boolean {
    if (this.phase === 'victory' || this.phase === 'defeat') return false;
    if (this.getWave(this.nextWave) === null) return false;
    return this.phase === 'ready' || this.waveCountdown !== Infinity;
  }

  earlyBonusPreview(): number {
    if (this.phase !== 'running' || this.waveCountdown === Infinity) return 0;
    return Math.floor(this.waveCountdown * 2.2 * this.mods.waveBonusMult);
  }

  callNextWave(): CommandResult {
    if (!this.canCallWave()) return { ok: false, reason: 'Nenhuma onda disponível' };
    const early = this.phase === 'running';
    if (early) {
      const bonus = this.earlyBonusPreview();
      if (bonus > 0) {
        this.addGold(bonus);
        this.stats.earlyCalls++;
        this.stats.earlyBonus += bonus;
        this.emit({ t: 'earlyBonus', amount: bonus });
      }
    }
    this.startWave(early);
    return { ok: true };
  }

  useAbility(id: AbilityId, x = 0, y = 0): CommandResult {
    if (this.phase !== 'running') return { ok: false, reason: 'Disponível durante as ondas' };
    const a = this.abilities[id];
    if (a.cooldown > 0) return { ok: false, reason: 'Recarregando' };
    a.cooldown = a.maxCooldown;
    this.stats.abilitiesUsed++;
    this.emit({ t: 'ability', id, x, y });
    if (id === 'meteor') {
      for (let i = 0; i < 6; i++) {
        const ang = this.rng.range(0, Math.PI * 2);
        const r = i === 0 ? 0 : this.rng.range(20, 85);
        const m = { at: this.time + 0.55 + i * 0.16, x: x + Math.cos(ang) * r, y: y + Math.sin(ang) * r };
        this.meteors.push(m);
        this.emit({ t: 'meteorFall', x: m.x, y: m.y, delay: m.at - this.time });
      }
    } else if (id === 'timePulse') {
      this.timePulse = 5 + this.mods.pulseBonusDuration;
    } else {
      const near = this.nearestPathPoint(x, y);
      const n = 3 + this.mods.reinforcementsExtra;
      for (let i = 0; i < n; i++) {
        const ang = (i / n) * Math.PI * 2;
        const hx = near.px + Math.cos(ang) * 20;
        const hy = near.py + Math.sin(ang) * 14;
        this.soldiers.push({
          uid: this.uid(),
          towerUid: 0,
          hp: 170 * this.mods.soldierHpMult,
          maxHp: 170 * this.mods.soldierHpMult,
          damage: 16,
          cooldown: 0.8,
          armor: 0.3,
          speed: 130,
          timer: 0,
          x: hx,
          y: hy - 30,
          homeX: hx,
          homeY: hy,
          targetUid: 0,
          alive: true,
          respawn: 0,
          respawnTime: 0,
          temporary: true,
          life: 18,
          slotIndex: i,
        });
      }
    }
    return { ok: true };
  }

  // ───────────────────────────── ondas ─────────────────────────────

  private startWave(early: boolean) {
    const wave = this.getWave(this.nextWave);
    if (!wave) return;
    const index = this.nextWave;
    this.phase = 'running';
    let count = 0;
    for (const g of wave.groups) {
      for (let i = 0; i < g.count; i++) {
        this.schedule.push({ at: this.time + g.delay + g.interval * i, enemy: g.enemy, path: Math.min(g.path ?? 0, this.paths.length - 1), elite: !!g.elite, wave: index });
        count++;
      }
    }
    this.schedule.sort((a, b) => a.at - b.at);
    this.waveRemaining.set(index, count);
    this.waveRewards.set(index, wave.reward);
    this.nextWave++;
    this.waveCountdown = Infinity;
    this.emit({ t: 'waveStart', wave: index, early });
  }

  /** Chamado quando a última aparição da onda atual foi agendada e ocorreu. */
  private armCountdown() {
    const next = this.getWave(this.nextWave);
    if (!next) {
      this.waveCountdown = Infinity;
      return;
    }
    const boss = next.groups.some((g) => ENEMIES[g.enemy].boss);
    this.waveCountdownMax = boss ? BOSS_CALL_WINDOW : EARLY_CALL_WINDOW;
    this.waveCountdown = this.waveCountdownMax;
  }

  private waveUnitDone(wave: number) {
    const left = (this.waveRemaining.get(wave) ?? 1) - 1;
    this.waveRemaining.set(wave, left);
    if (left <= 0) {
      this.waveRemaining.delete(wave);
      const reward = Math.round((this.waveRewards.get(wave) ?? 0) * this.mods.waveBonusMult);
      if (reward > 0) this.addGold(reward);
      this.emit({ t: 'waveCleared', wave, reward });
    }
  }

  // ───────────────────────────── inimigos ─────────────────────────────

  spawnEnemy(id: EnemyId, path: number, wave: number, elite = false, dist0 = 0): Enemy {
    const def = ENEMIES[id];
    const scale = def.boss ? 1 : this.hpScaleForWave(wave);
    const hp = Math.round(def.hp * scale * (elite ? 1.8 : 1));
    const e: Enemy = {
      uid: this.uid(),
      def,
      hp,
      maxHp: hp,
      shield: 0,
      maxShield: 0,
      shieldDelay: 0,
      pathIndex: path,
      dist: dist0,
      offset: def.boss ? 0 : this.rng.range(-13, 13),
      x: 0,
      y: 0,
      dirX: 1,
      alive: true,
      leaked: false,
      elite,
      status: emptyStatus(),
      blockedBy: 0,
      meleeTimer: 0,
      abilityTimer: def.traits.heal?.cooldown ?? def.traits.sabotage?.cooldown ?? def.traits.burrow?.interval ?? 8,
      abilityTimer2: 12,
      burrowed: false,
      burrowTime: 0,
      channelTime: 0,
      channelTarget: 0,
      phase: 1,
      hitFlash: 0,
      spawnTime: this.time,
      wave,
      rootedBy: 0,
    };
    if (id === 'voidColossus') {
      e.maxShield = Math.round(hp * 0.25);
      e.shield = e.maxShield;
    }
    if (def.traits.heal) e.abilityTimer = 2;
    this.placeEnemy(e);
    this.enemies.push(e);
    this.seenEnemies.add(id);
    this.emit({ t: 'spawn', uid: e.uid, enemy: id, elite });
    if (def.boss) this.emit({ t: 'bossSpawn', uid: e.uid, enemy: id });
    e.wave = wave;
    return e;
  }

  private tmp = { x: 0, y: 0, dx: 0, dy: 0 };

  placeEnemy(e: Enemy) {
    const s = this.paths[e.pathIndex].sample(e.dist, this.tmp);
    e.x = s.x - s.dy * e.offset;
    e.y = s.y + s.dx * e.offset;
    if (Math.abs(s.dx) > 0.15) e.dirX = s.dx > 0 ? 1 : -1;
  }

  samplePath(path: number, d: number) {
    return this.paths[path].sample(d, { x: 0, y: 0, dx: 0, dy: 0 });
  }

  nearestPathPoint(x: number, y: number) {
    let best = this.paths[0].closestDistance(x, y);
    let bestPath = 0;
    for (let i = 1; i < this.paths.length; i++) {
      const c = this.paths[i].closestDistance(x, y);
      if (c.gap < best.gap) {
        best = c;
        bestPath = i;
      }
    }
    return { ...best, path: bestPath };
  }

  enemySpeed(e: Enemy): number {
    const st = e.status;
    if (st.freezeTime > 0 || st.stunTime > 0 || st.rootTime > 0) return 0;
    if (e.blockedBy) return 0;
    if (e.channelTime > 0) return 0;
    let mult = 1;
    const maxSlow = e.def.boss ? 0.35 : 0.8;
    if (st.slowTime > 0) mult *= 1 - Math.min(maxSlow, st.slowAmount);
    if (this.timePulse > 0) mult *= e.def.boss ? 0.6 : 0.35;
    if (e.burrowed) mult *= e.def.traits.burrow?.speedMult ?? 1.8;
    if (e.def.id === 'voidColossus' && e.phase >= 3) mult *= 1.35;
    if (e.def.id === 'rootMother' && e.phase >= 3) mult *= 1.25;
    return e.def.speed * mult;
  }

  /** Aplica dano com o sistema centralizado e trata morte/recompensas. */
  damageEnemy(e: Enemy, raw: number, type: DamageType, opts: { armorPen?: number; magicPen?: number; mult?: number; tower?: Tower; crit?: boolean; kind?: string; silent?: boolean } = {}): number {
    if (!e.alive) return 0;
    let mult = opts.mult ?? 1;
    if (type === 'physical') mult *= this.mods.physDmgMult;
    else if (type === 'magic') mult *= this.mods.magicDmgMult;
    const amount = computeDamage(e, raw, type, { armorPen: opts.armorPen, magicPen: opts.magicPen, mult });
    const res = applyDamageToEnemy(e, amount, type);
    e.hitFlash = 0.12;
    if (opts.tower) opts.tower.damageDealt += res.dealt;
    if (!opts.silent) this.emit({ t: 'hit', x: e.x, y: e.y - e.def.radius, amount: Math.round(amount), crit: !!opts.crit, kind: opts.kind ?? type, shield: res.shieldHit });
    if (e.maxShield > 0 && res.shieldHit && e.shield <= 0) this.emit({ t: 'shieldBreak', uid: e.uid, x: e.x, y: e.y });
    if (e.hp <= 0) this.killEnemy(e, opts.tower);
    return res.dealt;
  }

  killEnemy(e: Enemy, tower?: Tower) {
    if (!e.alive) return;
    e.alive = false;
    const reward = Math.round(e.def.reward * (e.elite ? 1.5 : 1) * this.mods.killGoldMult * (e.def.boss ? 1 : Math.sqrt(this.hpScaleForWave(e.wave))));
    this.addGold(reward);
    this.stats.kills++;
    this.stats.killsByEnemy[e.def.id] = (this.stats.killsByEnemy[e.def.id] ?? 0) + 1;
    if (e.def.boss) this.stats.bossKills++;
    if (tower) tower.kills++;
    this.releaseBlock(e);
    this.emit({ t: 'death', uid: e.uid, x: e.x, y: e.y, enemy: e.def.id, reward, boss: !!e.def.boss });
    const wave = e.wave;
    const split = e.def.traits.split;
    if (split) {
      for (let i = 0; i < split.count; i++) {
        this.waveRemaining.set(wave, (this.waveRemaining.get(wave) ?? 0) + 1);
        const child = this.spawnEnemy(split.into, e.pathIndex, wave, false, Math.max(0, e.dist - 12 + i * 12));
        child.offset = (i - 1) * 12;
        this.placeEnemy(child);
      }
    }
    this.waveUnitDone(wave);
  }

  /** Invocações de chefes contam para a onda atual. */
  summon(id: EnemyId, from: Enemy, count: number, spread = 40) {
    const wave = from.wave;
    for (let i = 0; i < count; i++) {
      this.waveRemaining.set(wave, (this.waveRemaining.get(wave) ?? 0) + 1);
      const d = Math.max(0, from.dist - this.rng.range(0, spread));
      const child = this.spawnEnemy(id, from.pathIndex, wave, false, d);
      child.offset = this.rng.range(-22, 22);
      this.placeEnemy(child);
    }
  }

  releaseBlock(e: Enemy) {
    if (e.blockedBy) {
      const s = this.soldiers.find((x) => x.uid === e.blockedBy);
      if (s && s.targetUid === e.uid) s.targetUid = 0;
      e.blockedBy = 0;
    }
  }

  disableTower(t: Tower, duration: number, cause: 'sabotage' | 'roots' | 'quake' | 'beam') {
    t.disabledTime = Math.max(t.disabledTime, duration);
    this.emit({ t: 'towerDisabled', towerUid: t.uid, duration, cause });
  }

  private updateStatus(e: Enemy, dt: number) {
    const st = e.status;
    if (st.slowTime > 0 && (st.slowTime -= dt) <= 0) st.slowAmount = 0;
    if (st.freezeTime > 0) st.freezeTime -= dt;
    if (st.stunTime > 0) st.stunTime -= dt;
    if (st.rootTime > 0) st.rootTime -= dt;
    if (st.shredTime > 0 && (st.shredTime -= dt) <= 0) st.shredAmount = 0;
    if (st.markTime > 0 && (st.markTime -= dt) <= 0) st.markAmount = 0;
    if (st.slowTime <= 0 && st.freezeTime <= 0) st.vulnAmount = 0;
    if (st.poisonTime > 0) {
      st.poisonTime -= dt;
      const src = this.towers.find((t) => t.uid === st.poisonSource);
      this.damageEnemy(e, st.poisonDps * dt, 'true', { tower: src, silent: true });
      if (st.poisonTime <= 0) st.poisonDps = 0;
    }
  }

  private updateEnemyAbilities(e: Enemy, dt: number) {
    const tr = e.def.traits;
    const incapacitated = e.status.freezeTime > 0 || e.status.stunTime > 0;
    if (tr.heal) {
      e.abilityTimer -= dt;
      if (e.abilityTimer <= 0 && !incapacitated) {
        e.abilityTimer = tr.heal.cooldown;
        const r2 = tr.heal.radius * tr.heal.radius;
        let healed = false;
        for (const o of this.enemies) {
          if (!o.alive || o === e || o.hp >= o.maxHp) continue;
          if (dist2(o.x, o.y, e.x, e.y) <= r2) {
            o.hp = Math.min(o.maxHp, o.hp + o.maxHp * (o.def.boss ? 0.03 : tr.heal.pct));
            healed = true;
          }
        }
        if (healed || this.rng.chance(0.3)) this.emit({ t: 'heal', x: e.x, y: e.y, radius: tr.heal.radius });
      }
    }
    if (tr.sabotage) {
      if (e.channelTime > 0) {
        if (incapacitated) {
          e.channelTime = 0;
          e.abilityTimer = 3;
        } else {
          e.channelTime -= dt;
          if (e.channelTime <= 0) {
            const t = this.towers.find((x) => x.uid === e.channelTarget);
            if (t) this.disableTower(t, tr.sabotage.duration, 'sabotage');
            e.abilityTimer = tr.sabotage.cooldown;
          }
        }
      } else {
        e.abilityTimer -= dt;
        if (e.abilityTimer <= 0 && !incapacitated) {
          const r2 = tr.sabotage.radius * tr.sabotage.radius;
          let best: Tower | null = null;
          let bestD = Infinity;
          for (const t of this.towers) {
            if (t.disabledTime > 0) continue;
            const d = dist2(t.x, t.y, e.x, e.y);
            if (d <= r2 && d < bestD) {
              best = t;
              bestD = d;
            }
          }
          if (best) {
            e.channelTime = tr.sabotage.channel;
            e.channelTarget = best.uid;
            this.emit({ t: 'sabotageStart', enemyUid: e.uid, towerUid: best.uid, x: e.x, y: e.y, tx: best.x, ty: best.y });
          } else e.abilityTimer = 1;
        }
      }
    }
    if (tr.burrow && !e.def.boss) {
      if (e.burrowed) {
        e.burrowTime -= dt;
        if (e.burrowTime <= 0) {
          e.burrowed = false;
          e.abilityTimer = tr.burrow.interval;
          this.emit({ t: 'emerge', uid: e.uid, x: e.x, y: e.y, boss: false });
        }
      } else if (!incapacitated && e.status.rootTime <= 0) {
        e.abilityTimer -= dt;
        if (e.abilityTimer <= 0 && this.enemyRemaining(e) > 220) {
          e.burrowed = true;
          e.burrowTime = tr.burrow.duration;
          this.releaseBlock(e);
          const ahead = this.samplePath(e.pathIndex, e.dist + e.def.speed * tr.burrow.speedMult * tr.burrow.duration);
          this.emit({ t: 'burrow', uid: e.uid, x: e.x, y: e.y, ex: ahead.x, ey: ahead.y, boss: false });
        }
      }
    }
  }

  private updateEnemies(dt: number) {
    let aliveCount = 0;
    for (const e of this.enemies) {
      if (!e.alive) continue;
      aliveCount++;
      if (e.hitFlash > 0) e.hitFlash -= dt;
      this.updateStatus(e, dt);
      if (!e.alive) continue;
      if (e.def.boss) updateBoss(this, e, dt);
      else this.updateEnemyAbilities(e, dt);
      // validação do bloqueio
      if (e.blockedBy) {
        const s = this.soldiers.find((x) => x.uid === e.blockedBy);
        if (!s || !s.alive || s.targetUid !== e.uid) e.blockedBy = 0;
      }
      e.dist += this.enemySpeed(e) * dt;
      this.placeEnemy(e);
      // combate corpo a corpo contra soldado que o bloqueia
      if (e.blockedBy) {
        e.meleeTimer -= dt;
        if (e.meleeTimer <= 0 && e.status.stunTime <= 0 && e.status.freezeTime <= 0) {
          e.meleeTimer = e.def.melee.cooldown;
          const s = this.soldiers.find((x) => x.uid === e.blockedBy);
          if (s) this.hurtSoldier(s, e.def.melee.damage * (e.elite ? 1.4 : 1));
        }
      }
      if (e.dist >= this.paths[e.pathIndex].length) {
        e.alive = false;
        e.leaked = true;
        this.releaseBlock(e);
        this.lives = Math.max(0, this.lives - e.def.lifeCost);
        this.stats.leaks += e.def.lifeCost;
        this.emit({ t: 'leak', uid: e.uid, lives: e.def.lifeCost, enemy: e.def.id });
        this.waveUnitDone(e.wave);
      }
    }
    if (aliveCount > this.stats.maxSimultaneous) this.stats.maxSimultaneous = aliveCount;
    // compactação periódica para evitar crescimento infinito do array
    if (this.enemies.length > 64 && this.enemies.length > aliveCount * 2) this.enemies = this.enemies.filter((e) => e.alive);
  }

  // ───────────────────────────── soldados ─────────────────────────────

  defaultRally(t: Tower) {
    const near = this.nearestPathPoint(t.x, t.y);
    return { x: near.px, y: near.py };
  }

  assignHome(t: Tower, s: Soldier) {
    const count = t.def.tiers[0].stats.soldiers?.count ?? 3;
    const ang = (s.slotIndex / Math.max(3, count)) * Math.PI * 2 + 0.6;
    s.homeX = t.rally.x + Math.cos(ang) * 20;
    s.homeY = t.rally.y + Math.sin(ang) * 14;
  }

  syncSoldiers(t: Tower) {
    const st = this.towerStats(t).soldiers;
    if (!st) return;
    const mine = this.soldiers.filter((s) => s.towerUid === t.uid);
    for (const s of mine) {
      const ratio = s.alive ? s.hp / s.maxHp : 1;
      s.maxHp = st.hp * this.mods.soldierHpMult;
      s.hp = s.maxHp * Math.max(ratio, 0.5);
      s.damage = st.damage;
      s.cooldown = st.cooldown;
      s.armor = st.armor;
      s.speed = st.speed;
    }
    for (let i = mine.length; i < st.count; i++) {
      const s: Soldier = {
        uid: this.uid(),
        towerUid: t.uid,
        hp: st.hp * this.mods.soldierHpMult,
        maxHp: st.hp * this.mods.soldierHpMult,
        damage: st.damage,
        cooldown: st.cooldown,
        armor: st.armor,
        speed: st.speed,
        timer: 0,
        x: t.x,
        y: t.y + 10,
        homeX: t.x,
        homeY: t.y,
        targetUid: 0,
        alive: true,
        respawn: st.respawn,
        respawnTime: 0,
        temporary: false,
        life: Infinity,
        slotIndex: i,
      };
      this.assignHome(t, s);
      this.soldiers.push(s);
    }
    for (const s of mine) s.respawn = st.respawn;
  }

  hurtSoldier(s: Soldier, raw: number) {
    if (!s.alive) return;
    s.hp -= raw * (1 - s.armor);
    this.emit({ t: 'soldierHit', x: s.x, y: s.y });
    if (s.hp <= 0) this.killSoldier(s, true);
  }

  killSoldier(s: Soldier, emit: boolean) {
    if (!s.alive) return;
    s.alive = false;
    s.hp = 0;
    const target = this.enemies.find((e) => e.uid === s.targetUid);
    if (target && target.blockedBy === s.uid) target.blockedBy = 0;
    s.targetUid = 0;
    s.respawnTime = s.respawn;
    if (emit) this.emit({ t: 'soldierDeath', x: s.x, y: s.y });
  }

  // ───────────────────────────── torres ─────────────────────────────

  /** Atributos efetivos da torre considerando estágio, auras e melhorias permanentes. */
  towerStats(t: Tower): TowerStats {
    return towerStage(t.def, t.tier, t.spec).stats;
  }

  auraFor(t: Tower): { damageMult: number; rateMult: number; rangeMult: number } {
    const out = { damageMult: 0, rateMult: 0, rangeMult: 0 };
    if (t.def.style === 'aura') return out;
    for (const o of this.towers) {
      if (o.def.style !== 'aura' || o.disabledTime > 0) continue;
      const st = this.towerStats(o);
      if (!st.aura) continue;
      if (dist2(o.x, o.y, t.x, t.y) <= st.range * st.range) {
        out.damageMult = Math.max(out.damageMult, st.aura.damageMult);
        out.rateMult = Math.max(out.rateMult, st.aura.rateMult);
        out.rangeMult = Math.max(out.rangeMult, st.aura.rangeMult);
      }
    }
    return out;
  }

  effectiveRange(t: Tower, aura = this.auraFor(t)): number {
    return this.towerStats(t).range * (1 + aura.rangeMult) * this.mods.rangeMult;
  }

  // ───────────────────────────── projéteis ─────────────────────────────

  acquireProjectile(): Projectile {
    const p = this.projectilePool.pop();
    if (p) return p;
    return {
      uid: 0, kind: '', towerUid: 0, x: 0, y: 0, sx: 0, sy: 0, tx: 0, ty: 0, vx: 0, vy: 0, speed: 0, targetUid: 0,
      stats: undefined as unknown as TowerStats, damageMult: 1, t: 0, duration: 0, alive: true, hitSet: [], pierceLeft: 0,
      bouncesLeft: 0, travelled: 0, maxTravel: 0, crit: false, tier: 0, spec: -1,
    };
  }

  releaseProjectile(p: Projectile) {
    p.alive = false;
    p.hitSet.length = 0;
    this.projectilePool.push(p);
  }

  // ───────────────────────────── zonas e meteoros ─────────────────────────────

  addZone(z: Omit<GroundZone, 'uid'>) {
    this.zones.push({ ...z, uid: this.uid() });
  }

  private updateZones(dt: number) {
    for (const z of this.zones) {
      z.time -= dt;
      const r2 = z.radius * z.radius;
      for (const e of this.enemies) {
        if (!this.isTargetable(e) || e.def.flying) continue;
        if (dist2(e.x, e.y, z.x, z.y) > r2) continue;
        if (z.kind === 'fire') this.damageEnemy(e, z.dps * dt, 'true', { silent: true });
        else if (z.kind === 'roots' && e.status.rootTime <= 0 && e.rootedBy !== z.uid) {
          e.status.rootTime = e.def.boss ? z.rootDuration * 0.3 : z.rootDuration;
          e.rootedBy = z.uid;
        }
      }
    }
    if (this.zones.some((z) => z.time <= 0)) this.zones = this.zones.filter((z) => z.time > 0);
  }

  private updateMeteors() {
    if (!this.meteors.length) return;
    const due = this.meteors.filter((m) => m.at <= this.time);
    if (!due.length) return;
    this.meteors = this.meteors.filter((m) => m.at > this.time);
    for (const m of due) {
      const radius = 72;
      this.emit({ t: 'explosion', x: m.x, y: m.y, radius, kind: 'meteor' });
      for (const e of this.enemies) {
        if (!this.isTargetable(e)) continue;
        if (dist2(e.x, e.y, m.x, m.y) <= (radius + e.def.radius) ** 2) {
          this.damageEnemy(e, 90 * this.mods.meteorDmgMult, 'physical', { armorPen: 0.5, kind: 'meteor' });
        }
      }
      this.addZone({ kind: 'fire', x: m.x, y: m.y, radius: 50, time: 3, dps: 18 * this.mods.meteorDmgMult, rootDuration: 0 });
    }
  }

  // ───────────────────────────── laço principal ─────────────────────────────

  step(dt = STEP) {
    if (this.phase === 'victory' || this.phase === 'defeat') return;
    this.time += dt;
    for (const a of Object.values(this.abilities)) if (a.cooldown > 0) a.cooldown = Math.max(0, a.cooldown - dt);
    if (this.timePulse > 0) this.timePulse = Math.max(0, this.timePulse - dt);

    if (this.phase === 'running') {
      // aparições agendadas
      let spawnedAny = false;
      while (this.schedule.length && this.schedule[0].at <= this.time) {
        const s = this.schedule.shift()!;
        this.spawnEnemy(s.enemy, s.path, s.wave, s.elite);
        spawnedAny = true;
      }
      if (spawnedAny && this.schedule.length === 0) this.armCountdown();
      if (this.waveCountdown !== Infinity) {
        this.waveCountdown -= dt;
        if (this.waveCountdown <= 0) {
          this.waveCountdown = Infinity;
          this.startWave(false);
        }
      }
    }

    for (const t of this.towers) if (t.disabledTime > 0) t.disabledTime = Math.max(0, t.disabledTime - dt);

    this.updateEnemies(dt);
    updateSoldiers(this, dt);
    updateTowers(this, dt);
    updateProjectiles(this, dt);
    this.updateZones(dt);
    this.updateMeteors();

    this.checkEnd();
  }

  private checkEnd() {
    if (this.lives <= 0) {
      this.phase = 'defeat';
      this.emit({ t: 'defeat' });
      return;
    }
    if (this.phase !== 'running' || this.survival) return;
    if (this.nextWave >= this.map.waves.length && this.schedule.length === 0 && this.waveRemaining.size === 0 && !this.enemies.some((e) => e.alive)) {
      this.phase = 'victory';
      this.emit({ t: 'victory' });
    }
  }

  /** Estrelas: 3 se perdeu até 10% das vidas, 2 se manteve ao menos metade, senão 1. */
  starsEarned(): number {
    if (this.phase !== 'victory') return 0;
    const ratio = this.lives / this.maxLives;
    return ratio >= 0.9 ? 3 : ratio >= 0.5 ? 2 : 1;
  }

  score(): number {
    return this.stats.kills * 10 + this.lives * 150 + Math.floor(this.gold / 2) + this.stats.earlyBonus * 3 + this.stats.bossKills * 1000;
  }

  /** Quantidade de ondas concluídas (iniciadas e sem inimigos restantes). */
  wavesCompleted(): number {
    let pending = 0;
    for (const k of this.waveRemaining.keys()) if (k < this.nextWave) pending++;
    return Math.max(0, this.nextWave - pending);
  }

  scheduledCount() {
    return this.schedule.length;
  }
}
