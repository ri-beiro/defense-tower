import { useState } from 'react';
import { useSave, type Screen } from '../store';
import { Button, Icon } from '../components/ui';
import { TOWERS, TOWER_ORDER } from '../../game/data/towers';
import { ENEMIES, ENEMY_ORDER, BOSS_ORDER } from '../../game/data/enemies';
import { enemyIconUrl, towerIconUrl } from '../../game/rendering/art/icons';
import { statLines } from '../components/BattlePanels';
import { unlockedTowers } from '../../game/progression/progression';
import type { EnemyId, TowerId } from '../../game/core/types';

type Tab = 'towers' | 'enemies' | 'bosses';

export function Encyclopedia({ go }: { go: (s: Screen) => void }) {
  const save = useSave();
  const [tab, setTab] = useState<Tab>('towers');
  const [tower, setTower] = useState<TowerId>('archer');
  const [enemy, setEnemy] = useState<EnemyId>('raider');
  const [boss, setBoss] = useState<EnemyId>('rootMother');
  const owned = unlockedTowers(save);
  const seen = (e: EnemyId) => save.seenEnemies.includes(e) || (save.stats.killsByEnemy[e] ?? 0) > 0;

  return (
    <div className="screen page">
      <div className="page-head">
        <Button icon="home" onClick={() => go({ name: 'menu' })}>
          Menu
        </Button>
        <h2 className="screen-title">Enciclopédia</h2>
        <div className="tabs">
          {(['towers', 'enemies', 'bosses'] as Tab[]).map((t) => (
            <button key={t} className={'tab' + (tab === t ? ' on' : '')} onClick={() => setTab(t)}>
              {t === 'towers' ? 'Torres' : t === 'enemies' ? 'Inimigos' : 'Chefes'}
            </button>
          ))}
        </div>
      </div>

      {tab === 'towers' && (
        <div className="codex">
          <div className="codex-list">
            {TOWER_ORDER.map((id) => (
              <button key={id} className={'codex-item' + (tower === id ? ' on' : '')} onClick={() => setTower(id)}>
                <img src={towerIconUrl(id, 3, -1)} alt="" />
                <span>{TOWERS[id].name}</span>
                {!owned.includes(id) && <Icon name="lock" size={16} />}
              </button>
            ))}
          </div>
          <TowerEntry id={tower} />
        </div>
      )}

      {tab === 'enemies' && (
        <div className="codex">
          <div className="codex-list">
            {ENEMY_ORDER.map((id) => (
              <button key={id} className={'codex-item' + (enemy === id ? ' on' : '') + (seen(id) ? '' : ' unseen')} onClick={() => setEnemy(id)}>
                <img src={enemyIconUrl(id)} alt="" />
                <span>{seen(id) ? ENEMIES[id].name : '???'}</span>
              </button>
            ))}
          </div>
          <EnemyEntry id={enemy} known={seen(enemy)} kills={save.stats.killsByEnemy[enemy] ?? 0} />
        </div>
      )}

      {tab === 'bosses' && (
        <div className="codex">
          <div className="codex-list">
            {BOSS_ORDER.map((id) => (
              <button key={id} className={'codex-item' + (boss === id ? ' on' : '') + (seen(id) ? '' : ' unseen')} onClick={() => setBoss(id)}>
                <img src={enemyIconUrl(id)} alt="" />
                <span>{seen(id) ? ENEMIES[id].name : '???'}</span>
              </button>
            ))}
          </div>
          <EnemyEntry id={boss} known={seen(boss)} kills={save.stats.killsByEnemy[boss] ?? 0} />
        </div>
      )}
    </div>
  );
}

function TowerEntry({ id }: { id: TowerId }) {
  const d = TOWERS[id];
  return (
    <article className="codex-entry">
      <div className="codex-hero">
        <div className="tier-strip">
          {[0, 1, 2, 3].map((t) => (
            <img key={t} src={towerIconUrl(id, t, -1)} alt="" />
          ))}
        </div>
        <div>
          <h3>{d.name}</h3>
          <div className="role">{d.role}</div>
          <p>{d.description}</p>
        </div>
      </div>
      <div className="codex-stats">
        {statLines(d.tiers[0].stats).map((l) => (
          <div key={l.key} className="stat-row">
            <span className="stat-label">{l.label}</span>
            <span className="stat-value">{l.value}</span>
          </div>
        ))}
      </div>
      <h4>Evolução</h4>
      <ol className="tier-list">
        {d.tiers.map((t, i) => (
          <li key={t.name}>
            <strong>{t.name}</strong> <span className="cost-inline">{i === 0 ? 'construção' : 'melhoria'}: {t.cost}</span>
            <div>{t.description}</div>
          </li>
        ))}
      </ol>
      <h4>Especializações exclusivas</h4>
      <div className="spec-pair">
        {d.specs.map((s, i) => (
          <div key={s.name} className="spec-card static">
            <img src={towerIconUrl(id, 3, i)} alt="" />
            <strong>{s.name}</strong>
            <span className="cost">
              <Icon name="coin" size={14} /> {s.cost}
            </span>
            <p>{s.description}</p>
          </div>
        ))}
      </div>
    </article>
  );
}

function EnemyEntry({ id, known, kills }: { id: EnemyId; known: boolean; kills: number }) {
  const e = ENEMIES[id];
  if (!known)
    return (
      <article className="codex-entry unseen">
        <img className="codex-portrait silhouette" src={enemyIconUrl(id)} alt="" />
        <h3>Criatura desconhecida</h3>
        <p>Enfrente esta criatura em batalha para registrar suas informações.</p>
      </article>
    );
  const resist = (v: number) => (v >= 0.5 ? 'Alta' : v >= 0.25 ? 'Média' : v > 0 ? 'Baixa' : 'Nenhuma');
  return (
    <article className="codex-entry">
      <div className="codex-hero">
        <img className="codex-portrait" src={enemyIconUrl(id)} alt="" />
        <div>
          <h3>{e.name}</h3>
          <div className="role">{e.boss ? 'Chefe' : e.flying ? 'Voador' : 'Terrestre'}</div>
          <p>{e.description}</p>
        </div>
      </div>
      <div className="codex-stats">
        <div className="stat-row"><span className="stat-label">Vida</span><span className="stat-value">{e.hp}</span></div>
        <div className="stat-row"><span className="stat-label">Velocidade</span><span className="stat-value">{e.speed >= 70 ? 'Muito rápida' : e.speed >= 48 ? 'Rápida' : e.speed >= 32 ? 'Normal' : 'Lenta'}</span></div>
        <div className="stat-row"><span className="stat-label">Armadura</span><span className="stat-value">{resist(e.armor)}</span></div>
        <div className="stat-row"><span className="stat-label">Resist. mágica</span><span className="stat-value">{resist(e.mres)}</span></div>
        <div className="stat-row"><span className="stat-label">Recompensa</span><span className="stat-value">{e.reward} ouro</span></div>
        <div className="stat-row"><span className="stat-label">Custo em vidas</span><span className="stat-value">{e.lifeCost}</span></div>
        <div className="stat-row"><span className="stat-label">Derrotados</span><span className="stat-value">{kills}</span></div>
      </div>
      <div className="codex-tip">
        <Icon name="book" size={22} /> {e.tip}
      </div>
    </article>
  );
}
