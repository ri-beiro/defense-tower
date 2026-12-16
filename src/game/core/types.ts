/**
 * Tipos centrais do motor de simulação.
 * O núcleo não depende de Phaser nem de React: ele é a fonte de verdade da batalha.
 */

export type Vec = { x: number; y: number };

export type DamageType = 'physical' | 'magic' | 'true';

export type TargetPriority = 'first' | 'last' | 'strong' | 'close';

export type TowerId =
  | 'archer'
  | 'bombard'
  | 'arcane'
  | 'frost'
  | 'druid'
  | 'tesla'
  | 'barracks'
  | 'ballista'
  | 'obelisk';

export type EnemyId =
  | 'raider'
  | 'runner'
  | 'brute'
  | 'runeguard'
  | 'larva'
  | 'specter'
  | 'shaman'
  | 'shatterer'
  | 'shard'
  | 'saboteur'
  | 'burrower'
  | 'rootMother'
  | 'ashWorm'
  | 'voidColossus';

export type AbilityId = 'meteor' | 'timePulse' | 'reinforcements';

export type AttackStyle = 'homing' | 'lob' | 'bolt' | 'chain' | 'pulse' | 'barracks' | 'aura';

/** Atributos de uma torre num estágio específico. Todos os efeitos são opcionais. */
export interface TowerStats {
  range: number;
  damage: number;
  /** segundos entre ataques */
  cooldown: number;
  dmgType: DamageType;
  hitsAir: boolean;
  projectileSpeed?: number;
  splash?: number;
  multishot?: number;
  pierce?: number;
  bounces?: number;
  bounceRange?: number;
  chains?: number;
  chainRange?: number;
  chainFalloff?: number;
  critChance?: number;
  critMult?: number;
  markOnHit?: { amount: number; duration: number };
  eliteBonus?: number;
  bossBonus?: number;
  highHpBonus?: number;
  slow?: { amount: number; duration: number };
  freezeChance?: number;
  freezeDuration?: number;
  /** a cada N pulsos congela todos no alcance */
  freezeEvery?: number;
  frozenVulnerability?: number;
  shatterDamage?: number;
  poison?: { dps: number; duration: number };
  poisonSpread?: number;
  rootChance?: number;
  rootDuration?: number;
  rootZone?: { radius: number; duration: number; every: number };
  stunChance?: number;
  stunDuration?: number;
  burnZone?: { dps: number; duration: number; radius: number };
  armorShred?: { amount: number; duration: number };
  magicPen?: number;
  armorPen?: number;
  soldiers?: { count: number; hp: number; damage: number; cooldown: number; respawn: number; armor: number; speed: number };
  aura?: { damageMult: number; rateMult: number; rangeMult: number };
}

export interface TowerTier {
  name: string;
  /** custo para atingir este estágio (o estágio 0 é o custo de construção) */
  cost: number;
  description: string;
  stats: TowerStats;
}

export interface TowerDef {
  id: TowerId;
  name: string;
  role: string;
  description: string;
  style: AttackStyle;
  color: number;
  tiers: [TowerTier, TowerTier, TowerTier, TowerTier];
  specs: [TowerTier, TowerTier];
}

export interface EnemyTraits {
  heal?: { radius: number; pct: number; cooldown: number };
  split?: { into: EnemyId; count: number };
  sabotage?: { radius: number; cooldown: number; duration: number; channel: number };
  burrow?: { interval: number; duration: number; speedMult: number };
}

export interface EnemyDef {
  id: EnemyId;
  name: string;
  description: string;
  hp: number;
  speed: number;
  armor: number;
  mres: number;
  reward: number;
  lifeCost: number;
  flying: boolean;
  radius: number;
  melee: { damage: number; cooldown: number };
  traits: EnemyTraits;
  boss?: boolean;
  /** não aparece na enciclopédia como entrada própria */
  hidden?: boolean;
  tip: string;
}

export interface MapPath {
  points: Vec[];
}

export interface BuildSlot {
  x: number;
  y: number;
}

export interface DecorDef {
  kind: string;
  x: number;
  y: number;
  scale?: number;
  flip?: boolean;
}

export type RegionTheme = 'forest' | 'canyon' | 'sky';

export interface MapDef {
  id: string;
  index: number;
  name: string;
  region: string;
  theme: RegionTheme;
  description: string;
  paths: MapPath[];
  slots: BuildSlot[];
  decor: DecorDef[];
  water?: Vec[][];
  bridges?: { x: number; y: number; angle: number; length: number }[];
  startGold: number;
  startLives: number;
  /** multiplicador de vida dos inimigos comuns no mapa */
  hpScale: number;
  /** posição do núcleo protegido (saída) */
  core: Vec;
  waves: WaveDef[];
  bossId: EnemyId;
  unlocksTowers: TowerId[];
  availableTowers: TowerId[];
}

export interface SpawnGroup {
  enemy: EnemyId;
  count: number;
  /** intervalo entre aparições do grupo (s) */
  interval: number;
  /** atraso a partir do início da onda (s) */
  delay: number;
  path?: number;
  elite?: boolean;
}

export interface WaveDef {
  groups: SpawnGroup[];
  /** recompensa ao concluir a onda */
  reward: number;
  /** rótulo de perigo de 1 a 5 */
  danger: number;
  note?: string;
  bonusWave?: boolean;
}

export interface StatusState {
  slowAmount: number;
  slowTime: number;
  freezeTime: number;
  stunTime: number;
  rootTime: number;
  poisonDps: number;
  poisonTime: number;
  poisonSource: number;
  shredAmount: number;
  shredTime: number;
  markAmount: number;
  markTime: number;
  vulnAmount: number;
  burnDps: number;
}

export interface Enemy {
  uid: number;
  def: EnemyDef;
  hp: number;
  maxHp: number;
  shield: number;
  maxShield: number;
  shieldDelay: number;
  pathIndex: number;
  dist: number;
  offset: number;
  x: number;
  y: number;
  dirX: number;
  alive: boolean;
  leaked: boolean;
  elite: boolean;
  status: StatusState;
  blockedBy: number;
  meleeTimer: number;
  abilityTimer: number;
  abilityTimer2: number;
  burrowed: boolean;
  burrowTime: number;
  channelTime: number;
  channelTarget: number;
  phase: number;
  hitFlash: number;
  spawnTime: number;
  wave: number;
  rootedBy: number;
}

export interface Tower {
  uid: number;
  def: TowerDef;
  slot: number;
  x: number;
  y: number;
  tier: number;
  spec: -1 | 0 | 1;
  invested: number;
  cooldown: number;
  priority: TargetPriority;
  disabledTime: number;
  angle: number;
  pulseCount: number;
  rally: Vec;
  kills: number;
  damageDealt: number;
  buildTime: number;
  rootZoneTimer: number;
}

export interface Projectile {
  uid: number;
  kind: string;
  towerUid: number;
  x: number;
  y: number;
  sx: number;
  sy: number;
  tx: number;
  ty: number;
  vx: number;
  vy: number;
  speed: number;
  targetUid: number;
  stats: TowerStats;
  damageMult: number;
  t: number;
  duration: number;
  alive: boolean;
  hitSet: number[];
  pierceLeft: number;
  bouncesLeft: number;
  travelled: number;
  maxTravel: number;
  crit: boolean;
  tier: number;
  spec: number;
}

export interface Soldier {
  uid: number;
  towerUid: number;
  hp: number;
  maxHp: number;
  damage: number;
  cooldown: number;
  armor: number;
  speed: number;
  timer: number;
  x: number;
  y: number;
  homeX: number;
  homeY: number;
  targetUid: number;
  alive: boolean;
  respawn: number;
  respawnTime: number;
  temporary: boolean;
  life: number;
  slotIndex: number;
}

export interface GroundZone {
  uid: number;
  kind: 'fire' | 'roots' | 'meteorMark';
  x: number;
  y: number;
  radius: number;
  time: number;
  dps: number;
  rootDuration: number;
}

export type BattlePhase = 'ready' | 'running' | 'victory' | 'defeat';

export interface AbilityState {
  id: AbilityId;
  cooldown: number;
  maxCooldown: number;
}
