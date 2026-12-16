// Teste ponta a ponta: sobe o build de produção, joga de verdade (toques no canvas)
// e captura telas em desktop e celular. Uso: npm run build && npm run test:e2e [pastaDeSaida]
import { createRequire } from 'node:module';
import { spawn } from 'node:child_process';
import { mkdirSync } from 'node:fs';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');
const OUT = process.argv[2] ?? 'e2e-shots';
mkdirSync(OUT, { recursive: true });

const PORT = 4179;
const server = spawn(process.execPath, ['node_modules/vite/bin/vite.js', 'preview', '--port', String(PORT), '--strictPort'], { stdio: 'pipe' });
await new Promise((res, rej) => {
  const t = setTimeout(() => rej(new Error('preview não iniciou')), 20000);
  server.stdout.on('data', (d) => {
    if (String(d).includes(String(PORT))) {
      clearTimeout(t);
      res();
    }
  });
});
const URL = `http://localhost:${PORT}/`;
const errors = [];
let failed = false;
const check = (cond, msg) => {
  if (!cond) {
    failed = true;
    console.error('FALHOU:', msg);
  } else console.log('ok -', msg);
};

async function tapWorld(page, x, y) {
  const p = await page.evaluate(([x, y]) => window.__ag.toScreen(x, y), [x, y]);
  await page.mouse.click(p.x, p.y);
}

async function run(name, ctxOpts) {
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--ignore-gpu-blocklist'] });
  const ctx = await browser.newContext(ctxOpts);
  const page = await ctx.newPage();
  page.on('pageerror', (e) => errors.push(`[${name}] ${e.message}`));
  page.on('console', (m) => m.type() === 'error' && errors.push(`[${name}] console: ${m.text()}`));
  await page.goto(URL);
  await page.waitForSelector('.menu', { timeout: 30000 });
  await page.waitForTimeout(600);
  await page.screenshot({ path: `${OUT}/${name}-01-menu.png` });

  await page.click('button:has-text("Campanha")');
  await page.waitForSelector('.world-card');
  await page.waitForTimeout(300);
  await page.screenshot({ path: `${OUT}/${name}-02-mapa.png` });
  await page.click('.world-card .btn-gold');
  await page.waitForFunction(() => window.__ag && window.__ag.ctl);
  await page.waitForTimeout(900);
  check(await page.isVisible('.topbar'), `${name}: HUD visível`);
  await page.screenshot({ path: `${OUT}/${name}-03-batalha.png` });

  // constrói uma Sentinela tocando no local de construção
  const slot = await page.evaluate(() => window.__ag.ctl.map.slots[2]);
  await tapWorld(page, slot.x, slot.y);
  await page.waitForSelector('.build-menu');
  const goldBefore = await page.evaluate(() => window.__ag.ctl.sim.gold);
  await page.click('.build-card >> nth=0');
  await page.waitForTimeout(150);
  await page.screenshot({ path: `${OUT}/${name}-04-construir.png` });
  await page.click('.build-card >> nth=0');
  await page.waitForTimeout(500);
  const towers = await page.evaluate(() => window.__ag.ctl.sim.towers.length);
  const goldAfter = await page.evaluate(() => window.__ag.ctl.sim.gold);
  check(towers === 1 && goldAfter < goldBefore, `${name}: torre construída pelo toque (${goldBefore}→${goldAfter})`);
  check(await page.isVisible('.tower-panel'), `${name}: painel da torre aberto`);
  await page.screenshot({ path: `${OUT}/${name}-05-torre.png` });

  // mais defesas via comandos tipados (mesma API usada pela interface)
  await page.evaluate(() => {
    const c = window.__ag.ctl;
    for (const [i, id] of [[5, 'bombard'], [8, 'arcane'], [11, 'barracks']]) {
      c.select({ kind: 'slot', slot: i });
      c.build(id);
    }
    c.select(null);
  });
  await page.click('.call-wave');
  await page.evaluate(() => window.__ag.ctl.setSpeed(3));
  await page.waitForTimeout(6000);
  const st = await page.evaluate(() => ({ phase: window.__ag.ctl.sim.phase, kills: window.__ag.ctl.sim.stats.kills, alive: window.__ag.ctl.sim.enemies.filter((e) => e.alive).length }));
  check(st.phase === 'running' && st.kills + st.alive > 0, `${name}: onda em andamento (abates ${st.kills}, vivos ${st.alive})`);
  await page.screenshot({ path: `${OUT}/${name}-06-combate.png` });

  // habilidade de meteoro com mira
  await page.evaluate(() => window.__ag.ctl.beginAbility('meteor'));
  const p = await page.evaluate(() => window.__ag.ctl.map.paths[0].points[3]);
  await tapWorld(page, p.x, p.y);
  await page.waitForTimeout(700);
  const used = await page.evaluate(() => window.__ag.ctl.sim.stats.abilitiesUsed);
  check(used === 1, `${name}: habilidade lançada`);
  await page.screenshot({ path: `${OUT}/${name}-07-meteoro.png` });

  // pausa
  await page.keyboard.press('Space');
  await page.waitForSelector('.pause-panel');
  await page.screenshot({ path: `${OUT}/${name}-08-pausa.png` });
  await page.click('.pause-panel .btn-gold');

  // vitória forçada para validar a tela de resultado e o save
  await page.evaluate(() => {
    const s = window.__ag.ctl.sim;
    s.nextWave = s.map.waves.length;
    s.schedule.length = 0;
    s.waveRemaining.clear();
    for (const e of s.enemies) e.alive = false;
  });
  await page.waitForSelector('.result', { timeout: 10000 });
  await page.waitForTimeout(1600);
  await page.screenshot({ path: `${OUT}/${name}-09-vitoria.png` });
  const save = await page.evaluate(() => JSON.parse(localStorage.getItem('aetherguard.save')));
  check(save.maps['amber-grove']?.completed === true && save.crystals > 0, `${name}: progresso salvo (cristais ${save.crystals})`);

  await page.click('button:has-text("Próxima fase")');
  await page.waitForFunction(() => window.__ag?.ctl?.map.id === 'crimson-gorge');
  await page.waitForTimeout(900);
  await page.screenshot({ path: `${OUT}/${name}-10-desfiladeiro.png` });
  await page.evaluate(() => {
    const c = window.__ag.ctl;
    c.sim.lives = 1;
    c.callWave();
    c.setSpeed(3);
  });
  await page.waitForSelector('.result.lose', { timeout: 60000 });
  await page.waitForTimeout(1300);
  await page.screenshot({ path: `${OUT}/${name}-11-derrota.png` });

  await page.click('.result-actions button:has-text("Melhorias")');
  await page.waitForSelector('.upgrade-lines');
  await page.screenshot({ path: `${OUT}/${name}-12-melhorias.png` });
  await page.click('button:has-text("Menu")');
  await page.click('button:has-text("Enciclopédia")');
  await page.waitForSelector('.codex-entry');
  await page.screenshot({ path: `${OUT}/${name}-13-enciclopedia.png` });
  await page.click('button:has-text("Menu")');
  await page.click('button:has-text("Conquistas")');
  await page.waitForSelector('.ach-list');
  await page.screenshot({ path: `${OUT}/${name}-14-conquistas.png` });

  // celeste (terceira região) liberada via save para validar a arte
  await page.evaluate(() => {
    const d = JSON.parse(localStorage.getItem('aetherguard.save'));
    d.maps['crimson-gorge'] = { stars: 2, completed: true, bestScore: 1, bestLives: 10, plays: 1, wins: 1 };
    localStorage.setItem('aetherguard.save', JSON.stringify(d));
  });
  await page.reload();
  await page.waitForSelector('.menu', { timeout: 30000 });
  await page.click('button:has-text("Campanha")');
  await page.click('.world-node >> nth=2');
  await page.click('.world-card .btn-gold');
  await page.waitForFunction(() => window.__ag?.ctl?.map.id === 'celestial-ruins');
  await page.evaluate(() => {
    const c = window.__ag.ctl;
    const ids = ['archer', 'tesla', 'frost', 'obelisk', 'ballista', 'druid'];
    ids.forEach((id, i) => {
      c.sim.gold = 5000;
      c.select({ kind: 'slot', slot: i * 2 + 1 });
      c.build(id);
      for (let k = 0; k < 3; k++) c.upgrade();
      c.upgrade(i % 2);
    });
    c.select(null);
    c.callWave();
    c.setSpeed(2);
  });
  await page.waitForTimeout(7000);
  await page.screenshot({ path: `${OUT}/${name}-15-ceu.png` });
  await browser.close();
}

try {
  await run('desktop', { viewport: { width: 1440, height: 810 }, deviceScaleFactor: 1 });
  await run('celular', { viewport: { width: 844, height: 390 }, deviceScaleFactor: 2, hasTouch: true, isMobile: true });
} catch (e) {
  failed = true;
  console.error(e);
} finally {
  server.kill();
}
if (errors.length) {
  console.error('Erros no navegador:\n' + errors.join('\n'));
  failed = true;
}
console.log(failed ? 'E2E: FALHOU' : 'E2E: tudo certo');
process.exit(failed ? 1 : 0);
