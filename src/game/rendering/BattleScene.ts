import Phaser from 'phaser';
import type { GameController } from '../bridge/GameController';
import type { SimEvent } from '../core/events';
import type { Enemy, EnemyId, Projectile, Soldier, Tower, TowerId } from '../core/types';
import { WORLD_H, WORLD_W } from '../data/maps';
import { audio, type Sfx } from '../audio/audio';
import { type Clip, ENEMY_ART, enemyClipFrames, enemyKey, frameBox, rasterScale, soldierClipFrames, soldierKey, textureBank, towerKey, turretKey } from './textures';
import { TOWER_TOP } from './art3d';
import { TOWER_ANCHOR_Y, TOWER_H, towerHeadOffset } from './art/towers';
import { MARGIN_X, MARGIN_Y, paintMap, type ScatterItem } from './mapPainter';

const TOWER_SCALE = 1.3;
/** torretas 3D acompanham a escala maior das torres */
const TURRET_3D = 1.2;
/** Inimigos um pouco maiores que a arte base: leitura clara contra o cenário. */
const ENEMY_SCALE = 1.16;
const SCATTER_TINT: Record<string, number> = { forest: 0xc9d2bf, canyon: 0xd8c6b8, sky: 0xd2d6e2 };
const FLY_DEPTH = 3000;

interface EnemyView {
  img: Phaser.GameObjects.Image;
  glow?: Phaser.GameObjects.Image;
  shield?: Phaser.GameObjects.Image;
  shadow: Phaser.GameObjects.Image;
  /** ciclo atual (andar/ataque) e quadro */
  clip: Clip;
  frame: number;
  animT: number;
  id: EnemyId;
  baseScale: number;
  /** 0→1 no surgimento (pop elástico) */
  spawnK: number;
  /** reação ao golpe: 1 no impacto, decai rápido (achatamento + recuo) */
  squash: number;
  lastFlash: number;
  dying: boolean;
  burrowFx: number;
}

interface TowerView {
  base: Phaser.GameObjects.Image;
  turret?: Phaser.GameObjects.Image;
  key: string;
  turretKey: string;
  id: TowerId;
  head: number;
  disabledFx?: Phaser.GameObjects.Image;
  pips: Phaser.GameObjects.Graphics;
  /** sombra de contato suave sob o modelo 3D */
  shadow?: Phaser.GameObjects.Image;
  t: number;
  recoil: number;
}

interface SoldierView {
  img: Phaser.GameObjects.Image;
  kind: string;
  clip: Clip;
  t: number;
  frame: number;
  px: number;
  py: number;
  /** tempo desde o último deslocamento (evita alternar correr/parado a cada quadro) */
  still: number;
}

interface Bolt {
  points: { x: number; y: number }[];
  life: number;
  max: number;
  color: number;
  width: number;
}

interface FloatText {
  txt: Phaser.GameObjects.Text;
  life: number;
  vy: number;
}

export interface BattleSceneData {
  controller: GameController;
  quality: 'high' | 'low';
  damageNumbers: boolean;
  screenShake: boolean;
  onReady?: () => void;
}

export class BattleScene extends Phaser.Scene {
  private ctl!: GameController;
  private opts!: BattleSceneData;
  private enemyViews = new Map<number, EnemyView>();
  private towerViews = new Map<number, TowerView>();
  private soldierViews = new Map<number, SoldierView>();
  private projViews = new Map<Projectile, Phaser.GameObjects.Image>();
  private imagePool: Phaser.GameObjects.Image[] = [];
  private slotImgs: Phaser.GameObjects.Image[] = [];
  private bars!: Phaser.GameObjects.Graphics;
  private ground!: Phaser.GameObjects.Graphics;
  private overlay!: Phaser.GameObjects.Graphics;
  private lightning!: Phaser.GameObjects.Graphics;
  private bolts: Bolt[] = [];
  private texts: FloatText[] = [];
  private textPool: Phaser.GameObjects.Text[] = [];
  private emitters: Record<string, Phaser.GameObjects.Particles.ParticleEmitter> = {};
  private ambient: Phaser.GameObjects.Particles.ParticleEmitter | null = null;
  private zoneFx = 0;
  private fitZoom = 1;
  private unsub: (() => void)[] = [];
  private pointers = new Map<number, { x: number; y: number; sx: number; sy: number; t: number }>();
  private pinchDist = 0;
  private dragging = false;
  private reticle!: Phaser.GameObjects.Image;
  private markers: { img: Phaser.GameObjects.Image; life: number; max: number; kind: string; x: number; y: number }[] = [];
  private timePulseOverlay!: Phaser.GameObjects.Rectangle;
  private lastSpeed = 1;
  /** hit-stop: congela o tempo por um instante nos golpes decisivos (morte/fase de chefe) */
  private hitStopT = 0;
  private rs = 1;

  constructor() {
    super('battle');
  }

  init(data: BattleSceneData) {
    this.opts = data;
    this.ctl = data.controller;
    this.enemyViews.clear();
    this.towerViews.clear();
    this.soldierViews.clear();
    this.projViews.clear();
    this.imagePool = [];
    this.slotImgs = [];
    this.bolts = [];
    this.texts = [];
    this.textPool = [];
    this.markers = [];
    this.emitters = {};
    this.pointers.clear();
  }

  // ───────────────────────────── criação ─────────────────────────────

  create() {
    this.rs = rasterScale();
    // registra texturas rasterizadas (persistem entre partidas)
    for (const [key, entry] of textureBank()) {
      if (!this.textures.exists(key)) this.textures.addCanvas(key, entry.canvas);
    }
    const map = this.ctl.map;
    const paintScale = Math.min(1.5, Math.max(1, this.rs));
    const { canvas, scatter } = paintMap(map, paintScale);
    const mapKey = `map-${map.id}`;
    if (this.textures.exists(mapKey)) this.textures.remove(mapKey);
    this.textures.addCanvas(mapKey, canvas);
    this.add.image(-MARGIN_X, -MARGIN_Y, mapKey).setOrigin(0, 0).setScale(1 / paintScale).setDepth(-10000);

    this.ground = this.add.graphics().setDepth(-900);
    this.overlay = this.add.graphics().setDepth(9000);
    this.bars = this.add.graphics().setDepth(8500);
    this.lightning = this.add.graphics().setDepth(7000);
    this.lightning.setBlendMode(Phaser.BlendModes.ADD);

    this.buildDecor(scatter);
    this.buildSlots();
    this.buildCore();
    this.buildEmitters();

    this.reticle = this.add.image(0, 0, 'fx-ring').setDepth(9500).setVisible(false).setBlendMode(Phaser.BlendModes.ADD);
    this.timePulseOverlay = this.add.rectangle(WORLD_W / 2, WORLD_H / 2, WORLD_W + MARGIN_X * 2, WORLD_H + MARGIN_Y * 2, 0x6fa8ff, 0).setDepth(9400);

    this.setupCamera();
    this.setupInput();

    this.unsub.push(this.ctl.onEvent((e) => this.onSimEvent(e)));
    this.scale.on(Phaser.Scale.Events.RESIZE, this.onResize, this);
    this.events.once(Phaser.Scenes.Events.SHUTDOWN, () => this.cleanup());
    this.cameras.main.fadeIn(400, 10, 8, 20);
    // ganchos para testes automatizados (Playwright)
    (globalThis as unknown as { __ag?: object }).__ag = {
      ctl: this.ctl,
      toScreen: (x: number, y: number) => {
        const cam = this.cameras.main;
        const k = this.scale.canvasBounds.width / this.scale.width || 1;
        return { x: (x - cam.worldView.x) * cam.zoom * k + this.scale.canvasBounds.left, y: (y - cam.worldView.y) * cam.zoom * k + this.scale.canvasBounds.top };
      },
    };
    this.opts.onReady?.();
  }

  private cleanup() {
    for (const u of this.unsub) u();
    this.unsub = [];
    this.scale.off(Phaser.Scale.Events.RESIZE, this.onResize, this);
    this.input.removeAllListeners();
    this.input.keyboard?.removeAllListeners();
    this.tweens.killAll();
    this.time.removeAllEvents();
  }

  private img(key: string, x: number, y: number): Phaser.GameObjects.Image {
    const i = this.add.image(x, y, key);
    const entry = textureBank().get(key);
    if (entry) i.setScale(entry.w / i.width);
    return i;
  }

  /** Escala de exibição para que a textura tenha o tamanho lógico da arte. */
  private logicalScale(key: string) {
    const entry = textureBank().get(key);
    const frame = this.textures.getFrame(key);
    return entry && frame ? entry.w / frame.width : 1 / this.rs;
  }

  private buildDecor(scatter: ScatterItem[]) {
    const map = this.ctl.map;
    const decor: { key: string; x: number; y: number; scale: number; flip: boolean; sway: boolean }[] = [...scatter];
    for (const d of map.decor) {
      let key = d.kind;
      if (d.kind === 'crystal' && map.theme !== 'canyon') key = map.theme === 'sky' ? 'crystal' : 'crystalBlue';
      decor.push({ key, x: d.x, y: d.y, scale: d.scale ?? 1, flip: !!d.flip, sway: d.kind === 'bigTree' });
    }
    for (const d of decor) {
      if (!this.textures.exists(d.key)) continue;
      const i = this.img(d.key, d.x, d.y).setOrigin(0.5, 0.97);
      i.setScale(i.scaleX * d.scale).setFlipX(d.flip);
      // hierarquia de valor: o cenário de preenchimento fica um tom abaixo do que importa
      if (scatter.includes(d as ScatterItem) || d.key === 'bigTree') i.setTint(SCATTER_TINT[map.theme]);
      const tall = i.displayHeight > 60;
      i.setDepth(d.key === 'floatIsland' ? -800 : d.key === 'volcano' || d.key === 'mesa' ? d.y - 40 : d.y);
      if (d.key === 'floatIsland') {
        this.tweens.add({ targets: i, y: d.y - 10, duration: 3000 + Math.random() * 1500, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });
      }
      if (d.sway && tall && this.opts.quality === 'high') {
        i.setAngle(-1);
        this.tweens.add({ targets: i, angle: 1.4, duration: 2200 + Math.random() * 1800, yoyo: true, repeat: -1, ease: 'Sine.easeInOut', delay: Math.random() * 2000 });
      }
      if (d.key === 'crystal' || d.key === 'crystalBlue' || d.key === 'brazier') {
        const glow = this.add.image(d.x, d.y - 40, 'fx-soft').setTint(d.key === 'brazier' ? 0xff9a3a : 0xa98bff).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.35).setScale(1.6).setDepth(d.y + 1);
        this.tweens.add({ targets: glow, alpha: 0.6, scale: 1.9, duration: 1400 + Math.random() * 800, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });
      }
    }
    // nuvens projetando sombra (céu) e névoa
    if (map.theme === 'sky' || map.theme === 'forest') {
      for (let i = 0; i < (map.theme === 'sky' ? 4 : 3); i++) {
        const c = this.img('cloud', -300 + Math.random() * 2000, 100 + Math.random() * 700);
        c.setTint(0x000000).setAlpha(0.09).setScale(c.scaleX * 2.4).setDepth(8000);
        this.tweens.add({ targets: c, x: c.x + 2200, duration: 90000 + Math.random() * 40000, repeat: -1, onRepeat: () => (c.x = -500) });
      }
    }
  }

  private buildSlots() {
    this.ctl.map.slots.forEach((s, i) => {
      const img = this.img('slot', s.x, s.y + 6).setDepth(-700);
      this.slotImgs[i] = img;
    });
  }

  private buildCore() {
    const m = this.ctl.map;
    const core = this.img(`core-${m.theme}`, m.core.x, m.core.y + 40).setOrigin(0.5, 0.95).setDepth(m.core.y + 40);
    this.tweens.add({ targets: core, scaleX: core.scaleX * 1.02, scaleY: core.scaleY * 1.03, duration: 1600, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });
    const glow = this.add.image(m.core.x, m.core.y - 30, 'fx-soft').setTint(m.theme === 'canyon' ? 0xffb84a : m.theme === 'sky' ? 0xb59bff : 0x6ff0d0).setBlendMode(Phaser.BlendModes.ADD).setScale(3).setAlpha(0.45).setDepth(m.core.y + 41);
    this.tweens.add({ targets: glow, alpha: 0.75, scale: 3.6, duration: 1300, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });
    // portal de entrada (fenda do vazio) em cada início de caminho
    for (const p of m.paths) {
      const a = p.points[0];
      const b = p.points[1];
      const ex = Math.max(-20, Math.min(WORLD_W + 20, a.x + (b.x - a.x) * 0.25));
      const ey = Math.max(30, Math.min(WORLD_H - 10, a.y + (b.y - a.y) * 0.25));
      const rift = this.add.image(ex, ey, 'fx-soft').setTint(0x8a4dff).setBlendMode(Phaser.BlendModes.ADD).setScale(2.2, 1.6).setAlpha(0.6).setDepth(ey - 5);
      this.tweens.add({ targets: rift, alpha: 0.95, scaleX: 2.6, duration: 900, yoyo: true, repeat: -1, ease: 'Sine.easeInOut' });
      const ring = this.add.image(ex, ey, 'fx-ring').setTint(0xb48cff).setBlendMode(Phaser.BlendModes.ADD).setScale(0.6, 0.4).setAlpha(0.7).setDepth(ey - 4);
      this.tweens.add({ targets: ring, angle: 360, duration: 6000, repeat: -1 });
    }
  }

  private buildEmitters() {
    const high = this.opts.quality === 'high';
    const mk = (name: string, tex: string, cfg: Phaser.Types.GameObjects.Particles.ParticleEmitterConfig, depth = 6000) => {
      const e = this.add.particles(0, 0, tex, { emitting: false, maxAliveParticles: high ? 400 : 150, ...cfg });
      e.setDepth(depth);
      this.emitters[name] = e;
    };
    mk('spark', 'fx-dot', { speed: { min: 60, max: 220 }, lifespan: { min: 200, max: 450 }, scale: { start: 0.45, end: 0 }, blendMode: 'ADD', tint: 0xffe08a });
    mk('sparkBlue', 'fx-dot', { speed: { min: 60, max: 240 }, lifespan: { min: 200, max: 450 }, scale: { start: 0.4, end: 0 }, blendMode: 'ADD', tint: 0x9ff0ff });
    mk('sparkPurple', 'fx-dot', { speed: { min: 40, max: 180 }, lifespan: { min: 250, max: 550 }, scale: { start: 0.5, end: 0 }, blendMode: 'ADD', tint: 0xc28cff });
    mk('sparkGreen', 'fx-dot', { speed: { min: 20, max: 90 }, lifespan: { min: 300, max: 700 }, scale: { start: 0.45, end: 0 }, blendMode: 'ADD', tint: 0xa6ff5a, gravityY: -40 });
    mk('flame', 'fx-soft', { speed: { min: 30, max: 160 }, lifespan: { min: 250, max: 600 }, scale: { start: 0.7, end: 0 }, blendMode: 'ADD', color: [0xfff2a0, 0xff9a2a, 0xd2401a], gravityY: -80 });
    mk('smoke', 'fx-smoke', { speed: { min: 10, max: 60 }, lifespan: { min: 600, max: 1100 }, scale: { start: 0.4, end: 1.1 }, alpha: { start: 0.45, end: 0 }, tint: 0x6b5d50, gravityY: -30 }, 5900);
    mk('dust', 'fx-smoke', { speed: { min: 20, max: 90 }, lifespan: { min: 400, max: 800 }, scale: { start: 0.25, end: 0.7 }, alpha: { start: 0.55, end: 0 }, tint: 0xb89a70 }, 5900);
    mk('flake', 'fx-flake', { speed: { min: 30, max: 120 }, lifespan: { min: 400, max: 800 }, scale: { start: 0.6, end: 0 }, rotate: { min: 0, max: 360 }, tint: 0xdff8ff, blendMode: 'ADD' });
    mk('shard', 'fx-shard', { speed: { min: 80, max: 260 }, lifespan: { min: 300, max: 600 }, scale: { start: 0.7, end: 0.1 }, rotate: { min: 0, max: 360 }, tint: 0xd59bff, gravityY: 300 });
    mk('leaf', 'fx-leaf', { speed: { min: 30, max: 120 }, lifespan: { min: 500, max: 900 }, scale: { start: 0.7, end: 0.2 }, rotate: { min: 0, max: 360 }, tint: 0x7fcf4a, gravityY: 60 });
    mk('heal', 'fx-star', { speed: { min: 10, max: 50 }, lifespan: { min: 500, max: 900 }, scale: { start: 0.5, end: 0 }, tint: 0x7dff8a, blendMode: 'ADD', gravityY: -60 });
    mk('coin', 'fx-coin', { speed: { min: 60, max: 140 }, angle: { min: 230, max: 310 }, lifespan: 600, scale: { start: 0.6, end: 0.3 }, gravityY: 400 }, 6500);
    mk('star', 'fx-star', { speed: { min: 80, max: 260 }, lifespan: { min: 400, max: 900 }, scale: { start: 0.8, end: 0 }, rotate: { min: 0, max: 360 }, tint: 0xffe36a, blendMode: 'ADD' });
    mk('trail', 'fx-soft', { lifespan: 260, scale: { start: 0.28, end: 0 }, alpha: { start: 0.7, end: 0 }, blendMode: 'ADD', tint: 0xb48cff }, 4900);
    mk('trailGreen', 'fx-soft', { lifespan: 260, scale: { start: 0.24, end: 0 }, alpha: { start: 0.7, end: 0 }, blendMode: 'ADD', tint: 0xa6ff5a }, 4900);
    mk('trailFire', 'fx-soft', { lifespan: 320, scale: { start: 0.6, end: 0 }, alpha: { start: 0.8, end: 0 }, blendMode: 'ADD', color: [0xfff2a0, 0xff7a2a, 0x802010] }, 4900);
    mk('poison', 'fx-dot', { speed: { min: 5, max: 25 }, lifespan: { min: 400, max: 800 }, scale: { start: 0.35, end: 0 }, tint: 0x9bd23c, gravityY: -50 });
    // ambiente: vagalumes, brasas ou partículas arcanas
    if (high) {
      const theme = this.ctl.map.theme;
      this.ambient = this.add.particles(0, 0, 'fx-soft', {
        x: { min: -100, max: WORLD_W + 100 },
        y: { min: 0, max: WORLD_H },
        lifespan: { min: 3000, max: 6000 },
        speedX: { min: -12, max: 12 },
        speedY: theme === 'canyon' ? { min: -40, max: -15 } : { min: -10, max: 10 },
        scale: { start: 0.12, end: 0 },
        alpha: { start: 0.9, end: 0 },
        tint: theme === 'forest' ? 0xe9ff9a : theme === 'canyon' ? 0xff9a3a : 0xc9b6ff,
        frequency: 220,
        blendMode: 'ADD',
      });
      this.ambient.setDepth(7900);
    }
  }

  // ───────────────────────────── câmera e entrada ─────────────────────────────

  private setupCamera() {
    const cam = this.cameras.main;
    cam.setBackgroundColor(this.ctl.map.theme === 'sky' ? '#5aa8e8' : '#141018');
    this.onResize();
  }

  private onResize() {
    const cam = this.cameras.main;
    const w = this.scale.width;
    const h = this.scale.height;
    cam.setSize(w, h);
    // ajusta para caber o mundo inteiro, deixando um respiro para a interface
    this.fitZoom = Math.min(w / (WORLD_W + 40), h / (WORLD_H + 80));
    cam.setZoom(this.fitZoom);
    cam.centerOn(WORLD_W / 2, WORLD_H / 2 + 10);
    this.clampCamera();
  }

  private clampCamera() {
    const cam = this.cameras.main;
    const viewW = cam.width / cam.zoom;
    const viewH = cam.height / cam.zoom;
    const minX = -MARGIN_X + viewW / 2;
    const maxX = WORLD_W + MARGIN_X - viewW / 2;
    const minY = -MARGIN_Y + viewH / 2;
    const maxY = WORLD_H + MARGIN_Y - viewH / 2;
    const cx = cam.midPoint.x;
    const cy = cam.midPoint.y;
    const nx = minX > maxX ? WORLD_W / 2 : Phaser.Math.Clamp(cx, minX, maxX);
    const ny = minY > maxY ? WORLD_H / 2 : Phaser.Math.Clamp(cy, minY, maxY);
    if (nx !== cx || ny !== cy) cam.centerOn(nx, ny);
  }

  private zoomBy(factor: number, sx?: number, sy?: number) {
    const cam = this.cameras.main;
    const before = sx !== undefined ? cam.getWorldPoint(sx, sy!) : null;
    const z = Phaser.Math.Clamp(cam.zoom * factor, this.fitZoom, this.fitZoom * 2.6);
    cam.setZoom(z);
    if (before) {
      const after = cam.getWorldPoint(sx!, sy!);
      cam.scrollX += before.x - after.x;
      cam.scrollY += before.y - after.y;
    }
    this.clampCamera();
  }

  private setupInput() {
    this.input.addPointer(2);
    this.input.on(Phaser.Input.Events.POINTER_DOWN, (p: Phaser.Input.Pointer) => {
      audio.unlock();
      this.pointers.set(p.id, { x: p.x, y: p.y, sx: p.x, sy: p.y, t: performance.now() });
      if (this.pointers.size === 2) {
        const [a, b] = [...this.pointers.values()];
        this.pinchDist = Math.hypot(a.x - b.x, a.y - b.y);
      }
      this.dragging = false;
    });
    this.input.on(Phaser.Input.Events.POINTER_MOVE, (p: Phaser.Input.Pointer) => {
      const info = this.pointers.get(p.id);
      if (!info) {
        this.updateHover(p);
        return;
      }
      const cam = this.cameras.main;
      if (this.pointers.size >= 2) {
        info.x = p.x;
        info.y = p.y;
        const [a, b] = [...this.pointers.values()];
        const d = Math.hypot(a.x - b.x, a.y - b.y);
        if (this.pinchDist > 0) this.zoomBy(d / this.pinchDist, (a.x + b.x) / 2, (a.y + b.y) / 2);
        this.pinchDist = d;
        this.dragging = true;
        return;
      }
      const dx = p.x - info.x;
      const dy = p.y - info.y;
      if (!this.dragging && Math.hypot(p.x - info.sx, p.y - info.sy) > 14 * (this.scale.width / (this.scale.canvasBounds.width || this.scale.width))) this.dragging = true;
      if (this.dragging && cam.zoom > this.fitZoom * 1.01) {
        cam.scrollX -= dx / cam.zoom;
        cam.scrollY -= dy / cam.zoom;
        this.clampCamera();
      }
      info.x = p.x;
      info.y = p.y;
      this.updateHover(p);
    });
    this.input.on(Phaser.Input.Events.POINTER_UP, (p: Phaser.Input.Pointer) => {
      const info = this.pointers.get(p.id);
      this.pointers.delete(p.id);
      if (this.pointers.size < 2) this.pinchDist = 0;
      if (!info || this.dragging || this.pointers.size > 0) {
        if (this.pointers.size === 0) this.dragging = false;
        return;
      }
      const world = this.cameras.main.getWorldPoint(p.x, p.y);
      this.handleTap(world.x, world.y);
    });
    this.input.on(Phaser.Input.Events.POINTER_WHEEL, (p: Phaser.Input.Pointer, _o: unknown, _dx: number, dy: number) => {
      this.zoomBy(dy > 0 ? 0.9 : 1.1, p.x, p.y);
    });
    const kb = this.input.keyboard;
    if (kb) {
      kb.on('keydown', (ev: KeyboardEvent) => {
        audio.unlock();
        const k = ev.key.toLowerCase();
        if (k === 'escape') {
          if (this.ctl.targeting) this.ctl.cancelTargeting();
          else if (this.ctl.selection) this.ctl.select(null);
          else this.ctl.setPaused(!this.ctl.paused);
        } else if (k === ' ' || k === 'p') this.ctl.setPaused(!this.ctl.paused);
        else if (k === 'n' || k === 'enter') this.ctl.callWave();
        else if (k === 'f' || k === 'tab') {
          ev.preventDefault();
          this.ctl.cycleSpeed();
        } else if (k === 'q') this.ctl.beginAbility('meteor');
        else if (k === 'w') this.ctl.beginAbility('timePulse');
        else if (k === 'e') this.ctl.beginAbility('reinforcements');
        else if (k === 'u') this.ctl.upgrade();
        else if (k === 's' && this.ctl.selection?.kind === 'tower') this.ctl.sell();
        else if (/^[1-9]$/.test(k) && this.ctl.selection?.kind === 'slot') {
          const avail = this.ctl.sim.unlockedTowers;
          const order: TowerId[] = ['archer', 'bombard', 'arcane', 'frost', 'druid', 'tesla', 'barracks', 'ballista', 'obelisk'];
          const id = order[parseInt(k) - 1];
          if (avail.includes(id)) this.ctl.build(id);
        }
      });
    }
  }

  private updateHover(p: Phaser.Input.Pointer) {
    if (!this.ctl.targeting) return;
    const w = this.cameras.main.getWorldPoint(p.x, p.y);
    this.reticle.setPosition(w.x, w.y);
  }

  private handleTap(x: number, y: number) {
    const ctl = this.ctl;
    if (ctl.targeting) {
      ctl.confirmTarget(x, y);
      return;
    }
    // torre construída?
    let best: Tower | null = null;
    let bestD = 60 * 60;
    for (const t of ctl.sim.towers) {
      const d = (t.x - x) ** 2 + (t.y - 30 - y) ** 2;
      if (d < bestD) {
        best = t;
        bestD = d;
      }
    }
    if (best) {
      audio.play('click');
      ctl.select(ctl.selection?.kind === 'tower' && ctl.selection.uid === best.uid ? null : { kind: 'tower', uid: best.uid });
      return;
    }
    const slots = ctl.map.slots;
    for (let i = 0; i < slots.length; i++) {
      if ((slots[i].x - x) ** 2 + (slots[i].y - y) ** 2 < 52 * 52 && !ctl.sim.towers.some((t) => t.slot === i)) {
        audio.play('click');
        ctl.select(ctl.selection?.kind === 'slot' && ctl.selection.slot === i ? null : { kind: 'slot', slot: i });
        return;
      }
    }
    if (ctl.selection) ctl.select(null);
  }

  // ───────────────────────────── eventos da simulação ─────────────────────────────

  private sfx(name: Sfx, x?: number, intensity = 1) {
    // atenua sons fora da tela
    if (x !== undefined) {
      const cam = this.cameras.main;
      if (x < cam.worldView.x - 100 || x > cam.worldView.right + 100) intensity *= 0.4;
    }
    audio.play(name, intensity);
  }

  private shake(intensity: number, duration = 200) {
    if (this.opts.screenShake) this.cameras.main.shake(duration, intensity / 1000);
  }

  private onSimEvent(e: SimEvent) {
    const em = this.emitters;
    switch (e.t) {
      case 'shoot': {
        const tv = this.towerViews.get(e.towerUid);
        if (tv) tv.recoil = 1;
        const snd: Record<TowerId, Sfx | null> = { archer: 'arrow', bombard: 'cannon', arcane: 'arcane', frost: 'frost', druid: 'poison', tesla: 'tesla', barracks: null, ballista: 'ballista', obelisk: null };
        const s = snd[e.tower];
        if (s) this.sfx(s, e.x, 0.8);
        if (e.tower === 'bombard' && tv) em.smoke.emitParticleAt(e.x + Math.cos(this.ctl.sim.towers.find((t) => t.uid === e.towerUid)?.angle ?? 0) * 26, e.y - tv.head, 4);
        break;
      }
      case 'hit': {
        if (e.kind === 'archer' || e.kind === 'ballista' || e.kind === 'melee') em.spark.emitParticleAt(e.x, e.y, e.crit ? 10 : 3);
        else if (e.kind === 'arcane') em.sparkPurple.emitParticleAt(e.x, e.y, 6);
        else if (e.kind === 'druid') em.sparkGreen.emitParticleAt(e.x, e.y, 5);
        if (e.shield) em.sparkPurple.emitParticleAt(e.x, e.y, 4);
        if (e.kind !== 'tesla' && e.kind !== 'frost') this.sfx('impact', e.x, 0.6);
        if (this.opts.damageNumbers && (e.crit || e.amount >= 40)) this.floatText(e.x, e.y - 10, e.crit ? `${e.amount}!` : `${e.amount}`, e.crit ? '#ffd34a' : '#ffffff', e.crit ? 24 : 18);
        break;
      }
      case 'explosion': {
        const big = e.kind === 'meteor' || e.kind === 'siege';
        const color = e.kind === 'void' ? 0xb48cff : e.kind === 'fire' ? 0xff7a2a : 0xffc070;
        this.ringFx(e.x, e.y, e.radius, color, big ? 500 : 380);
        em.flame.emitParticleAt(e.x, e.y, big ? 26 : 14);
        em.smoke.emitParticleAt(e.x, e.y, big ? 12 : 6);
        em.spark.emitParticleAt(e.x, e.y, big ? 18 : 8);
        if (e.kind === 'void') em.sparkPurple.emitParticleAt(e.x, e.y, 20);
        this.scorch(e.x, e.y, e.radius * 0.6);
        this.sfx(e.kind === 'meteor' ? 'meteor' : 'explosion', e.x, big ? 1 : 0.8);
        if (big) this.shake(e.kind === 'meteor' ? 6 : 3, 180);
        break;
      }
      case 'chain': {
        this.bolts.push({ points: this.jagged(e.points), life: 0.22, max: 0.22, color: e.stun ? 0xfff07a : 0x9ff0ff, width: 3 + Math.min(3, e.tier) });
        for (const p of e.points.slice(1)) em.sparkBlue.emitParticleAt(p.x, p.y, 5);
        break;
      }
      case 'pulse': {
        this.ringFx(e.x, e.y - 10, e.radius, e.freeze ? 0xdff8ff : 0x7fdcff, 520, 0.55);
        em.flake.emitParticleAt(e.x, e.y - 30, e.freeze ? 18 : 6);
        if (e.freeze) this.sfx('freeze', e.x);
        break;
      }
      case 'freeze':
        em.flake.emitParticleAt(e.x, e.y - 14, 6);
        break;
      case 'poisonSpread':
        for (const p of e.to) em.sparkGreen.emitParticleAt(p.x, p.y - 12, 5);
        break;
      case 'death': {
        const v = this.enemyViews.get(e.uid);
        if (v) this.killEnemyView(e.uid, v, e.boss);
        if (e.enemy === 'shatterer') em.shard.emitParticleAt(e.x, e.y - 20, 16);
        else em.sparkPurple.emitParticleAt(e.x, e.y - 12, e.boss ? 60 : 8);
        em.smoke.emitParticleAt(e.x, e.y - 8, e.boss ? 20 : 3);
        if (e.reward > 0) {
          em.coin.emitParticleAt(e.x, e.y - 20, Math.min(4, 1 + Math.floor(e.reward / 10)));
          if (this.opts.damageNumbers) this.floatText(e.x, e.y - 34, `+${e.reward}`, '#ffd34a', 18);
        }
        this.sfx(e.boss ? 'bigDeath' : 'death', e.x, 0.6);
        this.sfx('coin', e.x, 0.5);
        if (e.boss) {
          this.hitStopT = 0.16;
          this.shake(10, 700);
          for (let i = 0; i < 5; i++) this.time.delayedCall(i * 160, () => {
            this.ringFx(e.x + Phaser.Math.Between(-40, 40), e.y + Phaser.Math.Between(-40, 20), 120, 0xffe36a, 500);
            em.star.emitParticleAt(e.x, e.y - 40, 20);
          });
        }
        break;
      }
      case 'leak': {
        const v = this.enemyViews.get(e.uid);
        if (v) this.recycleEnemyView(e.uid, v);
        const c = this.ctl.map.core;
        this.ringFx(c.x, c.y - 30, 90, 0xff4a4a, 400);
        em.sparkPurple.emitParticleAt(c.x, c.y - 40, 10);
        this.cameras.main.flash(180, 160, 20, 20, false);
        this.sfx('leak');
        this.shake(e.lives >= 20 ? 12 : 3, 200);
        break;
      }
      case 'build': {
        const t = this.ctl.sim.towers.find((x) => x.uid === e.towerUid);
        if (t) {
          // construção: a torre desce, assenta com achatamento (peso) e levanta poeira
          const v = this.ensureTowerView(t);
          const s = this.logicalScale(v.key) * TOWER_SCALE;
          const y0 = v.base.y;
          v.base.setY(y0 - 80).setAlpha(0).setScale(s * 0.88, s * 1.12);
          const sh = v.shadow;
          const shS = sh ? sh.scaleX : 0;
          sh?.setScale(shS * 0.3, sh.scaleY * 0.3).setAlpha(0.15);
          if (v.turret) v.turret.setAlpha(0);
          this.tweens.add({
            targets: v.base,
            y: y0,
            alpha: 1,
            duration: 240,
            ease: 'Quad.easeIn',
            onComplete: () => {
              v.base.setScale(s * 1.16, s * 0.8);
              this.tweens.add({ targets: v.base, scaleX: s, scaleY: s, duration: 420, ease: 'Back.easeOut' });
              em.dust.emitParticleAt(e.x, e.y + 8, 20);
              em.smoke.emitParticleAt(e.x, e.y + 4, 4);
              this.ringFx(e.x, e.y + 8, 70, 0xe8c25a, 420, 0.6);
              this.shake(2, 90);
              if (v.turret) this.tweens.add({ targets: v.turret, alpha: 1, duration: 220, delay: 160 });
            },
          });
          if (sh) this.tweens.add({ targets: sh, scaleX: shS, scaleY: (shS * 0.75) / 1.7, alpha: 0.5, duration: 240, ease: 'Quad.easeIn' });
        } else {
          em.dust.emitParticleAt(e.x, e.y, 14);
        }
        this.sfx('build');
        break;
      }
      case 'upgrade': {
        const t = this.ctl.sim.towers.find((x) => x.uid === e.towerUid);
        if (t) {
          // melhoria: antecipação (agacha), estica com o novo modelo e assenta elástico + coluna de luz
          const v = this.ensureTowerView(t);
          const s = this.logicalScale(v.key) * TOWER_SCALE;
          v.base.setScale(s * 1.12, s * 0.84);
          this.tweens.chain({
            targets: v.base,
            tweens: [
              { scaleX: s * 0.92, scaleY: s * 1.12, duration: 130, ease: 'Quad.easeOut' },
              { scaleX: s, scaleY: s, duration: 520, ease: 'Elastic.easeOut' },
            ],
          });
          const col = e.spec >= 0 ? 0xffe36a : 0x9ff0ff;
          const pillar = this.add.image(e.x, e.y - 40, 'fx-soft').setTint(col).setBlendMode(Phaser.BlendModes.ADD).setDepth(t.y + 3).setAlpha(0.9);
          const ps = this.logicalScale('fx-soft');
          pillar.setScale(ps * 0.9, ps * 0.6);
          this.tweens.add({ targets: pillar, scaleY: ps * 5.5, scaleX: ps * 0.5, y: e.y - 160, alpha: 0, duration: 700, ease: 'Quad.easeOut', onComplete: () => pillar.destroy() });
          em.dust.emitParticleAt(e.x, e.y + 8, 8);
        }
        this.ringFx(e.x, e.y - 30, 90, e.spec >= 0 ? 0xffe36a : 0x9ff0ff, 520);
        em.star.emitParticleAt(e.x, e.y - 50, e.spec >= 0 ? 30 : 16);
        this.sfx('upgrade');
        break;
      }
      case 'sell': {
        const v = this.towerViews.get(e.towerUid);
        if (v) {
          // venda: a torre afunda no chão levantando poeira
          this.tweens.add({ targets: [v.base, v.turret].filter(Boolean), alpha: 0, y: '+=26', scaleY: '*=0.55', duration: 360, ease: 'Quad.easeIn', onComplete: () => this.destroyTowerView(v) });
          if (v.shadow) this.tweens.add({ targets: v.shadow, alpha: 0, duration: 360 });
          this.towerViews.delete(e.towerUid);
        }
        em.dust.emitParticleAt(e.x, e.y, 16);
        em.coin.emitParticleAt(e.x, e.y - 30, 6);
        this.floatText(e.x, e.y - 60, `+${e.refund}`, '#ffd34a', 22);
        this.sfx('sell');
        break;
      }
      case 'waveStart':
        this.sfx('wave');
        break;
      case 'earlyBonus':
        this.sfx('coin');
        break;
      case 'bossSpawn':
        this.sfx('boss');
        this.shake(5, 900);
        audio.playMusic('boss');
        break;
      case 'bossPhase': {
        const en = this.ctl.sim.enemies.find((x) => x.uid === e.uid);
        if (en) {
          this.ringFx(en.x, en.y - 40, 160, 0xff5a5a, 600);
          em.sparkPurple.emitParticleAt(en.x, en.y - 60, 30);
          if (e.enemy === 'rootMother') em.leaf.emitParticleAt(en.x, en.y - 60, 40);
        }
        this.sfx('bossPhase');
        this.hitStopT = 0.09;
        this.shake(6, 500);
        break;
      }
      case 'heal':
        this.ringFx(e.x, e.y - 10, e.radius, 0x7dff8a, 600, 0.5);
        em.heal.emitParticleAt(e.x, e.y - 20, 10);
        this.sfx('heal', e.x);
        break;
      case 'sabotageStart':
        this.marker('fx-ring', e.tx, e.ty - 30, 1.1, 'sabotage');
        this.bolts.push({ points: [{ x: e.x, y: e.y - 20 }, { x: e.tx, y: e.ty - 40 }], life: 1.1, max: 1.1, color: 0xffb84a, width: 2 });
        this.sfx('sabotage', e.x);
        break;
      case 'towerDisabled': {
        const v = this.towerViews.get(e.towerUid);
        if (v) {
          const t = this.ctl.sim.towers.find((x) => x.uid === e.towerUid)!;
          if (e.cause === 'roots') em.leaf.emitParticleAt(t.x, t.y - 20, 20);
          else if (e.cause === 'beam') em.sparkPurple.emitParticleAt(t.x, t.y - 40, 24);
          else em.spark.emitParticleAt(t.x, t.y - 40, 16);
        }
        break;
      }
      case 'burrow':
        em.dust.emitParticleAt(e.x, e.y, e.boss ? 30 : 12);
        this.marker('fx-ring', e.ex, e.ey, e.boss ? 3 : 2.2, e.boss ? 'emergeBoss' : 'emerge');
        this.sfx('burrow', e.x, e.boss ? 1 : 0.6);
        if (e.boss) this.shake(3, 500);
        break;
      case 'emerge':
        em.dust.emitParticleAt(e.x, e.y, e.boss ? 40 : 14);
        em.smoke.emitParticleAt(e.x, e.y, e.boss ? 14 : 4);
        break;
      case 'quake':
        this.ringFx(e.x, e.y, e.radius, 0xff8a3a, 600);
        this.scorch(e.x, e.y, e.radius * 0.5);
        this.sfx('quake');
        this.shake(10, 600);
        break;
      case 'beamCharge':
        this.bolts.push({ points: [{ x: e.x, y: e.y - 90 }, { x: e.tx, y: e.ty - 50 }], life: 1.3, max: 1.3, color: 0xb48cff, width: 5 });
        this.marker('fx-ring', e.tx, e.ty - 30, 1.3, 'beam');
        this.sfx('beam', e.x);
        break;
      case 'shieldBreak':
        this.ringFx(e.x, e.y - 60, 120, 0xc9a7ff, 500);
        em.sparkPurple.emitParticleAt(e.x, e.y - 60, 30);
        this.sfx('shieldBreak', e.x);
        break;
      case 'ability':
        if (e.id === 'timePulse') {
          this.timePulseOverlay.setFillStyle(0x6fa8ff, 0.22);
          const ring = this.add.image(WORLD_W / 2, WORLD_H / 2, 'fx-ring').setTint(0x9fd0ff).setBlendMode(Phaser.BlendModes.ADD).setDepth(9450).setScale(0.2);
          this.tweens.add({ targets: ring, scale: 30, alpha: 0, duration: 1000, onComplete: () => ring.destroy() });
          this.sfx('timePulse');
        } else if (e.id === 'reinforcements') {
          const near = this.ctl.sim.nearestPathPoint(e.x, e.y);
          this.ringFx(near.px, near.py, 70, 0xffe36a, 500);
          em.star.emitParticleAt(near.px, near.py - 20, 20);
          this.sfx('reinforce');
        }
        break;
      case 'meteorFall': {
        const m = this.add.image(e.x + 260, e.y - 520, 'proj-meteor').setDepth(9000).setScale(this.logicalScale('proj-meteor') * 1.3);
        const shadow = this.add.ellipse(e.x, e.y, 30, 12, 0x000000, 0.25).setDepth(-400);
        this.tweens.add({ targets: shadow, scaleX: 2.4, scaleY: 2.4, alpha: 0.5, duration: e.delay * 1000 });
        this.tweens.add({
          targets: m,
          x: e.x,
          y: e.y,
          duration: e.delay * 1000,
          ease: 'Quad.easeIn',
          onUpdate: () => em.trailFire.emitParticleAt(m.x, m.y, 2),
          onComplete: () => {
            m.destroy();
            shadow.destroy();
          },
        });
        this.sfx('meteorFall');
        break;
      }
      case 'soldierDeath':
        em.dust.emitParticleAt(e.x, e.y, 6);
        break;
      case 'soldierHit':
        this.sfx('soldierHit', e.x, 0.5);
        break;
      case 'rootZone':
        this.marker('fx-ring', e.x, e.y, e.duration, 'roots', e.radius);
        em.leaf.emitParticleAt(e.x, e.y, 14);
        break;
      case 'victory':
        audio.playMusic('victory');
        this.sfx('victory');
        break;
      case 'defeat':
        audio.playMusic('defeat');
        this.sfx('defeat');
        break;
      default:
        break;
    }
  }

  // ───────────────────────────── efeitos ─────────────────────────────

  private ringFx(x: number, y: number, radius: number, color: number, duration: number, alpha = 0.85) {
    const r = this.add.image(x, y, 'fx-ring').setTint(color).setBlendMode(Phaser.BlendModes.ADD).setDepth(6100).setAlpha(alpha);
    const base = this.logicalScale('fx-ring');
    r.setScale(base * 0.15, base * 0.15 * 0.6);
    this.tweens.add({ targets: r, scaleX: (base * radius) / 58, scaleY: ((base * radius) / 58) * 0.6, alpha: 0, duration, ease: 'Cubic.easeOut', onComplete: () => r.destroy() });
  }

  private scorch(x: number, y: number, r: number) {
    const s = this.add.ellipse(x, y, r * 2, r * 1.1, 0x1a120a, 0.3).setDepth(-850);
    this.tweens.add({ targets: s, alpha: 0, duration: 2600, delay: 400, onComplete: () => s.destroy() });
  }

  private marker(tex: string, x: number, y: number, life: number, kind: string, radius = 60) {
    const img = this.add.image(x, y, tex).setDepth(kind === 'roots' ? -600 : 6200).setBlendMode(Phaser.BlendModes.ADD);
    const base = this.logicalScale(tex);
    img.setScale((base * radius) / 58, ((base * radius) / 58) * 0.55);
    img.setTint(kind === 'roots' ? 0x7fcf4a : kind === 'beam' ? 0xb48cff : kind.startsWith('emerge') ? 0xff5a3a : 0xffb84a);
    this.markers.push({ img, life, max: life, kind, x, y });
  }

  private jagged(points: { x: number; y: number }[]) {
    const out: { x: number; y: number }[] = [];
    for (let i = 0; i < points.length - 1; i++) {
      const a = points[i];
      const b = points[i + 1];
      const segs = 5;
      for (let k = 0; k < segs; k++) {
        const t = k / segs;
        const jitter = k === 0 ? 0 : 12;
        out.push({ x: a.x + (b.x - a.x) * t + (Math.random() - 0.5) * jitter, y: a.y + (b.y - a.y) * t + (Math.random() - 0.5) * jitter });
      }
    }
    out.push(points[points.length - 1]);
    return out;
  }

  private floatText(x: number, y: number, text: string, color: string, size: number) {
    if (this.texts.length > 24) return;
    let t = this.textPool.pop();
    if (!t) {
      t = this.add.text(0, 0, '', { fontFamily: 'Cinzel, Georgia, serif', fontStyle: 'bold', fontSize: '20px', color: '#fff', stroke: '#1a1210', strokeThickness: 5 }).setOrigin(0.5).setDepth(8800);
    }
    t.setText(text).setColor(color).setFontSize(size).setPosition(x, y).setAlpha(1).setVisible(true).setScale(0.6);
    this.tweens.add({ targets: t, scale: 1, duration: 140, ease: 'Back.easeOut' });
    this.texts.push({ txt: t, life: 0.9, vy: -46 });
  }

  // ───────────────────────────── visualização de entidades ─────────────────────────────

  private getImage(key: string): Phaser.GameObjects.Image {
    const i = this.imagePool.pop();
    if (i) {
      i.setTexture(key).setVisible(true).setActive(true).setAlpha(1).setAngle(0).clearTint().setFlip(false, false).setBlendMode(Phaser.BlendModes.NORMAL).setOrigin(0.5, 0.5);
      return i;
    }
    return this.add.image(0, 0, key);
  }

  private releaseImage(i: Phaser.GameObjects.Image) {
    this.tweens.killTweensOf(i);
    i.setVisible(false).setActive(false);
    if (this.imagePool.length < 300) this.imagePool.push(i);
    else i.destroy();
  }

  private ensureEnemyView(e: Enemy): EnemyView {
    let v = this.enemyViews.get(e.uid);
    if (v) return v;
    const key = enemyKey(e.def.id, 'w', 0);
    const img = this.getImage(key);
    const art = ENEMY_ART[e.def.id];
    img.setOrigin(0.5, (art.h - art.foot) / art.h);
    const baseScale = this.logicalScale(key) * ENEMY_SCALE * (e.elite ? 1.15 : 1);
    img.setScale(baseScale * 0.2);
    // sombra de contato: ancora a criatura no chão e separa do fundo
    const shadow = this.getImage('fx-soft').setTint(0x000000).setDepth(-300);
    const sw = (e.def.radius * 2.3 * ENEMY_SCALE) / 50;
    shadow.setScale(this.logicalScale('fx-soft') * sw, this.logicalScale('fx-soft') * sw * 0.42).setAlpha(e.def.flying ? 0.22 : 0.42);
    v = { img, shadow, clip: 'w', frame: 0, animT: Math.random() * 6, id: e.def.id, baseScale, spawnK: 0.2, squash: 0, lastFlash: 0, dying: false, burrowFx: 0 };
    this.tweens.add({ targets: v, spawnK: 1, duration: 320, ease: 'Back.easeOut' });
    if (e.elite) {
      v.glow = this.getImage('fx-soft').setTint(0xffc94a).setBlendMode(Phaser.BlendModes.ADD).setAlpha(0.5);
      v.glow.setScale(this.logicalScale('fx-soft') * (art.w / 50));
    }
    if (e.maxShield > 0) {
      v.shield = this.getImage('fx-ring').setTint(0xb48cff).setBlendMode(Phaser.BlendModes.ADD);
    }
    this.enemyViews.set(e.uid, v);
    return v;
  }

  private killEnemyView(uid: number, v: EnemyView, boss: boolean) {
    if (v.dying) return;
    v.dying = true;
    this.enemyViews.delete(uid);
    this.tweens.killTweensOf(v);
    const img = v.img;
    const n = enemyClipFrames(v.id, 'd');
    if (v.glow) this.releaseImage(v.glow);
    if (v.shield) this.releaseImage(v.shield);
    const s = v.baseScale;
    img.setScale(s);
    const done = () => {
      img.setTintMode(Phaser.TintModes.MULTIPLY);
      this.releaseImage(img);
    };
    if (n > 0) {
      // morte animada: clarão branco no impacto, queda (quadros do modelo), pausa e dissolução
      img.setTint(0xffffff).setTintMode(Phaser.TintModes.FILL);
      this.time.delayedCall(70, () => img.setTintMode(Phaser.TintModes.MULTIPLY).setTint(0xd8d0e0));
      const setF = (f: number) => {
        const key = enemyKey(v.id, 'd', f);
        const b = frameBox(key);
        img.setTexture(key);
        if (b) img.setOrigin(b.ox, b.oy);
      };
      setF(0);
      this.tweens.addCounter({
        from: 0,
        to: n - 0.001,
        duration: boss ? 1300 : 520,
        ease: 'Quad.easeOut',
        onUpdate: (tw) => setF(Math.floor(tw.getValue() ?? 0)),
        onComplete: () => {
          this.tweens.add({ targets: v.shadow, alpha: 0, duration: 380, delay: boss ? 700 : 260, onComplete: () => this.releaseImage(v.shadow) });
          this.tweens.add({ targets: img, alpha: 0, y: img.y + 6, duration: 380, delay: boss ? 700 : 260, ease: 'Quad.easeIn', onComplete: done });
        },
      });
      return;
    }
    img.setTint(0xffffff).setTintMode(Phaser.TintModes.FILL);
    this.tweens.add({
      targets: img,
      alpha: 0,
      scaleY: s * 0.2,
      scaleX: s * 1.3,
      angle: boss ? 0 : (Math.random() - 0.5) * 50,
      duration: boss ? 1200 : 320,
      ease: 'Quad.easeIn',
      onComplete: done,
    });
    this.releaseImage(v.shadow);
  }

  private recycleEnemyView(uid: number, v: EnemyView) {
    this.enemyViews.delete(uid);
    this.tweens.killTweensOf(v);
    this.tweens.add({ targets: v.img, alpha: 0, duration: 200, onComplete: () => this.releaseImage(v.img) });
    if (v.glow) this.releaseImage(v.glow);
    if (v.shield) this.releaseImage(v.shield);
    this.releaseImage(v.shadow);
  }

  private ensureTowerView(t: Tower): TowerView {
    const key = towerKey(t.def.id, t.tier, t.spec);
    const tk = turretKey(t.def.id, t.tier, t.spec);
    let v = this.towerViews.get(t.uid);
    if (v && v.key === key) return v;
    if (!v) {
      const base = this.add.image(t.x, t.y + 12, key).setOrigin(0.5, TOWER_ANCHOR_Y / TOWER_H).setDepth(t.y);
      base.setScale(this.logicalScale(key) * TOWER_SCALE);
      v = { base, key, turretKey: '', id: t.def.id, head: 0, pips: this.add.graphics().setDepth(t.y + 2), t: Math.random() * 10, recoil: 0 };
      this.towerViews.set(t.uid, v);
      this.slotImgs[t.slot]?.setVisible(false);
      v.shadow = this.add.image(t.x + 6, t.y + 10, 'fx-soft').setTint(0x000000).setAlpha(0.5).setDepth(-250);
      v.shadow.setScale(this.logicalScale('fx-soft') * 1.7, this.logicalScale('fx-soft') * 0.75);
    }
    v.key = key;
    v.base.setTexture(key).setScale(this.logicalScale(key) * TOWER_SCALE);
    v.head = this.towerHead(t.def.id, key, t.tier) * TOWER_SCALE;
    if (this.textures.exists(tk)) {
      if (!v.turret) v.turret = this.add.image(t.x, t.y, tk);
      v.turret.setTexture(tk).setScale(this.logicalScale(tk) * (t.def.id === 'archer' ? 1.04 : 0.93) * TURRET_3D).setDepth(t.y + 1);
      v.turretKey = tk;
    }
    // indicadores de nível
    v.pips.clear();
    const n = t.spec >= 0 ? 4 : t.tier + 1;
    for (let i = 0; i < n; i++) {
      const px = t.x - (n - 1) * 6 + i * 12;
      v.pips.fillStyle(0x1a1210, 1).fillCircle(px, t.y + 34, 5);
      v.pips.fillStyle(t.spec >= 0 ? 0xffd34a : 0xe8c25a, 1).fillCircle(px, t.y + 34, 3.4);
    }
    return v;
  }

  /** Altura da "cabeça" (origem dos disparos/torreta): topo real do modelo 3D quando houver. */
  private towerHead(id: Tower['def']['id'], key: string, tier: number): number {
    const top = TOWER_TOP[key];
    if (top === undefined) return towerHeadOffset(id, tier);
    const k: Partial<Record<string, number>> = { archer: 0.86, bombard: 0.92, ballista: 0.97, barracks: 0.7 };
    return top * (k[id] ?? 1);
  }

  private destroyTowerView(v: TowerView) {
    v.base.destroy();
    v.turret?.destroy();
    v.disabledFx?.destroy();
    v.pips.destroy();
    v.shadow?.destroy();
  }

  private soldierKind(s: Soldier): string {
    if (s.temporary) return 'knight';
    const t = this.ctl.sim.towers.find((x) => x.uid === s.towerUid);
    if (t && t.spec === 0) return 'wall';
    if (t && t.spec === 1) return 'blade';
    return 'guard';
  }

  // ───────────────────────────── laço visual ─────────────────────────────

  update(_time: number, delta: number) {
    const ctl = this.ctl;
    if (this.hitStopT > 0) {
      this.hitStopT -= delta / 1000;
      delta *= 0.06;
    }
    ctl.tick(delta);
    const sim = ctl.sim;
    const paused = ctl.paused || sim.phase === 'victory' || sim.phase === 'defeat';
    const speed = paused ? 0 : ctl.speed;
    if (speed !== this.lastSpeed) {
      this.lastSpeed = speed;
      this.tweens.timeScale = Math.max(0.0001, speed);
      for (const e of Object.values(this.emitters)) e.timeScale = Math.max(0.0001, speed);
    }
    const dt = (delta / 1000) * speed;

    // slots: destaque do selecionado
    const sel = ctl.selection;
    this.slotImgs.forEach((img, i) => {
      const occupied = sim.towers.some((t) => t.slot === i);
      img.setVisible(!occupied);
      if (!occupied) {
        const active = sel?.kind === 'slot' && sel.slot === i;
        img.setTint(active ? 0xfff2b0 : 0xffffff);
        img.setAlpha(active ? 1 : 0.85 + Math.sin(performance.now() / 500 + i) * 0.1);
      }
    });

    this.updateTowers(dt, delta);
    this.updateEnemies(dt);
    this.updateSoldiers(dt);
    this.updateProjectiles();
    this.updateZones(delta);
    this.updateOverlays(delta);
  }

  private updateTowers(dt: number, delta: number) {
    const sim = this.ctl.sim;
    const seen = new Set<number>();
    for (const t of sim.towers) {
      seen.add(t.uid);
      const v = this.ensureTowerView(t);
      v.t += dt;
      const disabled = t.disabledTime > 0;
      v.base.setTint(disabled ? 0x8a8aa0 : 0xffffff);
      if (disabled && !v.disabledFx) {
        v.disabledFx = this.add.image(t.x, t.y - v.head - 18, 'fx-ring').setDepth(t.y + 5).setTint(0xff6a4a).setBlendMode(Phaser.BlendModes.ADD).setScale(this.logicalScale('fx-ring') * 0.35);
      } else if (!disabled && v.disabledFx) {
        v.disabledFx.destroy();
        v.disabledFx = undefined;
      }
      if (v.disabledFx) v.disabledFx.setAngle(v.disabledFx.angle + delta * 0.2).setAlpha(0.5 + Math.sin(performance.now() / 120) * 0.3);
      if (!v.turret) continue;
      const head = v.head;
      v.recoil = Math.max(0, v.recoil - dt * 6);
      // antecipação: nos instantes antes do disparo a peça recua/encolhe (lê-se o "puxar a corda")
      const pre = sim.enemies.length > 0 && t.cooldown > 0 && t.cooldown < 0.2 ? 1 - t.cooldown / 0.2 : 0;
      const tr = v.turret;
      const baseS = this.logicalScale(v.turretKey) * (t.def.id === 'archer' ? 1.04 : 0.93) * TURRET_3D;
      switch (t.def.id) {
        case 'archer': {
          tr.setPosition(t.x, t.y - head + 10);
          tr.setFlipX(Math.cos(t.angle) < 0);
          tr.setScale(baseS * (1 - v.recoil * 0.08 + pre * 0.04), baseS * (1 + v.recoil * 0.05 - pre * 0.06));
          break;
        }
        case 'bombard':
        case 'ballista': {
          const left = Math.cos(t.angle) < 0;
          const kick = v.recoil * 8 + pre * 3;
          tr.setPosition(t.x - Math.cos(t.angle) * kick, t.y - head + 4 - Math.sin(t.angle) * kick);
          tr.setRotation(t.angle);
          tr.setFlipY(left);
          tr.setOrigin(t.def.id === 'bombard' ? 0.28 : 0.45, 0.5);
          break;
        }
        case 'arcane':
          tr.setPosition(t.x, t.y - head - 14 + Math.sin(v.t * 2.2) * 5);
          tr.setScale(baseS * (1 + v.recoil * 0.35 - pre * 0.1));
          tr.setRotation(Math.sin(v.t * 1.3) * 0.12);
          break;
        case 'tesla':
          tr.setPosition(t.x, t.y - head - 8);
          tr.setScale(baseS * (1 + v.recoil * 0.4 + Math.sin(v.t * 8) * 0.04 + pre * Math.sin(v.t * 60) * 0.05));
          break;
        case 'frost':
          tr.setPosition(t.x, t.y - head - 16 + Math.sin(v.t * 1.6) * 4);
          tr.setScale(baseS * (1 + v.recoil * 0.25 - pre * 0.08));
          tr.setRotation(Math.sin(v.t * 1.2) * 0.15);
          break;
        case 'obelisk':
          tr.setPosition(t.x, t.y - head - 12 + Math.sin(v.t * 1.8) * 4);
          tr.setScale(baseS * (1 + Math.sin(v.t * 2) * 0.06 + v.recoil * 0.25 - pre * 0.08));
          break;
        case 'druid':
          tr.setPosition(t.x, t.y - head - 12 + Math.sin(v.t * 3) * 3);
          tr.setScale(baseS * (0.9 + Math.sin(v.t * 4) * 0.06 + v.recoil * 0.3));
          break;
      }
      tr.setDepth(t.y + 1);
      tr.setAlpha(disabled ? 0.5 : 1);
    }
    for (const [uid, v] of this.towerViews) {
      if (!seen.has(uid)) {
        this.destroyTowerView(v);
        this.towerViews.delete(uid);
      }
    }
  }

  private updateEnemies(dt: number) {
    const sim = this.ctl.sim;
    const bars = this.bars;
    bars.clear();
    const em = this.emitters;
    for (const e of sim.enemies) {
      if (!e.alive) continue;
      const v = this.ensureEnemyView(e);
      const img = v.img;
      const st = e.status;
      const spd = sim.enemySpeed(e);
      // máquina de estados da animação: andar ↔ atacar (bloqueado por guardião ou conjurando)
      const canAtk = enemyClipFrames(e.def.id, 'a') > 0;
      const clip: Clip = canAtk && !e.burrowed && (e.blockedBy > 0 || e.channelTime > 0) ? 'a' : 'w';
      if (clip !== v.clip) {
        v.clip = clip;
        v.animT = 0;
        v.frame = -1;
      }
      const n = enemyClipFrames(e.def.id, clip);
      const held = st.freezeTime > 0 || st.stunTime > 0;
      // ciclos por segundo: o passo acompanha a velocidade real (lento → passos lentos)
      const cps = held ? 0 : clip === 'a' ? 1.5 : spd > 0 ? Phaser.Math.Clamp(spd / 42, 0.7, 2.6) : 0.12;
      v.animT += dt * cps * n;
      const frame = Math.floor(v.animT) % n;
      if (frame !== v.frame) {
        v.frame = frame;
        const key = enemyKey(e.def.id, clip, frame);
        img.setTexture(key);
        const b = frameBox(key);
        if (b) img.setOrigin(b.ox, b.oy);
      }
      // reação ao golpe: achatamento curto + recuo contra a direção de marcha
      if (e.hitFlash > v.lastFlash + 0.001) v.squash = 1;
      v.lastFlash = e.hitFlash;
      v.squash = Math.max(0, v.squash - dt * 9);
      const sq = v.squash * v.squash;
      const bob = e.def.flying ? Math.sin(performance.now() / 260 + e.uid) * 6 - 18 : 0;
      img.setPosition(e.x - (e.dirX < 0 ? -1 : 1) * sq * 4, e.y + bob);
      v.shadow.setPosition(e.x, e.y + 2).setVisible(!e.burrowed);
      img.setFlipX(e.dirX < 0);
      img.setDepth(e.def.flying ? e.y + FLY_DEPTH : e.y);
      // estados visuais
      if (e.hitFlash > 0.06) {
        img.setTint(0xffffff).setTintMode(Phaser.TintModes.FILL);
      } else {
        img.setTintMode(Phaser.TintModes.MULTIPLY);
        if (st.freezeTime > 0) img.setTint(0x9fe8ff);
        else if (st.stunTime > 0) img.setTint(0xfff07a);
        else if (st.rootTime > 0) img.setTint(0xa8d080);
        else if (st.poisonTime > 0) img.setTint(0xb8ff90);
        else if (st.slowTime > 0) img.setTint(0xc8e8ff);
        else if (e.channelTime > 0) img.setTint(0xffc080);
        else img.clearTint();
      }
      if (st.poisonTime > 0 && Math.random() < dt * 4) em.poison.emitParticleAt(e.x, e.y - e.def.radius, 1);
      if (st.freezeTime > 0 && Math.random() < dt * 3) em.flake.emitParticleAt(e.x, e.y - e.def.radius, 1);
      // escavação: corpo oculto, monte de terra visível (nunca invisível injustamente)
      if (e.burrowed) {
        img.setAlpha(0.18);
        img.setScale(v.baseScale, v.baseScale * 0.35);
        v.burrowFx -= dt;
        if (v.burrowFx <= 0) {
          v.burrowFx = 0.06;
          em.dust.emitParticleAt(e.x, e.y, e.def.boss ? 3 : 1);
        }
      } else if (!v.dying) {
        img.setAlpha(1);
        const k = v.baseScale * v.spawnK;
        img.setScale(k * (1 + 0.14 * sq), k * (1 - 0.12 * sq));
      }
      if (v.glow) v.glow.setPosition(e.x, e.y - e.def.radius).setDepth(img.depth - 1).setVisible(!e.burrowed);
      if (v.shield) {
        const ratio = e.maxShield > 0 ? e.shield / e.maxShield : 0;
        const s = this.logicalScale('fx-ring') * (e.def.radius * 2.4) / 58;
        v.shield.setPosition(e.x, e.y - e.def.radius * 1.6).setScale(s, s * 1.05).setAlpha(ratio * 0.8).setDepth(img.depth + 1).setVisible(ratio > 0.01);
        v.shield.setAngle(v.shield.angle + dt * 30);
      }
      // barra de vida (chefes usam a barra exclusiva da interface)
      if (!e.def.boss && (e.hp < e.maxHp || e.elite) && !e.burrowed) {
        const art = ENEMY_ART[e.def.id];
        const w = Math.max(26, Math.min(56, art.w * 0.55));
        const x = e.x - w / 2;
        const y = e.y - (art.h - art.foot) * (e.elite ? 1.15 : 1) * 0.9 + bob - 6;
        const ratio = Math.max(0, e.hp / e.maxHp);
        bars.fillStyle(0x1a1210, 0.85).fillRoundedRect(x - 2, y - 2, w + 4, 8, 3);
        bars.fillStyle(ratio > 0.5 ? 0x6fd24a : ratio > 0.25 ? 0xf2c24b : 0xe0503a, 1).fillRoundedRect(x, y, w * ratio, 4, 2);
        if (e.elite) bars.lineStyle(1.5, 0xffd34a, 1).strokeRoundedRect(x - 2, y - 2, w + 4, 8, 3);
      }
    }
    // remove visões de inimigos que sumiram sem evento (segurança)
    for (const [uid, v] of this.enemyViews) {
      const e = sim.enemies.find((x) => x.uid === uid);
      if (!e || !e.alive) this.recycleEnemyView(uid, v);
    }
  }

  private updateSoldiers(dt: number) {
    const sim = this.ctl.sim;
    const seen = new Set<number>();
    for (const s of sim.soldiers) {
      if (!s.alive) continue;
      seen.add(s.uid);
      let v = this.soldierViews.get(s.uid);
      const kind = this.soldierKind(s);
      if (!v) {
        const k0 = soldierKey(kind, 'r', 0);
        const img = this.getImage(k0);
        const b = frameBox(k0);
        img.setOrigin(0.5, b ? b.oy : 0.92);
        img.setScale(this.logicalScale(k0) * 1.2);
        v = { img, kind, clip: 'r', t: Math.random() * 4, frame: -1, px: s.x, py: s.y, still: 1 };
        this.soldierViews.set(s.uid, v);
        if (s.temporary) this.emitters.star.emitParticleAt(s.x, s.y, 6);
      }
      const target = s.targetUid ? sim.enemies.find((e) => e.uid === s.targetUid) : undefined;
      const fighting = !!target && Math.hypot(target.x - s.x, target.y - s.y) < target.def.radius + 16;
      const moved = Math.hypot(s.x - v.px, s.y - v.py);
      v.still = moved > 0.05 ? 0 : v.still + dt;
      const walkDir = s.x - v.px;
      v.px = s.x;
      v.py = s.y;
      // correr ao se deslocar, golpear em combate, respirar parado
      let clip: Clip = fighting && soldierClipFrames('a') ? 'a' : v.still < 0.12 ? 'r' : soldierClipFrames('i') ? 'i' : 'r';
      if (!soldierClipFrames(clip)) clip = 'r';
      if (clip !== v.clip) {
        v.clip = clip;
        v.t = 0;
        v.frame = -1;
      }
      const n = soldierClipFrames(clip);
      v.t += dt * n * (clip === 'a' ? 1.4 : clip === 'r' ? 1.8 : 0.5);
      const f = Math.floor(v.t) % n;
      if (f !== v.frame || v.kind !== kind) {
        v.frame = f;
        v.kind = kind;
        const key = soldierKey(kind, clip, f);
        v.img.setTexture(key);
        const b = frameBox(key);
        if (b) v.img.setOrigin(b.ox, b.oy);
      }
      if (!target && Math.abs(walkDir) > 0.05) v.img.setFlipX(walkDir < 0);
      v.img.setPosition(s.x, s.y).setDepth(s.y);
      if (target) v.img.setFlipX(target.x < s.x);
      if (s.temporary && s.life < 3) v.img.setAlpha(0.5 + Math.sin(performance.now() / 80) * 0.3);
      // barra de vida dos soldados
      if (s.hp < s.maxHp) {
        const w = 22;
        const r = Math.max(0, s.hp / s.maxHp);
        this.bars.fillStyle(0x1a1210, 0.85).fillRect(s.x - w / 2 - 1, s.y - 64, w + 2, 5);
        this.bars.fillStyle(0x6fc8ff, 1).fillRect(s.x - w / 2, s.y - 63, w * r, 3);
      }
    }
    for (const [uid, v] of this.soldierViews) {
      if (!seen.has(uid)) {
        this.soldierViews.delete(uid);
        const dead = sim.soldiers.find((x) => x.uid === uid);
        const n = soldierClipFrames('d');
        if (dead && dead.hp <= 0 && n > 0) {
          // tomba (quadros de morte do modelo) e some
          const img = v.img;
          this.tweens.addCounter({
            from: 0,
            to: n - 0.001,
            duration: 480,
            onUpdate: (tw) => {
              const key = soldierKey(v.kind, 'd', Math.floor(tw.getValue() ?? 0));
              img.setTexture(key);
              const b = frameBox(key);
              if (b) img.setOrigin(b.ox, b.oy);
            },
            onComplete: () => this.tweens.add({ targets: img, alpha: 0, duration: 300, delay: 250, onComplete: () => this.releaseImage(img) }),
          });
        } else {
          this.tweens.add({ targets: v.img, alpha: 0, duration: 220, onComplete: () => this.releaseImage(v.img) });
        }
      }
    }
  }

  private projKey(p: Projectile): string {
    switch (p.kind) {
      case 'archer':
        return 'proj-arrow';
      case 'bombard':
        return 'proj-bomb';
      case 'ballista':
        return 'proj-bolt';
      case 'arcane':
        return p.spec === 1 ? 'proj-ruby' : p.tier >= 2 || p.spec === 0 ? 'proj-arcane1' : 'proj-arcane';
      case 'druid':
        return p.spec === 0 ? 'proj-spore1' : 'proj-spore';
      default:
        return 'proj-arcane';
    }
  }

  private updateProjectiles() {
    const sim = this.ctl.sim;
    const live = new Set<Projectile>();
    const em = this.emitters;
    for (const p of sim.projectiles) {
      if (!p.alive) continue;
      live.add(p);
      let img = this.projViews.get(p);
      if (!img) {
        img = this.getImage(this.projKey(p)).setDepth(5000);
        img.setScale(this.logicalScale(this.projKey(p)) * (p.kind === 'ballista' ? 0.9 : 1));
        if (p.kind === 'arcane' || p.kind === 'druid') img.setBlendMode(Phaser.BlendModes.ADD);
        this.projViews.set(p, img);
      }
      if (p.kind === 'bombard') {
        const k = Math.min(1, p.t / p.duration);
        const h = Math.sin(Math.PI * k) * 120;
        img.setPosition(p.x, p.y - h).setRotation(k * 8);
        if (p.stats.burnZone) em.trailFire.emitParticleAt(p.x, p.y - h, 1);
      } else {
        img.setPosition(p.x, p.y);
        img.setRotation(Math.atan2(p.vy, p.vx));
        if (p.kind === 'arcane') em.trail.emitParticleAt(p.x, p.y, 1);
        else if (p.kind === 'druid') em.trailGreen.emitParticleAt(p.x, p.y, 1);
      }
    }
    for (const [p, img] of this.projViews) {
      if (!live.has(p) || !p.alive) {
        img.setBlendMode(Phaser.BlendModes.NORMAL);
        this.releaseImage(img);
        this.projViews.delete(p);
      }
    }
  }

  private updateZones(delta: number) {
    const sim = this.ctl.sim;
    const g = this.ground;
    g.clear();
    this.zoneFx -= delta;
    const emit = this.zoneFx <= 0;
    if (emit) this.zoneFx = 70;
    for (const z of sim.zones) {
      if (z.kind === 'fire') {
        g.fillStyle(0xff6a1a, 0.18).fillEllipse(z.x, z.y, z.radius * 2, z.radius * 1.1);
        if (emit) this.emitters.flame.emitParticleAt(z.x + Phaser.Math.Between(-z.radius, z.radius) * 0.7, z.y + Phaser.Math.Between(-z.radius, z.radius) * 0.35, 1);
      } else if (z.kind === 'roots') {
        g.fillStyle(0x3f7d2a, 0.3).fillEllipse(z.x, z.y, z.radius * 2, z.radius * 1.1);
        g.lineStyle(4, 0x5a4129, 0.9);
        for (let i = 0; i < 6; i++) {
          const a = (i / 6) * Math.PI * 2 + z.uid;
          g.beginPath();
          g.moveTo(z.x, z.y);
          g.lineTo(z.x + Math.cos(a) * z.radius * 0.8, z.y + Math.sin(a) * z.radius * 0.45);
          g.strokePath();
        }
      }
    }
  }

  private updateOverlays(delta: number) {
    const ctl = this.ctl;
    const sim = ctl.sim;
    const o = this.overlay;
    o.clear();
    // relâmpagos
    const L = this.lightning;
    L.clear();
    const dt = delta / 1000;
    this.bolts = this.bolts.filter((b) => (b.life -= dt * Math.max(1, ctl.paused ? 0 : ctl.speed)) > 0);
    for (const b of this.bolts) {
      const a = b.life / b.max;
      L.lineStyle(b.width * 2.4, b.color, 0.25 * a);
      L.strokePoints(b.points as Phaser.Math.Vector2[], false);
      L.lineStyle(b.width, 0xffffff, 0.95 * a);
      L.strokePoints(b.points as Phaser.Math.Vector2[], false);
    }
    // marcadores temporários
    this.markers = this.markers.filter((m) => {
      m.life -= dt * (ctl.paused ? 0 : ctl.speed);
      const a = Math.max(0, m.life / m.max);
      m.img.setAlpha(m.kind === 'roots' ? a * 0.8 : 0.4 + Math.sin(performance.now() / 90) * 0.4);
      if (m.kind.startsWith('emerge') || m.kind === 'beam' || m.kind === 'sabotage') m.img.setAngle(m.img.angle + delta * 0.15);
      if (m.life <= 0) {
        m.img.destroy();
        return false;
      }
      return true;
    });
    // textos flutuantes
    this.texts = this.texts.filter((t) => {
      t.life -= dt;
      t.txt.y += t.vy * dt;
      t.vy *= 0.96;
      t.txt.setAlpha(Math.min(1, t.life * 2.5));
      if (t.life <= 0) {
        t.txt.setVisible(false);
        this.textPool.push(t.txt);
        return false;
      }
      return true;
    });
    // seleção: alcance de torre / prévia de construção
    const sel = ctl.selection;
    if (sel?.kind === 'tower') {
      const t = sim.towers.find((x) => x.uid === sel.uid);
      if (t) {
        const r = sim.effectiveRange(t);
        this.rangeCircle(o, t.x, t.y, r, t.def.style === 'aura' ? 0xffd34a : 0x9ff0ff);
        if (t.def.style === 'barracks') {
          o.fillStyle(0xe8c25a, 0.9).fillCircle(t.rally.x, t.rally.y, 6);
          o.lineStyle(2, 0xe8c25a, 0.8).strokeCircle(t.rally.x, t.rally.y, 26);
        }
        if (t.def.style === 'aura') {
          for (const other of sim.towers) {
            if (other === t || other.def.style === 'aura') continue;
            if ((other.x - t.x) ** 2 + (other.y - t.y) ** 2 <= sim.towerStats(t).range ** 2) o.lineStyle(3, 0xffd34a, 0.7).strokeEllipse(other.x, other.y + 10, 70, 26);
          }
        }
      }
    } else if (sel?.kind === 'slot') {
      const s = ctl.map.slots[sel.slot];
      o.lineStyle(3, 0xfff2b0, 0.9).strokeEllipse(s.x, s.y + 6, 92, 40);
      if (ctl.previewTower) {
        const st = ctl.towerDef(ctl.previewTower).tiers[0].stats;
        this.rangeCircle(o, s.x, s.y, st.range * sim.mods.rangeMult, 0xfff2b0);
      }
    }
    // mira de habilidade
    const tg = ctl.targeting;
    if (tg) {
      this.reticle.setVisible(true);
      const r = tg.kind === 'ability' ? (tg.id === 'meteor' ? 110 : 60) : 30;
      const s = this.logicalScale('fx-ring') * (r / 58);
      this.reticle.setScale(s, s * 0.6).setTint(tg.kind === 'ability' && tg.id === 'meteor' ? 0xff7a2a : 0xffe36a).setAlpha(0.6 + Math.sin(performance.now() / 120) * 0.3);
      if (tg.kind === 'rally') {
        const t = sim.towers.find((x) => x.uid === tg.towerUid);
        if (t) this.rangeCircle(o, t.x, t.y, sim.effectiveRange(t), 0xe8c25a);
      }
    } else this.reticle.setVisible(false);
    // pulso temporal
    const tp = sim.timePulse;
    const targetAlpha = tp > 0 ? 0.16 + Math.sin(performance.now() / 200) * 0.03 : 0;
    this.timePulseOverlay.fillAlpha += (targetAlpha - this.timePulseOverlay.fillAlpha) * 0.1;
  }

  private rangeCircle(g: Phaser.GameObjects.Graphics, x: number, y: number, r: number, color: number) {
    g.fillStyle(color, 0.1).fillEllipse(x, y, r * 2, r * 2);
    g.lineStyle(3, color, 0.75).strokeEllipse(x, y, r * 2, r * 2);
  }
}
