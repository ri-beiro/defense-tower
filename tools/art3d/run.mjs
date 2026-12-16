// Uso: node run.mjs jobs.mjs  (jobs.mjs exporta default: array de {out, spec} ou função async(page))
import { createRequire } from 'node:module';
const { chromium } = createRequire(import.meta.url)('playwright');
import fs from 'node:fs';
import path from 'node:path';

const HERE = path.dirname(new URL(import.meta.url).pathname);
const GLB = process.env.GLB_DIR || path.resolve(HERE, '../../.cache/quaternius/public/glb');
const mime = { '.js': 'text/javascript', '.html': 'text/html', '.glb': 'model/gltf-binary', '.png': 'image/png', '.bin': 'application/octet-stream', '.wasm': 'application/wasm' };

const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--ignore-gpu-blocklist', '--enable-unsafe-swiftshader'] });
const page = await browser.newPage();
page.on('console', (m) => { if (m.type() === 'error') console.log('[page]', m.text()); });
page.on('pageerror', (e) => console.log('[pageerror]', e.message));
await page.route('http://r3d.local/**', async (route) => {
  const u = new URL(route.request().url());
  let p = decodeURIComponent(u.pathname);
  let f;
  if (p.startsWith('/three/')) f = path.join(HERE, 'node_modules', p);
  else if (p.startsWith('/glb/')) f = path.join(GLB, p.slice(5));
  else f = path.join(HERE, p);
  if (!fs.existsSync(f)) return route.fulfill({ status: 404, body: 'nf ' + f });
  route.fulfill({ status: 200, body: fs.readFileSync(f), contentType: mime[path.extname(f)] || 'application/octet-stream' });
});
await page.goto('http://r3d.local/render.html');
await page.waitForFunction(() => window.ready === true, null, { timeout: 60000 });

const mod = await import(path.resolve(process.argv[2]));
const jobs = typeof mod.default === 'function' ? await mod.default(page) : mod.default;
let i = 0;
const meta = {};
for (const j of jobs || []) {
  const r = await page.evaluate((s) => window.render(s), j.spec);
  const b64 = r.url.split(',')[1];
  fs.mkdirSync(path.dirname(j.out), { recursive: true });
  fs.writeFileSync(j.out, Buffer.from(b64, 'base64'));
  if (j.key) meta[j.key] = { top: Math.round(r.top * 10) / 10, ...(j.meta || {}) };
  i++;
  if (i % 10 === 0) console.log(`${i}/${jobs.length}`);
}
console.log('ok', i);
if (process.env.META) fs.writeFileSync(process.env.META, JSON.stringify(meta, null, 1));
await browser.close();
