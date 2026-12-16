import type { DamageType, Enemy } from './types';

export interface DamageModifiers {
  armorPen?: number;
  magicPen?: number;
  /** multiplicador final (crítico, buffs, bônus contra chefes...) */
  mult?: number;
}

/** Limite máximo de mitigação: nada fica 100% imune. */
export const MAX_MITIGATION = 0.85;

/**
 * Armadura efetiva considerando redução temporária (shred) e penetração da torre.
 */
export function effectiveArmor(enemy: Enemy, armorPen = 0): number {
  const base = enemy.def.armor + (enemy.elite ? 0.1 : 0);
  const shredded = Math.max(0, base - enemy.status.shredAmount);
  return Math.min(MAX_MITIGATION, shredded * (1 - armorPen));
}

export function effectiveMres(enemy: Enemy, magicPen = 0): number {
  const base = enemy.def.mres + (enemy.elite ? 0.1 : 0);
  return Math.min(MAX_MITIGATION, base * (1 - magicPen));
}

/**
 * Cálculo centralizado de dano: tipo, armadura física, resistência mágica,
 * vulnerabilidades (marca, congelamento) e multiplicadores de origem.
 */
export function computeDamage(enemy: Enemy, raw: number, type: DamageType, mods: DamageModifiers = {}): number {
  if (raw <= 0) return 0;
  let mitigation = 0;
  if (type === 'physical') mitigation = effectiveArmor(enemy, mods.armorPen);
  else if (type === 'magic') mitigation = effectiveMres(enemy, mods.magicPen);
  let dmg = raw * (1 - mitigation);
  const vuln = 1 + enemy.status.markAmount + (enemy.status.freezeTime > 0 || enemy.status.slowTime > 0 ? enemy.status.vulnAmount : 0);
  dmg *= vuln * (mods.mult ?? 1);
  return Math.max(0, dmg);
}

/**
 * Aplica dano considerando o escudo de energia (Colosso do Vazio).
 * Magia é mais eficiente contra escudos; dano físico menos.
 * Retorna o dano efetivamente aplicado à vida + escudo.
 */
export function applyDamageToEnemy(enemy: Enemy, amount: number, type: DamageType): { dealt: number; shieldHit: boolean } {
  if (!enemy.alive || amount <= 0) return { dealt: 0, shieldHit: false };
  let remaining = amount;
  let shieldHit = false;
  if (enemy.shield > 0) {
    shieldHit = true;
    const shieldMult = type === 'magic' ? 1.5 : type === 'physical' ? 0.75 : 1;
    const effective = remaining * shieldMult;
    if (effective <= enemy.shield) {
      enemy.shield -= effective;
      enemy.shieldDelay = 5;
      return { dealt: amount, shieldHit };
    }
    remaining -= enemy.shield / shieldMult;
    enemy.shield = 0;
    enemy.shieldDelay = 5;
  }
  const before = enemy.hp;
  enemy.hp = Math.max(0, enemy.hp - remaining);
  return { dealt: amount - remaining + (before - enemy.hp), shieldHit };
}
