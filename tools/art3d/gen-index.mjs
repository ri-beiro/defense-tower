// Gera src/game/rendering/art3d.ts a partir dos sprites em public/art3d e das definições dos jobs.
// Uso: node gen-index.mjs <dir public/art3d> <meta-towers.json> <saída art3d.ts>
import fs from 'node:fs';
import units, { ART, CLIPS } from './jobs-units.mjs';
import { BOX } from './jobs-decor.mjs';
const [dir, towersMeta, out] = process.argv.slice(2);
units();
const keys = fs.readdirSync(dir).filter((f) => f.endsWith('.webp')).map((f) => f.slice(0, -5)).sort();
const tm = JSON.parse(fs.readFileSync(towersMeta, 'utf8'));
const q = (k) => `'${k}'`;
let s = `// Gerado por tools/art3d/gen-index.mjs (modelos CC0 de Quaternius). Não editar à mão.\n`;
s += `/** Sprites pré-renderizados a partir de modelos 3D texturizados (public/art3d/<chave>.webp). */\n`;
s += `export const ART3D_KEYS: ReadonlySet<string> = new Set([\n${keys.map((k) => `  ${q(k)},`).join('\n')}\n]);\n\n`;
s += `/** Altura do topo de cada torre (unidades lógicas, a partir da base). */\n`;
s += `export const TOWER_TOP: Readonly<Record<string, number>> = {\n${Object.entries(tm).filter(([k]) => k.startsWith('tower-')).map(([k, v]) => `  ${q(k)}: ${v.top},`).join('\n')}\n};\n\n`;
s += `/** Caixa lógica dos inimigos 3D: [largura, altura, pé]. */\n`;
s += `export const ENEMY_BOX: Readonly<Record<string, [number, number, number]>> = {\n${Object.entries(ART).map(([k, v]) => `  ${k}: [${v.join(', ')}],`).join('\n')}\n};\n\n`;
s += `/** Quadros por ciclo de cada inimigo: w = andar (loop), a = ataque (loop), d = morte (mantém a pose final). */\n`;
s += `export const ENEMY_CLIPS: Readonly<Record<string, { w?: number; a?: number; d?: number }>> = {\n${Object.entries(CLIPS).map(([k, v]) => `  ${k}: { ${Object.entries(v).map(([c, n]) => `${c}: ${n}`).join(', ')} },`).join('\n')}\n};\n\n`;
s += `/** Quadros por ciclo dos guardiões: r = correr, a = ataque, i = parado, d = morte. */\nexport const SOLDIER_CLIPS = { r: 6, a: 4, i: 4, d: 4 } as const;\n\n`;
s += `/** Caixa lógica [largura, altura] dos objetos de cenário 3D (âncora a 97% da altura). */\n`;
s += `export const DECOR_BOX: Readonly<Record<string, [number, number]>> = {\n${Object.entries(BOX).map(([k, v]) => `  ${/^[a-zA-Z]+$/.test(k) ? k : q(k)}: [${v.join(', ')}],`).join('\n')}\n};\n\n`;
s += `export function art3dUrl(key: string): string {\n  return \`\${import.meta.env.BASE_URL}art3d/\${key}.webp\`;\n}\n`;
fs.writeFileSync(out, s);
console.log('keys', keys.length);
