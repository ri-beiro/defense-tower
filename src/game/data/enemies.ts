import type { EnemyDef, EnemyId } from '../core/types';

const e = (d: Omit<EnemyDef, 'traits' | 'melee'> & Partial<Pick<EnemyDef, 'traits' | 'melee'>>): EnemyDef => ({
  traits: {},
  melee: { damage: 6, cooldown: 1 },
  ...d,
});

export const ENEMIES: Record<EnemyId, EnemyDef> = {
  raider: e({ id: 'raider', name: 'Saqueador', description: 'Batedor da Fenda armado com lâminas de obsidiana. Equilibrado em tudo.', hp: 70, speed: 44, armor: 0, mres: 0, reward: 7, lifeCost: 1, flying: false, radius: 15, melee: { damage: 6, cooldown: 1 }, tip: 'Qualquer torre resolve. Ótimo alvo para Sentinelas.' }),
  runner: e({ id: 'runner', name: 'Corredor', description: 'Criatura esguia que dispara pelo caminho antes que as defesas lentas reajam.', hp: 42, speed: 88, armor: 0, mres: 0, reward: 6, lifeCost: 1, flying: false, radius: 13, melee: { damage: 4, cooldown: 0.8 }, tip: 'Use Sentinelas e Totens Glaciais. Bombardas costumam errar.' }),
  brute: e({ id: 'brute', name: 'Brutamonte', description: 'Montanha de músculos coberta por placas de pedra vulcânica.', hp: 420, speed: 28, armor: 0.5, mres: 0, reward: 22, lifeCost: 2, flying: false, radius: 24, melee: { damage: 22, cooldown: 1.4 }, tip: 'Armadura física alta: use Arcanistas, Tesla e veneno.' }),
  runeguard: e({ id: 'runeguard', name: 'Escudeiro Rúnico', description: 'Guerreiro protegido por runas que dissipam magia.', hp: 230, speed: 38, armor: 0.1, mres: 0.65, reward: 16, lifeCost: 1, flying: false, radius: 18, melee: { damage: 12, cooldown: 1 }, tip: 'Resistente a magia: use Sentinelas, Bombardas e Balistas.' }),
  larva: e({ id: 'larva', name: 'Enxame de Larvas', description: 'Larvas do Vazio que chegam aos montes. Frágeis sozinhas, perigosas em grupo.', hp: 22, speed: 56, armor: 0, mres: 0, reward: 2, lifeCost: 1, flying: false, radius: 10, melee: { damage: 3, cooldown: 0.8 }, tip: 'Dano em área: Bombarda, Tesla e Totem Glacial.' }),
  specter: e({ id: 'specter', name: 'Espectro Voador', description: 'Alma errante que flutua sobre o campo. Não pode ser bloqueada por soldados.', hp: 120, speed: 52, armor: 0, mres: 0.3, reward: 12, lifeCost: 1, flying: true, radius: 16, tip: 'Voa: Bombardas e Guardiões não o alcançam. Use Sentinelas e Balistas.' }),
  shaman: e({ id: 'shaman', name: 'Xamã', description: 'Místico da Fenda que regenera a vida dos aliados próximos.', hp: 160, speed: 36, armor: 0.1, mres: 0.35, reward: 18, lifeCost: 1, flying: false, radius: 17, traits: { heal: { radius: 130, pct: 0.12, cooldown: 4 } }, tip: 'Prioridade máxima! Use a prioridade "Mais forte" ou ataque à distância.' }),
  shatterer: e({ id: 'shatterer', name: 'Estilhaçador', description: 'Golem de cristal instável que se parte em fragmentos ao ser destruído.', hp: 260, speed: 34, armor: 0.25, mres: 0.1, reward: 14, lifeCost: 2, flying: false, radius: 21, traits: { split: { into: 'shard', count: 3 } }, tip: 'Tenha dano em área perto do fim do caminho para os fragmentos.' }),
  shard: e({ id: 'shard', name: 'Fragmento', description: 'Pedaço de cristal animado.', hp: 55, speed: 62, armor: 0.15, mres: 0, reward: 3, lifeCost: 1, flying: false, radius: 11, hidden: true, tip: '' }),
  saboteur: e({ id: 'saboteur', name: 'Sabotador', description: 'Engenheiro goblin do Vazio que lança bombas de pulso para desativar torres.', hp: 140, speed: 46, armor: 0.15, mres: 0.15, reward: 15, lifeCost: 1, flying: false, radius: 15, traits: { sabotage: { radius: 150, cooldown: 9, duration: 4, channel: 1.1 } }, tip: 'Atordoe, congele ou elimine-o antes que termine de canalizar.' }),
  burrower: e({ id: 'burrower', name: 'Escavador', description: 'Toupeira colossal que mergulha no solo e ressurge mais à frente.', hp: 190, speed: 40, armor: 0.3, mres: 0, reward: 15, lifeCost: 1, flying: false, radius: 18, traits: { burrow: { interval: 5.5, duration: 2.2, speedMult: 1.8 } }, tip: 'Enquanto escava é intocável. Rastros de terra indicam onde vai emergir.' }),
  rootMother: e({ id: 'rootMother', name: 'Mãe das Raízes', description: 'Ancestral da floresta corrompida pela Fenda. Invoca crias e prende torres com raízes.', hp: 3600, speed: 11, armor: 0.25, mres: 0.25, reward: 300, lifeCost: 20, flying: false, radius: 52, boss: true, melee: { damage: 60, cooldown: 1.2 }, tip: 'Em cada fase ela enraíza torres próximas. Espalhe suas defesas.' }),
  ashWorm: e({ id: 'ashWorm', name: 'Verme das Cinzas', description: 'Colosso subterrâneo do desfiladeiro. Mergulha, reaparece e estremece o caminho.', hp: 4000, speed: 11, armor: 0.3, mres: 0.15, reward: 400, lifeCost: 20, flying: false, radius: 50, boss: true, melee: { damage: 90, cooldown: 1.2 }, tip: 'O círculo vermelho mostra onde emergirá: a onda de choque atordoa torres e fere soldados.' }),
  voidColossus: e({ id: 'voidColossus', name: 'Colosso do Vazio', description: 'Entidade ancestral protegida por um escudo de energia. Fica mais perigosa a cada fase.', hp: 4600, speed: 11, armor: 0.3, mres: 0.3, reward: 600, lifeCost: 20, flying: false, radius: 58, boss: true, melee: { damage: 120, cooldown: 1 }, tip: 'O escudo absorve dano e se regenera: magia é 50% mais eficaz contra ele. Na fase 3 dispara raios que desativam torres.' }),
};

export const ENEMY_ORDER: EnemyId[] = ['raider', 'runner', 'brute', 'runeguard', 'larva', 'specter', 'shaman', 'shatterer', 'saboteur', 'burrower'];
export const BOSS_ORDER: EnemyId[] = ['rootMother', 'ashWorm', 'voidColossus'];
