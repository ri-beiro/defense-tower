import { describe, expect, it } from 'vitest';
import { MAPS } from '../src/game/data/maps';
import { autoPlay } from './bot';
import { buildModifiers, PERMANENT_UPGRADES } from '../src/game/data/upgrades';

describe('partidas completas', () => {
  for (const map of MAPS) {
    it(`bot vence ${map.region} sem melhorias permanentes`, () => {
      const r = autoPlay(map, { maxTowers: map.index === 2 ? 9 : 7 });
      const s = r.sim;
      // eslint-disable-next-line no-console
      console.log(`${map.region}: ${r.phase} em ${r.time.toFixed(0)}s, vidas ${s.lives}/${s.maxLives}, estrelas ${r.stars}, abates ${s.stats.kills}, chefes ${s.stats.bossKills}, ouro ${s.gold}`);
      expect(r.phase).toBe('victory');
      expect(s.stats.bossKills).toBe(1);
      expect(s.gold).toBeGreaterThanOrEqual(0);
      expect(s.enemies.filter((e) => e.alive).length).toBe(0);
      expect(s.wavesCompleted()).toBe(10);
    });
  }

  it('sem defesas, o jogador perde (as ondas realmente ameaçam)', () => {
    const r = autoPlay(MAPS[0], { plan: [] });
    expect(r.phase).toBe('defeat');
    expect(r.sim.lives).toBe(0);
  });

  it('melhorias permanentes ajudam mas não eliminam o desafio', () => {
    const all = buildModifiers(PERMANENT_UPGRADES.map((u) => u.id));
    const r = autoPlay(MAPS[2], { mods: all, maxTowers: 9 });
    expect(r.phase).toBe('victory');
    const lazy = autoPlay(MAPS[2], { mods: all, plan: ['archer'], maxTowers: 1 });
    expect(lazy.phase).toBe('defeat');
  });

  it('modo sobrevivência gera ondas infinitas e termina em derrota', () => {
    const r = autoPlay(MAPS[0], { survival: true, maxTime: 4000 });
    expect(r.phase).toBe('defeat');
    expect(r.sim.nextWave).toBeGreaterThan(8);
  });
});
