import type { Simulation } from '../Simulation';
import type { Enemy, Soldier } from '../types';
import { dist2 } from '../math';

const LEASH = 105;
const TEMP_LEASH = 135;

function findTarget(sim: Simulation, s: Soldier): Enemy | null {
  const leash = s.temporary ? TEMP_LEASH : LEASH;
  const l2 = leash * leash;
  let freeBest: Enemy | null = null;
  let freeD = Infinity;
  let anyBest: Enemy | null = null;
  let anyD = Infinity;
  for (const e of sim.enemies) {
    if (!sim.isTargetable(e) || e.def.flying) continue;
    if (dist2(e.x, e.y, s.homeX, s.homeY) > l2) continue;
    const d = dist2(e.x, e.y, s.x, s.y);
    const blockable = !e.def.boss && e.blockedBy === 0;
    if (blockable && d < freeD) {
      freeD = d;
      freeBest = e;
    }
    if (d < anyD) {
      anyD = d;
      anyBest = e;
    }
  }
  return freeBest ?? anyBest;
}

/**
 * Guardiões: buscam inimigos terrestres próximos ao ponto de reunião, bloqueiam
 * um inimigo cada e lutam até morrer. Renascem no quartel após o tempo de recarga.
 */
export function updateSoldiers(sim: Simulation, dt: number) {
  let removeTemp = false;
  for (const s of sim.soldiers) {
    if (s.temporary) {
      s.life -= dt;
      if (s.life <= 0 && s.alive) {
        sim.killSoldier(s, false);
        removeTemp = true;
        continue;
      }
    }
    if (!s.alive) {
      if (s.temporary) {
        removeTemp = true;
        continue;
      }
      const tower = sim.towers.find((t) => t.uid === s.towerUid);
      if (!tower) continue;
      if (tower.disabledTime > 0) continue;
      s.respawnTime -= dt;
      if (s.respawnTime <= 0) {
        s.alive = true;
        s.hp = s.maxHp;
        s.x = tower.x;
        s.y = tower.y + 12;
        s.targetUid = 0;
      }
      continue;
    }
    // regeneração lenta fora de combate
    if (!s.targetUid && s.hp < s.maxHp) s.hp = Math.min(s.maxHp, s.hp + s.maxHp * 0.06 * dt);

    let target = s.targetUid ? sim.enemies.find((e) => e.uid === s.targetUid) ?? null : null;
    const leash = s.temporary ? TEMP_LEASH : LEASH;
    if (target && (!sim.isTargetable(target) || target.def.flying || dist2(target.x, target.y, s.homeX, s.homeY) > (leash + 25) ** 2)) {
      if (target.blockedBy === s.uid) target.blockedBy = 0;
      target = null;
      s.targetUid = 0;
    }
    // prefira trocar para um inimigo livre se o atual já está bloqueado por outro soldado
    if (!target || (target.blockedBy !== s.uid && target.blockedBy !== 0)) {
      const candidate = findTarget(sim, s);
      if (candidate && candidate !== target) {
        if (target && target.blockedBy === s.uid) target.blockedBy = 0;
        target = candidate;
        s.targetUid = candidate.uid;
      }
    }
    if (target) {
      const reach = target.def.radius + 12;
      const dx = target.x - s.x;
      const dy = target.y - s.y;
      const d = Math.sqrt(dx * dx + dy * dy);
      if (d > reach) {
        const stepLen = Math.min(d - reach + 1, s.speed * dt);
        s.x += (dx / d) * stepLen;
        s.y += (dy / d) * stepLen;
      } else {
        if (target.blockedBy === 0 && !target.def.boss && !target.burrowed) target.blockedBy = s.uid;
        s.timer -= dt;
        if (s.timer <= 0) {
          s.timer = s.cooldown;
          sim.damageEnemy(target, s.damage, 'physical', { kind: 'melee', silent: s.damage < 10 });
        }
      }
    } else {
      const dx = s.homeX - s.x;
      const dy = s.homeY - s.y;
      const d = Math.sqrt(dx * dx + dy * dy);
      if (d > 2) {
        const stepLen = Math.min(d, s.speed * dt);
        s.x += (dx / d) * stepLen;
        s.y += (dy / d) * stepLen;
      }
    }
  }
  if (removeTemp) sim.soldiers = sim.soldiers.filter((s) => !(s.temporary && (!s.alive || s.life <= 0)));
}
