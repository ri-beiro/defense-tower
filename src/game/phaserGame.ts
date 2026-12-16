import Phaser from 'phaser';
import { BattleScene, type BattleSceneData } from './rendering/BattleScene';

/**
 * Instância única do Phaser. É criada uma vez e reaproveitada entre batalhas:
 * só a cena é reiniciada, o que evita vazamentos de contexto WebGL em celulares.
 *
 * Nitidez em telas de alta densidade: modo NONE com o tamanho do jogo em pixels
 * físicos e `zoom = 1/dpr`, para que o canvas ocupe exatamente o tamanho CSS.
 */
let game: Phaser.Game | null = null;
let parentEl: HTMLElement | null = null;
let ro: ResizeObserver | null = null;
let dpr = 1;

function pixelRatio(quality: 'high' | 'low') {
  const raw = window.devicePixelRatio || 1;
  return quality === 'low' ? Math.min(raw, 1.25) : Math.min(raw, 2);
}

function fit() {
  if (!game || !parentEl) return;
  const w = Math.max(1, parentEl.clientWidth);
  const h = Math.max(1, parentEl.clientHeight);
  const pw = Math.round(w * dpr);
  const ph = Math.round(h * dpr);
  if (game.scale.width !== pw || game.scale.height !== ph) game.scale.resize(pw, ph);
  game.scale.setZoom(1 / dpr);
}

export function mountGame(parent: HTMLElement, quality: 'high' | 'low'): Phaser.Game {
  dpr = pixelRatio(quality);
  if (game) {
    if (parentEl !== parent) {
      parent.appendChild(game.canvas);
      parentEl = parent;
      ro?.disconnect();
      ro = new ResizeObserver(fit);
      ro.observe(parent);
    }
    fit();
    return game;
  }
  parentEl = parent;
  game = new Phaser.Game({
    type: Phaser.AUTO,
    parent,
    backgroundColor: '#0c0a14',
    width: Math.round(Math.max(1, parent.clientWidth) * dpr),
    height: Math.round(Math.max(1, parent.clientHeight) * dpr),
    scale: { mode: Phaser.Scale.NONE, zoom: 1 / dpr },
    input: { activePointers: 3, mouse: { preventDefaultWheel: true } },
    render: { antialias: true, powerPreference: 'high-performance' },
    fps: { target: 60, smoothStep: true },
    banner: false,
    audio: { noAudio: true },
    scene: [],
  });
  game.scene.add('battle', BattleScene, false);
  ro = new ResizeObserver(fit);
  ro.observe(parent);
  return game;
}

export function startBattle(data: BattleSceneData) {
  if (!game) throw new Error('Phaser não inicializado');
  const g = game;
  const run = () => {
    g.scene.stop('battle');
    g.scene.start('battle', data);
    fit();
  };
  if (g.isBooted) run();
  else g.events.once(Phaser.Core.Events.READY, run);
}

export function stopBattle() {
  if (!game) return;
  game.scene.stop('battle');
}

export function pauseRendering(paused: boolean) {
  if (!game) return;
  if (paused) game.loop.sleep();
  else game.loop.wake();
}
