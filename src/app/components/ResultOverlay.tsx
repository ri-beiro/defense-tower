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
        <div className="result-main">
          <div className="result-map">{map.name}</div>
          {!s.survival && win && <Stars count={s.stars} size={56} animate />}
          {s.survival && (
            <div className="result-big">
              <Icon name="wave" size={36} /> {s.wavesCompleted} ondas resistidas {r.newRecord && <span className="tag gold">Novo recorde!</span>}
            </div>
          )}
          {!s.survival && !win && (
            <p className="result-tip">O Núcleo caiu na onda {s.wavesCompleted + 1}. Experimente outras torres, especializações e as melhorias permanentes.</p>
          )}

          <div className="result-kpis">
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
              <span>Abates</span>
              <strong>{fmt(s.stats.kills)}</strong>
            </div>
          </div>
          <p className="result-sub">
            <span>
              Ouro obtido <b>{fmt(s.stats.goldEarned)}</b>
            </span>
            <span>
              Torres <b>{s.stats.towersBuilt}</b>
            </span>
            <span>
              Duração <b>{fmtTime(s.time)}</b>
            </span>
          </p>
        </div>
        <div className="result-side">
          <h3 className="result-section-title">Recompensas</h3>
          <div className="result-loot">
            <div className="loot crystal">
              <Icon name="crystal" size={40} />
              <strong>+{totalCrystals}</strong>
              <em>{r.firstClear ? 'Primeira vitória' : r.newRecord && !s.survival ? 'Novo recorde' : 'Cristais'}</em>
            </div>
            {r.unlockedTowers.map((t, i) => (
              <div key={t} className="loot" style={{ animationDelay: `${0.5 + i * 0.12}s` }}>
                <img src={towerIconUrl(t)} alt="" />
                <em>Nova torre</em>
                {TOWERS[t].name}
              </div>
            ))}
            {r.unlockedMap && (
              <div
                className="loot region"
                style={{
                  animationDelay: `${0.5 + r.unlockedTowers.length * 0.12}s`,
                }}
              >
                <Icon name="flag" size={44} />
                <em>Nova região</em>
                {MAPS.find((m) => m.id === r.unlockedMap)?.region}
              </div>
            )}
          </div>
          {r.achievements.length > 0 && (
            <ul className="result-achs" aria-label="Conquistas desbloqueadas">
              {r.achievements.map((a, i) => {
                const def = ACHIEVEMENTS.find((x) => x.id === a)!;
                return (
                  <li key={a} style={{ animationDelay: `${0.8 + i * 0.1}s` }}>
                    <Icon name="trophy" size={22} /> {def.name}
                  </li>
                );
              })}
            </ul>
          )}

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
    </div>
  );
}
