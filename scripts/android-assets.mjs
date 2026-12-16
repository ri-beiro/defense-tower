// Gera ícones adaptativos e telas de abertura do Android a partir de public/icon.svg.
import { createRequire } from 'node:module';
import { readFileSync, writeFileSync, readdirSync, existsSync } from 'node:fs';
import { execFileSync } from 'node:child_process';
const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const RES = 'android/app/src/main/res';
const svg = readFileSync('public/icon.svg', 'utf8');
const src = `data:image/svg+xml;utf8,${encodeURIComponent(svg)}`;
const size = (f) => {
  const out = execFileSync('file', [f]).toString();
  const m = /(\d+) x (\d+)/.exec(out);
  return [parseInt(m[1]), parseInt(m[2])];
};

const browser = await chromium.launch();
const page = await browser.newPage();
async function shot(out, w, h, html, transparent) {
  await page.setViewportSize({ width: w, height: h });
  await page.setContent(`<html><body style="margin:0;overflow:hidden">${html}</body></html>`);
  await page.waitForTimeout(60);
  writeFileSync(out, await page.screenshot({ omitBackground: transparent }));
}

for (const dir of readdirSync(RES).filter((d) => d.startsWith('mipmap-') && !d.includes('anydpi'))) {
  for (const name of ['ic_launcher.png', 'ic_launcher_round.png']) {
    const f = `${RES}/${dir}/${name}`;
    if (!existsSync(f)) continue;
    const [w] = size(f);
    const round = name.includes('round') ? 'border-radius:50%;overflow:hidden;' : '';
    await shot(f, w, w, `<div style="width:${w}px;height:${w}px;${round}"><img src="${src}" style="width:100%;height:100%;${round ? 'transform:scale(1.12)' : ''}"></div>`, true);
  }
  const fg = `${RES}/${dir}/ic_launcher_foreground.png`;
  if (existsSync(fg)) {
    const [w] = size(fg);
    const inner = Math.round(w * 0.7);
    await shot(fg, w, w, `<div style="width:${w}px;height:${w}px;display:grid;place-items:center"><img src="${src}" style="width:${inner}px;height:${inner}px"></div>`, true);
  }
}

for (const dir of readdirSync(RES).filter((d) => d.startsWith('drawable'))) {
  const f = `${RES}/${dir}/splash.png`;
  if (!existsSync(f)) continue;
  const [w, h] = size(f);
  const m = Math.min(w, h);
  await shot(
    f,
    w,
    h,
    `<div style="width:${w}px;height:${h}px;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:${m * 0.03}px;background:radial-gradient(circle at 50% 40%,#3a2466,#0c0a14 70%);font-family:Georgia,serif">
      <img src="${src}" style="width:${m * 0.34}px;height:${m * 0.34}px">
      <div style="font-size:${m * 0.09}px;font-weight:800;letter-spacing:.08em;color:#f2cf6a;text-shadow:0 ${m * 0.006}px 0 #1a1210">AETHERGUARD</div>
      <div style="font-size:${m * 0.035}px;letter-spacing:.4em;color:#d9c7ff">O ÚLTIMO BASTIÃO</div>
    </div>`,
    false,
  );
}
await browser.close();
writeFileSync(
  `${RES}/values/ic_launcher_background.xml`,
  `<?xml version="1.0" encoding="utf-8"?>\n<resources>\n    <color name="ic_launcher_background">#241A44</color>\n</resources>\n`,
);
console.log('recursos Android gerados');
