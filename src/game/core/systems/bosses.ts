import type { Simulation } from '../Simulation';
import type { Enemy, Tower } from '../types';
import { dist2 } from '../math';

function towersNear(sim: Simulation, x: number, y: number, radius: number): Tower[] {
  const r2 = radius * radius;
  return sim.towers
    .filter((t) => dist2(t.x, t.y, x, y) <= r2)
    .sort((a, b) => dist2(a.x, a.y, x, y) - dist2(b.x, b.y, x, y));
}

function stomp(sim: Simulation, e: Enemy, dt: number) {
  e.meleeTimer -= dt;
  if (e.meleeTimer > 0 || e.burrowed) return;
  const r2 = (e.def.radius + 30) ** 2;
  let any = false;
  for (const s of sim.soldiers) {
    if (s.alive && dist2(s.x, s.y, e.x, e.y) <= r2) {
      sim.hurtSoldier(s, e.def.melee.damage);
      any = true;
    }
  }
  e.meleeTimer = any ? e.def.melee.cooldown : 0.2;
}

function checkPhase(sim: Simulation, e: Enemy, thresholds: number[]): boolean {
  const ratio = e.hp / e.maxHp;
  const target = 1 + thresholds.filter((th) => ratio <= th).length;
  if (target > e.phase) {
    e.phase = target;
    sim.emit({ t: 'bossPhase', uid: e.uid, phase: e.phase, enemy: e.def.id });
    return true;
  }
  return false;
}

/** Mãe das Raízes: invoca larvas e prende torres com raízes a cada fase. */
function rootMother(sim: Simulation, e: Enemy, dt: number) {
  if (checkPhase(sim, e, [0.66, 0.33])) {
    sim.summon('larva', e, 4 + e.phase * 2, 60);
    for (const t of towersNear(sim, e.x, e.y, 320).slice(0, 1 + e.phase)) sim.disableTower(t, 4.5, 'roots');
    e.abilityTimer = 5;
  }
  e.abilityTimer -= dt;
  if (e.abilityTimer <= 0) {
    e.abilityTimer = e.phase === 1 ? 9 : e.phase === 2 ? 7 : 5;
    sim.summon('larva', e, 1 + e.phase, 40);
  }
  e.abilityTimer2 -= dt;
  if (e.abilityTimer2 <= 0) {
    e.abilityTimer2 = e.phase >= 3 ? 9 : 14;
    const near = towersNear(sim, e.x, e.y, 260)[0];
    if (near) sim.disableTower(near, 3.5, 'roots');
  }
}

/** Verme das Cinzas: mergulha, se desloca intocável e emerge com onda de choque. */
function ashWorm(sim: Simulation, e: Enemy, dt: number) {
  checkPhase(sim, e, [0.6, 0.3]);
  if (e.burrowed) {
    e.burrowTime -= dt;
    if (e.burrowTime <= 0) {
      e.burrowed = false;
      e.abilityTimer = e.phase >= 3 ? 8 : 10;
      sim.emit({ t: 'emerge', uid: e.uid, x: e.x, y: e.y, boss: true });
      sim.emit({ t: 'quake', x: e.x, y: e.y, radius: 160 });
      for (const t of towersNear(sim, e.x, e.y, 160)) sim.disableTower(t, 2.5, 'quake');
      for (const s of sim.soldiers) if (s.alive && dist2(s.x, s.y, e.x, e.y) <= 160 * 160) sim.hurtSoldier(s, 140);
      if (e.phase >= 2) sim.summon('larva', e, e.phase >= 3 ? 5 : 3, 30);
    }
    return;
  }
  e.abilityTimer -= dt;
  if (e.abilityTimer <= 0 && sim.enemyRemaining(e) > 380) {
    const duration = 3;
    e.burrowed = true;
    e.burrowTime = duration;
    e.status.freezeTime = 0;
    e.status.stunTime = 0;
    e.status.rootTime = 0;
    const ahead = sim.samplePath(e.pathIndex, e.dist + e.def.speed * 1.8 * duration * (e.status.slowTime > 0 ? 1 - Math.min(0.35, e.status.slowAmount) : 1));
    sim.emit({ t: 'burrow', uid: e.uid, x: e.x, y: e.y, ex: ahead.x, ey: ahead.y, boss: true });
  }
}

/** Colosso do Vazio: escudo regenerável, invocações e raios que desativam torres. */
function voidColossus(sim: Simulation, e: Enemy, dt: number) {
  if (checkPhase(sim, e, [0.66, 0.33])) {
    if (e.phase === 2) {
      e.shield = Math.max(e.shield, e.maxShield * 0.6);
      sim.summon('specter', e, 4, 50);
      sim.summon('brute', e, 2, 30);
    } else {
      e.shield = Math.max(e.shield, e.maxShield * 0.3);
      sim.summon('specter', e, 3, 50);
      e.abilityTimer2 = 2;
    }
  }
  if (e.shieldDelay > 0) e.shieldDelay -= dt;
  else if (e.shield < e.maxShield) e.shield = Math.min(e.maxShield, e.shield + e.maxShield * 0.06 * dt);

  if (e.phase >= 2) {
    e.abilityTimer -= dt;
    if (e.abilityTimer <= 0) {
      e.abilityTimer = e.phase >= 3 ? 11 : 15;
      sim.summon(e.phase >= 3 ? 'shatterer' : 'raider', e, 2, 40);
    }
  }
  if (e.phase >= 3) {
    if (e.channelTime > 0) {
      e.channelTime -= dt;
      if (e.channelTime <= 0) {
        const t = sim.towers.find((x) => x.uid === e.channelTarget);
        if (t) {
          sim.disableTower(t, 5, 'beam');
          sim.emit({ t: 'explosion', x: t.x, y: t.y, radius: 60, kind: 'void' });
        }
      }
    } else {
      e.abilityTimer2 -= dt;
      if (e.abilityTimer2 <= 0) {
        e.abilityTimer2 = 7;
        const candidates = towersNear(sim, e.x, e.y, 340).filter((t) => t.disabledTime <= 0);
        candidates.sort((a, b) => b.invested - a.invested);
        const t = candidates[0];
        if (t) {
          e.channelTime = 1.3;
          e.channelTarget = t.uid;
          sim.emit({ t: 'beamCharge', uid: e.uid, towerUid: t.uid, x: e.x, y: e.y, tx: t.x, ty: t.y });
        }
      }
    }
  }
}

export function updateBoss(sim: Simulation, e: Enemy, dt: number) {
  stomp(sim, e, dt);
  if (e.def.id === 'rootMother') rootMother(sim, e, dt);
  else if (e.def.id === 'ashWorm') ashWorm(sim, e, dt);
  else if (e.def.id === 'voidColossus') voidColossus(sim, e, dt);
}
