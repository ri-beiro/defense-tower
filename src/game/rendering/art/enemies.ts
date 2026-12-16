import type { EnemyId } from '../../core/types';
import { OUTLINE as O, groundShadow, lg, rg, shade, svg } from './svg';

export interface EnemyArt {
  w: number;
  h: number;
  /** distância do pé (âncora) até a base da textura */
  foot: number;
}

export const ENEMY_ART: Record<EnemyId, EnemyArt> = {
  raider: { w: 72, h: 72, foot: 8 },
  runner: { w: 72, h: 64, foot: 8 },
  brute: { w: 104, h: 104, foot: 8 },
  runeguard: { w: 84, h: 84, foot: 8 },
  larva: { w: 48, h: 40, foot: 6 },
  specter: { w: 80, h: 88, foot: 6 },
  shaman: { w: 80, h: 88, foot: 8 },
  shatterer: { w: 96, h: 96, foot: 8 },
  shard: { w: 48, h: 48, foot: 6 },
  saboteur: { w: 72, h: 72, foot: 8 },
  burrower: { w: 88, h: 76, foot: 8 },
  rootMother: { w: 240, h: 240, foot: 14 },
  ashWorm: { w: 240, h: 220, foot: 14 },
  voidColossus: { w: 260, h: 260, foot: 14 },
};

const eye = (x: number, y: number, r: number, c = '#ffd34a') => `<circle cx="${x}" cy="${y}" r="${r + 1.5}" fill="${c}" opacity="0.35"/><circle cx="${x}" cy="${y}" r="${r}" fill="${c}"/><circle cx="${x + r * 0.3}" cy="${y - r * 0.3}" r="${r * 0.35}" fill="#fff"/>`;

function legs(cx: number, y: number, spread: number, len: number, f: number, color: string, w = 6): string {
  const a = f ? 1 : -1;
  return `<path d="M${cx - 4} ${y} L${cx - 4 - spread * a} ${y + len}" stroke="${O}" stroke-width="${w + 3}" stroke-linecap="round"/><path d="M${cx - 4} ${y} L${cx - 4 - spread * a} ${y + len}" stroke="${color}" stroke-width="${w}" stroke-linecap="round"/>
  <path d="M${cx + 4} ${y} L${cx + 4 + spread * a} ${y + len}" stroke="${O}" stroke-width="${w + 3}" stroke-linecap="round"/><path d="M${cx + 4} ${y} L${cx + 4 + spread * a} ${y + len}" stroke="${shade(color, -0.2)}" stroke-width="${w}" stroke-linecap="round"/>`;
}

function raider(f: number): string {
  const [d, skin] = lg([[0, '#7b5ea7'], [1, '#4a3570']]);
  return `<defs>${d}</defs>${groundShadow(36, 64, 16, 5)}
  ${legs(36, 48, 6, 14, f, '#3a2d4f')}
  <path d="M24 50 Q22 30 36 26 Q50 30 48 50 Z" fill="${skin}" stroke="${O}" stroke-width="2.5"/>
  <path d="M26 44 L46 44" stroke="#2a1d3a" stroke-width="3"/>
  <circle cx="38" cy="22" r="11" fill="#8f73bd" stroke="${O}" stroke-width="2.5"/>
  <path d="M30 14 L26 4 L34 11 M44 13 L50 4 L46 14" fill="#c9b6e8" stroke="${O}" stroke-width="2"/>
  ${eye(42, 21, 2.6)}
  <path d="M46 34 L62 ${f ? 22 : 28}" stroke="${O}" stroke-width="5"/><path d="M48 33 L64 ${f ? 20 : 26}" stroke="#2d2a3a" stroke-width="3"/>
  <path d="M60 ${f ? 18 : 24} L68 ${f ? 12 : 18} L64 ${f ? 24 : 30} Z" fill="#7f6bff" stroke="${O}" stroke-width="1.6"/>`;
}

function runner(f: number): string {
  return `${groundShadow(36, 56, 16, 4)}
  <path d="M22 40 L${f ? 12 : 18} 54 M30 42 L${f ? 34 : 26} 56 M44 42 L${f ? 52 : 46} 54" stroke="${O}" stroke-width="5" stroke-linecap="round"/>
  <path d="M22 40 L${f ? 12 : 18} 54 M30 42 L${f ? 34 : 26} 56 M44 42 L${f ? 52 : 46} 54" stroke="#3f8a8a" stroke-width="3" stroke-linecap="round"/>
  <path d="M12 34 Q20 22 40 24 Q56 26 60 34 Q50 46 30 44 Q16 44 12 34 Z" fill="#4fb3a9" stroke="${O}" stroke-width="2.5"/>
  <path d="M14 32 L4 26 L10 34 Z" fill="#4fb3a9" stroke="${O}" stroke-width="2"/>
  <path d="M22 26 L28 18 L32 26 L38 16 L42 26" fill="#8ef0d8" stroke="${O}" stroke-width="1.8"/>
  <path d="M56 32 L66 32 L58 38 Z" fill="#e8f6f0" stroke="${O}" stroke-width="1.6"/>
  ${eye(52, 30, 2.4, '#ff5a3d')}`;
}

function brute(f: number): string {
  const [d, skin] = lg([[0, '#b2603f'], [1, '#6e3320']]);
  return `<defs>${d}</defs>${groundShadow(52, 96, 30, 8)}
  ${legs(52, 74, 8, 18, f, '#4a2a1c', 11)}
  <path d="M20 78 Q12 40 52 30 Q92 40 84 78 Z" fill="${skin}" stroke="${O}" stroke-width="3"/>
  <path d="M26 50 L44 42 L48 60 L28 66 Z M60 42 L80 50 L78 66 L58 60 Z" fill="#4b4f57" stroke="${O}" stroke-width="2.2"/>
  <path d="M30 52 L42 48 M64 48 L76 52" stroke="#8a8f99" stroke-width="2"/>
  <circle cx="58" cy="30" r="14" fill="#c57452" stroke="${O}" stroke-width="3"/>
  <path d="M46 24 Q40 14 46 8 M70 24 Q76 14 70 8" fill="none" stroke="#eadfc8" stroke-width="5"/><path d="M46 24 Q40 14 46 8 M70 24 Q76 14 70 8" fill="none" stroke="${O}" stroke-width="1.2"/>
  ${eye(64, 28, 3)}
  <path d="M60 38 h8" stroke="${O}" stroke-width="2"/>
  <circle cx="${f ? 88 : 86}" cy="${f ? 56 : 60}" r="12" fill="#5a3a24" stroke="${O}" stroke-width="2.5"/><circle cx="${f ? 88 : 86}" cy="${f ? 56 : 60}" r="4" fill="#8a8f99"/>`;
}

function runeguard(f: number): string {
  const [d, armor] = lg([[0, '#8aa2c8'], [1, '#3e5376']]);
  return `<defs>${d}</defs>${groundShadow(42, 78, 20, 6)}
  ${legs(42, 58, 6, 16, f, '#2e3d57', 8)}
  <path d="M24 62 Q22 34 42 30 Q62 34 60 62 Z" fill="${armor}" stroke="${O}" stroke-width="2.5"/>
  <circle cx="42" cy="24" r="11" fill="#6f87ad" stroke="${O}" stroke-width="2.5"/>
  <path d="M34 22 h16" stroke="${O}" stroke-width="3"/><path d="M36 22 h12" stroke="#6ff0ff" stroke-width="1.6"/>
  <path d="M42 13 L42 6" stroke="${O}" stroke-width="3"/><circle cx="42" cy="6" r="3" fill="#6ff0ff" stroke="${O}" stroke-width="1.4"/>
  <path d="M54 36 h18 v16 q0 14 -9 20 q-9 -6 -9 -20 Z" transform="translate(${f ? 0 : -2} 0)" fill="#2d4a73" stroke="${O}" stroke-width="2.5"/>
  <path d="M63 42 l-4 8 h8 l-4 8" transform="translate(${f ? 0 : -2} 0)" fill="none" stroke="#6ff0ff" stroke-width="2"/>
  <circle cx="63" cy="50" r="12" fill="#6ff0ff" opacity="0.18"/>`;
}

function larva(f: number): string {
  return `${groundShadow(24, 36, 14, 3)}
  <path d="M6 ${f ? 30 : 32} Q10 ${f ? 18 : 20} 24 20 Q40 18 42 30 Q30 36 6 ${f ? 30 : 32} Z" fill="#c7d35a" stroke="${O}" stroke-width="2.2"/>
  <path d="M14 22 Q16 32 14 33 M22 20 Q24 32 22 34 M30 20 Q32 32 30 34" stroke="#8a9a2c" stroke-width="2" fill="none"/>
  ${eye(37, 25, 2, '#ff6b4a')}
  <path d="M41 30 L46 28 M41 31 L46 33" stroke="${O}" stroke-width="1.6"/>`;
}

function specter(f: number): string {
  const [d, body] = lg([[0, '#d8f4ff'], [0.6, '#7fbcd9'], [1, '#7fbcd900']]);
  const [d2, gl] = rg([[0, '#bdf0ff', 0.6], [1, '#bdf0ff', 0]]);
  return `<defs>${d}${d2}</defs>
  <ellipse cx="40" cy="84" rx="14" ry="3" fill="#000" opacity="0.2"/>
  <circle cx="40" cy="34" r="30" fill="${gl}"/>
  <path d="M18 40 Q16 12 40 10 Q64 12 62 40 L62 ${f ? 64 : 60} L54 ${f ? 56 : 62} L46 ${f ? 66 : 60} L38 ${f ? 58 : 66} L30 ${f ? 66 : 60} L22 ${f ? 58 : 64} L18 ${f ? 64 : 58} Z" fill="${body}" stroke="${O}" stroke-width="2.2" stroke-opacity="0.8"/>
  <path d="M18 34 Q6 ${f ? 30 : 40} 4 ${f ? 22 : 46} M62 34 Q74 ${f ? 30 : 40} 76 ${f ? 22 : 46}" fill="none" stroke="#a9dff2" stroke-width="5" stroke-linecap="round" opacity="0.85"/>
  <ellipse cx="32" cy="28" rx="4" ry="6" fill="#1b3550"/><ellipse cx="48" cy="28" rx="4" ry="6" fill="#1b3550"/>
  <circle cx="33" cy="27" r="1.6" fill="#bff"/><circle cx="49" cy="27" r="1.6" fill="#bff"/>
  <ellipse cx="40" cy="40" rx="4" ry="5" fill="#1b3550"/>`;
}

function shaman(f: number): string {
  const [d, robe] = lg([[0, '#3f8f5a'], [1, '#1f4d30']]);
  return `<defs>${d}</defs>${groundShadow(40, 82, 18, 5)}
  ${legs(40, 66, 5, 12, f, '#2a3a2a', 6)}
  <path d="M24 70 Q22 38 40 32 Q58 38 56 70 Z" fill="${robe}" stroke="${O}" stroke-width="2.5"/>
  <path d="M30 46 L50 46 M32 56 L48 56" stroke="#c9a24a" stroke-width="2"/>
  <circle cx="40" cy="26" r="11" fill="#a6c48a" stroke="${O}" stroke-width="2.5"/>
  <path d="M28 22 Q40 0 52 22 Z" fill="#5a3a1e" stroke="${O}" stroke-width="2.2"/>
  <path d="M30 14 L22 8 M50 14 L58 8" stroke="#e8e0c8" stroke-width="3"/>
  ${eye(44, 26, 2.2, '#7dff8a')}
  <path d="M60 ${f ? 18 : 20} L60 78" stroke="${O}" stroke-width="5"/><path d="M60 ${f ? 18 : 20} L60 78" stroke="#7a5230" stroke-width="3"/>
  <circle cx="60" cy="${f ? 14 : 16}" r="7" fill="#7dff8a" stroke="${O}" stroke-width="2"/><circle cx="60" cy="${f ? 14 : 16}" r="13" fill="#7dff8a" opacity="0.25"/>`;
}

function shatterer(f: number): string {
  const [d, c] = lg([[0, '#f0a8ff'], [0.5, '#b05ad0'], [1, '#5a2580']], 0, 0, 1, 1);
  return `<defs>${d}</defs>${groundShadow(48, 88, 26, 7)}
  ${legs(48, 70, 7, 14, f, '#4a2468', 10)}
  <path d="M22 74 L18 46 L34 24 L56 18 L76 34 L80 62 L66 78 Z" fill="${c}" stroke="${O}" stroke-width="3"/>
  <path d="M34 24 L44 52 L22 74 M56 18 L44 52 L66 78 M76 34 L44 52" stroke="#ffe3ff" stroke-width="1.6" opacity="0.7" fill="none"/>
  <path d="M30 30 L24 10 L40 22 Z M62 22 L74 6 L72 28 Z" fill="#e7b6ff" stroke="${O}" stroke-width="2"/>
  ${eye(60, 38, 3.2, '#fff6a8')}${eye(48, 36, 2.6, '#fff6a8')}
  <circle cx="44" cy="52" r="6" fill="#fff" opacity="0.6"/>`;
}

function shard(f: number): string {
  return `${groundShadow(24, 42, 12, 3)}
  ${legs(24, 32, 4, 8, f, '#5a2580', 4)}
  <path d="M10 34 L8 20 L20 8 L34 14 L38 30 L26 38 Z" fill="#c77dff" stroke="${O}" stroke-width="2.2"/>
  <path d="M20 8 L22 24 L10 34 M22 24 L38 30" stroke="#ffe3ff" stroke-width="1.2" fill="none"/>
  ${eye(30, 20, 2, '#fff6a8')}`;
}

function saboteur(f: number): string {
  return `${groundShadow(36, 64, 16, 5)}
  ${legs(36, 48, 6, 14, f, '#3d3326')}
  <path d="M22 52 Q20 30 36 28 Q52 30 50 52 Z" fill="#6b5a3a" stroke="${O}" stroke-width="2.5"/>
  <rect x="14" y="30" width="14" height="20" rx="3" fill="#8a6d3b" stroke="${O}" stroke-width="2.2"/>
  <circle cx="21" cy="34" r="3" fill="#ff5a3d"/><path d="M14 40 h14" stroke="${O}" stroke-width="1.6"/>
  <circle cx="38" cy="22" r="11" fill="#8fbf5a" stroke="${O}" stroke-width="2.5"/>
  <path d="M28 22 L16 16 L28 18 M48 22 L60 16 L48 18" fill="#8fbf5a" stroke="${O}" stroke-width="2"/>
  <rect x="31" y="16" width="16" height="7" rx="3" fill="#2a2a2e" stroke="${O}" stroke-width="1.6"/><circle cx="35" cy="19.5" r="2.4" fill="#ffd34a"/><circle cx="43" cy="19.5" r="2.4" fill="#ffd34a"/>
  <path d="M46 40 L58 ${f ? 30 : 34}" stroke="${O}" stroke-width="4"/>
  <circle cx="60" cy="${f ? 28 : 32}" r="6" fill="#2a2a2e" stroke="${O}" stroke-width="2"/><path d="M62 ${f ? 22 : 26} l4 -6" stroke="#ffb84a" stroke-width="2"/>`;
}

function burrower(f: number): string {
  const [d, fur] = lg([[0, '#8b6b4a'], [1, '#4d3622']]);
  return `<defs>${d}</defs>${groundShadow(44, 68, 26, 6)}
  ${legs(40, 52, 7, 12, f, '#3a281a', 8)}
  <path d="M12 54 Q10 26 44 22 Q74 24 78 46 Q76 60 54 62 L22 62 Q12 62 12 54 Z" fill="${fur}" stroke="${O}" stroke-width="2.5"/>
  <path d="M20 30 L26 22 L30 30 M34 24 L40 16 L44 24 M48 24 L54 16 L56 26" fill="#6b5236" stroke="${O}" stroke-width="1.8"/>
  <path d="M70 40 Q86 42 84 50 Q76 54 70 50 Z" fill="#e8a7a0" stroke="${O}" stroke-width="2"/>
  <path d="M66 58 l6 ${f ? 8 : 6} l3 -7 l4 ${f ? 7 : 5} l2 -8" fill="#eadfc8" stroke="${O}" stroke-width="1.6"/>
  ${eye(64, 36, 2, '#ff6b4a')}
  <path d="M62 60 L74 66 M70 58 L82 62" stroke="#cfc3a8" stroke-width="3" stroke-linecap="round"/>`;
}

function rootMother(f: number): string {
  const [d, bark] = lg([[0, '#6b5a3a'], [0.5, '#4a3b25'], [1, '#2a2014']], 0, 0, 1, 1);
  const [d2, gl] = rg([[0, '#6ff0d0', 0.7], [1, '#6ff0d0', 0]]);
  const sway = f ? 6 : -6;
  return `<defs>${d}${d2}</defs>${groundShadow(120, 222, 80, 16, 0.45)}
  <path d="M70 200 Q50 218 30 224 M100 206 Q96 224 86 230 M140 206 Q146 224 158 230 M170 200 Q190 214 212 222" stroke="${O}" stroke-width="12" fill="none" stroke-linecap="round"/>
  <path d="M70 200 Q50 218 30 224 M100 206 Q96 224 86 230 M140 206 Q146 224 158 230 M170 200 Q190 214 212 222" stroke="#4a3b25" stroke-width="8" fill="none" stroke-linecap="round"/>
  <path d="M60 206 Q48 120 80 80 Q100 56 120 54 Q144 56 162 82 Q192 124 180 206 Z" fill="${bark}" stroke="${O}" stroke-width="4"/>
  <path d="M84 200 Q78 140 96 96 M120 204 L120 110 M156 200 Q162 140 146 98" stroke="#2a2014" stroke-width="4" fill="none"/>
  <path d="M80 82 Q${40 + sway} 40 ${20 + sway} 20 M90 70 Q${70 + sway} 26 ${74 + sway} 4 M150 70 Q${170 - sway} 26 ${166 - sway} 4 M160 82 Q${200 - sway} 40 ${220 - sway} 20" stroke="${O}" stroke-width="11" fill="none" stroke-linecap="round"/>
  <path d="M80 82 Q${40 + sway} 40 ${20 + sway} 20 M90 70 Q${70 + sway} 26 ${74 + sway} 4 M150 70 Q${170 - sway} 26 ${166 - sway} 4 M160 82 Q${200 - sway} 40 ${220 - sway} 20" stroke="#5a4a30" stroke-width="7" fill="none" stroke-linecap="round"/>
  ${[[24, 22], [70, 10], [170, 10], [214, 24], [46, 46], [196, 48]].map(([x, y]) => `<circle cx="${x}" cy="${y}" r="14" fill="#3f7d4a" stroke="${O}" stroke-width="2.5"/><circle cx="${x - 4}" cy="${y - 4}" r="5" fill="#5fae5a"/>`).join('')}
  <circle cx="120" cy="140" r="40" fill="${gl}"/>
  <circle cx="120" cy="140" r="16" fill="#6ff0d0" stroke="${O}" stroke-width="3"/><circle cx="120" cy="140" r="7" fill="#e9fffa"/>
  ${eye(100, 98, 6, '#6ff0d0')}${eye(140, 98, 6, '#6ff0d0')}
  <path d="M100 118 Q120 ${f ? 132 : 126} 140 118" fill="#120c08" stroke="${O}" stroke-width="3"/>
  <path d="M104 120 l4 6 l4 -6 l4 6 l4 -6 l4 6 l4 -6 l4 6" fill="none" stroke="#d9cfa8" stroke-width="2"/>`;
}

function ashWorm(f: number): string {
  const [d, skin] = lg([[0, '#d88a5a'], [0.5, '#a3502c'], [1, '#4a2012']], 0, 0, 1, 0);
  const [d2, mouth] = rg([[0, '#ffdd66'], [0.4, '#ff6a1a'], [1, '#3a0a04']]);
  const b = f ? 4 : -4;
  return `<defs>${d}${d2}</defs>${groundShadow(120, 204, 90, 14, 0.5)}
  <path d="M10 200 Q40 170 70 190 Q90 204 110 196" stroke="${O}" stroke-width="36" fill="none" stroke-linecap="round"/>
  <path d="M10 200 Q40 170 70 190 Q90 204 110 196" stroke="#a3502c" stroke-width="30" fill="none" stroke-linecap="round"/>
  <path d="M96 204 Q90 120 120 ${70 + b} Q150 ${40 + b} 180 ${60 + b} Q206 80 200 120 L190 204 Z" fill="${skin}" stroke="${O}" stroke-width="4"/>
  ${[0, 1, 2, 3, 4].map((i) => `<path d="M${102 + i * 2} ${190 - i * 26} Q150 ${176 - i * 26} ${194 - i * 1.5} ${186 - i * 26}" stroke="#5a2412" stroke-width="3" fill="none"/>`).join('')}
  ${[0, 1, 2, 3].map((i) => `<path d="M${110 + i * 20} ${120 - i * 14} l6 -16 l6 14" fill="#3a2418" stroke="${O}" stroke-width="2"/>`).join('')}
  <ellipse cx="${190 + (f ? 2 : 0)}" cy="${84 + b}" rx="${26 + (f ? 4 : 0)}" ry="${30 + (f ? 4 : 0)}" fill="${mouth}" stroke="${O}" stroke-width="4"/>
  ${[0, 1, 2, 3, 4, 5, 6, 7].map((i) => {
    const a = (i / 8) * Math.PI * 2;
    const x = 190 + Math.cos(a) * 22;
    const y = 84 + b + Math.sin(a) * 26;
    return `<path d="M${x.toFixed(1)} ${y.toFixed(1)} L${(190 + Math.cos(a) * 12).toFixed(1)} ${(84 + b + Math.sin(a) * 14).toFixed(1)}" stroke="#f4ead2" stroke-width="4" stroke-linecap="round"/>`;
  }).join('')}
  ${eye(158, 62 + b, 4, '#ffdd66')}${eye(170, 52 + b, 3, '#ffdd66')}`;
}

function voidColossus(f: number): string {
  const [d, armor] = lg([[0, '#4b4a73'], [0.5, '#2a2948'], [1, '#121126']], 0, 0, 1, 1);
  const [d2, core] = rg([[0, '#ffffff'], [0.3, '#c9a7ff'], [1, '#5a2ad0']]);
  const [d3, gl] = rg([[0, '#9d7bff', 0.55], [1, '#9d7bff', 0]]);
  const s = f ? 3 : -3;
  return `<defs>${d}${d2}${d3}</defs>${groundShadow(130, 244, 86, 16, 0.5)}
  <circle cx="130" cy="120" r="110" fill="${gl}"/>
  <path d="M96 190 L${86 - s} 244 L112 244 L118 196 Z M164 190 L${174 + s} 244 L148 244 L142 196 Z" fill="${armor}" stroke="${O}" stroke-width="4"/>
  <path d="M66 190 Q50 110 92 70 L130 56 L168 70 Q210 110 194 190 Z" fill="${armor}" stroke="${O}" stroke-width="4"/>
  <path d="M80 110 L130 92 L180 110 M86 150 L130 136 L174 150" stroke="#7b6fd0" stroke-width="3" fill="none"/>
  <path d="M66 96 L${30 + s} 150 L${36 + s} 196 L56 190 L72 140 Z M194 96 L${230 - s} 150 L${224 - s} 196 L204 190 L188 140 Z" fill="${armor}" stroke="${O}" stroke-width="4"/>
  <path d="M${28 + s} 196 l-6 14 l10 -4 l4 12 l8 -12 l8 6 l0 -14 Z M${232 - s} 196 l6 14 l-10 -4 l-4 12 l-8 -12 l-8 6 l0 -14 Z" fill="#c9a7ff" stroke="${O}" stroke-width="2.5"/>
  <path d="M92 70 L80 26 L106 56 Z M168 70 L180 26 L154 56 Z M118 58 L130 14 L142 58 Z" fill="#8f6fff" stroke="${O}" stroke-width="3"/>
  <circle cx="130" cy="124" r="22" fill="${core}" stroke="${O}" stroke-width="3"/>
  <path d="M104 80 L124 86 M156 80 L136 86" stroke="${O}" stroke-width="4"/>
  ${eye(114, 84, 5, '#e2d4ff')}${eye(146, 84, 5, '#e2d4ff')}
  ${[0, 1, 2, 3, 4, 5].map((i) => `<path d="M${70 + i * 24} ${46 + (i % 2) * 8} l4 -10 l4 10 z" fill="#ffe86a" stroke="${O}" stroke-width="1.6"/>`).join('')}`;
}

const FNS: Record<EnemyId, (f: number) => string> = { raider, runner, brute, runeguard, larva, specter, shaman, shatterer, shard, saboteur, burrower, rootMother, ashWorm, voidColossus };

export function enemySvg(id: EnemyId, frame: number): string {
  const a = ENEMY_ART[id];
  return svg(a.w, a.h, FNS[id](frame));
}
