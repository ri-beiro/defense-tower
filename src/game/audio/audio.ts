/**
 * Motor de áudio 100% sintetizado (Web Audio API): efeitos sonoros e música
 * procedural original. Só inicia após uma interação válida do jogador.
 */

export type Sfx =
  | 'click' | 'build' | 'upgrade' | 'sell' | 'error' | 'coin'
  | 'arrow' | 'cannon' | 'explosion' | 'arcane' | 'frost' | 'freeze' | 'tesla' | 'poison' | 'ballista' | 'impact'
  | 'death' | 'bigDeath' | 'boss' | 'bossPhase' | 'meteor' | 'meteorFall' | 'timePulse' | 'reinforce' | 'leak' | 'wave'
  | 'victory' | 'defeat' | 'quake' | 'beam' | 'heal' | 'sabotage' | 'burrow' | 'soldierHit' | 'shieldBreak';

export type Track = 'menu' | 'forest' | 'canyon' | 'sky' | 'boss' | 'victory' | 'defeat' | null;

interface TrackDef {
  tempo: number;
  root: number; // MIDI
  scale: number[];
  chords: number[][]; // graus da escala
  arp: boolean;
  drums: boolean;
  padVol: number;
  loop: boolean;
  bars?: number;
}

const MINOR = [0, 2, 3, 5, 7, 8, 10];
const DORIAN = [0, 2, 3, 5, 7, 9, 10];
const LYDIAN = [0, 2, 4, 6, 7, 9, 11];
const PHRYG = [0, 1, 3, 5, 7, 8, 10];
const MAJOR = [0, 2, 4, 5, 7, 9, 11];

const TRACKS: Record<Exclude<Track, null>, TrackDef> = {
  menu: { tempo: 72, root: 50, scale: DORIAN, chords: [[0, 2, 4], [5, 0, 2], [3, 5, 0], [4, 6, 1]], arp: true, drums: false, padVol: 0.5, loop: true },
  forest: { tempo: 84, root: 55, scale: MAJOR, chords: [[0, 2, 4], [5, 0, 2], [3, 5, 0], [4, 6, 1]], arp: true, drums: true, padVol: 0.4, loop: true },
  canyon: { tempo: 92, root: 52, scale: PHRYG, chords: [[0, 2, 4], [1, 3, 5], [0, 2, 4], [6, 1, 3]], arp: true, drums: true, padVol: 0.42, loop: true },
  sky: { tempo: 78, root: 57, scale: LYDIAN, chords: [[0, 2, 4], [1, 3, 5], [4, 6, 1], [0, 2, 4]], arp: true, drums: false, padVol: 0.45, loop: true },
  boss: { tempo: 128, root: 45, scale: MINOR, chords: [[0, 2, 4], [5, 0, 2], [6, 1, 3], [4, 6, 1]], arp: true, drums: true, padVol: 0.5, loop: true },
  victory: { tempo: 112, root: 60, scale: MAJOR, chords: [[0, 2, 4], [3, 5, 0], [4, 6, 1], [0, 2, 4]], arp: true, drums: false, padVol: 0.5, loop: false, bars: 4 },
  defeat: { tempo: 60, root: 48, scale: MINOR, chords: [[0, 2, 4], [5, 0, 2], [3, 5, 0], [0, 2, 4]], arp: false, drums: false, padVol: 0.5, loop: false, bars: 4 },
};

const mtof = (m: number) => 440 * Math.pow(2, (m - 69) / 12);

class AudioEngine {
  private ctx: AudioContext | null = null;
  private master!: GainNode;
  private sfxBus!: GainNode;
  private musicBus!: GainNode;
  private noise!: AudioBuffer;
  private musicVol = 0.6;
  private sfxVol = 0.8;
  private lastPlay = new Map<Sfx, number>();
  private track: Track = null;
  private pendingTrack: Track = null;
  private scheduler: number | null = null;
  private nextNoteTime = 0;
  private step = 0;
  private musicNodes: AudioNode[] = [];

  get ready() {
    return !!this.ctx && this.ctx.state === 'running';
  }

  /** Deve ser chamado dentro de um gesto do usuário (clique/toque/tecla). */
  unlock() {
    try {
      if (!this.ctx) {
        const Ctx = window.AudioContext ?? (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
        if (!Ctx) return;
        this.ctx = new Ctx({ latencyHint: 'interactive' });
        this.master = this.ctx.createGain();
        const comp = this.ctx.createDynamicsCompressor();
        comp.threshold.value = -14;
        comp.ratio.value = 4;
        this.master.connect(comp).connect(this.ctx.destination);
        this.sfxBus = this.ctx.createGain();
        this.musicBus = this.ctx.createGain();
        this.sfxBus.connect(this.master);
        this.musicBus.connect(this.master);
        this.applyVolumes();
        const len = this.ctx.sampleRate;
        this.noise = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
        const data = this.noise.getChannelData(0);
        for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
      }
      if (this.ctx.state === 'suspended') void this.ctx.resume();
      if (this.pendingTrack !== this.track) this.playMusic(this.pendingTrack);
    } catch {
      /* sem áudio disponível */
    }
  }

  setVolumes(music: number, sfx: number) {
    this.musicVol = music;
    this.sfxVol = sfx;
    this.applyVolumes();
  }

  private applyVolumes() {
    if (!this.ctx) return;
    this.musicBus.gain.setTargetAtTime(this.musicVol * 0.32, this.ctx.currentTime, 0.05);
    this.sfxBus.gain.setTargetAtTime(this.sfxVol * 0.55, this.ctx.currentTime, 0.05);
  }

  suspend() {
    void this.ctx?.suspend();
  }

  resume() {
    if (this.ctx && this.ctx.state === 'suspended') void this.ctx.resume();
  }

  // ───────────── síntese de efeitos ─────────────

  private env(g: GainNode, t: number, a: number, d: number, peak: number) {
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(peak, t + a);
    g.gain.exponentialRampToValueAtTime(0.0001, t + a + d);
  }

  private tone(type: OscillatorType, f0: number, f1: number, dur: number, vol: number, delay = 0, bus?: AudioNode) {
    const c = this.ctx!;
    const t = c.currentTime + delay;
    const o = c.createOscillator();
    const g = c.createGain();
    o.type = type;
    o.frequency.setValueAtTime(f0, t);
    o.frequency.exponentialRampToValueAtTime(Math.max(20, f1), t + dur);
    this.env(g, t, 0.005, dur, vol);
    o.connect(g).connect(bus ?? this.sfxBus);
    o.start(t);
    o.stop(t + dur + 0.05);
  }

  private noiseHit(filter: BiquadFilterType, f0: number, f1: number, dur: number, vol: number, delay = 0, q = 1) {
    const c = this.ctx!;
    const t = c.currentTime + delay;
    const src = c.createBufferSource();
    src.buffer = this.noise;
    src.playbackRate.value = 0.8 + Math.random() * 0.4;
    const f = c.createBiquadFilter();
    f.type = filter;
    f.Q.value = q;
    f.frequency.setValueAtTime(f0, t);
    f.frequency.exponentialRampToValueAtTime(Math.max(30, f1), t + dur);
    const g = c.createGain();
    this.env(g, t, 0.004, dur, vol);
    src.connect(f).connect(g).connect(this.sfxBus);
    src.start(t, Math.random() * 0.5);
    src.stop(t + dur + 0.05);
  }

  play(name: Sfx, intensity = 1) {
    if (!this.ready || this.sfxVol <= 0) return;
    const now = performance.now();
    const minGap: Partial<Record<Sfx, number>> = { arrow: 70, cannon: 120, explosion: 90, arcane: 80, frost: 120, tesla: 90, poison: 120, ballista: 120, impact: 45, death: 60, coin: 60, soldierHit: 120, heal: 400 };
    const gap = minGap[name] ?? 30;
    if (now - (this.lastPlay.get(name) ?? 0) < gap) return;
    this.lastPlay.set(name, now);
    const v = Math.min(1, intensity);
    const r = 0.92 + Math.random() * 0.16;
    switch (name) {
      case 'click':
        this.tone('triangle', 880, 660, 0.06, 0.25);
        break;
      case 'build':
        this.noiseHit('lowpass', 900, 200, 0.18, 0.5);
        this.tone('square', 220, 110, 0.12, 0.12, 0.02);
        this.tone('triangle', 440, 440, 0.1, 0.2, 0.12);
        this.tone('triangle', 660, 660, 0.14, 0.2, 0.2);
        break;
      case 'upgrade':
        [523, 659, 784, 1047].forEach((f, i) => this.tone('triangle', f, f, 0.18, 0.22, i * 0.07));
        this.noiseHit('highpass', 3000, 8000, 0.3, 0.12, 0.2);
        break;
      case 'sell':
        this.tone('triangle', 988, 988, 0.08, 0.2);
        this.tone('triangle', 1319, 1319, 0.12, 0.2, 0.07);
        break;
      case 'coin':
        this.tone('square', 1568 * r, 1568 * r, 0.05, 0.06);
        this.tone('square', 2093 * r, 2093 * r, 0.08, 0.05, 0.05);
        break;
      case 'error':
        this.tone('sawtooth', 180, 120, 0.18, 0.18);
        break;
      case 'arrow':
        this.noiseHit('bandpass', 2400 * r, 900, 0.09, 0.22 * v, 0, 3);
        this.tone('triangle', 300 * r, 180, 0.05, 0.1 * v);
        break;
      case 'cannon':
        this.noiseHit('lowpass', 1200, 120, 0.25, 0.55 * v);
        this.tone('sine', 120, 50, 0.22, 0.45 * v);
        break;
      case 'explosion':
        this.noiseHit('lowpass', 1600 * r, 80, 0.45, 0.6 * v);
        this.tone('sine', 90, 35, 0.4, 0.5 * v);
        break;
      case 'arcane':
        this.tone('sine', 520 * r, 1200 * r, 0.16, 0.16 * v);
        this.tone('triangle', 780 * r, 1560 * r, 0.12, 0.08 * v, 0.02);
        break;
      case 'frost':
        this.tone('sine', 1760 * r, 2637 * r, 0.25, 0.08 * v);
        this.noiseHit('highpass', 5000, 9000, 0.25, 0.1 * v);
        break;
      case 'freeze':
        [2093, 2637, 3136].forEach((f, i) => this.tone('sine', f, f, 0.2, 0.06, i * 0.04));
        break;
      case 'tesla':
        this.noiseHit('bandpass', 3000 * r, 1200, 0.16, 0.35 * v, 0, 6);
        this.tone('sawtooth', 110, 90, 0.14, 0.1 * v);
        break;
      case 'poison':
        this.tone('sine', 300 * r, 180, 0.12, 0.14 * v);
        this.tone('sine', 420 * r, 260, 0.1, 0.08 * v, 0.06);
        break;
      case 'ballista':
        this.noiseHit('lowpass', 700, 200, 0.12, 0.35 * v);
        this.tone('triangle', 160, 70, 0.16, 0.3 * v);
        break;
      case 'impact':
        this.noiseHit('bandpass', 1800 * r, 600, 0.05, 0.12 * v, 0, 2);
        break;
      case 'soldierHit':
        this.noiseHit('bandpass', 2600 * r, 1500, 0.05, 0.12, 0, 4);
        this.tone('square', 900 * r, 700, 0.04, 0.04);
        break;
      case 'death':
        this.tone('sawtooth', 300 * r, 90, 0.18, 0.1 * v);
        this.noiseHit('lowpass', 900, 200, 0.12, 0.12 * v);
        break;
      case 'bigDeath':
        this.tone('sawtooth', 160, 40, 1.2, 0.4);
        this.noiseHit('lowpass', 1200, 60, 1.4, 0.6);
        break;
      case 'boss':
        this.tone('sawtooth', 70, 55, 1.6, 0.35);
        this.tone('sawtooth', 105, 82, 1.6, 0.25);
        this.noiseHit('lowpass', 400, 60, 1.6, 0.4);
        break;
      case 'bossPhase':
        this.tone('sawtooth', 220, 110, 0.6, 0.3);
        this.tone('square', 330, 165, 0.6, 0.12);
        break;
      case 'meteorFall':
        this.noiseHit('bandpass', 600, 2400, 0.55, 0.2, 0, 2);
        break;
      case 'meteor':
        this.noiseHit('lowpass', 2000, 60, 0.7, 0.7);
        this.tone('sine', 70, 28, 0.6, 0.6);
        break;
      case 'timePulse':
        this.tone('sine', 880, 110, 1.2, 0.3);
        this.tone('triangle', 1320, 165, 1.2, 0.15);
        break;
      case 'reinforce':
        [392, 523, 659, 784].forEach((f, i) => this.tone('square', f, f, 0.14, 0.12, i * 0.09));
        break;
      case 'leak':
        this.tone('square', 330, 220, 0.25, 0.18);
        this.tone('square', 247, 165, 0.3, 0.15, 0.12);
        break;
      case 'wave':
        this.tone('sawtooth', 196, 196, 0.5, 0.18);
        this.tone('sawtooth', 294, 294, 0.5, 0.12, 0.05);
        this.tone('sawtooth', 392, 392, 0.7, 0.1, 0.25);
        break;
      case 'victory':
        [523, 659, 784, 1047, 1319].forEach((f, i) => this.tone('triangle', f, f, 0.3, 0.2, i * 0.12));
        break;
      case 'defeat':
        [392, 349, 311, 262].forEach((f, i) => this.tone('triangle', f, f * 0.98, 0.45, 0.2, i * 0.25));
        break;
      case 'quake':
        this.noiseHit('lowpass', 300, 40, 1.1, 0.7);
        this.tone('sine', 50, 30, 1, 0.6);
        break;
      case 'beam':
        this.tone('sawtooth', 120, 600, 1.2, 0.15);
        break;
      case 'heal':
        this.tone('sine', 660, 990, 0.3, 0.08);
        break;
      case 'sabotage':
        this.tone('square', 600, 1200, 0.5, 0.08);
        break;
      case 'burrow':
        this.noiseHit('lowpass', 500, 80, 0.5, 0.35);
        break;
      case 'shieldBreak':
        this.noiseHit('highpass', 2000, 6000, 0.4, 0.3);
        this.tone('triangle', 1200, 300, 0.4, 0.15);
        break;
    }
  }

  // ───────────── música procedural ─────────────

  playMusic(track: Track) {
    this.pendingTrack = track;
    if (!this.ctx || this.ctx.state !== 'running') return;
    if (track === this.track && this.scheduler !== null) return;
    this.stopMusic();
    this.track = track;
    if (!track) return;
    this.step = 0;
    this.nextNoteTime = this.ctx.currentTime + 0.15;
    const def = TRACKS[track];
    this.scheduler = window.setInterval(() => this.schedule(def), 60);
  }

  stopMusic() {
    if (this.scheduler !== null) clearInterval(this.scheduler);
    this.scheduler = null;
    for (const n of this.musicNodes) {
      try {
        (n as OscillatorNode).stop?.();
      } catch {
        /* já parado */
      }
    }
    this.musicNodes = [];
    this.track = null;
  }

  private schedule(def: TrackDef) {
    const c = this.ctx;
    if (!c) return;
    const sixteenth = 60 / def.tempo / 4;
    while (this.nextNoteTime < c.currentTime + 0.25) {
      const step = this.step;
      const bar = Math.floor(step / 16);
      if (!def.loop && def.bars && bar >= def.bars) {
        this.stopMusic();
        return;
      }
      const chord = def.chords[bar % def.chords.length];
      const t = this.nextNoteTime;
      const deg = (d: number, oct = 0) => {
        const s = def.scale;
        return def.root + s[((d % 7) + 7) % 7] + 12 * (Math.floor(d / 7) + oct);
      };
      if (step % 16 === 0) {
        // pad: acorde sustentado
        for (const d of chord) this.pad(mtof(deg(d)), t, sixteenth * 16, def.padVol);
        this.bass(mtof(deg(chord[0], -1)), t, sixteenth * 8);
      }
      if (step % 16 === 8) this.bass(mtof(deg(chord[0], -1)), t, sixteenth * 6);
      if (def.arp && step % 2 === 0) {
        const pattern = [0, 1, 2, 1, 2, 0, 1, 2];
        const idx = (step / 2) % pattern.length;
        const note = deg(chord[pattern[idx]], 1 + (idx > 4 ? 1 : 0));
        this.pluck(mtof(note), t, sixteenth * 2, step % 8 === 0 ? 0.12 : 0.07);
      }
      if (def.drums) {
        if (step % 8 === 0) this.kick(t);
        if (step % 8 === 4) this.snare(t, 0.12);
        if (step % 2 === 1) this.hat(t, 0.03);
      }
      this.nextNoteTime += sixteenth;
      this.step++;
    }
  }

  private track_(n: AudioScheduledSourceNode) {
    this.musicNodes.push(n);
    n.onended = () => {
      const i = this.musicNodes.indexOf(n);
      if (i >= 0) this.musicNodes.splice(i, 1);
    };
  }

  private pad(f: number, t: number, dur: number, vol: number) {
    const c = this.ctx!;
    const g = c.createGain();
    const lp = c.createBiquadFilter();
    lp.type = 'lowpass';
    lp.frequency.value = 900;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.linearRampToValueAtTime(0.06 * vol, t + dur * 0.3);
    g.gain.linearRampToValueAtTime(0.0001, t + dur * 1.05);
    for (const det of [-7, 7]) {
      const o = c.createOscillator();
      o.type = 'sawtooth';
      o.frequency.value = f;
      o.detune.value = det;
      o.connect(lp);
      o.start(t);
      o.stop(t + dur * 1.1);
      this.track_(o);
    }
    lp.connect(g).connect(this.musicBus);
  }

  private pluck(f: number, t: number, dur: number, vol: number) {
    const c = this.ctx!;
    const o = c.createOscillator();
    const g = c.createGain();
    o.type = 'triangle';
    o.frequency.value = f;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(vol, t + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur * 2);
    o.connect(g).connect(this.musicBus);
    o.start(t);
    o.stop(t + dur * 2.2);
    this.track_(o);
  }

  private bass(f: number, t: number, dur: number) {
    const c = this.ctx!;
    const o = c.createOscillator();
    const g = c.createGain();
    o.type = 'sine';
    o.frequency.value = f;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.22, t + 0.02);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(this.musicBus);
    o.start(t);
    o.stop(t + dur + 0.05);
    this.track_(o);
  }

  private kick(t: number) {
    const c = this.ctx!;
    const o = c.createOscillator();
    const g = c.createGain();
    o.frequency.setValueAtTime(120, t);
    o.frequency.exponentialRampToValueAtTime(40, t + 0.15);
    g.gain.setValueAtTime(0.35, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 0.2);
    o.connect(g).connect(this.musicBus);
    o.start(t);
    o.stop(t + 0.22);
    this.track_(o);
  }

  private snare(t: number, vol: number) {
    const c = this.ctx!;
    const src = c.createBufferSource();
    src.buffer = this.noise;
    const f = c.createBiquadFilter();
    f.type = 'bandpass';
    f.frequency.value = 1800;
    const g = c.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 0.15);
    src.connect(f).connect(g).connect(this.musicBus);
    src.start(t, Math.random() * 0.5);
    src.stop(t + 0.16);
    this.track_(src);
  }

  private hat(t: number, vol: number) {
    const c = this.ctx!;
    const src = c.createBufferSource();
    src.buffer = this.noise;
    const f = c.createBiquadFilter();
    f.type = 'highpass';
    f.frequency.value = 7000;
    const g = c.createGain();
    g.gain.setValueAtTime(vol, t);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 0.05);
    src.connect(f).connect(g).connect(this.musicBus);
    src.start(t, Math.random() * 0.5);
    src.stop(t + 0.06);
    this.track_(src);
  }
}

export const audio = new AudioEngine();
