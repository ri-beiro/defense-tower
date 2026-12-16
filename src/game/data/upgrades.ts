import type { AbilityId } from '../core/types';

/** Modificadores que as melhorias permanentes aplicam a cada batalha. */
export interface BattleModifiers {
  bonusGold: number;
  bonusLives: number;
  killGoldMult: number;
  buildCostMult: number;
  sellRatio: number;
  waveBonusMult: number;
  physDmgMult: number;
  magicDmgMult: number;
  rangeMult: number;
  soldierHpMult: number;
  abilityCooldownMult: number;
  meteorDmgMult: number;
  pulseBonusDuration: number;
  reinforcementsExtra: number;
}

export const DEFAULT_MODIFIERS: BattleModifiers = {
  bonusGold: 0,
  bonusLives: 0,
  killGoldMult: 1,
  buildCostMult: 1,
  sellRatio: 0.7,
  waveBonusMult: 1,
  physDmgMult: 1,
  magicDmgMult: 1,
  rangeMult: 1,
  soldierHpMult: 1,
  abilityCooldownMult: 1,
  meteorDmgMult: 1,
  pulseBonusDuration: 0,
  reinforcementsExtra: 0,
};

export type UpgradeLine = 'economy' | 'defense' | 'energy';

export interface PermanentUpgrade {
  id: string;
  line: UpgradeLine;
  rank: number;
  name: string;
  description: string;
  cost: number;
  apply: (m: BattleModifiers) => void;
}

export const UPGRADE_LINES: { id: UpgradeLine; name: string; description: string; color: string }[] = [
  { id: 'economy', name: 'Economia', description: 'Ouro, construção e recompensas.', color: '#f2c24b' },
  { id: 'defense', name: 'Poder Defensivo', description: 'Dano, alcance e resistência das defesas.', color: '#e8644a' },
  { id: 'energy', name: 'Energia e Habilidades', description: 'Feitiços do Guardião mais fortes e frequentes.', color: '#7ad7ff' },
];

export const PERMANENT_UPGRADES: PermanentUpgrade[] = [
  { id: 'eco1', line: 'economy', rank: 1, name: 'Cofre Inicial', description: '+40 de ouro no início de cada batalha.', cost: 2, apply: (m) => (m.bonusGold += 40) },
  { id: 'eco2', line: 'economy', rank: 2, name: 'Saque Arcano', description: '+6% de ouro por inimigo derrotado.', cost: 3, apply: (m) => (m.killGoldMult += 0.06) },
  { id: 'eco3', line: 'economy', rank: 3, name: 'Engenharia Anã', description: 'Construir torres custa 6% menos.', cost: 4, apply: (m) => (m.buildCostMult -= 0.06) },
  { id: 'eco4', line: 'economy', rank: 4, name: 'Reembolso Real', description: 'Vender devolve 80% do investimento (era 70%).', cost: 5, apply: (m) => (m.sellRatio = 0.8) },
  { id: 'eco5', line: 'economy', rank: 5, name: 'Juros de Guerra', description: '+20% nas recompensas de onda e de antecipação.', cost: 6, apply: (m) => (m.waveBonusMult += 0.2) },

  { id: 'def1', line: 'defense', rank: 1, name: 'Aço Temperado', description: '+5% de dano físico.', cost: 2, apply: (m) => (m.physDmgMult += 0.05) },
  { id: 'def2', line: 'defense', rank: 2, name: 'Runas de Foco', description: '+5% de dano mágico.', cost: 3, apply: (m) => (m.magicDmgMult += 0.05) },
  { id: 'def3', line: 'defense', rank: 3, name: 'Lentes Élficas', description: '+5% de alcance para todas as torres.', cost: 4, apply: (m) => (m.rangeMult += 0.05) },
  { id: 'def4', line: 'defense', rank: 4, name: 'Muralhas do Bastião', description: '+2 vidas e guardiões com +15% de vida.', cost: 5, apply: (m) => { m.bonusLives += 2; m.soldierHpMult += 0.15; } },
  { id: 'def5', line: 'defense', rank: 5, name: 'Bênção dos Reinos', description: '+5% de dano físico e mágico.', cost: 6, apply: (m) => { m.physDmgMult += 0.05; m.magicDmgMult += 0.05; } },

  { id: 'eng1', line: 'energy', rank: 1, name: 'Canalização Rápida', description: 'Habilidades recarregam 8% mais rápido.', cost: 2, apply: (m) => (m.abilityCooldownMult -= 0.08) },
  { id: 'eng2', line: 'energy', rank: 2, name: 'Meteoros Maiores', description: '+25% de dano da Chuva de Meteoros.', cost: 3, apply: (m) => (m.meteorDmgMult += 0.25) },
  { id: 'eng3', line: 'energy', rank: 3, name: 'Eco Temporal', description: 'Pulso Temporal dura +1,5s.', cost: 4, apply: (m) => (m.pulseBonusDuration += 1.5) },
  { id: 'eng4', line: 'energy', rank: 4, name: 'Chamado às Armas', description: 'Reforços invocam +1 soldado.', cost: 5, apply: (m) => (m.reinforcementsExtra += 1) },
  { id: 'eng5', line: 'energy', rank: 5, name: 'Fonte de Éter', description: 'Habilidades recarregam mais 10% mais rápido e meteoros +15%.', cost: 6, apply: (m) => { m.abilityCooldownMult -= 0.1; m.meteorDmgMult += 0.15; } },
];

export function buildModifiers(owned: string[]): BattleModifiers {
  const m: BattleModifiers = { ...DEFAULT_MODIFIERS };
  for (const u of PERMANENT_UPGRADES) if (owned.includes(u.id)) u.apply(m);
  return m;
}

export function canBuyUpgrade(id: string, owned: string[], crystals: number): boolean {
  const u = PERMANENT_UPGRADES.find((x) => x.id === id);
  if (!u || owned.includes(id) || crystals < u.cost) return false;
  const prev = PERMANENT_UPGRADES.find((x) => x.line === u.line && x.rank === u.rank - 1);
  return !prev || owned.includes(prev.id);
}

export interface AbilityDef {
  id: AbilityId;
  name: string;
  description: string;
  cooldown: number;
  targeted: boolean;
  hotkey: string;
}

export const ABILITIES: Record<AbilityId, AbilityDef> = {
  meteor: { id: 'meteor', name: 'Chuva de Meteoros', description: 'Escolha uma área: 6 meteoros caem causando 90 de dano em área cada e deixando chamas.', cooldown: 55, targeted: true, hotkey: 'Q' },
  timePulse: { id: 'timePulse', name: 'Pulso Temporal', description: 'Distorce o tempo: todos os inimigos ficam 65% mais lentos por 5s.', cooldown: 45, targeted: false, hotkey: 'W' },
  reinforcements: { id: 'reinforcements', name: 'Reforços', description: 'Invoca 3 cavaleiros por 18s no local escolhido para bloquear e combater.', cooldown: 28, targeted: true, hotkey: 'E' },
};
export const ABILITY_ORDER: AbilityId[] = ['meteor', 'timePulse', 'reinforcements'];
