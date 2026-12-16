import type { AbilityId, EnemyId, TowerId, Vec } from './types';

/** Eventos emitidos pelo motor para a camada visual/sonora. Não alteram o estado. */
export type SimEvent =
  | { t: 'spawn'; uid: number; enemy: EnemyId; elite: boolean }
  | { t: 'shoot'; towerUid: number; tower: TowerId; x: number; y: number; tx: number; ty: number; tier: number; spec: number }
  | { t: 'hit'; x: number; y: number; amount: number; crit: boolean; kind: string; shield: boolean }
  | { t: 'explosion'; x: number; y: number; radius: number; kind: 'bomb' | 'fire' | 'siege' | 'meteor' | 'shatter' | 'void' }
  | { t: 'chain'; points: Vec[]; tier: number; stun: boolean }
  | { t: 'pulse'; x: number; y: number; radius: number; freeze: boolean }
  | { t: 'poisonSpread'; from: Vec; to: Vec[] }
  | { t: 'death'; uid: number; x: number; y: number; enemy: EnemyId; reward: number; boss: boolean }
  | { t: 'leak'; uid: number; lives: number; enemy: EnemyId }
  | { t: 'build'; towerUid: number; tower: TowerId; x: number; y: number }
  | { t: 'upgrade'; towerUid: number; tower: TowerId; x: number; y: number; tier: number; spec: number }
  | { t: 'sell'; towerUid: number; refund: number; x: number; y: number }
  | { t: 'waveStart'; wave: number; early: boolean }
  | { t: 'waveCleared'; wave: number; reward: number }
  | { t: 'earlyBonus'; amount: number }
  | { t: 'bossSpawn'; uid: number; enemy: EnemyId }
  | { t: 'bossPhase'; uid: number; phase: number; enemy: EnemyId }
  | { t: 'heal'; x: number; y: number; radius: number }
  | { t: 'sabotageStart'; enemyUid: number; towerUid: number; x: number; y: number; tx: number; ty: number }
  | { t: 'towerDisabled'; towerUid: number; duration: number; cause: 'sabotage' | 'roots' | 'quake' | 'beam' }
  | { t: 'burrow'; uid: number; x: number; y: number; ex: number; ey: number; boss: boolean }
  | { t: 'emerge'; uid: number; x: number; y: number; boss: boolean }
  | { t: 'quake'; x: number; y: number; radius: number }
  | { t: 'beamCharge'; uid: number; towerUid: number; x: number; y: number; tx: number; ty: number }
  | { t: 'freeze'; uid: number; x: number; y: number }
  | { t: 'ability'; id: AbilityId; x: number; y: number }
  | { t: 'meteorFall'; x: number; y: number; delay: number }
  | { t: 'soldierDeath'; x: number; y: number }
  | { t: 'soldierHit'; x: number; y: number }
  | { t: 'gold'; amount: number; x: number; y: number }
  | { t: 'rootZone'; x: number; y: number; radius: number; duration: number }
  | { t: 'shieldBreak'; uid: number; x: number; y: number }
  | { t: 'victory' }
  | { t: 'defeat' };
