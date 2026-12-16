import { describe, expect, it } from 'vitest';
import { SaveStore, memoryAdapter, migrate, defaultSave, SAVE_KEY, SAVE_VERSION } from '../src/game/persistence/save';
import { applyBattleResult, buyUpgrade, isMapUnlocked, refundUpgrades, survivalUnlocked, towersForMap, unlockedTowers, type BattleSummary } from '../src/game/progression/progression';
import { buildModifiers, canBuyUpgrade } from '../src/game/data/upgrades';
import { MAPS } from '../src/game/data/maps';
import { Simulation } from '../src/game/core/Simulation';

function summary(o: Partial<BattleSummary> = {}): BattleSummary {
  return {
    mapId: MAPS[0].id,
    survival: false,
    victory: true,
    stars: 3,
    score: 5000,
    lives: 20,
    maxLives: 20,
    wavesCompleted: 10,
    time: 600,
    stats: {
      kills: 150, bossKills: 1, leaks: 0, goldEarned: 2400, goldSpent: 2000, towersBuilt: 8, upgrades: 10, specs: 2,
      abilitiesUsed: 5, earlyCalls: 3, earlyBonus: 90, killsByEnemy: { raider: 100, rootMother: 1 }, towersByType: {}, sold: 0, maxSimultaneous: 20,
    },
    seenEnemies: ['raider', 'runner'],
    towerCount: 8,
    ...o,
  } as BattleSummary;
}

describe('salvamento', () => {
  it('salva e restaura o progresso', () => {
    const adapter = memoryAdapter();
    const a = new SaveStore(adapter);
    a.update((d) => {
      d.crystals = 9;
      d.settings.music = 0.25;
      d.upgrades.push('eco1');
    });
    const b = new SaveStore(adapter);
    expect(b.get().crystals).toBe(9);
    expect(b.get().settings.music).toBe(0.25);
    expect(b.get().upgrades).toEqual(['eco1']);
    expect(b.get().version).toBe(SAVE_VERSION);
  });

  it('migra saves da versão 1', () => {
    const d = migrate({ version: 1, crystals: 4, stars: { 'amber-grove': 2 }, upgrades: ['def1'] });
    expect(d.version).toBe(SAVE_VERSION);
    expect(d.maps['amber-grove']).toMatchObject({ stars: 2, completed: true });
    expect(d.crystals).toBe(4);
    expect(d.upgrades).toEqual(['def1']);
    expect(d.settings).toEqual(defaultSave().settings);
  });

  it('preenche campos novos ausentes e tolera lixo', () => {
    const d = migrate({ version: SAVE_VERSION, crystals: 3, settings: { music: 0.1 } });
    expect(d.settings.sfx).toBe(defaultSave().settings.sfx);
    expect(d.stats.killsByEnemy).toEqual({});
    expect(migrate(null)).toEqual(defaultSave());
    expect(migrate('x')).toEqual(defaultSave());
  });

  it('save corrompido vira backup e o jogo recomeça limpo', () => {
    const adapter = memoryAdapter();
    adapter.save(SAVE_KEY, '{quebrado');
    const s = new SaveStore(adapter);
    expect(s.get().crystals).toBe(0);
    expect(adapter.load(SAVE_KEY + '.corrupt')).toBe('{quebrado');
  });

  it('reset apaga o progresso', () => {
    const adapter = memoryAdapter();
    const s = new SaveStore(adapter);
    s.update((d) => void (d.crystals = 50));
    s.reset();
    expect(s.get().crystals).toBe(0);
    expect(adapter.load(SAVE_KEY)).toBeNull();
  });
});

describe('progressão', () => {
  it('libera fases e torres em sequência', () => {
    const save = defaultSave();
    expect(isMapUnlocked(save, MAPS[0].id)).toBe(true);
    expect(isMapUnlocked(save, MAPS[1].id)).toBe(false);
    expect(unlockedTowers(save).sort()).toEqual([...MAPS[0].availableTowers].sort());
    const r = applyBattleResult(save, summary());
    expect(r.firstClear).toBe(true);
    expect(r.unlockedMap).toBe(MAPS[1].id);
    expect(r.unlockedTowers.sort()).toEqual([...MAPS[0].unlocksTowers].sort());
    expect(isMapUnlocked(save, MAPS[1].id)).toBe(true);
    // replay da fase 1 já oferece as torres liberadas
    expect(towersForMap(save, MAPS[0].id)).toEqual(expect.arrayContaining(MAPS[0].unlocksTowers));
  });

  it('recompensa só melhora de desempenho (sem farm de estrelas)', () => {
    const save = defaultSave();
    const first = applyBattleResult(save, summary({ stars: 2, score: 3000 }));
    expect(first.crystals).toBe(2 + 2 * 3); // primeira vitória + 2 estrelas novas
    expect(save.crystals).toBe(first.crystals + first.achievementCrystals);
    const before = save.crystals;
    const again = applyBattleResult(save, summary({ stars: 2, score: 3000 }));
    expect(again.crystals).toBe(0);
    const better = applyBattleResult(save, summary({ stars: 3, score: 3500 }));
    expect(better.newStars).toBe(1);
    expect(better.crystals).toBe(3 + 1);
    expect(save.crystals).toBeGreaterThan(before);
    expect(save.maps[MAPS[0].id].stars).toBe(3);
  });

  it('derrota conta estatística mas não conclui a fase', () => {
    const save = defaultSave();
    const r = applyBattleResult(save, summary({ victory: false, stars: 0, lives: 0, wavesCompleted: 6 }));
    expect(r.firstClear).toBe(false);
    expect(save.maps[MAPS[0].id].completed).toBe(false);
    expect(save.stats.losses).toBe(1);
    expect(save.stats.totalKills).toBe(150);
  });

  it('sobrevivência é liberada após a campanha e guarda recorde', () => {
    const save = defaultSave();
    for (const m of MAPS) applyBattleResult(save, summary({ mapId: m.id }));
    expect(survivalUnlocked(save)).toBe(true);
    const r = applyBattleResult(save, summary({ survival: true, victory: false, wavesCompleted: 12 }));
    expect(r.newRecord).toBe(true);
    expect(r.crystals).toBe(2);
    expect(save.stats.survivalBest[MAPS[0].id]).toBe(12);
  });

  it('conquistas são concedidas uma única vez', () => {
    const save = defaultSave();
    const r1 = applyBattleResult(save, summary());
    expect(r1.achievements).toContain('first_win');
    expect(r1.achievements).toContain('flawless');
    const r2 = applyBattleResult(save, summary());
    expect(r2.achievements).not.toContain('first_win');
  });
});

describe('melhorias permanentes', () => {
  it('exigem cristais e ordem dentro da linha', () => {
    const save = defaultSave();
    save.crystals = 10;
    expect(canBuyUpgrade('eco2', save.upgrades, save.crystals)).toBe(false);
    expect(buyUpgrade(save, 'eco1')).toBe(true);
    expect(save.crystals).toBe(8);
    expect(buyUpgrade(save, 'eco1')).toBe(false);
    expect(buyUpgrade(save, 'eco2')).toBe(true);
    refundUpgrades(save);
    expect(save.upgrades).toEqual([]);
    expect(save.crystals).toBe(10);
  });

  it('modificam a batalha', () => {
    const mods = buildModifiers(['eco1', 'eco2', 'eco3', 'eco4', 'def1', 'def2', 'def3', 'def4']);
    const sim = new Simulation({ map: MAPS[0], modifiers: mods, seed: 1 });
    expect(sim.gold).toBe(MAPS[0].startGold + 40);
    expect(sim.lives).toBe(MAPS[0].startLives + 2);
    expect(sim.buildCost('archer')).toBeLessThan(70);
    sim.build(0, 'archer');
    const t = sim.towers[0];
    expect(sim.sellValue(t)).toBe(Math.floor(t.invested * 0.8));
    expect(sim.effectiveRange(t)).toBeCloseTo(175 * 1.05, 5);
  });
});
