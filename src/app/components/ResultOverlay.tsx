import type { MapDef } from '../../game/core/types';
import type { BattleRewards, BattleSummary } from '../../game/progression/progression';
import { ACHIEVEMENTS } from '../../game/progression/progression';
import { MAPS } from '../../game/data/maps';
import { TOWERS } from '../../game/data/towers';
import { towerIconUrl } from '../../game/rendering/art/icons';
import { Button, Icon, Stars, fmt, fmtTime } from './ui';

interface Props {
  summary: BattleSummary;
  rewards: BattleRewards;
  map: MapDef;
  onRetry: () => void;
  onNext?: () => void;
  onMap: () => void;
  onUpgrades: () => void;
}

export function ResultOverlay({ summary: s, rewards: r, map, onRetry, onNext, onMap, onUpgrades }: Props) {
  const win = s.victory;
  const title = s.survival ? 'Fim da Resistência' : win ? 'Vitória!' : 'Derrota';
  const totalCrystals = r.crystals + r.achievementCrystals;
  return (
    <div className="modal-backdrop result-backdrop">
      <div className={'panel result ' + (win ? 'win' : 'lose')}>
        <div className="result-ribbon">{title}</div>
        <div className="result-map">{map.name}</div>
        {!s.survival && win && <Stars count={s.stars} size={56} animate />}
        {s.survival && (
          <div className="result-big">
            <Icon name="wave" size={36} /> {s.wavesCompleted} ondas resistidas {r.newRecord && <span className="tag gold">Novo recorde!</span>}
          </div>
        )}
        {!s.survival && !win && <p className="result-tip">O Núcleo caiu na onda {s.wavesCompleted + 1}. Experimente outras torres, especializações e as melhorias permanentes.</p>}

        <div className="result-grid">
          <div>
            <span>Pontuação</span>
            <strong>{fmt(s.score)}</strong>
          </div>
          <div>
            <span>Vidas</span>
            <strong>
              {s.lives}/{s.maxLives}
            </strong>
          </div>
          <div>
            <span>Inimigos derrotados</span>
            <strong>{fmt(s.stats.kills)}</strong>
          </div>
          <div>
            <span>Ouro obtido</span>
            <strong>{fmt(s.stats.goldEarned)}</strong>
          </div>
          <div>
            <span>Torres construídas</span>
            <strong>{s.stats.towersBuilt}</strong>
          </div>
          <div>
            <span>Duração</span>
            <strong>{fmtTime(s.time)}</strong>
          </div>
        </div>

        <div className="result-rewards">
          <div className="reward">
            <Icon name="crystal" size={30} /> +{totalCrystals} cristais
          </div>
          {r.firstClear && <div className="reward">Primeira conquista da fase!</div>}
          {r.newRecord && !r.firstClear && !s.survival && <div className="reward">Novo recorde de pontuação</div>}
          {r.unlockedTowers.map((t) => (
            <div key={t} className="reward unlock">
              <img src={towerIconUrl(t)} alt="" /> Nova torre: {TOWERS[t].name}
            </div>
          ))}
          {r.unlockedMap && (
            <div className="reward unlock">
              <Icon name="flag" size={26} /> Nova região: {MAPS.find((m) => m.id === r.unlockedMap)?.region}
            </div>
          )}
          {r.achievements.map((a) => {
            const def = ACHIEVEMENTS.find((x) => x.id === a)!;
            return (
              <div key={a} className="reward ach">
                <Icon name="trophy" size={26} /> Conquista: {def.name}
              </div>
            );
          })}
        </div>

        <div className="result-actions">
          {onNext && (
            <Button variant="gold" size="lg" icon="play" onClick={onNext}>
              Próxima fase
            </Button>
          )}
          <Button variant={onNext ? 'dark' : 'gold'} size={onNext ? 'md' : 'lg'} icon="retry" onClick={onRetry}>
            {win ? 'Jogar de novo' : 'Tentar novamente'}
          </Button>
          <Button icon="upgrade" onClick={onUpgrades}>
            Melhorias
          </Button>
          <Button icon="flag" onClick={onMap}>
            Mapa
          </Button>
        </div>
      </div>
    </div>
  );
}
