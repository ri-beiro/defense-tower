import type { Simulation } from '../Simulation';
import type { Enemy, TargetPriority, Tower, TowerStats } from '../types';
import { dist2 } from '../math';

/** Seleção de alvo centralizada — usada pelas torres e pelos testes. */
export function selectTarget(sim: Simulation, x: number, y: number, range: number, priority: TargetPriority, hitsAir: boolean, exclude?: Set<number>): Enemy | null {
  let best: Enemy | null = null;
  let bestScore = Infinity;
  const r2 = range * range;
  for (const e of sim.enemies) {
    if (!sim.isTargetable(e)) continue;
    if (e.def.flying && !hitsAir) continue;
    if (exclude && exclude.has(e.uid)) continue;
    const d2 = dist2(x, y, e.x, e.y);
    if (d2 > r2 + e.def.radius * e.def.radius) continue;
    let score: number;
    switch (priority) {
      case 'first':
        score = sim.enemyRemaining(e);
        break;
      case 'last':
        score = -sim.enemyRemaining(e);
        break;
      case 'strong':
        score = -(e.hp + e.shield);
        break;
      default:
        score = d2;
    }
    if (score < bestScore) {
      bestScore = score;
      best = e;
    }
  }
  return best;
}

export function enemiesInRadius(sim: Simulation, x: number, y: number, radius: number, hitsAir: boolean): Enemy[] {
  const out: Enemy[] = [];
  for (const e of sim.enemies) {
    if (!sim.isTargetable(e)) continue;
    if (e.def.flying && !hitsAir) continue;
    if (dist2(x, y, e.x, e.y) <= (radius + e.def.radius * 0.6) ** 2) out.push(e);
  }
  return out;
}

/** Multiplicador de dano específico do alvo (bônus contra chefes, elites, alvos com muita vida). */
export function targetMult(st: TowerStats, e: Enemy): number {
  let m = 1;
  if (e.def.boss && st.bossBonus) m += st.bossBonus;
  if (e.elite && st.eliteBonus) m += st.eliteBonus;
  if (st.highHpBonus && e.maxHp >= 400) m += st.highHpBonus;
  return m;
}

function fireProjectile(sim: Simulation, t: Tower, st: TowerStats, target: Enemy, dmgMult: number) {
  const p = sim.acquireProjectile();
  const style = t.def.style;
  p.uid = sim.uid();
  p.kind = t.def.id;
  p.towerUid = t.uid;
  p.x = t.x;
  p.y = t.y - 34;
  p.sx = p.x;
  p.sy = p.y;
  p.targetUid = target.uid;
  p.stats = st;
  p.damageMult = dmgMult;
  p.t = 0;
  p.alive = true;
  p.hitSet.length = 0;
  p.tier = t.tier;
  p.spec = t.spec;
  p.crit = false;
  p.bouncesLeft = st.bounces ?? 0;
  if (style === 'lob') {
    const flight = st.projectileSpeed ?? 0.85;
    const lead = sim.enemySpeed(target) * flight;
    const ahead = sim.samplePath(target.pathIndex, target.dist + lead);
    p.tx = ahead.x - ahead.dy * target.offset;
    p.ty = ahead.y + ahead.dx * target.offset;
    p.duration = flight;
    p.speed = 0;
  } else if (style === 'bolt') {
    const speed = st.projectileSpeed ?? 1000;
    const tt = Math.sqrt(dist2(p.x, p.y, target.x, target.y)) / speed;
    const ahead = sim.samplePath(target.pathIndex, target.dist + sim.enemySpeed(target) * tt);
    const ax = ahead.x - ahead.dy * target.offset;
    const ay = ahead.y + ahead.dx * target.offset;
    const len = Math.sqrt(dist2(p.x, p.y, ax, ay)) || 1;
    p.vx = ((ax - p.x) / len) * speed;
    p.vy = ((ay - p.y) / len) * speed;
    p.speed = speed;
    p.pierceLeft = st.pierce ?? 1;
    p.travelled = 0;
    p.maxTravel = st.range * 1.45;
    p.tx = ax;
    p.ty = ay;
  } else {
    p.speed = st.projectileSpeed ?? 600;
    p.tx = target.x;
    p.ty = target.y;
  }
  if (st.critChance && sim.rng.chance(st.critChance)) {
    p.crit = true;
    p.damageMult *= st.critMult ?? 2;
  }
  sim.projectiles.push(p);
  sim.emit({ t: 'shoot', towerUid: t.uid, tower: t.def.id, x: t.x, y: t.y, tx: target.x, ty: target.y, tier: t.tier, spec: t.spec });
}

function chainLightning(sim: Simulation, t: Tower, st: TowerStats, first: Enemy, dmgMult: number) {
  const hit = new Set<number>();
  const points = [{ x: t.x, y: t.y - 52 }];
  let cur: Enemy | null = first;
  let dmg = st.damage * dmgMult;
  const chains = st.chains ?? 1;
  let stunned = false;
  for (let i = 0; i < chains && cur; i++) {
    hit.add(cur.uid);
    points.push({ x: cur.x, y: cur.y - cur.def.radius * 0.6 });
    sim.damageEnemy(cur, dmg * targetMult(st, cur), st.dmgType, { magicPen: st.magicPen, tower: t, kind: 'tesla' });
    if (st.stunChance && cur.alive && sim.rng.chance(st.stunChance)) {
      cur.status.stunTime = Math.max(cur.status.stunTime, (st.stunDuration ?? 1) * (cur.def.boss ? 0.3 : 1));
      stunned = true;
    }
    dmg *= st.chainFalloff ?? 0.8;
    const from: Enemy = cur;
    cur = selectTarget(sim, from.x, from.y, st.chainRange ?? 100, 'close', st.hitsAir, hit);
  }
  sim.emit({ t: 'chain', points, tier: t.tier + (t.spec >= 0 ? 1 : 0), stun: stunned });
  sim.emit({ t: 'shoot', towerUid: t.uid, tower: t.def.id, x: t.x, y: t.y, tx: first.x, ty: first.y, tier: t.tier, spec: t.spec });
}

function frostPulse(sim: Simulation, t: Tower, st: TowerStats, range: number, dmgMult: number) {
  t.pulseCount++;
  const massFreeze = !!st.freezeEvery && t.pulseCount % st.freezeEvery === 0;
  const targets = enemiesInRadius(sim, t.x, t.y, range, st.hitsAir);
  for (const e of targets) {
    const s = e.status;
    if (st.slow) {
      s.slowAmount = Math.max(s.slowTime > 0 ? s.slowAmount : 0, st.slow.amount);
      s.slowTime = Math.max(s.slowTime, st.slow.duration);
    }
    if (st.frozenVulnerability) s.vulnAmount = Math.max(s.vulnAmount, st.frozenVulnerability);
    const freeze = massFreeze || (!!st.freezeChance && sim.rng.chance(st.freezeChance));
    if (freeze && (st.freezeDuration ?? 0) > 0) {
      const dur = (st.freezeDuration ?? 1) * (e.def.boss ? 0.25 : 1);
      if (s.freezeTime <= 0) sim.emit({ t: 'freeze', uid: e.uid, x: e.x, y: e.y });
      s.freezeTime = Math.max(s.freezeTime, dur);
      e.channelTime = 0;
      if (st.shatterDamage) sim.damageEnemy(e, st.shatterDamage * dmgMult, 'magic', { tower: t, kind: 'frost' });
    }
    if (e.alive) sim.damageEnemy(e, st.damage * dmgMult, st.dmgType, { magicPen: st.magicPen, tower: t, kind: 'frost', silent: st.damage < 8 });
  }
  sim.emit({ t: 'pulse', x: t.x, y: t.y, radius: range, freeze: massFreeze });
  sim.emit({ t: 'shoot', towerUid: t.uid, tower: t.def.id, x: t.x, y: t.y, tx: t.x, ty: t.y, tier: t.tier, spec: t.spec });
}

export function updateTowers(sim: Simulation, dt: number) {
  for (const t of sim.towers) {
    const st = sim.towerStats(t);
    const style = t.def.style;
    if (style === 'aura' || style === 'barracks') continue;
    if (t.disabledTime > 0) continue;
    const aura = sim.auraFor(t);
    const range = sim.effectiveRange(t, aura);
    t.cooldown -= dt * (1 + aura.rateMult);
    const target = selectTarget(sim, t.x, t.y, range, t.priority, st.hitsAir);
    if (target) t.angle = Math.atan2(target.y - t.y, target.x - t.x);
    // zona de raízes da especialização Raízes Ancestrais
    if (st.rootZone && target) {
      t.rootZoneTimer -= dt;
      if (t.rootZoneTimer <= 0) {
        t.rootZoneTimer = st.rootZone.every;
        const ahead = sim.samplePath(target.pathIndex, target.dist + 40);
        sim.addZone({ kind: 'roots', x: ahead.x, y: ahead.y, radius: st.rootZone.radius, time: st.rootZone.duration, dps: 0, rootDuration: st.rootDuration ?? 1.5 });
        sim.emit({ t: 'rootZone', x: ahead.x, y: ahead.y, radius: st.rootZone.radius, duration: st.rootZone.duration });
      }
    }
    if (t.cooldown > 0 || !target) continue;
    t.cooldown = st.cooldown;
    const dmgMult = 1 + aura.damageMult;
    if (style === 'chain') chainLightning(sim, t, st, target, dmgMult);
    else if (style === 'pulse') frostPulse(sim, t, st, range, dmgMult);
    else {
      const shots = st.multishot ?? 1;
      const used = new Set<number>();
      let tgt: Enemy | null = target;
      for (let i = 0; i < shots; i++) {
        if (!tgt) tgt = target;
        fireProjectile(sim, t, st, tgt, dmgMult);
        used.add(tgt.uid);
        tgt = selectTarget(sim, t.x, t.y, range, t.priority, st.hitsAir, used);
      }
    }
  }
}
