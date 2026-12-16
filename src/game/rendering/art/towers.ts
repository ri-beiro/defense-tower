import type { TowerId } from '../../core/types';
import { OUTLINE as O, groundShadow, lg, rg, shade, stoneBricks, svg } from './svg';

export const TOWER_W = 120;
export const TOWER_H = 160;
/** Ponto de ancoragem (centro da base) em coordenadas da textura. */
export const TOWER_ANCHOR_Y = 140;

const SPEC_COLORS: Record<TowerId, [string, string]> = {
  archer: ['#e9b949', '#59c96b'],
  bombard: ['#ff7a2f', '#9aa3b5'],
  arcane: ['#c77dff', '#ff4fa3'],
  frost: ['#9be8ff', '#5f8dff'],
  druid: ['#b6e85a', '#3fa34d'],
  tesla: ['#ffe76a', '#7fe3ff'],
  barracks: ['#c9d1e0', '#e05a4b'],
  ballista: ['#d4a373', '#e2483d'],
  obelisk: ['#7ad7ff', '#ff9d2e'],
};

export function specColor(id: TowerId, spec: number): string {
  return spec >= 0 ? SPEC_COLORS[id][spec] : '#e8c25a';
}

/** Plataforma de pedra comum a todas as torres, mais rica a cada estágio. */
function base(tier: number, spec: number, accent: string): [string, string] {
  const [d1, top] = lg([[0, '#a79e90'], [1, '#6e665c']]);
  const [d2, side] = lg([[0, '#5d554c'], [1, '#2f2a25']]);
  let s = groundShadow(60, 142, 52, 15, 0.4);
  s += `<path d="M10 126 Q60 150 110 126 L110 134 Q60 160 10 134 Z" fill="${side}" stroke="${O}" stroke-width="2.5"/>`;
  s += `<ellipse cx="60" cy="126" rx="50" ry="17" fill="${top}" stroke="${O}" stroke-width="2.5"/>`;
  // pedras do anel
  for (let i = 0; i < 10; i++) {
    const a = (i / 10) * Math.PI * 2;
    const x = 60 + Math.cos(a) * 42;
    const y = 126 + Math.sin(a) * 13;
    s += `<ellipse cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" rx="7" ry="3.2" fill="#8d8476" opacity="0.6"/>`;
  }
  if (tier >= 2) s += `<path d="M10 128 Q60 152 110 128" fill="none" stroke="#e8c25a" stroke-width="3"/>`;
  if (spec >= 0) {
    s += `<ellipse cx="60" cy="126" rx="44" ry="14" fill="none" stroke="${accent}" stroke-width="2" opacity="0.9"/>`;
    for (let i = 0; i < 6; i++) {
      const a = (i / 6) * Math.PI * 2 + 0.3;
      s += `<circle cx="${(60 + Math.cos(a) * 44).toFixed(1)}" cy="${(126 + Math.sin(a) * 14).toFixed(1)}" r="2.6" fill="${accent}"/>`;
    }
  }
  return [d1 + d2, s];
}

/** Estandarte lateral (estágio 1+). */
function banner(x: number, y: number, color: string, flip = false): string {
  const dx = flip ? -1 : 1;
  return `<line x1="${x}" y1="${y}" x2="${x}" y2="${y - 34}" stroke="${O}" stroke-width="3"/><line x1="${x}" y1="${y}" x2="${x}" y2="${y - 34}" stroke="#7a5230" stroke-width="1.6"/>
  <path d="M${x} ${y - 33} L${x + 16 * dx} ${y - 30} L${x + 12 * dx} ${y - 24} L${x + 16 * dx} ${y - 18} L${x} ${y - 20} Z" fill="${color}" stroke="${O}" stroke-width="1.8"/>`;
}

function gem(x: number, y: number, r: number, color: string): string {
  const [d, f] = rg([[0, '#ffffff'], [0.35, color], [1, shade(color, -0.45)]], 0.35, 0.3, 0.7);
  return `<defs>${d}</defs><circle cx="${x}" cy="${y}" r="${r + 3}" fill="${color}" opacity="0.25"/><path d="M${x} ${y - r} L${x + r * 0.8} ${y} L${x} ${y + r} L${x - r * 0.8} ${y} Z" fill="${f}" stroke="${O}" stroke-width="1.6"/>`;
}

// ───────────────────────────── torres ─────────────────────────────

function archer(tier: number, spec: number, acc: string): string {
  const h = 52 + tier * 8;
  const top = 126 - h;
  const [d1, wall] = lg([[0, '#c2b39a'], [0.5, '#a8987d'], [1, '#7e705c']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  s += `<path d="M30 126 L34 ${top + 10} L86 ${top + 10} L90 126 Z" fill="${wall}" stroke="${O}" stroke-width="2.5"/>`;
  s += stoneBricks(34, top + 12, 52, h - 16, Math.max(3, Math.round(h / 12)), '#b3a387');
  s += `<path d="M30 126 L34 ${top + 10} L86 ${top + 10} L90 126 Z" fill="none" stroke="${O}" stroke-width="2.5"/>`;
  // porta
  s += `<path d="M52 126 L52 110 Q60 100 68 110 L68 126 Z" fill="#3b2617" stroke="${O}" stroke-width="2"/>`;
  // janela de seteira
  s += `<rect x="57" y="${top + 26}" width="6" height="14" rx="2" fill="#24170f"/>`;
  // plataforma de madeira com ameias
  const wood = tier >= 2 ? '#8b5a2b' : '#7a4f28';
  s += `<path d="M22 ${top + 12} L98 ${top + 12} L94 ${top} L26 ${top} Z" fill="${wood}" stroke="${O}" stroke-width="2.5"/>`;
  for (let i = 0; i < 5; i++) s += `<rect x="${26 + i * 15}" y="${top - 9}" width="10" height="11" fill="${shade(wood, 0.1)}" stroke="${O}" stroke-width="2"/>`;
  if (tier >= 1) s += banner(28, top + 40, spec >= 0 ? acc : '#2f7d3b');
  if (tier >= 1) s += banner(92, top + 40, spec >= 0 ? acc : '#2f7d3b', true);
  if (tier >= 2) s += `<path d="M30 ${top + 14} L90 ${top + 14}" stroke="#e8c25a" stroke-width="3"/>`;
  if (tier >= 3) s += gem(60, top + 50, 5, spec === 1 ? '#59c96b' : '#e9b949');
  if (spec === 0) s += `<path d="M48 ${top - 9} L60 ${top - 26} L72 ${top - 9}" fill="${acc}" stroke="${O}" stroke-width="2"/><circle cx="60" cy="${top - 18}" r="3" fill="#fff"/>`;
  if (spec === 1) for (let i = 0; i < 3; i++) s += `<path d="M${40 + i * 18} ${top - 10} l4 -16 l4 16 z" fill="#c8e6a0" stroke="${O}" stroke-width="1.5"/>`;
  return s;
}

function bombard(tier: number, spec: number, acc: string): string {
  const h = 34 + tier * 5;
  const top = 126 - h;
  const [d1, wall] = lg([[0, '#8a8f99'], [0.5, '#6b707a'], [1, '#474b53']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  s += `<path d="M18 126 L24 ${top + 8} Q60 ${top - 6} 96 ${top + 8} L102 126 Z" fill="${wall}" stroke="${O}" stroke-width="2.5"/>`;
  s += stoneBricks(26, top + 10, 68, h - 14, 3, '#7c818b');
  s += `<path d="M18 126 L24 ${top + 8} Q60 ${top - 6} 96 ${top + 8} L102 126 Z" fill="none" stroke="${O}" stroke-width="2.5"/>`;
  // anel de bronze
  s += `<ellipse cx="60" cy="${top + 6}" rx="38" ry="11" fill="#3a3027" stroke="${O}" stroke-width="2.5"/>`;
  s += `<ellipse cx="60" cy="${top + 4}" rx="34" ry="9" fill="${tier >= 2 ? '#b8862f' : '#7a5d35'}" stroke="${O}" stroke-width="2"/>`;
  // caixas de pólvora
  s += `<rect x="12" y="112" width="18" height="14" fill="#7a4f28" stroke="${O}" stroke-width="2"/><path d="M12 117 h18" stroke="${O}" stroke-width="1.5"/>`;
  if (tier >= 1) s += `<g><circle cx="98" cy="118" r="7" fill="#2a2a2e" stroke="${O}" stroke-width="2"/><circle cx="104" cy="122" r="6" fill="#2a2a2e" stroke="${O}" stroke-width="2"/><circle cx="96" cy="124" r="2" fill="#666"/></g>`;
  if (tier >= 2) s += `<path d="M24 ${top + 30} L96 ${top + 30}" stroke="#e8c25a" stroke-width="3"/>`;
  if (tier >= 3) s += `<path d="M30 ${top + 34} l-6 -6 M90 ${top + 34} l6 -6" stroke="${O}" stroke-width="3"/>` + gem(60, top + 24, 5, '#ff8a3d');
  if (spec === 0) s += `<path d="M26 ${top + 8} q4 -14 10 -4 q2 -12 8 -2" fill="#ff8a3d" stroke="${O}" stroke-width="1.6"/>`;
  if (spec === 1) s += `<rect x="20" y="${top + 16}" width="80" height="6" fill="${acc}" stroke="${O}" stroke-width="1.6"/>`;
  return s;
}

function arcane(tier: number, spec: number, acc: string): string {
  const h = 66 + tier * 8;
  const top = 126 - h;
  const robe = spec === 1 ? '#7a1f5c' : '#4b2c8f';
  const [d1, wall] = lg([[0, '#9b8fc4'], [0.5, '#7466a8'], [1, '#463b77']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  // torre esguia
  s += `<path d="M38 126 L44 ${top + 22} L76 ${top + 22} L82 126 Z" fill="${wall}" stroke="${O}" stroke-width="2.5"/>`;
  s += stoneBricks(44, top + 24, 32, h - 28, Math.max(4, Math.round(h / 11)), '#7f73b3');
  s += `<path d="M38 126 L44 ${top + 22} L76 ${top + 22} L82 126 Z" fill="none" stroke="${O}" stroke-width="2.5"/>`;
  // telhado cônico
  s += `<path d="M34 ${top + 24} L60 ${top - 6} L86 ${top + 24} Z" fill="${robe}" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M60 ${top - 6} L66 ${top + 24}" stroke="${shade(robe, 0.25)}" stroke-width="3"/>`;
  // janela brilhante
  s += `<path d="M54 ${top + 50} Q60 ${top + 40} 66 ${top + 50} L66 ${top + 62} L54 ${top + 62} Z" fill="#c9b6ff" stroke="${O}" stroke-width="2"/>`;
  s += `<path d="M53 126 L53 112 Q60 104 67 112 L67 126 Z" fill="#2a1d45" stroke="${O}" stroke-width="2"/>`;
  // runas
  for (let i = 0; i <= tier; i++) s += `<circle cx="${48 + i * 8}" cy="${top + 80 + (i % 2) * 6}" r="2" fill="#d7c8ff" opacity="0.9"/>`;
  if (tier >= 1) s += `<path d="M34 ${top + 24} L28 ${top + 34} M86 ${top + 24} L92 ${top + 34}" stroke="${O}" stroke-width="3"/>`;
  if (tier >= 2) s += `<path d="M38 ${top + 24} L82 ${top + 24}" stroke="#e8c25a" stroke-width="3"/>`;
  if (tier >= 3) s += `<circle cx="60" cy="${top - 8}" r="4" fill="#ffe08a" stroke="${O}" stroke-width="1.5"/>`;
  if (spec >= 0) s += `<path d="M30 ${top + 60} L22 ${top + 40} L30 ${top + 44} Z M90 ${top + 60} L98 ${top + 40} L90 ${top + 44} Z" fill="${acc}" stroke="${O}" stroke-width="1.6"/>`;
  return s;
}

function frost(tier: number, spec: number, acc: string): string {
  const h = 52 + tier * 7;
  const top = 126 - h;
  const [d1, ice] = lg([[0, '#e9fbff'], [0.45, '#9ee3f7'], [1, '#3d8fb8']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  // pedestal de pedra com runas
  s += `<path d="M34 126 L38 104 L82 104 L86 126 Z" fill="#6d7b8a" stroke="${O}" stroke-width="2.5"/>`;
  s += `<rect x="36" y="98" width="48" height="8" fill="#8494a3" stroke="${O}" stroke-width="2"/>`;
  // totem de gelo esculpido
  s += `<path d="M44 100 L48 ${top + 14} L60 ${top} L72 ${top + 14} L76 100 Z" fill="${ice}" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M52 98 L55 ${top + 18} M66 98 L64 ${top + 22}" stroke="#ffffff" stroke-width="2" opacity="0.7"/>`;
  // rosto esculpido
  s += `<path d="M52 ${top + 34} l6 3 M68 ${top + 34} l-6 3" stroke="#245f7e" stroke-width="2.5"/><path d="M54 ${top + 46} q6 4 12 0" fill="none" stroke="#245f7e" stroke-width="2"/>`;
  // cristais laterais
  const crystals = 2 + tier;
  for (let i = 0; i < crystals; i++) {
    const side = i % 2 ? 1 : -1;
    const x = 60 + side * (22 + (i >> 1) * 8);
    const y = 112 - (i >> 1) * 6;
    s += `<path d="M${x} ${y} L${x + side * 4} ${y - 16 - tier * 2} L${x + side * 9} ${y} Z" fill="#c6f2ff" stroke="${O}" stroke-width="1.8"/>`;
  }
  if (tier >= 2) s += `<rect x="36" y="98" width="48" height="3" fill="#e8c25a"/>`;
  if (spec === 0) s += `<circle cx="60" cy="${top + 22}" r="8" fill="${acc}" opacity="0.6" stroke="#fff" stroke-width="1.5"/>`;
  if (spec === 1) s += `<path d="M40 ${top + 30} L30 ${top + 12} L44 ${top + 22} M80 ${top + 30} L90 ${top + 12} L76 ${top + 22}" fill="none" stroke="${acc}" stroke-width="3"/>`;
  return s;
}

function druid(tier: number, spec: number, acc: string): string {
  const h = 44 + tier * 6;
  const top = 126 - h;
  const [d1, bark] = lg([[0, '#8a6a43'], [0.5, '#6e5133'], [1, '#4a3520']], 0, 0, 1, 0);
  const cap = spec === 0 ? '#9a3fb5' : spec === 1 ? '#2f7d3b' : '#5aa63c';
  const [d2, capG] = lg([[0, shade(cap, 0.25)], [1, shade(cap, -0.3)]]);
  let s = `<defs>${d1}${d2}</defs>`;
  // tronco oco
  s += `<path d="M30 126 Q28 ${top + 30} 38 ${top + 12} L82 ${top + 12} Q92 ${top + 30} 90 126 Z" fill="${bark}" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M42 124 Q40 ${top + 40} 46 ${top + 16} M74 124 Q80 ${top + 40} 76 ${top + 16} M60 124 L60 ${top + 30}" stroke="#3a2a19" stroke-width="2" fill="none"/>`;
  // porta redonda
  s += `<ellipse cx="60" cy="114" rx="10" ry="12" fill="#1f2a12" stroke="${O}" stroke-width="2"/>`;
  // raízes
  s += `<path d="M30 124 q-10 2 -16 8 M90 124 q10 2 16 8 M42 126 q-4 6 -10 10" stroke="#5a4129" stroke-width="5" fill="none" stroke-linecap="round"/>`;
  // chapéu de cogumelo
  s += `<path d="M18 ${top + 16} Q60 ${top - 30 - tier * 4} 102 ${top + 16} Q60 ${top + 26} 18 ${top + 16} Z" fill="${capG}" stroke="${O}" stroke-width="2.5"/>`;
  for (let i = 0; i < 3 + tier; i++) s += `<circle cx="${34 + ((i * 23) % 56)}" cy="${top + 2 - ((i * 7) % 12)}" r="${3 + (i % 2)}" fill="#f4f0d8" opacity="0.9"/>`;
  // caldeirão / brilho tóxico
  s += `<circle cx="60" cy="${top + 32}" r="6" fill="${tier >= 2 ? '#c4ff4a' : '#9bd23c'}" opacity="0.9"/>`;
  if (tier >= 1) s += `<path d="M96 126 q2 -14 -2 -22 q8 6 6 22 Z" fill="#6fb840" stroke="${O}" stroke-width="1.6"/>`;
  if (tier >= 2) s += `<path d="M24 126 q-2 -16 4 -24 q4 10 2 24 Z" fill="#6fb840" stroke="${O}" stroke-width="1.6"/>`;
  if (tier >= 3) s += gem(60, top - 6 - tier * 2, 4, acc);
  return s;
}

function tesla(tier: number, spec: number, acc: string): string {
  const h = 60 + tier * 8;
  const top = 126 - h;
  const [d1, brass] = lg([[0, '#f0c36b'], [0.5, '#c08a3a'], [1, '#7c5420']], 0, 0, 1, 0);
  const [d2, steel] = lg([[0, '#7d8794'], [1, '#3c434d']], 0, 0, 1, 0);
  let s = `<defs>${d1}${d2}</defs>`;
  // base metálica
  s += `<path d="M30 126 L36 102 L84 102 L90 126 Z" fill="${steel}" stroke="${O}" stroke-width="2.5"/>`;
  for (let i = 0; i < 4; i++) s += `<circle cx="${40 + i * 13}" cy="114" r="2.2" fill="#c9d3dc"/>`;
  // coluna e bobinas
  s += `<rect x="52" y="${top + 16}" width="16" height="${102 - top - 16}" fill="${brass}" stroke="${O}" stroke-width="2.5"/>`;
  const rings = 3 + tier;
  for (let i = 0; i < rings; i++) {
    const y = 96 - i * ((96 - top - 24) / rings);
    const rx = 20 - i * 1.2;
    s += `<ellipse cx="60" cy="${y.toFixed(1)}" rx="${rx}" ry="5" fill="#b8642e" stroke="${O}" stroke-width="2"/>`;
    s += `<ellipse cx="60" cy="${(y - 1.5).toFixed(1)}" rx="${rx - 3}" ry="2.5" fill="#e08a4b"/>`;
  }
  // garras de suporte
  s += `<path d="M44 102 L52 ${top + 40} M76 102 L68 ${top + 40}" stroke="${O}" stroke-width="4"/><path d="M44 102 L52 ${top + 40} M76 102 L68 ${top + 40}" stroke="#9aa5b1" stroke-width="2"/>`;
  if (tier >= 2) s += `<path d="M36 102 L84 102" stroke="#e8c25a" stroke-width="3"/>`;
  if (tier >= 3) s += `<path d="M26 108 L18 70 M94 108 L102 70" stroke="${O}" stroke-width="3"/><circle cx="18" cy="68" r="4" fill="#9ff0ff" stroke="${O}" stroke-width="1.5"/><circle cx="102" cy="68" r="4" fill="#9ff0ff" stroke="${O}" stroke-width="1.5"/>`;
  if (spec >= 0) s += `<path d="M42 ${top + 20} l-8 -6 l6 -2 l-6 -8" fill="none" stroke="${acc}" stroke-width="2.5"/><path d="M78 ${top + 20} l8 -6 l-6 -2 l6 -8" fill="none" stroke="${acc}" stroke-width="2.5"/>`;
  return s;
}

function barracks(tier: number, spec: number, acc: string): string {
  const h = 40 + tier * 5;
  const top = 126 - h;
  const roof = spec === 0 ? '#4a6fa5' : spec === 1 ? '#a33b2f' : tier >= 2 ? '#8f3a2b' : '#7a4a2b';
  const [d1, wall] = lg([[0, '#d8c9a8'], [1, '#a89574']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  s += `<path d="M20 126 L20 ${top + 18} L100 ${top + 18} L100 126 Z" fill="${wall}" stroke="${O}" stroke-width="2.5"/>`;
  s += stoneBricks(22, top + 20, 76, h - 22, 3, '#c6b691');
  s += `<path d="M20 126 L20 ${top + 18} L100 ${top + 18} L100 126 Z" fill="none" stroke="${O}" stroke-width="2.5"/>`;
  // vigas de madeira
  s += `<path d="M20 ${top + 20} L100 ${top + 20}" stroke="#5a3a1e" stroke-width="5"/>`;
  // telhado
  s += `<path d="M12 ${top + 22} L60 ${top - 12} L108 ${top + 22} Z" fill="${roof}" stroke="${O}" stroke-width="2.5"/>`;
  for (let i = 1; i < 4; i++) s += `<path d="M${12 + i * 12} ${top + 22 - i * 8.5} L${108 - i * 12} ${top + 22 - i * 8.5}" stroke="${shade(roof, -0.25)}" stroke-width="2"/>`;
  // portão
  s += `<path d="M46 126 L46 104 Q60 92 74 104 L74 126 Z" fill="#4a2f1a" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M53 126 L53 100 M60 126 L60 97 M67 126 L67 100" stroke="#2a1a0e" stroke-width="2"/>`;
  // escudos decorativos
  const shield = (x: number) => `<path d="M${x - 7} ${top + 30} h14 v8 q0 8 -7 12 q-7 -4 -7 -12 z" fill="${spec >= 0 ? acc : '#c0392b'}" stroke="${O}" stroke-width="1.8"/>`;
  s += shield(32);
  if (tier >= 1) s += shield(88);
  // bandeira no topo
  s += `<line x1="60" y1="${top - 12}" x2="60" y2="${top - 44}" stroke="${O}" stroke-width="3"/><path d="M60 ${top - 44} L84 ${top - 38} L60 ${top - 30} Z" fill="${spec >= 0 ? acc : '#e8c25a'}" stroke="${O}" stroke-width="1.8"/>`;
  if (tier >= 2) s += `<path d="M20 ${top + 18} L100 ${top + 18}" stroke="#e8c25a" stroke-width="2.5"/>`;
  if (tier >= 3) s += `<path d="M14 126 L14 ${top + 30} M106 126 L106 ${top + 30}" stroke="${O}" stroke-width="3"/><path d="M8 ${top + 30} l6 -10 l6 10 z M100 ${top + 30} l6 -10 l6 10 z" fill="#9aa5b1" stroke="${O}" stroke-width="1.5"/>`;
  return s;
}

function ballista(tier: number, spec: number, acc: string): string {
  const h = 30 + tier * 4;
  const top = 126 - h;
  const [d1, wood] = lg([[0, '#a8743d'], [1, '#6b4421']], 0, 0, 1, 0);
  let s = `<defs>${d1}</defs>`;
  // plataforma de madeira elevada
  s += `<path d="M16 126 L22 ${top + 6} L98 ${top + 6} L104 126 Z" fill="${wood}" stroke="${O}" stroke-width="2.5"/>`;
  for (let i = 0; i < 5; i++) s += `<path d="M${26 + i * 17} ${top + 8} L${24 + i * 17.5} 124" stroke="#4a2f17" stroke-width="2"/>`;
  s += `<path d="M22 ${top + 30} L98 ${top + 30}" stroke="#4a2f17" stroke-width="3"/>`;
  s += `<ellipse cx="60" cy="${top + 4}" rx="42" ry="10" fill="#8b5a2b" stroke="${O}" stroke-width="2.5"/>`;
  s += `<ellipse cx="60" cy="${top + 3}" rx="34" ry="7" fill="${tier >= 2 ? '#c8a165' : '#9c6b38'}"/>`;
  // feixe de virotes
  s += `<g transform="translate(92 ${top + 20})"><rect x="-4" y="-2" width="12" height="20" fill="#5a3a1e" stroke="${O}" stroke-width="1.8"/>${[0, 3, 6].map((o) => `<line x1="${-2 + o}" y1="-2" x2="${-2 + o}" y2="-14" stroke="#ccc" stroke-width="1.6"/>`).join('')}</g>`;
  if (tier >= 1) s += `<path d="M22 ${top + 6} L98 ${top + 6}" stroke="#7d8794" stroke-width="3"/>`;
  if (tier >= 2) s += `<path d="M22 ${top + 8} L98 ${top + 8}" stroke="#e8c25a" stroke-width="2"/>`;
  if (tier >= 3) s += `<path d="M16 126 l-4 -18 l10 4 z M104 126 l4 -18 l-10 4 z" fill="#9aa5b1" stroke="${O}" stroke-width="1.6"/>`;
  if (spec >= 0) s += `<rect x="28" y="${top + 14}" width="16" height="10" fill="${acc}" stroke="${O}" stroke-width="1.6"/>`;
  return s;
}

function obelisk(tier: number, spec: number, acc: string): string {
  const h = 78 + tier * 8;
  const top = 126 - h;
  const [d1, stone] = lg([[0, '#fff3d1'], [0.5, '#e6cf98'], [1, '#a88a50']], 0, 0, 1, 0);
  const [d2, glow] = rg([[0, '#fff6c2', 0.9], [1, '#ffc94a', 0]]);
  let s = `<defs>${d1}${d2}</defs>`;
  s += `<circle cx="60" cy="${top + 30}" r="${36 + tier * 4}" fill="${glow}"/>`;
  // degraus
  s += `<path d="M30 126 L34 114 L86 114 L90 126 Z" fill="#c9b07a" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M38 114 L41 104 L79 104 L82 114 Z" fill="#dcc590" stroke="${O}" stroke-width="2.5"/>`;
  // obelisco
  s += `<path d="M46 104 L52 ${top + 16} L60 ${top} L68 ${top + 16} L74 104 Z" fill="${stone}" stroke="${O}" stroke-width="2.5"/>`;
  s += `<path d="M60 ${top} L60 104" stroke="#fff8e0" stroke-width="2" opacity="0.7"/>`;
  // hieróglifos solares
  for (let i = 0; i < 3 + tier; i++) {
    const y = top + 28 + i * 14;
    if (y > 96) break;
    s += `<circle cx="56" cy="${y}" r="2.5" fill="none" stroke="#a8792c" stroke-width="1.5"/><path d="M62 ${y - 3} l4 3 l-4 3" fill="none" stroke="#a8792c" stroke-width="1.5"/>`;
  }
  if (tier >= 2) s += `<path d="M38 104 L82 104" stroke="#ffd700" stroke-width="3"/>`;
  if (tier >= 3) s += `<path d="M30 126 L24 96 L36 112 Z M90 126 L96 96 L84 112 Z" fill="${stone}" stroke="${O}" stroke-width="1.8"/>`;
  if (spec >= 0) s += `<circle cx="60" cy="${top + 22}" r="6" fill="${acc}" stroke="${O}" stroke-width="1.8"/>`;
  return s;
}

const BODY: Record<TowerId, (t: number, s: number, acc: string) => string> = { archer, bombard, arcane, frost, druid, tesla, barracks, ballista, obelisk };

/** Arte completa de uma torre em um estágio (0..3) e especialização (-1, 0, 1). */
export function towerSvg(id: TowerId, tier: number, spec: number): string {
  const acc = specColor(id, spec);
  const [bd, b] = base(tier, spec, acc);
  return svg(TOWER_W, TOWER_H, b + BODY[id](tier, spec, acc), bd);
}

/** Altura (a partir da base) onde fica a "cabeça" da torre — origem dos disparos. */
export function towerHeadOffset(id: TowerId, tier: number): number {
  const m: Record<TowerId, number> = { archer: 66, bombard: 44, arcane: 96, frost: 70, druid: 60, tesla: 82, barracks: 40, ballista: 40, obelisk: 96 };
  return m[id] + tier * 7;
}

// ───────────────────────────── partes giratórias ─────────────────────────────

/** Atirador / canhão / balista posicionado no topo, desenhado apontando para a direita. */
export function turretSvg(id: TowerId, tier: number, spec: number): string | null {
  const acc = specColor(id, spec);
  switch (id) {
    case 'archer': {
      const cloak = spec === 0 ? '#8a6d1f' : spec === 1 ? '#2f7d3b' : '#2e6b3a';
      return svg(64, 64, `
        <ellipse cx="30" cy="56" rx="12" ry="4" fill="#000" opacity="0.25"/>
        <path d="M22 56 L26 34 L38 34 L40 56 Z" fill="${cloak}" stroke="${O}" stroke-width="2.5"/>
        <circle cx="32" cy="28" r="8" fill="#f0c9a0" stroke="${O}" stroke-width="2.5"/>
        <path d="M23 28 Q32 12 41 28 L38 24 Q32 18 26 24 Z" fill="${shade(cloak, -0.2)}" stroke="${O}" stroke-width="2"/>
        <path d="M44 18 Q56 32 44 50" fill="none" stroke="#6b3f1d" stroke-width="3.5"/><path d="M44 18 L44 50" stroke="#ddd" stroke-width="1.2"/>
        <path d="M30 38 L46 34" stroke="${O}" stroke-width="4"/><path d="M30 38 L46 34" stroke="#f0c9a0" stroke-width="2"/>
        ${tier >= 2 ? `<path d="M24 40 h14" stroke="${acc}" stroke-width="3"/>` : ''}`);
    }
    case 'bombard': {
      const [d, metal] = lg([[0, '#6b6f78'], [0.4, '#2c2f36'], [1, '#14161a']]);
      const len = 30 + tier * 3;
      return svg(80, 64, `
        <rect x="18" y="24" width="${len}" height="${16 + Math.min(tier, 2)}" rx="6" fill="${metal}" stroke="${O}" stroke-width="2.5"/>
        <rect x="${16 + len}" y="21" width="10" height="${22 + Math.min(tier, 2)}" rx="3" fill="${tier >= 2 ? '#b8862f' : '#555'}" stroke="${O}" stroke-width="2.5"/>
        <circle cx="22" cy="32" r="13" fill="#3a3d44" stroke="${O}" stroke-width="2.5"/>
        <circle cx="22" cy="32" r="5" fill="${tier >= 3 ? acc : '#8a8f99'}" stroke="${O}" stroke-width="1.5"/>
        <path d="M24 26 h${len - 6}" stroke="#9aa0aa" stroke-width="2" opacity="0.6"/>`, d);
    }
    case 'ballista': {
      const arm = tier >= 2 ? '#7d8794' : '#6b4421';
      return svg(96, 64, `
        <rect x="20" y="28" width="56" height="8" rx="2" fill="#8b5a2b" stroke="${O}" stroke-width="2.5"/>
        <path d="M44 32 Q40 6 26 4 M44 32 Q40 58 26 60" fill="none" stroke="${O}" stroke-width="6"/>
        <path d="M44 32 Q40 6 26 4 M44 32 Q40 58 26 60" fill="none" stroke="${arm}" stroke-width="3.5"/>
        <path d="M26 4 L20 32 L26 60" fill="none" stroke="#ddd" stroke-width="1.4"/>
        <path d="M16 32 L84 32" stroke="${O}" stroke-width="4"/><path d="M16 32 L84 32" stroke="#c9c2b0" stroke-width="2"/>
        <path d="M84 28 L94 32 L84 36 Z" fill="${spec === 1 ? acc : '#9aa5b1'}" stroke="${O}" stroke-width="1.6"/>
        <circle cx="44" cy="32" r="5" fill="${tier >= 3 ? '#e8c25a' : '#5a3a1e'}" stroke="${O}" stroke-width="2"/>`);
    }
    case 'arcane': {
      const c = spec === 1 ? '#ff4fa3' : spec === 0 ? '#c77dff' : '#9d7bff';
      const [d, f] = rg([[0, '#ffffff'], [0.3, c], [1, shade(c, -0.5)]], 0.4, 0.35, 0.6);
      const [d2, gl] = rg([[0, c, 0.6], [1, c, 0]]);
      return svg(64, 64, `<circle cx="32" cy="32" r="30" fill="${gl}"/><circle cx="32" cy="32" r="${11 + tier}" fill="${f}" stroke="${O}" stroke-width="2"/>
        <ellipse cx="32" cy="32" rx="${20 + tier}" ry="6" fill="none" stroke="#e7dcff" stroke-width="1.6" opacity="0.8" transform="rotate(-25 32 32)"/>`, d + d2);
    }
    case 'frost': {
      const [d, f] = lg([[0, '#ffffff'], [0.5, '#aef0ff'], [1, '#4aa8d8']]);
      return svg(64, 64, `<path d="M32 4 L44 26 L32 60 L20 26 Z" fill="${f}" stroke="${O}" stroke-width="2.2"/><path d="M32 4 L32 60 M20 26 L44 26" stroke="#ffffff" stroke-width="1.4" opacity="0.8"/>
        ${spec >= 0 ? `<circle cx="32" cy="28" r="5" fill="${acc}"/>` : ''}`, d);
    }
    case 'tesla': {
      const [d, f] = rg([[0, '#ffffff'], [0.4, '#9ff0ff'], [1, '#2a7fa8']], 0.4, 0.35, 0.6);
      const [d2, gl] = rg([[0, '#9ff0ff', 0.7], [1, '#9ff0ff', 0]]);
      return svg(64, 64, `<circle cx="32" cy="32" r="30" fill="${gl}"/><circle cx="32" cy="32" r="${12 + tier}" fill="${f}" stroke="${O}" stroke-width="2.2"/>
        <path d="M24 30 l6 -6 l2 6 l6 -6" fill="none" stroke="#fff" stroke-width="2"/>`, d + d2);
    }
    case 'obelisk': {
      const c = spec === 0 ? '#7ad7ff' : spec === 1 ? '#ff9d2e' : '#ffd34a';
      let rays = '';
      const n = 8 + tier * 2;
      for (let i = 0; i < n; i++) {
        const a = (i / n) * Math.PI * 2;
        rays += `<path d="M${32 + Math.cos(a) * 12} ${32 + Math.sin(a) * 12} L${32 + Math.cos(a + 0.12) * 28} ${32 + Math.sin(a + 0.12) * 28} L${32 + Math.cos(a - 0.12) * 28} ${32 + Math.sin(a - 0.12) * 28} Z" fill="${c}" opacity="0.85"/>`;
      }
      const [d, f] = rg([[0, '#ffffff'], [0.5, '#ffe58a'], [1, c]]);
      return svg(64, 64, rays + `<circle cx="32" cy="32" r="12" fill="${f}" stroke="${O}" stroke-width="2"/>`, d);
    }
    case 'druid': {
      const [d, gl] = rg([[0, '#e9ff9a', 0.95], [0.5, '#9bd23c', 0.6], [1, '#9bd23c', 0]]);
      return svg(64, 64, `<circle cx="32" cy="32" r="28" fill="${gl}"/><circle cx="32" cy="32" r="6" fill="#f4ffd0"/>`, d);
    }
    default:
      return null;
  }
}
