import type { Simulation } from '../Simulation';
import type { Enemy, Projectile } from '../types';
import { dist2 } from '../math';
import { enemiesInRadius, selectTarget, targetMult } from './towers';

function applyOnHit(sim: Simulation, p: Projectile, e: Enemy) {
  const st = p.stats;
  const tower = sim.towers.find((t) => t.uid === p.towerUid);
  sim.damageEnemy(e, st.damage * p.damageMult * targetMult(st, e), st.dmgType, {
    armorPen: st.armorPen,
    magicPen: st.magicPen,
    tower,
    crit: p.crit,
    kind: p.kind,
  });
  const s = e.status;
  if (st.markOnHit) {
    s.markAmount = Math.max(s.markAmount, st.markOnHit.amount);
    s.markTime = Math.max(s.markTime, st.markOnHit.duration);
  }
  if (st.poison) {
    s.poisonDps = Math.max(s.poisonTime > 0 ? s.poisonDps : 0, st.poison.dps * p.damageMult);
    s.poisonTime = Math.max(s.poisonTime, st.poison.duration);
    s.poisonSource = p.towerUid;
    if (st.poisonSpread) {
      const others = enemiesInRadius(sim, e.x, e.y, 95, true)
        .filter((o) => o !== e)
        .slice(0, st.poisonSpread);
      for (const o of others) {
        o.status.poisonDps = Math.max(o.status.poisonTime > 0 ? o.status.poisonDps : 0, st.poison.dps * 0.75 * p.damageMult);
        o.status.poisonTime = Math.max(o.status.poisonTime, st.poison.duration);
        o.status.poisonSource = p.towerUid;
      }
      if (others.length) sim.emit({ t: 'poisonSpread', from: { x: e.x, y: e.y }, to: others.map((o) => ({ x: o.x, y: o.y })) });
    }
  }
  if (st.rootChance && e.alive && !e.def.flying && sim.rng.chance(st.rootChance)) {
    s.rootTime = Math.max(s.rootTime, (st.rootDuration ?? 1) * (e.def.boss ? 0.3 : 1));
  }
  if (st.slow && e.alive) {
    s.slowAmount = Math.max(s.slowTime > 0 ? s.slowAmount : 0, st.slow.amount);
    s.slowTime = Math.max(s.slowTime, st.slow.duration);
  }
}

function explode(sim: Simulation, p: Projectile) {
  const st = p.stats;
  const radius = st.splash ?? 50;
  const tower = sim.towers.find((t) => t.uid === p.towerUid);
  const kind = st.burnZone ? 'fire' : st.armorShred ? 'siege' : 'bomb';
  sim.emit({ t: 'explosion', x: p.tx, y: p.ty, radius, kind });
  for (const e of enemiesInRadius(sim, p.tx, p.ty, radius, st.hitsAir)) {
    // dano diminui levemente na borda da explosão
    const d = Math.sqrt(dist2(e.x, e.y, p.tx, p.ty));
    const falloff = 1 - 0.35 * Math.min(1, d / radius);
    if (st.armorShred) {
      e.status.shredAmount = Math.max(e.status.shredAmount, st.armorShred.amount);
      e.status.shredTime = Math.max(e.status.shredTime, st.armorShred.duration);
    }
    sim.damageEnemy(e, st.damage * p.damageMult * falloff * targetMult(st, e), st.dmgType, { armorPen: st.armorPen, tower, kind: 'bomb' });
  }
  if (st.burnZone) {
    sim.addZone({ kind: 'fire', x: p.tx, y: p.ty, radius: st.burnZone.radius, time: st.burnZone.duration, dps: st.burnZone.dps * p.damageMult, rootDuration: 0 });
  }
}

export function updateProjectiles(sim: Simulation, dt: number) {
  const list = sim.projectiles;
  for (let i = list.length - 1; i >= 0; i--) {
    const p = list[i];
    if (!p.alive) {
      list.splice(i, 1);
      continue;
    }
    const st = p.stats;
    if (p.kind === 'bombard') {
      p.t += dt;
      const k = Math.min(1, p.t / p.duration);
      p.x = p.sx + (p.tx - p.sx) * k;
      p.y = p.sy + (p.ty - p.sy) * k;
      if (k >= 1) {
        explode(sim, p);
        list.splice(i, 1);
        sim.releaseProjectile(p);
      }
      continue;
    }
    if (p.kind === 'ballista') {
      const nx = p.x + p.vx * dt;
      const ny = p.y + p.vy * dt;
      p.travelled += p.speed * dt;
      // colisão ao longo do segmento percorrido
      for (const e of sim.enemies) {
        if (!sim.isTargetable(e) || p.hitSet.includes(e.uid)) continue;
        if (e.def.flying && !st.hitsAir) continue;
        const r = e.def.radius + 8;
        if (segmentHits(p.x, p.y, nx, ny, e.x, e.y - e.def.radius * 0.5, r)) {
          p.hitSet.push(e.uid);
          applyOnHit(sim, p, e);
          p.pierceLeft--;
          p.damageMult *= 0.9;
          if (p.pierceLeft <= 0) break;
        }
      }
      p.x = nx;
      p.y = ny;
      if (p.pierceLeft <= 0 || p.travelled >= p.maxTravel) {
        list.splice(i, 1);
        sim.releaseProjectile(p);
      }
      continue;
    }
    // projéteis teleguiados
    let target = sim.enemies.find((e) => e.uid === p.targetUid);
    if (!target || !sim.isTargetable(target)) {
      // redireciona para o inimigo mais próximo: projéteis nunca "somem" sem motivo
      const next = selectTarget(sim, p.x, p.y, 140, 'close', st.hitsAir, new Set(p.hitSet));
      if (next) {
        p.targetUid = next.uid;
        target = next;
      } else {
        list.splice(i, 1);
        sim.releaseProjectile(p);
        continue;
      }
    }
    const tx = target.x;
    const ty = target.y - target.def.radius * 0.6;
    const dx = tx - p.x;
    const dy = ty - p.y;
    const d = Math.sqrt(dx * dx + dy * dy);
    const stepLen = p.speed * dt;
    if (d <= stepLen + target.def.radius * 0.5) {
      p.x = tx;
      p.y = ty;
      p.hitSet.push(target.uid);
      applyOnHit(sim, p, target);
      if (p.bouncesLeft > 0) {
        p.bouncesLeft--;
        const next = selectTarget(sim, p.x, p.y, st.bounceRange ?? 120, 'close', st.hitsAir, new Set(p.hitSet));
        if (next) {
          p.targetUid = next.uid;
          p.damageMult *= 0.85;
          continue;
        }
      }
      list.splice(i, 1);
      sim.releaseProjectile(p);
      continue;
    }
    p.vx = (dx / d) * p.speed;
    p.vy = (dy / d) * p.speed;
    p.x += p.vx * dt;
    p.y += p.vy * dt;
    p.tx = tx;
    p.ty = ty;
  }
}

export function segmentHits(ax: number, ay: number, bx: number, by: number, cx: number, cy: number, r: number): boolean {
  const abx = bx - ax;
  const aby = by - ay;
  const len2 = abx * abx + aby * aby || 1;
  let t = ((cx - ax) * abx + (cy - ay) * aby) / len2;
  t = t < 0 ? 0 : t > 1 ? 1 : t;
  const px = ax + abx * t;
  const py = ay + aby * t;
  return (px - cx) * (px - cx) + (py - cy) * (py - cy) <= r * r;
}
