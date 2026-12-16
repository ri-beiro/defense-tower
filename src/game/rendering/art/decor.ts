import { OUTLINE as O, groundShadow, lg, rg, shade, svg } from './svg';

/** Elementos de cenário, soldados, projéteis e partículas — arte vetorial original. */

export function pineTree(v: number, palette: 'forest' | 'canyon' | 'sky' = 'forest'): string {
  const greens = palette === 'forest' ? ['#2f7d4a', '#1f5a36', '#4ba35f'] : palette === 'sky' ? ['#3a8f7a', '#22604f', '#5fc2a2'] : ['#6b7a3a', '#4a5627', '#8d9a4e'];
  const h = 90 + v * 8;
  let s = groundShadow(40, h + 2, 26, 7);
  s += `<rect x="36" y="${h - 20}" width="8" height="20" fill="#5a3a1e" stroke="${O}" stroke-width="2"/>`;
  for (let i = 0; i < 3; i++) {
    const y = h - 16 - i * 24;
    const w = 34 - i * 8;
    const [d, f] = lg([[0, greens[2]], [1, greens[1]]], 0, 0, 1, 1);
    s += `<defs>${d}</defs><path d="M${40 - w} ${y} L40 ${y - 36} L${40 + w} ${y} Q40 ${y + 8} ${40 - w} ${y} Z" fill="${f}" stroke="${O}" stroke-width="2.2"/>`;
    s += `<path d="M40 ${y - 36} L${40 + w * 0.5} ${y - 4}" stroke="${greens[0]}" stroke-width="3" opacity="0.6"/>`;
  }
  return svg(80, h + 10, s);
}

export function roundTree(v: number, palette: 'forest' | 'canyon' | 'sky' = 'forest'): string {
  const c = palette === 'forest' ? (v % 2 ? '#3f8f4a' : '#5a9e3a') : palette === 'sky' ? '#4aa88a' : '#8a7a3a';
  const [d, f] = rg([[0, shade(c, 0.35)], [0.7, c], [1, shade(c, -0.35)]], 0.4, 0.35, 0.7);
  return svg(90, 110, `<defs>${d}</defs>${groundShadow(45, 104, 30, 7)}
  <path d="M41 104 L43 60 L47 60 L49 104 Z" fill="#6b4421" stroke="${O}" stroke-width="2"/>
  <circle cx="30" cy="54" r="22" fill="${f}" stroke="${O}" stroke-width="2.2"/><circle cx="60" cy="52" r="24" fill="${f}" stroke="${O}" stroke-width="2.2"/>
  <circle cx="45" cy="34" r="26" fill="${f}" stroke="${O}" stroke-width="2.2"/>
  ${v % 3 === 0 ? `<circle cx="36" cy="30" r="3" fill="#ff7a7a"/><circle cx="58" cy="44" r="3" fill="#ff7a7a"/><circle cx="48" cy="58" r="3" fill="#ff7a7a"/>` : ''}`);
}

export function bigTree(): string {
  const [d, f] = rg([[0, '#7fc35a'], [0.6, '#3f8f4a'], [1, '#1f5a36']], 0.4, 0.3, 0.75);
  return svg(170, 190, `<defs>${d}</defs>${groundShadow(85, 182, 60, 12)}
  <path d="M70 182 Q74 130 66 110 L104 110 Q96 130 100 182 Z" fill="#6b4421" stroke="${O}" stroke-width="3"/>
  <path d="M66 182 q-14 2 -22 -2 M104 182 q14 2 22 -2" stroke="#6b4421" stroke-width="7" stroke-linecap="round"/>
  <circle cx="50" cy="96" r="38" fill="${f}" stroke="${O}" stroke-width="3"/><circle cx="122" cy="94" r="40" fill="${f}" stroke="${O}" stroke-width="3"/>
  <circle cx="86" cy="56" r="48" fill="${f}" stroke="${O}" stroke-width="3"/>
  <circle cx="70" cy="40" r="10" fill="#9be07a" opacity="0.5"/><circle cx="110" cy="70" r="7" fill="#9be07a" opacity="0.5"/>
  ${[[60, 70], [100, 40], [130, 100], [40, 110], [90, 90]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="3.5" fill="#ffd34a" opacity="0.9"/>`).join('')}`);
}

export function bush(v: number): string {
  const c = ['#3f8f4a', '#5a9e3a', '#2f7d4a'][v % 3];
  return svg(60, 40, `${groundShadow(30, 36, 24, 5)}<circle cx="18" cy="24" r="13" fill="${c}" stroke="${O}" stroke-width="2"/><circle cx="40" cy="24" r="14" fill="${c}" stroke="${O}" stroke-width="2"/><circle cx="29" cy="16" r="13" fill="${shade(c, 0.12)}" stroke="${O}" stroke-width="2"/>
  ${v % 2 ? `<circle cx="22" cy="14" r="2.5" fill="#fff3a0"/><circle cx="36" cy="20" r="2.5" fill="#ff9ad5"/>` : ''}`);
}

export function rock(v: number, tint = '#8d8a80'): string {
  const c = shade(tint, (v % 3) * 0.06 - 0.06);
  return svg(64, 46, `${groundShadow(32, 40, 26, 6)}<path d="M8 38 L12 20 L26 10 L44 12 L56 24 L58 38 Z" fill="${c}" stroke="${O}" stroke-width="2.2"/><path d="M26 10 L30 26 L12 20 M30 26 L56 24" stroke="${shade(c, 0.25)}" stroke-width="2" fill="none"/>`);
}

export function mossRock(): string {
  return svg(110, 70, `${groundShadow(55, 62, 46, 8)}<path d="M10 60 L16 30 L40 12 L74 14 L98 34 L100 60 Z" fill="#7d7a70" stroke="${O}" stroke-width="2.5"/>
  <path d="M16 30 Q40 20 52 30 Q70 14 98 34 L92 26 Q74 6 40 12 Z" fill="#5fae5a" stroke="${O}" stroke-width="2"/><path d="M40 12 L50 40 L16 30 M50 40 L98 34" stroke="#9a978c" stroke-width="2" fill="none"/>`);
}

export function flowers(v: number): string {
  const cols = ['#ff7a9c', '#ffd34a', '#9ad7ff', '#e8a0ff'];
  let s = '';
  for (let i = 0; i < 5; i++) {
    const x = 6 + ((i * 13 + v * 7) % 34);
    const y = 10 + ((i * 11 + v * 5) % 14);
    s += `<path d="M${x} ${y + 6} L${x} ${y + 12}" stroke="#2f7d3b" stroke-width="1.6"/><circle cx="${x}" cy="${y + 4}" r="3.2" fill="${cols[(i + v) % 4]}" stroke="${O}" stroke-width="1"/>`;
  }
  return svg(48, 32, s);
}

export function grassTuft(v: number, color = '#4ba35f'): string {
  return svg(32, 24, `<path d="M4 22 Q8 ${8 + v} 10 22 M10 22 Q14 4 16 22 M16 22 Q20 ${10 - v} 24 22 M22 22 Q26 12 28 22" stroke="${color}" stroke-width="2.2" fill="none" stroke-linecap="round"/>`);
}

export function mushrooms(): string {
  return svg(70, 50, `${groundShadow(35, 46, 26, 5)}
  ${[[18, 40, 10, '#d94a4a'], [40, 44, 14, '#e06a3a'], [56, 40, 8, '#d94a4a']].map(([x, y, r, c]) => `<rect x="${(x as number) - 2.5}" y="${(y as number) - (r as number)}" width="5" height="${r}" fill="#f0e6d0" stroke="${O}" stroke-width="1.6"/><path d="M${(x as number) - (r as number)} ${(y as number) - (r as number)} Q${x} ${(y as number) - (r as number) * 2.2} ${(x as number) + (r as number)} ${(y as number) - (r as number)} Z" fill="${c}" stroke="${O}" stroke-width="2"/><circle cx="${(x as number) - 2}" cy="${(y as number) - (r as number) * 1.4}" r="2" fill="#fff"/>`).join('')}`);
}

export function ruinPillar(): string {
  return svg(60, 120, `${groundShadow(30, 114, 24, 6)}<rect x="10" y="100" width="40" height="14" fill="#b0a895" stroke="${O}" stroke-width="2.2"/>
  <path d="M16 100 L18 30 L28 24 L34 36 L42 28 L44 100 Z" fill="#c9c0aa" stroke="${O}" stroke-width="2.5"/>
  <path d="M24 98 L24 40 M36 98 L36 44" stroke="#9a917c" stroke-width="2"/>
  <path d="M18 60 Q30 52 44 64 L44 74 Q30 64 18 70 Z" fill="#5fae5a" opacity="0.85"/>`);
}

export function ruinArch(): string {
  return svg(170, 140, `${groundShadow(85, 132, 70, 10)}
  <path d="M20 132 L20 54 Q20 14 85 12 Q150 14 150 54 L150 132 L122 132 L122 60 Q120 38 85 38 Q50 38 48 60 L48 132 Z" fill="#c9c0aa" stroke="${O}" stroke-width="3"/>
  <path d="M20 80 L48 80 M20 106 L48 106 M122 80 L150 80 M122 106 L150 106 M60 20 L66 40 M110 20 L104 40 M85 12 L85 38" stroke="#9a917c" stroke-width="2.2"/>
  <path d="M142 40 Q150 14 120 10 L150 20 Z" fill="#c9c0aa"/>
  <path d="M20 54 Q30 40 50 46 L48 62 Q34 54 20 66 Z M118 30 Q140 24 150 50 L146 60 Q136 40 120 44 Z" fill="#5fae5a" stroke="${O}" stroke-width="1.6"/>
  <circle cx="85" cy="26" r="6" fill="#7ad7ff" stroke="${O}" stroke-width="2"/>`);
}

export function statue(): string {
  return svg(70, 130, `${groundShadow(35, 124, 28, 7)}<rect x="12" y="104" width="46" height="20" fill="#9a917c" stroke="${O}" stroke-width="2.2"/>
  <path d="M22 104 L24 60 Q35 48 46 60 L48 104 Z" fill="#c9c0aa" stroke="${O}" stroke-width="2.5"/>
  <circle cx="35" cy="44" r="11" fill="#c9c0aa" stroke="${O}" stroke-width="2.5"/>
  <path d="M48 64 L60 30" stroke="${O}" stroke-width="5"/><path d="M48 64 L60 30" stroke="#c9c0aa" stroke-width="3"/><path d="M56 30 L60 14 L64 30 Z" fill="#e8c25a" stroke="${O}" stroke-width="1.6"/>
  <path d="M22 80 Q34 72 48 84 L48 92 Q34 84 22 90 Z" fill="#5fae5a" opacity="0.8"/>`);
}

export function crystal(color = '#9d7bff'): string {
  const [d, f] = lg([[0, '#ffffff'], [0.4, color], [1, shade(color, -0.4)]], 0, 0, 1, 1);
  const [d2, gl] = rg([[0, color, 0.5], [1, color, 0]]);
  return svg(90, 110, `<defs>${d}${d2}</defs><circle cx="45" cy="60" r="44" fill="${gl}"/>${groundShadow(45, 102, 30, 7)}
  <path d="M38 102 L30 40 L42 10 L54 40 L50 102 Z" fill="${f}" stroke="${O}" stroke-width="2.5"/>
  <path d="M22 102 L12 60 L22 44 L32 66 L32 102 Z" fill="${f}" stroke="${O}" stroke-width="2.2"/>
  <path d="M56 102 L58 58 L70 40 L78 64 L66 102 Z" fill="${f}" stroke="${O}" stroke-width="2.2"/>
  <path d="M42 10 L44 96 M22 44 L26 100 M70 40 L64 100" stroke="#fff" stroke-width="1.6" opacity="0.6"/>`);
}

export function mesa(): string {
  const [d, f] = lg([[0, '#d8794a'], [1, '#7a3a22']]);
  return svg(200, 130, `<defs>${d}</defs>${groundShadow(100, 122, 92, 10)}
  <path d="M10 122 L24 50 L50 30 L150 28 L178 52 L192 122 Z" fill="${f}" stroke="${O}" stroke-width="3"/>
  <path d="M24 50 L178 52 M18 82 L186 84 M14 104 L190 106" stroke="#5a2414" stroke-width="2.5" opacity="0.7"/>
  <path d="M50 30 L150 28 L178 52 L24 50 Z" fill="#e89a62" stroke="${O}" stroke-width="2.5"/>
  <path d="M70 40 l4 -6 l4 6 M120 42 l5 -8 l5 8" stroke="#6b7a3a" stroke-width="3" fill="none"/>`);
}

export function volcano(): string {
  const [d, f] = lg([[0, '#7a3a2a'], [1, '#2a120c']]);
  const [d2, gl] = rg([[0, '#ffb84a', 0.8], [1, '#ff5a1a', 0]]);
  return svg(260, 170, `<defs>${d}${d2}</defs><ellipse cx="130" cy="30" rx="70" ry="40" fill="${gl}"/>
  <path d="M0 170 L96 34 L164 34 L260 170 Z" fill="${f}" stroke="${O}" stroke-width="3"/>
  <path d="M96 34 Q130 46 164 34 L158 30 Q130 40 102 30 Z" fill="#ff7a2a" stroke="${O}" stroke-width="2"/>
  <path d="M120 40 Q114 80 126 110 Q130 130 120 160 M146 40 Q152 70 140 96" stroke="#ff7a2a" stroke-width="5" fill="none" opacity="0.85"/>`);
}

export function deadTree(): string {
  return svg(100, 130, `${groundShadow(50, 124, 30, 6)}
  <path d="M46 124 L48 70 L30 40 M48 70 L70 30 M48 90 L66 74 M40 54 L22 48 M62 44 L80 40" stroke="${O}" stroke-width="9" fill="none" stroke-linecap="round"/>
  <path d="M46 124 L48 70 L30 40 M48 70 L70 30 M48 90 L66 74 M40 54 L22 48 M62 44 L80 40" stroke="#5a4433" stroke-width="5" fill="none" stroke-linecap="round"/>`);
}

export function redRock(v: number): string {
  return rock(v, '#b0603f');
}

export function skull(): string {
  return svg(80, 60, `${groundShadow(40, 54, 32, 6)}<path d="M14 50 Q6 20 40 14 Q74 20 66 50 L54 52 L52 44 L28 44 L26 52 Z" fill="#e8dcc0" stroke="${O}" stroke-width="2.5"/>
  <ellipse cx="30" cy="32" rx="7" ry="8" fill="#2a1d14"/><ellipse cx="50" cy="32" rx="7" ry="8" fill="#2a1d14"/><path d="M8 40 Q-2 30 6 18 M72 40 Q82 30 74 18" stroke="#e8dcc0" stroke-width="6" fill="none" stroke-linecap="round"/>`);
}

export function brazier(): string {
  return svg(50, 80, `${groundShadow(25, 76, 16, 4)}<path d="M18 76 L22 44 L28 44 L32 76 Z" fill="#4a4040" stroke="${O}" stroke-width="2"/>
  <path d="M8 40 L42 40 L36 52 L14 52 Z" fill="#6b5a4a" stroke="${O}" stroke-width="2.2"/>
  <path d="M14 40 Q16 22 24 28 Q26 10 32 26 Q38 20 36 40 Z" fill="#ff8a2a" stroke="${O}" stroke-width="1.6"/><path d="M20 40 Q22 30 26 34 Q28 24 31 40 Z" fill="#ffe36a"/>`);
}

export function floatIsland(): string {
  const [d, f] = lg([[0, '#8a6a4a'], [1, '#3a2a1a']]);
  return svg(200, 160, `<defs>${d}</defs><path d="M10 50 Q100 70 190 50 L150 100 L120 150 L96 120 L70 140 L50 96 Z" fill="${f}" stroke="${O}" stroke-width="3"/>
  <ellipse cx="100" cy="48" rx="92" ry="22" fill="#5fae7a" stroke="${O}" stroke-width="3"/><ellipse cx="96" cy="44" rx="70" ry="12" fill="#7fd39a"/>
  <path d="M60 44 L66 20 L72 44 Z M130 44 L134 28 L138 44 Z" fill="#2f7d5a" stroke="${O}" stroke-width="1.6"/>
  <circle cx="100" cy="38" r="6" fill="#9d7bff" stroke="${O}" stroke-width="1.6"/>`);
}

export function skyPillar(): string {
  return svg(70, 150, `${groundShadow(35, 144, 26, 6)}<rect x="12" y="130" width="46" height="14" fill="#c9c8e0" stroke="${O}" stroke-width="2.2"/>
  <rect x="18" y="30" width="34" height="100" fill="#e2e0f2" stroke="${O}" stroke-width="2.5"/>
  <path d="M26 34 L26 126 M35 34 L35 126 M44 34 L44 126" stroke="#b8b6d0" stroke-width="2"/>
  <rect x="12" y="20" width="46" height="12" fill="#c9c8e0" stroke="${O}" stroke-width="2.2"/>
  <circle cx="35" cy="10" r="8" fill="#7ad7ff" stroke="${O}" stroke-width="2"/><circle cx="35" cy="10" r="14" fill="#7ad7ff" opacity="0.3"/>`);
}

export function runeStone(): string {
  return svg(60, 80, `${groundShadow(30, 74, 22, 5)}<path d="M12 74 L14 24 Q30 6 46 24 L48 74 Z" fill="#7d7a90" stroke="${O}" stroke-width="2.5"/>
  <path d="M30 26 L24 40 L34 44 L26 60" stroke="#9ff0ff" stroke-width="3" fill="none"/><circle cx="30" cy="50" r="16" fill="#9ff0ff" opacity="0.15"/>`);
}

export function cloud(): string {
  return svg(220, 100, `<g fill="#ffffff" opacity="0.95"><circle cx="60" cy="60" r="34"/><circle cx="110" cy="44" r="42"/><circle cx="160" cy="62" r="32"/><rect x="40" y="60" width="140" height="32" rx="16"/></g>
  <g fill="#d8e4f5"><rect x="44" y="76" width="134" height="16" rx="8"/></g>`);
}

/** Núcleo protegido no fim do caminho. */
export function coreShrine(theme: 'forest' | 'canyon' | 'sky'): string {
  const c = theme === 'forest' ? '#6ff0d0' : theme === 'canyon' ? '#ffb84a' : '#b59bff';
  const [d, f] = lg([[0, '#ffffff'], [0.4, c], [1, shade(c, -0.5)]], 0, 0, 1, 1);
  const [d2, gl] = rg([[0, c, 0.6], [1, c, 0]]);
  return svg(150, 170, `<defs>${d}${d2}</defs><circle cx="75" cy="70" r="70" fill="${gl}"/>${groundShadow(75, 160, 60, 12)}
  <path d="M15 156 L22 132 L128 132 L135 156 Z" fill="#9a917c" stroke="${O}" stroke-width="3"/>
  <path d="M28 132 L34 116 L116 116 L122 132 Z" fill="#c9c0aa" stroke="${O}" stroke-width="2.5"/>
  <path d="M30 116 L30 70 L40 62 L40 116 M120 116 L120 70 L110 62 L110 116" fill="#c9c0aa" stroke="${O}" stroke-width="2.5"/>
  <path d="M60 116 L52 70 L75 18 L98 70 L90 116 Z" fill="${f}" stroke="${O}" stroke-width="3"/>
  <path d="M75 18 L75 112 M52 70 L98 70" stroke="#fff" stroke-width="2" opacity="0.7"/>
  <circle cx="35" cy="58" r="6" fill="${c}" stroke="${O}" stroke-width="2"/><circle cx="115" cy="58" r="6" fill="${c}" stroke="${O}" stroke-width="2"/>`);
}

/** Ponto de construção: placa de pedra com runas. */
export function buildSlot(): string {
  const [d, f] = lg([[0, '#b8a888'], [1, '#7d6e55']]);
  return svg(96, 56, `<defs>${d}</defs><ellipse cx="48" cy="32" rx="44" ry="20" fill="#000" opacity="0.25"/>
  <ellipse cx="48" cy="28" rx="40" ry="17" fill="${f}" stroke="${O}" stroke-width="2.5"/>
  <ellipse cx="48" cy="27" rx="30" ry="11" fill="none" stroke="#e8d9a8" stroke-width="1.6" stroke-dasharray="5 4" opacity="0.8"/>
  <path d="M42 26 L48 20 L54 26 L48 32 Z" fill="#e8c25a" stroke="${O}" stroke-width="1.4"/>`);
}

export function bridge(len: number): string {
  const n = Math.max(4, Math.round(len / 18));
  let planks = '';
  for (let i = 0; i < n; i++) planks += `<rect x="${6 + i * ((len - 12) / n)}" y="8" width="${(len - 12) / n - 2}" height="64" rx="2" fill="${i % 2 ? '#9c6b38' : '#a8743d'}" stroke="${O}" stroke-width="1.8"/>`;
  return svg(len, 80, `${planks}<rect x="0" y="2" width="${len}" height="8" rx="3" fill="#6b4421" stroke="${O}" stroke-width="2"/><rect x="0" y="70" width="${len}" height="8" rx="3" fill="#6b4421" stroke="${O}" stroke-width="2"/>`);
}

// ───────────────────────────── soldados ─────────────────────────────

export function soldierSvg(kind: 'guard' | 'wall' | 'blade' | 'knight', f: number): string {
  const armor = kind === 'wall' ? '#8aa2c8' : kind === 'blade' ? '#c9503e' : kind === 'knight' ? '#e8c25a' : '#9aa5b1';
  const legsA = f ? 3 : -3;
  return svg(48, 56, `${groundShadow(24, 52, 12, 3.5)}
  <path d="M20 40 L${20 - legsA} 52 M28 40 L${28 + legsA} 52" stroke="${O}" stroke-width="6" stroke-linecap="round"/><path d="M20 40 L${20 - legsA} 52 M28 40 L${28 + legsA} 52" stroke="#4a3a2a" stroke-width="3.5" stroke-linecap="round"/>
  <path d="M14 42 Q13 24 24 22 Q35 24 34 42 Z" fill="${armor}" stroke="${O}" stroke-width="2.2"/>
  <circle cx="24" cy="16" r="8" fill="#f0c9a0" stroke="${O}" stroke-width="2"/>
  <path d="M15 16 Q24 2 33 16 L33 12 Q24 4 15 12 Z" fill="${shade(armor, -0.15)}" stroke="${O}" stroke-width="1.8"/>
  ${kind === 'knight' ? `<path d="M24 4 L24 0" stroke="#e05a4b" stroke-width="4"/>` : ''}
  <path d="M8 26 h10 v8 q0 8 -5 10 q-5 -2 -5 -10 Z" fill="${kind === 'blade' ? '#5a2020' : '#c0392b'}" stroke="${O}" stroke-width="1.8"/>
  <path d="M34 34 L${f ? 44 : 42} ${f ? 14 : 18}" stroke="${O}" stroke-width="4"/><path d="M34 34 L${f ? 44 : 42} ${f ? 14 : 18}" stroke="#dfe6ee" stroke-width="2"/>`);
}

// ───────────────────────────── projéteis e partículas ─────────────────────────────

export const PROJECTILES: Record<string, string> = {
  arrow: svg(40, 10, `<path d="M2 5 L30 5" stroke="${O}" stroke-width="3.5"/><path d="M2 5 L30 5" stroke="#c9a46a" stroke-width="2"/><path d="M30 1 L40 5 L30 9 Z" fill="#dfe6ee" stroke="${O}" stroke-width="1.4"/><path d="M2 5 L8 0 M2 5 L8 10" stroke="#e8e0c8" stroke-width="2.4"/>`),
  bomb: svg(28, 28, `<circle cx="14" cy="15" r="10" fill="#2a2c33" stroke="${O}" stroke-width="2"/><circle cx="10" cy="11" r="3" fill="#6b6f78"/><path d="M18 6 l4 -4" stroke="#c9a46a" stroke-width="2"/><circle cx="23" cy="2.5" r="2.4" fill="#ffd34a"/>`),
  bolt: svg(64, 14, `<path d="M2 7 L52 7" stroke="${O}" stroke-width="5"/><path d="M2 7 L52 7" stroke="#8b5a2b" stroke-width="3"/><path d="M50 1 L64 7 L50 13 Z" fill="#c9d3dc" stroke="${O}" stroke-width="1.6"/><path d="M2 7 L10 1 M2 7 L10 13" stroke="#e05a4b" stroke-width="3"/>`),
  meteor: svg(64, 64, `<circle cx="40" cy="40" r="16" fill="#5a2a1a" stroke="${O}" stroke-width="2.5"/><circle cx="36" cy="36" r="6" fill="#ff8a2a"/><circle cx="46" cy="44" r="3" fill="#ffd34a"/>`),
};

export function orbSvg(color: string, r = 9): string {
  const [d, f] = rg([[0, '#ffffff'], [0.35, color], [1, shade(color, -0.4)]], 0.4, 0.4, 0.6);
  const [d2, g] = rg([[0, color, 0.65], [1, color, 0]]);
  const s = r * 3.2;
  return svg(s, s, `<circle cx="${s / 2}" cy="${s / 2}" r="${s / 2}" fill="${g}"/><circle cx="${s / 2}" cy="${s / 2}" r="${r}" fill="${f}"/>`, d + d2);
}

export const PARTICLES: Record<string, string> = {
  dot: svg(16, 16, `<circle cx="8" cy="8" r="7" fill="#ffffff"/>`),
  soft: (() => {
    const [d, f] = rg([[0, '#ffffff', 1], [0.4, '#ffffff', 0.6], [1, '#ffffff', 0]]);
    return svg(64, 64, `<circle cx="32" cy="32" r="32" fill="${f}"/>`, d);
  })(),
  smoke: (() => {
    const [d, f] = rg([[0, '#ffffff', 0.9], [1, '#ffffff', 0]]);
    return svg(64, 64, `<circle cx="32" cy="32" r="30" fill="${f}"/>`, d);
  })(),
  ring: svg(128, 128, `<circle cx="64" cy="64" r="58" fill="none" stroke="#ffffff" stroke-width="6"/>`),
  spark: svg(24, 8, `<path d="M0 4 Q12 0 24 4 Q12 8 0 4 Z" fill="#ffffff"/>`),
  flake: svg(24, 24, `<path d="M12 1 V23 M1 12 H23 M4 4 L20 20 M20 4 L4 20" stroke="#ffffff" stroke-width="2.4" stroke-linecap="round"/>`),
  leaf: svg(20, 12, `<path d="M1 6 Q10 -2 19 6 Q10 14 1 6 Z" fill="#ffffff"/>`),
  shard: svg(16, 20, `<path d="M8 0 L16 10 L8 20 L0 10 Z" fill="#ffffff"/>`),
  star: svg(24, 24, `<path d="M12 0 L15 9 L24 12 L15 15 L12 24 L9 15 L0 12 L9 9 Z" fill="#ffffff"/>`),
  coin: svg(24, 24, `<circle cx="12" cy="12" r="10" fill="#f2c24b" stroke="${O}" stroke-width="2"/><circle cx="12" cy="12" r="6" fill="none" stroke="#a8792c" stroke-width="1.6"/>`),
};
