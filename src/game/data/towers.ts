import type { TowerDef, TowerId, TowerStats, TowerTier } from '../core/types';

const up = (base: TowerStats, o: Partial<TowerStats>): TowerStats => ({ ...base, ...o });

function chain(base: TowerStats, steps: { name: string; cost: number; description: string; o: Partial<TowerStats> }[]): TowerTier[] {
  const out: TowerTier[] = [];
  let cur = base;
  for (const s of steps) {
    cur = up(cur, s.o);
    out.push({ name: s.name, cost: s.cost, description: s.description, stats: cur });
  }
  return out;
}

function tower(
  def: Omit<TowerDef, 'tiers' | 'specs'>,
  base: TowerStats,
  steps: { name: string; cost: number; description: string; o: Partial<TowerStats> }[],
  specs: [{ name: string; cost: number; description: string; o: Partial<TowerStats> }, { name: string; cost: number; description: string; o: Partial<TowerStats> }],
): TowerDef {
  const tiers = chain(base, steps) as TowerDef['tiers'];
  const last = tiers[3].stats;
  return {
    ...def,
    tiers,
    specs: [
      { name: specs[0].name, cost: specs[0].cost, description: specs[0].description, stats: up(last, specs[0].o) },
      { name: specs[1].name, cost: specs[1].cost, description: specs[1].description, stats: up(last, specs[1].o) },
    ],
  };
}

export const TOWERS: Record<TowerId, TowerDef> = {
  archer: tower(
    { id: 'archer', name: 'Sentinela do Arco', role: 'Dano individual rápido', description: 'Arqueiros de elite disparam flechas em alta cadência. Excelente contra inimigos rápidos e voadores.', style: 'homing', color: 0x6fbf5a },
    { range: 175, damage: 11, cooldown: 0.65, dmgType: 'physical', hitsAir: true, projectileSpeed: 720 },
    [
      { name: 'Posto de Vigia', cost: 70, description: 'Arqueiros treinados com arcos curtos.', o: {} },
      { name: 'Flechas Reforçadas', cost: 80, description: 'Pontas de aço: +55% de dano.', o: { damage: 17 } },
      { name: 'Mira Aprimorada', cost: 120, description: 'Alcance e cadência maiores.', o: { range: 195, cooldown: 0.52, damage: 20 } },
      { name: 'Precisão Avançada', cost: 170, description: 'Flechas perfurantes ignoram 25% da armadura.', o: { damage: 27, armorPen: 0.25, critChance: 0.1, critMult: 2 } },
    ],
    [
      { name: 'Olho de Águia', cost: 260, description: 'Críticos frequentes (25%, x2,5) e alcance enorme. Marca o alvo: +12% de dano recebido. +40% contra elites e chefes.', o: { range: 230, damage: 31, cooldown: 0.56, critChance: 0.25, critMult: 2.5, markOnHit: { amount: 0.12, duration: 3 }, eliteBonus: 0.4, bossBonus: 0.4 } },
      { name: 'Chuva de Flechas', cost: 250, description: 'Dispara 3 flechas por vez em alvos diferentes. Ideal contra grupos.', o: { multishot: 3, damage: 20, cooldown: 0.62 } },
    ],
  ),
  bombard: tower(
    { id: 'bombard', name: 'Bombarda', role: 'Dano em área', description: 'Canhão anão que lança bombas em arco. Dano em área devastador contra grupos — não atinge voadores.', style: 'lob', color: 0xe0783a },
    { range: 160, damage: 22, cooldown: 1.9, dmgType: 'physical', hitsAir: false, splash: 62, projectileSpeed: 0.85 },
    [
      { name: 'Bombarda de Campo', cost: 110, description: 'Bombas de pólvora negra.', o: {} },
      { name: 'Canhão Reforçado', cost: 110, description: 'Bombas mais pesadas: +60% de dano.', o: { damage: 35 } },
      { name: 'Munição Explosiva', cost: 160, description: 'Carga ampliada e recarga mais rápida.', o: { damage: 50, cooldown: 1.7, range: 170 } },
      { name: 'Impacto Ampliado', cost: 220, description: 'Área de explosão 35% maior.', o: { damage: 64, splash: 84 } },
    ],
    [
      { name: 'Morteiro Incendiário', cost: 300, description: 'As explosões deixam chamas no chão por 4s (32 dano/s).', o: { damage: 72, burnZone: { dps: 32, duration: 4, radius: 70 } } },
      { name: 'Bomba de Cerco', cost: 320, description: 'Explosão gigante que reduz 30% da armadura por 5s. Dano elevado contra resistentes.', o: { damage: 120, splash: 108, cooldown: 2.3, armorShred: { amount: 0.3, duration: 5 }, highHpBonus: 0.3 } },
    ],
  ),
  arcane: tower(
    { id: 'arcane', name: 'Arcanista', role: 'Dano mágico', description: 'Magos canalizam orbes arcanos que ignoram armadura física. A resposta para criaturas blindadas.', style: 'homing', color: 0x8a6cff },
    { range: 165, damage: 24, cooldown: 1.2, dmgType: 'magic', hitsAir: true, projectileSpeed: 520 },
    [
      { name: 'Torre do Aprendiz', cost: 100, description: 'Orbes arcanos de energia pura.', o: {} },
      { name: 'Energia Concentrada', cost: 100, description: '+50% de dano mágico.', o: { damage: 36 } },
      { name: 'Canalização Acelerada', cost: 150, description: 'Conjura mais rápido e mais longe.', o: { damage: 44, cooldown: 1.0, range: 180 } },
      { name: 'Núcleo Arcano', cost: 210, description: 'Penetra 20% da resistência mágica.', o: { damage: 58, magicPen: 0.2 } },
    ],
    [
      { name: 'Prisma Arcano', cost: 280, description: 'Os orbes saltam entre até 4 inimigos próximos.', o: { bounces: 4, bounceRange: 130, damage: 60 } },
      { name: 'Ruptura', cost: 300, description: 'Raio concentrado: ignora 60% da resistência mágica e +50% contra alvos com muita vida.', o: { damage: 120, cooldown: 1.35, magicPen: 0.6, highHpBonus: 0.5, range: 200 } },
    ],
  ),
  frost: tower(
    { id: 'frost', name: 'Totem Glacial', role: 'Controle de multidões', description: 'Emite pulsos de frio que reduzem a velocidade de todos ao redor e podem congelá-los.', style: 'pulse', color: 0x6fd8ff },
    { range: 125, damage: 6, cooldown: 1.6, dmgType: 'magic', hitsAir: true, slow: { amount: 0.35, duration: 1.8 }, freezeChance: 0, freezeDuration: 0 },
    [
      { name: 'Totem de Gelo', cost: 90, description: 'Pulsos gélidos que desaceleram em 35%.', o: {} },
      { name: 'Frio Intenso', cost: 90, description: 'Desaceleração de 45% e mais dano.', o: { damage: 10, slow: { amount: 0.45, duration: 2 } } },
      { name: 'Expansão do Alcance', cost: 130, description: 'Área de efeito 20% maior.', o: { range: 150, damage: 13 } },
      { name: 'Núcleo Congelante', cost: 190, description: '12% de chance de congelar por 1,2s.', o: { freezeChance: 0.12, freezeDuration: 1.2, damage: 16, slow: { amount: 0.5, duration: 2 } } },
    ],
    [
      { name: 'Coração Glacial', cost: 260, description: 'A cada 3 pulsos, congela todos os inimigos na área por 1,6s.', o: { freezeEvery: 3, freezeDuration: 1.6, freezeChance: 0.15, damage: 20 } },
      { name: 'Geada Fraturante', cost: 270, description: 'Inimigos lentos ou congelados recebem +30% de dano de todas as fontes. Estilhaços causam 40 de dano ao congelar.', o: { frozenVulnerability: 0.3, shatterDamage: 40, freezeChance: 0.2, damage: 24 } },
    ],
  ),
  druid: tower(
    { id: 'druid', name: 'Druida do Pântano', role: 'Veneno e controle', description: 'Lança esporos venenosos que corroem as criaturas ao longo do tempo. Raízes podem prendê-las.', style: 'homing', color: 0x9bd23c },
    { range: 155, damage: 8, cooldown: 1.3, dmgType: 'magic', hitsAir: true, projectileSpeed: 420, poison: { dps: 10, duration: 4 } },
    [
      { name: 'Círculo Druídico', cost: 90, description: 'Esporos que envenenam (10 dano/s).', o: {} },
      { name: 'Veneno Concentrado', cost: 90, description: 'Veneno de 18 dano/s.', o: { poison: { dps: 18, duration: 4 }, damage: 12 } },
      { name: 'Raízes Agressivas', cost: 140, description: '15% de chance de enraizar o alvo por 1,2s.', o: { rootChance: 0.15, rootDuration: 1.2, poison: { dps: 24, duration: 4 } } },
      { name: 'Pântano Tóxico', cost: 190, description: 'Veneno de 34 dano/s e alcance maior.', o: { poison: { dps: 34, duration: 5 }, range: 170, damage: 16 } },
    ],
    [
      { name: 'Pestilência', cost: 260, description: 'O veneno se espalha para até 3 inimigos próximos e fica mais letal.', o: { poisonSpread: 3, poison: { dps: 46, duration: 5 } } },
      { name: 'Raízes Ancestrais', cost: 270, description: 'Cria zonas de raízes no caminho que imobilizam por 1,6s. 30% de chance de enraizar.', o: { rootChance: 0.3, rootDuration: 1.6, rootZone: { radius: 70, duration: 3, every: 6 } } },
    ],
  ),
  tesla: tower(
    { id: 'tesla', name: 'Condutor Tesla', role: 'Raios encadeados', description: 'Bobina arcana que dispara raios que saltam entre vários inimigos instantaneamente.', style: 'chain', color: 0x66e0ff },
    { range: 140, damage: 20, cooldown: 1.4, dmgType: 'magic', hitsAir: true, chains: 3, chainRange: 110, chainFalloff: 0.8 },
    [
      { name: 'Bobina Simples', cost: 130, description: 'Raio que salta entre 3 alvos.', o: {} },
      { name: 'Condutor Aprimorado', cost: 120, description: '+50% de dano elétrico.', o: { damage: 30 } },
      { name: 'Saltos Ampliados', cost: 170, description: 'Atinge 5 alvos com saltos mais longos.', o: { chains: 5, chainRange: 130, damage: 34 } },
      { name: 'Sobrecarga de Energia', cost: 230, description: 'Descarga mais rápida e potente.', o: { damage: 44, cooldown: 1.15, range: 155 } },
    ],
    [
      { name: 'Sobrecarga', cost: 300, description: '25% de chance de atordoar cada alvo por 1s.', o: { stunChance: 0.25, stunDuration: 1, damage: 52 } },
      { name: 'Tempestade', cost: 300, description: 'Raios atingem até 9 alvos com perda menor de energia e maior alcance.', o: { chains: 9, chainFalloff: 0.92, chainRange: 150, range: 175 } },
    ],
  ),
  barracks: tower(
    { id: 'barracks', name: 'Quartel dos Guardiões', role: 'Bloqueio terrestre', description: 'Treina guardiões que bloqueiam e combatem inimigos no caminho. Não detém voadores.', style: 'barracks', color: 0xd8b25a },
    { range: 150, damage: 0, cooldown: 1, dmgType: 'physical', hitsAir: false, soldiers: { count: 3, hp: 90, damage: 7, cooldown: 1, respawn: 10, armor: 0.1, speed: 110 } },
    [
      { name: 'Posto da Guarda', cost: 80, description: 'Três guardiões com lança e escudo.', o: {} },
      { name: 'Mais Resistência', cost: 90, description: 'Armaduras de malha: +60% de vida.', o: { soldiers: { count: 3, hp: 145, damage: 9, cooldown: 1, respawn: 9, armor: 0.25, speed: 110 } } },
      { name: 'Mais Poder de Ataque', cost: 130, description: 'Espadas longas: dano dobrado.', o: { soldiers: { count: 3, hp: 170, damage: 17, cooldown: 0.95, respawn: 9, armor: 0.3, speed: 115 } } },
      { name: 'Treinamento Avançado', cost: 180, description: 'Veteranos: mais vida, dano e retorno rápido.', o: { soldiers: { count: 3, hp: 230, damage: 24, cooldown: 0.9, respawn: 7, armor: 0.35, speed: 120 } } },
    ],
    [
      { name: 'Muralha', cost: 240, description: 'Quatro paladinos com escudos de torre: muita vida e armadura.', o: { soldiers: { count: 4, hp: 420, damage: 24, cooldown: 0.9, respawn: 7, armor: 0.55, speed: 115 } } },
      { name: 'Lâminas', cost: 250, description: 'Mestres de espadas: dano altíssimo e golpes rápidos.', o: { soldiers: { count: 3, hp: 260, damage: 58, cooldown: 0.6, respawn: 6, armor: 0.35, speed: 140 } } },
    ],
  ),
  ballista: tower(
    { id: 'ballista', name: 'Balista do Bastião', role: 'Disparos pesados', description: 'Arma de cerco de longo alcance. Virotes perfurantes causam dano enorme por disparo.', style: 'bolt', color: 0xc9a27a },
    { range: 250, damage: 60, cooldown: 2.4, dmgType: 'physical', hitsAir: true, projectileSpeed: 1100, pierce: 1, armorPen: 0.2 },
    [
      { name: 'Balista Leve', cost: 140, description: 'Virote de longo alcance.', o: {} },
      { name: 'Projétil Reforçado', cost: 130, description: '+50% de dano por disparo.', o: { damage: 90 } },
      { name: 'Mira de Longo Alcance', cost: 180, description: 'Alcance de 290 e perfura 2 inimigos.', o: { range: 290, pierce: 2, damage: 100 } },
      { name: 'Balista Pesada', cost: 240, description: 'Virotes de aço rúnico: dano 150, ignora 40% da armadura.', o: { damage: 150, armorPen: 0.4, cooldown: 2.2 } },
    ],
    [
      { name: 'Perfuradora', cost: 300, description: 'O virote atravessa até 7 inimigos em linha.', o: { pierce: 7, damage: 165 } },
      { name: 'Caça-Colossos', cost: 320, description: '+120% de dano contra chefes e +60% contra inimigos com muita vida.', o: { damage: 230, bossBonus: 1.2, highHpBonus: 0.6, cooldown: 2.3 } },
    ],
  ),
  obelisk: tower(
    { id: 'obelisk', name: 'Obelisco Solar', role: 'Suporte', description: 'Não ataca: irradia energia solar que fortalece as torres próximas.', style: 'aura', color: 0xffc94a },
    { range: 150, damage: 0, cooldown: 1, dmgType: 'true', hitsAir: false, aura: { damageMult: 0.1, rateMult: 0, rangeMult: 0 } },
    [
      { name: 'Pedra Solar', cost: 120, description: 'Torres próximas causam +10% de dano.', o: {} },
      { name: 'Ampliação da Área', cost: 110, description: 'Área de influência 25% maior.', o: { range: 188 } },
      { name: 'Energia Solar', cost: 160, description: '+16% de dano e +6% de cadência.', o: { aura: { damageMult: 0.16, rateMult: 0.06, rangeMult: 0 } } },
      { name: 'Ressonância Inicial', cost: 210, description: '+20% de dano, +8% de cadência e +5% de alcance.', o: { aura: { damageMult: 0.2, rateMult: 0.08, rangeMult: 0.05 } } },
    ],
    [
      { name: 'Ressonância', cost: 260, description: 'Torres próximas ganham +18% de alcance e +22% de dano.', o: { range: 205, aura: { damageMult: 0.22, rateMult: 0.08, rangeMult: 0.18 } } },
      { name: 'Fúria Solar', cost: 280, description: 'Torres próximas ganham +32% de dano e +20% de cadência.', o: { aura: { damageMult: 0.32, rateMult: 0.2, rangeMult: 0.05 } } },
    ],
  ),
};

export const TOWER_ORDER: TowerId[] = ['archer', 'bombard', 'arcane', 'frost', 'druid', 'tesla', 'barracks', 'ballista', 'obelisk'];

export function towerStage(def: TowerDef, tier: number, spec: number): TowerTier {
  return spec >= 0 ? def.specs[spec] : def.tiers[tier];
}

/** Custo da próxima evolução (estágios 1..3) ou de uma especialização. */
export function nextUpgradeCost(def: TowerDef, tier: number, spec: number): number | null {
  if (spec >= 0) return null;
  if (tier < 3) return def.tiers[tier + 1].cost;
  return null;
}

export function damageTypeLabel(t: string) {
  return t === 'physical' ? 'Físico' : t === 'magic' ? 'Mágico' : 'Puro';
}
