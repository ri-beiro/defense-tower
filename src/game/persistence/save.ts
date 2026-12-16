/**
 * Camada de persistência versionada. O jogo fala apenas com `SaveStore`;
 * o adaptador de armazenamento pode ser trocado (ex.: sincronização em nuvem) sem
 * alterar o restante do código.
 */

export const SAVE_VERSION = 2;
export const SAVE_KEY = 'aetherguard.save';

export interface MapProgress {
  stars: number;
  completed: boolean;
  bestScore: number;
  bestLives: number;
  plays: number;
  wins: number;
}

export interface Settings {
  music: number;
  sfx: number;
  damageNumbers: boolean;
  quality: 'high' | 'low';
  screenShake: boolean;
  tutorialDone: boolean;
}

export interface LifetimeStats {
  totalKills: number;
  bossKills: number;
  towersBuilt: number;
  specs: number;
  wins: number;
  losses: number;
  abilitiesUsed: number;
  earlyCalls: number;
  goldEarned: number;
  playTimeSec: number;
  flawless: number;
  killsByEnemy: Record<string, number>;
  survivalBest: Record<string, number>;
}

export interface SaveData {
  version: number;
  crystals: number;
  maps: Record<string, MapProgress>;
  upgrades: string[];
  achievements: Record<string, number>;
  stats: LifetimeStats;
  seenEnemies: string[];
  settings: Settings;
  lastMap?: string;
}

export function defaultSave(): SaveData {
  return {
    version: SAVE_VERSION,
    crystals: 0,
    maps: {},
    upgrades: [],
    achievements: {},
    stats: {
      totalKills: 0,
      bossKills: 0,
      towersBuilt: 0,
      specs: 0,
      wins: 0,
      losses: 0,
      abilitiesUsed: 0,
      earlyCalls: 0,
      goldEarned: 0,
      playTimeSec: 0,
      flawless: 0,
      killsByEnemy: {},
      survivalBest: {},
    },
    seenEnemies: [],
    settings: { music: 0.6, sfx: 0.8, damageNumbers: true, quality: 'high', screenShake: true, tutorialDone: false },
  };
}

type Migration = (data: Record<string, unknown>) => Record<string, unknown>;

/** Migrações de versão: cada uma transforma a versão N na N+1. */
const MIGRATIONS: Record<number, Migration> = {
  // v1 guardava estrelas em `stars: Record<mapId, number>` e não tinha estatísticas.
  1: (d) => {
    const stars = (d.stars as Record<string, number>) ?? {};
    const maps: Record<string, MapProgress> = {};
    for (const [id, s] of Object.entries(stars)) {
      maps[id] = { stars: s, completed: s > 0, bestScore: 0, bestLives: 0, plays: 0, wins: s > 0 ? 1 : 0 };
    }
    const base = defaultSave();
    return { ...base, crystals: (d.crystals as number) ?? 0, upgrades: (d.upgrades as string[]) ?? [], maps, version: 2 };
  },
};

export function migrate(raw: unknown): SaveData {
  if (!raw || typeof raw !== 'object') return defaultSave();
  let data = raw as Record<string, unknown>;
  let v = typeof data.version === 'number' ? data.version : 1;
  while (v < SAVE_VERSION) {
    const m = MIGRATIONS[v];
    if (!m) return defaultSave();
    data = m(data);
    v++;
  }
  // mescla com o padrão para preencher campos novos
  const base = defaultSave();
  const d = data as unknown as SaveData;
  return {
    ...base,
    ...d,
    version: SAVE_VERSION,
    stats: { ...base.stats, ...(d.stats ?? {}) },
    settings: { ...base.settings, ...(d.settings ?? {}) },
    maps: d.maps ?? {},
    upgrades: Array.isArray(d.upgrades) ? d.upgrades : [],
    achievements: d.achievements ?? {},
    seenEnemies: Array.isArray(d.seenEnemies) ? d.seenEnemies : [],
  };
}

export interface StorageAdapter {
  load(key: string): string | null;
  save(key: string, value: string): void;
  remove(key: string): void;
}

export const localStorageAdapter: StorageAdapter = {
  load: (k) => {
    try {
      return globalThis.localStorage?.getItem(k) ?? null;
    } catch {
      return null;
    }
  },
  save: (k, v) => {
    try {
      globalThis.localStorage?.setItem(k, v);
    } catch {
      /* armazenamento cheio ou bloqueado */
    }
  },
  remove: (k) => {
    try {
      globalThis.localStorage?.removeItem(k);
    } catch {
      /* ignorado */
    }
  },
};

export function memoryAdapter(): StorageAdapter {
  const m = new Map<string, string>();
  return { load: (k) => m.get(k) ?? null, save: (k, v) => void m.set(k, v), remove: (k) => void m.delete(k) };
}

export class SaveStore {
  private data: SaveData;
  private listeners = new Set<(d: SaveData) => void>();

  constructor(private adapter: StorageAdapter = localStorageAdapter, private key = SAVE_KEY) {
    this.data = this.read();
  }

  private read(): SaveData {
    const raw = this.adapter.load(this.key);
    if (!raw) return defaultSave();
    try {
      return migrate(JSON.parse(raw));
    } catch {
      // backup do arquivo corrompido para não perder dados silenciosamente
      this.adapter.save(this.key + '.corrupt', raw);
      return defaultSave();
    }
  }

  get(): SaveData {
    return this.data;
  }

  update(fn: (d: SaveData) => void) {
    const next = structuredClone(this.data);
    fn(next);
    this.data = next;
    this.adapter.save(this.key, JSON.stringify(next));
    for (const l of this.listeners) l(next);
  }

  subscribe(fn: (d: SaveData) => void) {
    this.listeners.add(fn);
    return () => void this.listeners.delete(fn);
  }

  reset() {
    this.data = defaultSave();
    this.adapter.remove(this.key);
    for (const l of this.listeners) l(this.data);
  }

  export(): string {
    return JSON.stringify(this.data);
  }
}
