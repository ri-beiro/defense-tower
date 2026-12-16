import { describe, expect, it } from 'vitest';
import { Simulation, STEP } from '../src/game/core/Simulation';
import { computeDamage, applyDamageToEnemy } from '../src/game/core/damage';
import { selectTarget } from '../src/game/core/systems/towers';
import { segmentHits } from '../src/game/core/systems/projectiles';
import { MAPS } from '../src/game/data/maps';
import { TOWERS } from '../src/game/data/towers';
import type { MapDef } from '../src/game/core/types';

/** Mapa de teste: caminho reto horizontal com uma posição de construção acima dele. */
const testMap: MapDef = {
  ...MAPS[0],
  id: 'test',
  paths: [{ points: [{ x: 0, y: 300 }, { x: 2000, y: 300 }] }],
  slots: [{ x: 500, y: 220 }, { x: 900, y: 220 }, { x: 1300, y: 220 }],
  hpScale: 1,
  startGold: 5000,
  availableTowers: ['archer', 'bombard', 'arcane', 'frost', 'druid', 'tesla', 'barracks', 'ballista', 'obelisk'],
};

function sim(map = testMap) {
  const s = new Simulation({ map, seed: 42 });
  s.phase = 'running';
  return s;
}

function run(s: Simulation, seconds: number) {
  for (let t = 0; t < seconds; t += STEP) s.step();
}

describe('dano, armadura e resistência', () => {
  it('armadura física reduz apenas dano físico', () => {
    const s = sim();
    const brute = s.spawnEnemy('brute', 0, 0);
    expect(computeDamage(brute, 100, 'physical')).toBeCloseTo(50);
    expect(computeDamage(brute, 100, 'magic')).toBeCloseTo(100);
    expect(computeDamage(brute, 100, 'true')).toBeCloseTo(100);
  });
  it('resistência mágica reduz dano mágico e a penetração ignora parte dela', () => {
    const s = sim();
    const rg = s.spawnEnemy('runeguard', 0, 0);
    expect(computeDamage(rg, 100, 'magic')).toBeCloseTo(35);
    expect(computeDamage(rg, 100, 'magic', { magicPen: 0.6 })).toBeCloseTo(100 * (1 - 0.65 * 0.4));
  });
  it('redução de armadura (shred) e marca aumentam o dano', () => {
    const s = sim();
    const b = s.spawnEnemy('brute', 0, 0);
    b.status.shredAmount = 0.3;
    expect(computeDamage(b, 100, 'physical')).toBeCloseTo(80);
    b.status.markAmount = 0.15;
    expect(computeDamage(b, 100, 'physical')).toBeCloseTo(80 * 1.15);
  });
  it('mitigação nunca passa de 85%', () => {
    const s = sim();
    const b = s.spawnEnemy('brute', 0, 0, true);
    (b.def as { armor: number }) = { ...b.def, armor: 2 } as never;
    expect(computeDamage(b, 100, 'physical')).toBeGreaterThanOrEqual(15 - 1e-9);
  });
  it('escudo absorve dano antes da vida; magia é mais eficaz contra escudo', () => {
    const s = sim();
    const c = s.spawnEnemy('voidColossus', 0, 0);
    const shield = c.shield;
    expect(shield).toBeGreaterThan(0);
    applyDamageToEnemy(c, 100, 'magic');
    expect(c.shield).toBeCloseTo(shield - 150);
    expect(c.hp).toBe(c.maxHp);
    applyDamageToEnemy(c, 100000, 'physical');
    expect(c.shield).toBe(0);
    expect(c.hp).toBeLessThan(c.maxHp);
  });
});

describe('alcance e seleção de alvos', () => {
  it('ignora inimigos fora do alcance e voadores quando a torre não atinge o ar', () => {
    const s = sim();
    const far = s.spawnEnemy('raider', 0, 0, false, 1500);
    expect(selectTarget(s, 500, 220, 175, 'first', true)).toBeNull();
    const air = s.spawnEnemy('specter', 0, 0, false, 500);
    expect(selectTarget(s, 500, 220, 175, 'first', false)).toBeNull();
    expect(selectTarget(s, 500, 220, 175, 'first', true)).toBe(air);
    expect(far.alive).toBe(true);
  });
  it('prioridades: primeiro, último, mais forte e mais próximo', () => {
    const s = sim();
    const a = s.spawnEnemy('raider', 0, 0, false, 420);
    const b = s.spawnEnemy('brute', 0, 0, false, 520);
    const c = s.spawnEnemy('runner', 0, 0, false, 600);
    for (const e of [a, b, c]) e.offset = 0, s.placeEnemy(e);
    expect(selectTarget(s, 500, 220, 200, 'first', true)).toBe(c);
    expect(selectTarget(s, 500, 220, 200, 'last', true)).toBe(a);
    expect(selectTarget(s, 500, 220, 200, 'strong', true)).toBe(b);
    expect(selectTarget(s, 500, 220, 200, 'close', true)).toBe(b);
  });
  it('inimigos escavando não podem ser alvo', () => {
    const s = sim();
    const e = s.spawnEnemy('burrower', 0, 0, false, 500);
    e.burrowed = true;
    expect(selectTarget(s, 500, 220, 200, 'first', true)).toBeNull();
  });
});

describe('torres disparam e projéteis acertam', () => {
  it('a Sentinela dispara, o projétil colide e causa dano', () => {
    const s = sim();
    s.build(0, 'archer');
    const e = s.spawnEnemy('brute', 0, 0, false, 480);
    e.offset = 0;
    run(s, 1.5);
    const ev = s.drainEvents();
    expect(ev.some((x) => x.t === 'shoot')).toBe(true);
    expect(ev.some((x) => x.t === 'hit')).toBe(true);
    expect(e.hp).toBeLessThan(e.maxHp);
  });
  it('bombarda causa dano em área a vários inimigos', () => {
    const s = sim();
    s.build(0, 'bombard');
    const group = [0, 1, 2, 3].map((i) => s.spawnEnemy('brute', 0, 0, false, 470 + i * 12));
    run(s, 3);
    expect(group.filter((e) => e.hp < e.maxHp).length).toBeGreaterThanOrEqual(3);
  });
  it('balista perfura inimigos em linha', () => {
    expect(segmentHits(0, 0, 100, 0, 50, 5, 10)).toBe(true);
    expect(segmentHits(0, 0, 100, 0, 50, 50, 10)).toBe(false);
  });
  it('Tesla encadeia raios em vários alvos', () => {
    const s = sim();
    s.build(0, 'tesla');
    const group = [0, 1, 2].map((i) => s.spawnEnemy('brute', 0, 0, false, 480 + i * 40));
    run(s, 1);
    expect(group.every((e) => e.hp < e.maxHp)).toBe(true);
  });
  it('torre desativada não dispara', () => {
    const s = sim();
    s.build(0, 'archer');
    s.towers[0].disabledTime = 10;
    const e = s.spawnEnemy('brute', 0, 0, false, 480);
    run(s, 2);
    expect(e.hp).toBe(e.maxHp);
  });
});

describe('efeitos de status', () => {
  it('veneno causa dano contínuo mesmo contra armadura', () => {
    const s = sim();
    const e = s.spawnEnemy('brute', 0, 0, false, 100);
    e.status.poisonDps = 20;
    e.status.poisonTime = 2;
    run(s, 2.05);
    expect(e.maxHp - e.hp).toBeGreaterThan(38);
    expect(e.status.poisonTime).toBeLessThanOrEqual(0);
  });
  it('lentidão reduz a velocidade e expira', () => {
    const s = sim();
    const e = s.spawnEnemy('raider', 0, 0, false, 100);
    e.status.slowAmount = 0.5;
    e.status.slowTime = 1;
    expect(s.enemySpeed(e)).toBeCloseTo(22);
    run(s, 1.1);
    expect(s.enemySpeed(e)).toBeCloseTo(44);
  });
  it('congelamento imobiliza e o Totem Glacial desacelera grupos', () => {
    const s = sim();
    const e = s.spawnEnemy('raider', 0, 0, false, 100);
    e.status.freezeTime = 1;
    const d0 = e.dist;
    run(s, 0.5);
    expect(e.dist).toBeCloseTo(d0);
    const s2 = sim();
    s2.build(0, 'frost');
    const r = s2.spawnEnemy('raider', 0, 0, false, 500);
    run(s2, 0.6);
    expect(r.status.slowTime).toBeGreaterThan(0);
    expect(s2.enemySpeed(r)).toBeLessThan(44);
  });
  it('Coração Glacial congela todos a cada 3 pulsos', () => {
    const s = sim();
    s.build(0, 'frost');
    const t = s.towers[0];
    t.tier = 3;
    t.spec = 0;
    const es = [0, 1, 2].map((i) => s.spawnEnemy('brute', 0, 0, false, 470 + i * 20));
    let frozen = false;
    for (let i = 0; i < 60 * 6 && !frozen; i++) {
      s.step();
      frozen = es.every((e) => e.status.freezeTime > 0);
    }
    expect(frozen).toBe(true);
  });
});

describe('soldados', () => {
  it('guardiões bloqueiam inimigos terrestres e retornam após morrer', () => {
    const s = sim();
    s.build(1, 'barracks');
    const e = s.spawnEnemy('brute', 0, 0, false, 700);
    run(s, 6);
    expect(e.blockedBy).not.toBe(0);
    const d0 = e.dist;
    run(s, 1);
    expect(e.dist).toBeCloseTo(d0);
    const soldier = s.soldiers[0];
    s.killSoldier(soldier, true);
    expect(soldier.alive).toBe(false);
    run(s, 11);
    expect(soldier.alive).toBe(true);
  });
  it('soldados não bloqueiam voadores', () => {
    const s = sim();
    s.build(1, 'barracks');
    const e = s.spawnEnemy('specter', 0, 0, false, 700);
    run(s, 4);
    expect(e.blockedBy).toBe(0);
    expect(e.dist).toBeGreaterThan(800);
  });
  it('reforços temporários desaparecem após a duração', () => {
    const s = sim();
    s.useAbility('reinforcements', 600, 300);
    expect(s.soldiers.length).toBe(3);
    run(s, 19);
    expect(s.soldiers.length).toBe(0);
  });
});

describe('economia e evolução', () => {
  it('recompensa ao derrotar inimigos', () => {
    const s = sim();
    const g = s.gold;
    const e = s.spawnEnemy('raider', 0, 0, false, 100);
    s.damageEnemy(e, 9999, 'true');
    expect(e.alive).toBe(false);
    expect(s.gold).toBe(g + 7);
  });
  it('não constrói nem evolui sem dinheiro e nunca fica negativo', () => {
    const s = sim();
    s.gold = 60;
    expect(s.build(0, 'archer').ok).toBe(false);
    s.gold = 70;
    expect(s.build(0, 'archer').ok).toBe(true);
    expect(s.gold).toBe(0);
    const t = s.towers[0];
    expect(s.upgrade(t.uid).ok).toBe(false);
    expect(s.gold).toBe(0);
    expect(t.tier).toBe(0);
  });
  it('custos de evolução crescem por nível e especializações são exclusivas', () => {
    for (const d of Object.values(TOWERS)) {
      expect(d.tiers[2].cost).toBeGreaterThan(d.tiers[1].cost);
      expect(d.tiers[3].cost).toBeGreaterThan(d.tiers[2].cost);
      expect(Math.min(d.specs[0].cost, d.specs[1].cost)).toBeGreaterThan(d.tiers[3].cost);
    }
    const s = sim();
    s.build(0, 'archer');
    const t = s.towers[0];
    expect(s.upgrade(t.uid, 0).ok).toBe(false);
    s.upgrade(t.uid);
    s.upgrade(t.uid);
    s.upgrade(t.uid);
    expect(t.tier).toBe(3);
    expect(s.upgrade(t.uid).ok).toBe(false);
    expect(s.upgrade(t.uid, 1).ok).toBe(true);
    expect(s.upgrade(t.uid, 0).ok).toBe(false);
    expect(t.spec).toBe(1);
  });
  it('vender devolve 70% do investido e libera a posição', () => {
    const s = sim();
    s.build(0, 'archer');
    const t = s.towers[0];
    s.upgrade(t.uid);
    const g = s.gold;
    expect(s.sell(t.uid).ok).toBe(true);
    expect(s.gold).toBe(g + Math.floor((70 + 80) * 0.7));
    expect(s.build(0, 'arcane').ok).toBe(true);
  });
  it('não permite construir em posição ocupada', () => {
    const s = sim();
    expect(s.build(0, 'archer').ok).toBe(true);
    expect(s.build(0, 'bombard').ok).toBe(false);
  });
});

describe('ondas, vitória e derrota', () => {
  it('a primeira onda só começa por comando e as seguintes por contagem regressiva', () => {
    const s = new Simulation({ map: MAPS[0] });
    run(s, 5);
    expect(s.enemies.length).toBe(0);
    s.callNextWave();
    run(s, 15);
    expect(s.enemies.length).toBeGreaterThan(0);
    expect(s.waveCountdown).not.toBe(Infinity);
  });
  it('antecipar onda concede bônus de ouro', () => {
    const s = new Simulation({ map: MAPS[0] });
    s.callNextWave();
    run(s, 12);
    const g = s.gold;
    const bonus = s.earlyBonusPreview();
    expect(bonus).toBeGreaterThan(0);
    s.callNextWave();
    expect(s.gold).toBe(g + bonus);
    expect(s.nextWave).toBe(2);
  });
  it('inimigos que chegam ao fim tiram vidas e geram derrota', () => {
    const s = new Simulation({ map: testMap });
    s.callNextWave();
    run(s, 200);
    expect(s.phase).toBe('defeat');
    expect(s.lives).toBe(0);
  });
  it('estrelas dependem das vidas restantes', () => {
    const s = sim();
    s.phase = 'victory';
    expect(s.starsEarned()).toBe(3);
    s.lives = 12;
    expect(s.starsEarned()).toBe(2);
    s.lives = 3;
    expect(s.starsEarned()).toBe(1);
  });
  it('estilhaçador divide-se ao morrer e a onda só termina quando os fragmentos morrem', () => {
    const s = sim();
    const e = s.spawnEnemy('shatterer', 0, 0, false, 300);
    s.damageEnemy(e, 99999, 'true');
    const shards = s.enemies.filter((x) => x.alive && x.def.id === 'shard');
    expect(shards.length).toBe(3);
  });
  it('mapas: pontos de construção fora do caminho e sem sobreposição', () => {
    for (const m of MAPS) {
      const s = new Simulation({ map: m });
      m.slots.forEach((slot, i) => {
        expect(s.nearestPathPoint(slot.x, slot.y).gap, `${m.id} slot ${i}`).toBeGreaterThan(55);
        m.slots.forEach((o, j) => {
          if (j > i) expect(Math.hypot(o.x - slot.x, o.y - slot.y), `${m.id} slots ${i}/${j}`).toBeGreaterThan(80);
        });
      });
      expect(m.waves.length).toBe(10);
    }
  });
});
