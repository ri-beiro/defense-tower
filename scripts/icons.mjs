// Gera os ícones do app (PWA e Android) a partir de public/icon.svg usando o Chromium do Playwright.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, mkdirSync } from 'node:fs';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const svg = readFileSync(new URL('../public/icon.svg', import.meta.url), 'utf8');
const targets = [
  ['public/icons/icon-192.png', 192, false],
  ['public/icons/icon-512.png', 512, false],
  ['public/icons/icon-maskable-512.png', 512, true],
];
const extra = process.argv.slice(2); // pares caminho:tamanho adicionais
for (const e of extra) {
  const [p, s, m] = e.split(':');
  targets.push([p, parseInt(s), m === 'mask']);
}
const browser = await chromium.launch();
const page = await browser.newPage();
for (const [out, size, mask] of targets) {
  const pad = mask ? Math.round(size * 0.12) : 0;
  await page.setViewportSize({ width: size, height: size });
  await page.setContent(`<html><body style="margin:0;background:${mask ? '#1a1530' : 'transparent'}"><div style="width:${size}px;height:${size}px;display:grid;place-items:center"><img style="width:${size - pad * 2}px;height:${size - pad * 2}px" src="data:image/svg+xml;utf8,${encodeURIComponent(svg)}"></div></body></html>`);
  await page.waitForTimeout(50);
  mkdirSync(out.split('/').slice(0, -1).join('/'), { recursive: true });
  writeFileSync(out, await page.screenshot({ omitBackground: !mask }));
}
await browser.close();
console.log('ícones gerados:', targets.length);
