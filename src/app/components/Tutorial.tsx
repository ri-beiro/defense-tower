import type { BattleSnapshot } from '../../game/bridge/GameController';

/**
 * Dicas contextuais da primeira fase. Cada passo é derivado do estado da
 * batalha, então o jogador avança naturalmente ao executar a ação pedida.
 */
export function Tutorial({ snap }: { snap: BattleSnapshot }) {
  const tip = pick(snap);
  if (!tip) return null;
  return (
    <div className={'tutorial tutorial-' + tip.pos}>
      <div className="tutorial-step">Guia do Guardião</div>
      {tip.text}
    </div>
  );
}

function pick(s: BattleSnapshot): { text: string; pos: 'center' | 'bottom' | 'top' } | null {
  if (s.phase === 'ready' && s.gold >= 300 && !s.selection) return { text: 'Toque em um dos círculos de pedra perto do caminho para construir uma torre.', pos: 'center' };
  if (s.selection?.kind === 'slot') return { text: 'Escolha a Sentinela do Arco (toque duas vezes) — ótima para começar.', pos: 'top' };
  if (s.phase === 'ready' && s.tower) return { text: 'Aqui você melhora, vende e escolhe a prioridade de alvo. Construa mais uma ou duas torres.', pos: 'top' };
  if (s.phase === 'ready') return { text: 'Quando estiver pronto, toque em "Iniciar" no topo da tela para chamar a primeira onda.', pos: 'center' };
  if (s.wave === 1 && s.kills < 4) return { text: 'Os inimigos seguem a trilha até o Núcleo. Cada um que passar custa vidas!', pos: 'top' };
  if (s.wave <= 2 && s.canCallWave && s.earlyBonus > 0) return { text: 'Chamar a próxima onda antes da hora rende ouro extra (o valor aparece no botão).', pos: 'top' };
  if (s.wave === 3 && s.gold >= 80) return { text: 'Toque em uma torre para melhorá-la. No nível 4 você escolhe uma especialização exclusiva!', pos: 'top' };
  if (s.wave === 4 && s.abilities.some((a) => a.cooldown <= 0)) return { text: 'Use as habilidades no canto inferior: Meteoros (Q), Pulso Temporal (W) e Reforços (E).', pos: 'bottom' };
  return null;
}
