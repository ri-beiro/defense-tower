import { it } from 'vitest';
import { MAPS } from '../src/game/data/maps';
import { autoPlay } from './bot';
it('dbg', () => {
  const idx = Number(process.env.MAPI ?? 0);
  autoPlay(MAPS[idx], { maxTowers: Number(process.env.MT ?? 7), trace: (s) => process.stderr.write('\n' + s) });
});
