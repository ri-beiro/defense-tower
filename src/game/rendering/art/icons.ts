import { OUTLINE as O, lg, rg, svg, svgUrl } from './svg';
import { towerSvg } from './towers';
import { enemySvg } from './enemies';
import type { EnemyId, TowerId } from '../../core/types';
import { ART3D_KEYS, art3dUrl } from '../art3d';

/** Ícones da interface — desenhados à mão em SVG, sem emojis. */
const I = {
  coin: () => {
    const [d, f] = rg([[0, '#fff3b0'], [0.5, '#f2c24b'], [1, '#a8792c']], 0.4, 0.35, 0.7);
    return svg(48, 48, `<circle cx="24" cy="25" r="19" fill="#7a5418"/><circle cx="24" cy="23" r="19" fill="${f}" stroke="${O}" stroke-width="3"/><circle cx="24" cy="23" r="12" fill="none" stroke="#a8792c" stroke-width="2.5"/><path d="M24 15 L27 23 L24 31 L21 23 Z" fill="#fff3b0" stroke="#a8792c" stroke-width="1.5"/>`, d);
  },
  heart: () => {
    const [d, f] = lg([[0, '#ff8a8a'], [1, '#b8202a']]);
    return svg(48, 48, `<path d="M24 42 L7 25 Q0 16 7 9 Q15 2 24 12 Q33 2 41 9 Q48 16 41 25 Z" fill="${f}" stroke="${O}" stroke-width="3"/><path d="M12 14 Q16 10 20 14" stroke="#fff" stroke-width="3" fill="none" opacity="0.7"/>`, d);
  },
  crystal: () => {
    const [d, f] = lg([[0, '#e9f6ff'], [0.4, '#7ad7ff'], [1, '#3a5ad0']], 0, 0, 1, 1);
    return svg(48, 48, `<path d="M24 3 L38 18 L24 45 L10 18 Z" fill="${f}" stroke="${O}" stroke-width="3"/><path d="M10 18 L38 18 M24 3 L24 45 M17 18 L24 45 L31 18" stroke="#fff" stroke-width="1.5" fill="none" opacity="0.7"/>`, d);
  },
  star: () => {
    const [d, f] = lg([[0, '#fff3b0'], [1, '#e8a12a']]);
    return svg(48, 48, `<path d="M24 3 L30 17 L45 18 L33 28 L37 43 L24 35 L11 43 L15 28 L3 18 L18 17 Z" fill="${f}" stroke="${O}" stroke-width="3" stroke-linejoin="round"/>`, d);
  },
  starEmpty: () => svg(48, 48, `<path d="M24 3 L30 17 L45 18 L33 28 L37 43 L24 35 L11 43 L15 28 L3 18 L18 17 Z" fill="#2a2433" stroke="#5a4d6b" stroke-width="3" stroke-linejoin="round"/>`),
  skull: () => svg(48, 48, `<path d="M10 30 Q4 6 24 5 Q44 6 38 30 L34 32 L34 40 L14 40 L14 32 Z" fill="#e8dcc0" stroke="${O}" stroke-width="3"/><ellipse cx="17" cy="21" rx="5" ry="6" fill="#2a1d14"/><ellipse cx="31" cy="21" rx="5" ry="6" fill="#2a1d14"/><path d="M20 34 v6 M24 34 v6 M28 34 v6" stroke="${O}" stroke-width="2"/>`),
  wave: () => svg(48, 48, `<path d="M8 38 L8 10 L36 14 L28 22 L36 30 L8 26" fill="#c0392b" stroke="${O}" stroke-width="3" stroke-linejoin="round"/><path d="M8 44 V6" stroke="${O}" stroke-width="4" stroke-linecap="round"/><path d="M8 44 V6" stroke="#8b5a2b" stroke-width="2" stroke-linecap="round"/>`),
  meteor: () => {
    const [d, f] = rg([[0, '#ffe36a'], [0.5, '#ff7a2a'], [1, '#8a2a10']], 0.6, 0.6, 0.6);
    return svg(64, 64, `<path d="M6 6 L36 30 L28 38 Z" fill="#ff9a3a" opacity="0.8"/><path d="M14 4 L42 26 L38 32 Z M4 16 L28 40 L22 42 Z" fill="#ffd34a" opacity="0.7"/><circle cx="42" cy="42" r="16" fill="${f}" stroke="${O}" stroke-width="3"/><circle cx="38" cy="38" r="4" fill="#5a2a1a"/><circle cx="48" cy="46" r="3" fill="#5a2a1a"/>`, d);
  },
  time: () => {
    const [d, f] = lg([[0, '#c9f4ff'], [1, '#5a8dff']]);
    return svg(64, 64, `<path d="M16 6 H48 M16 58 H48" stroke="${O}" stroke-width="6" stroke-linecap="round"/><path d="M16 6 H48 M16 58 H48" stroke="#e8c25a" stroke-width="3" stroke-linecap="round"/>
    <path d="M20 8 Q20 26 32 32 Q20 38 20 56 H44 Q44 38 32 32 Q44 26 44 8 Z" fill="${f}" stroke="${O}" stroke-width="3"/><path d="M26 52 Q32 40 38 52 Z M28 16 H36 Q34 24 32 26 Q30 24 28 16 Z" fill="#ffe36a"/>`, d);
  },
  swords: () => svg(64, 64, `<path d="M10 54 L46 12 M54 54 L18 12" stroke="${O}" stroke-width="8" stroke-linecap="round"/><path d="M10 54 L46 12 M54 54 L18 12" stroke="#dfe6ee" stroke-width="4" stroke-linecap="round"/>
    <path d="M14 40 L24 50 M50 40 L40 50" stroke="${O}" stroke-width="8" stroke-linecap="round"/><path d="M14 40 L24 50 M50 40 L40 50" stroke="#e8c25a" stroke-width="4" stroke-linecap="round"/><circle cx="32" cy="22" r="6" fill="#c0392b" stroke="${O}" stroke-width="2"/>`),
  lock: () => svg(48, 48, `<path d="M15 22 V15 Q15 6 24 6 Q33 6 33 15 V22" fill="none" stroke="${O}" stroke-width="6"/><path d="M15 22 V15 Q15 6 24 6 Q33 6 33 15 V22" fill="none" stroke="#9aa5b1" stroke-width="3"/><rect x="9" y="21" width="30" height="22" rx="4" fill="#e8c25a" stroke="${O}" stroke-width="3"/><circle cx="24" cy="31" r="3" fill="${O}"/><path d="M24 31 v6" stroke="${O}" stroke-width="3"/>`),
  pause: () => svg(48, 48, `<rect x="12" y="10" width="9" height="28" rx="2" fill="#f4e6c0" stroke="${O}" stroke-width="2.5"/><rect x="27" y="10" width="9" height="28" rx="2" fill="#f4e6c0" stroke="${O}" stroke-width="2.5"/>`),
  play: () => svg(48, 48, `<path d="M14 9 L38 24 L14 39 Z" fill="#f4e6c0" stroke="${O}" stroke-width="2.5" stroke-linejoin="round"/>`),
  speed: () => svg(48, 48, `<path d="M6 10 L22 24 L6 38 Z M24 10 L40 24 L24 38 Z" fill="#f4e6c0" stroke="${O}" stroke-width="2.5" stroke-linejoin="round"/>`),
  gear: () => svg(48, 48, `<path d="M24 4 l4 6 l7 -2 l1 7 l7 2 l-2 7 l5 5 l-6 4 l1 7 l-7 1 l-3 6 l-6 -4 l-6 4 l-3 -6 l-7 -1 l1 -7 l-6 -4 l5 -5 l-2 -7 l7 -2 l1 -7 l7 2 Z" fill="#c9b27a" stroke="${O}" stroke-width="2.5" stroke-linejoin="round"/><circle cx="24" cy="24" r="7" fill="#3a2f22" stroke="${O}" stroke-width="2"/>`),
  book: () => svg(48, 48, `<path d="M6 10 Q16 6 24 12 Q32 6 42 10 V40 Q32 36 24 42 Q16 36 6 40 Z" fill="#7a3a2a" stroke="${O}" stroke-width="3"/><path d="M10 12 Q17 9 22 14 V38 Q17 34 10 36 Z M38 12 Q31 9 26 14 V38 Q31 34 38 36 Z" fill="#f4e6c0"/><path d="M24 12 V42" stroke="${O}" stroke-width="2"/>`),
  trophy: () => {
    const [d, f] = lg([[0, '#fff3b0'], [1, '#c8902a']]);
    return svg(48, 48, `<path d="M14 6 H34 V18 Q34 30 24 30 Q14 30 14 18 Z" fill="${f}" stroke="${O}" stroke-width="3"/><path d="M14 10 H6 Q6 22 15 22 M34 10 H42 Q42 22 33 22" fill="none" stroke="${O}" stroke-width="3"/><path d="M21 30 H27 V36 H21 Z M14 36 H34 V43 H14 Z" fill="${f}" stroke="${O}" stroke-width="3"/>`, d);
  },
  upgrade: () => svg(48, 48, `<path d="M24 4 L42 24 H31 V44 H17 V24 H6 Z" fill="#59c96b" stroke="${O}" stroke-width="3" stroke-linejoin="round"/><path d="M24 10 L34 22" stroke="#bff5c6" stroke-width="3" opacity="0.8"/>`),
  sell: () => svg(48, 48, `<circle cx="24" cy="24" r="18" fill="#f2c24b" stroke="${O}" stroke-width="3"/><path d="M14 24 H34 M28 18 L34 24 L28 30" stroke="${O}" stroke-width="3.5" fill="none" stroke-linecap="round"/>`),
  target: () => svg(48, 48, `<circle cx="24" cy="24" r="17" fill="none" stroke="${O}" stroke-width="6"/><circle cx="24" cy="24" r="17" fill="none" stroke="#e05a4b" stroke-width="3"/><circle cx="24" cy="24" r="8" fill="#e05a4b" stroke="${O}" stroke-width="2.5"/><path d="M24 2 V12 M24 36 V46 M2 24 H12 M36 24 H46" stroke="${O}" stroke-width="3"/>`),
  flag: () => svg(48, 48, `<path d="M12 44 V6" stroke="${O}" stroke-width="5" stroke-linecap="round"/><path d="M12 44 V6" stroke="#8b5a2b" stroke-width="2.5"/><path d="M13 7 L40 13 L13 22 Z" fill="#e8c25a" stroke="${O}" stroke-width="2.5" stroke-linejoin="round"/>`),
  home: () => svg(48, 48, `<path d="M6 24 L24 7 L42 24 M11 20 V42 H37 V20" fill="#c9b27a" stroke="${O}" stroke-width="3" stroke-linejoin="round"/><rect x="20" y="28" width="9" height="14" fill="#5a3a1e" stroke="${O}" stroke-width="2"/>`),
  retry: () => svg(48, 48, `<path d="M38 24 A14 14 0 1 1 30 11" fill="none" stroke="${O}" stroke-width="7" stroke-linecap="round"/><path d="M38 24 A14 14 0 1 1 30 11" fill="none" stroke="#f4e6c0" stroke-width="3.5" stroke-linecap="round"/><path d="M26 4 L36 11 L26 18 Z" fill="#f4e6c0" stroke="${O}" stroke-width="2.5" stroke-linejoin="round"/>`),
  shield: () => svg(48, 48, `<path d="M24 4 L40 10 V22 Q40 38 24 44 Q8 38 8 22 V10 Z" fill="#4a6fa5" stroke="${O}" stroke-width="3"/><path d="M24 10 L34 14 V22 Q34 32 24 37 Z" fill="#8aa2c8"/>`),
  bolt: () => svg(48, 48, `<path d="M28 3 L10 27 H22 L18 45 L38 19 H26 Z" fill="#ffe36a" stroke="${O}" stroke-width="3" stroke-linejoin="round"/>`),
  economy: () => svg(48, 48, `<path d="M8 40 H40 M12 40 V30 M20 40 V22 M28 40 V26 M36 40 V14" stroke="${O}" stroke-width="7" stroke-linecap="round"/><path d="M12 40 V30 M20 40 V22 M28 40 V26 M36 40 V14" stroke="#f2c24b" stroke-width="3.5" stroke-linecap="round"/>`),
  close: () => svg(48, 48, `<path d="M12 12 L36 36 M36 12 L12 36" stroke="${O}" stroke-width="8" stroke-linecap="round"/><path d="M12 12 L36 36 M36 12 L12 36" stroke="#f4e6c0" stroke-width="4" stroke-linecap="round"/>`),
  boss: () => svg(48, 48, `<path d="M6 36 L10 12 L18 22 L24 6 L30 22 L38 12 L42 36 Z" fill="#c0392b" stroke="${O}" stroke-width="3" stroke-linejoin="round"/><rect x="6" y="36" width="36" height="6" fill="#e8c25a" stroke="${O}" stroke-width="2.5"/>`),
};

export type IconName = keyof typeof I;

const cache = new Map<string, string>();
export function iconUrl(name: IconName): string {
  let u = cache.get(name);
  if (!u) {
    u = svgUrl(I[name]());
    cache.set(name, u);
  }
  return u;
}

export function towerIconUrl(id: TowerId, tier = 0, spec = -1): string {
  const k = `t:${id}:${tier}:${spec}`;
  let u = cache.get(k);
  if (!u) {
    const key = `tower-${id}-${tier}-${spec}`;
    u = ART3D_KEYS.has(key) ? art3dUrl(key) : svgUrl(towerSvg(id, tier, spec));
    cache.set(k, u);
  }
  return u;
}

export function enemyIconUrl(id: EnemyId): string {
  const k = `e:${id}`;
  let u = cache.get(k);
  if (!u) {
    const key = `enemy-${id}-w0`;
    u = ART3D_KEYS.has(key) ? art3dUrl(key) : svgUrl(enemySvg(id, 0));
    cache.set(k, u);
  }
  return u;
}
