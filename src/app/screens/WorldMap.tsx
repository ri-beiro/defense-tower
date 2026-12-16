import { useMemo, useState } from 'react';
import { useSave, type Screen } from '../store';
import { Button, Icon, Stars } from '../components/ui';
import { MAPS } from '../../game/data/maps';
import { ENEMIES } from '../../game/data/enemies';
import { TOWERS } from '../../game/data/towers';
import { isMapUnlocked, towersForMap } from '../../game/progression/progression';
import { WORLD_NODES, worldScene } from '../art/scenes';
import { enemyIconUrl, towerIconUrl } from '../../game/rendering/art/icons';

export function WorldMap({ go, survival }: { go: (s: Screen) => void; survival: boolean }) {
  const save = useSave();
  const scene = useMemo(() => worldScene(), []);
  const firstOpen = MAPS.find((m) => isMapUnlocked(save, m.id) && !save.maps[m.id]?.completed) ?? MAPS[MAPS.length - 1];
  const [selected, setSelected] = useState<string>(save.lastMap && isMapUnlocked(save, save.lastMap) ? save.lastMap : firstOpen.id);
  const map = MAPS.find((m) => m.id === selected)!;
  const prog = save.maps[map.id];
  const boss = ENEMIES[map.bossId];
  const towers = towersForMap(save, map.id);

  return (
    <div className="screen world">
      <div className="world-map">
        <div className="world-art" dangerouslySetInnerHTML={{ __html: scene }} />
        {WORLD_NODES.map((n, i) => {
          const m = MAPS.find((x) => x.id === n.mapId)!;
          const unlocked = isMapUnlocked(save, m.id);
          const p = save.maps[m.id];
          return (
            <button
              key={m.id}
              className={`world-node theme-${m.theme} ${selected === m.id ? 'active' : ''} ${unlocked ? '' : 'locked'}`}
              style={{ left: `${(n.x / 1600) * 100}%`, top: `${(n.y / 900) * 100}%` }}
              onClick={() => unlocked && setSelected(m.id)}
              aria-label={m.name}
            >
              <span className="node-ring">
                {unlocked ? <span className="node-num">{i + 1}</span> : <Icon name="lock" size={28} />}
              </span>
              <span className="node-label">{m.region}</span>
              {unlocked && <Stars count={p?.stars ?? 0} size={18} />}
            </button>
          );
        })}
      </div>

      <div className="world-top">
        <Button icon="home" onClick={() => go({ name: 'menu' })}>
          Menu
        </Button>
        <h2 className="screen-title">{survival ? 'Modo Sobrevivência' : 'Campanha'}</h2>
        <div className="chip">
          <Icon name="crystal" size={22} /> {save.crystals}
        </div>
      </div>

      <aside className={`world-card theme-${map.theme}`}>
        <div className="world-card-region">{map.region}</div>
        <h3>{map.name}</h3>
        <p>{map.description}</p>
        <div className="world-card-row">
          {survival ? (
            <span className="tag">
              <Icon name="wave" size={18} /> Recorde: {save.stats.survivalBest[map.id] ?? 0} ondas
            </span>
          ) : (
            <>
              <Stars count={prog?.stars ?? 0} size={22} />
              {prog?.bestScore ? <span className="tag">Recorde {prog.bestScore.toLocaleString('pt-BR')}</span> : null}
            </>
          )}
        </div>
        <div className="world-card-boss">
          <img src={enemyIconUrl(boss.id)} alt="" />
          <div>
            <div className="label">{survival ? 'Chefes a cada 10 ondas' : 'Chefe da onda 10'}</div>
            <strong>{boss.name}</strong>
          </div>
        </div>
        <div className="label">Torres disponíveis</div>
        <div className="world-card-towers">
          {towers.map((t) => (
            <img key={t} src={towerIconUrl(t)} alt={TOWERS[t].name} title={TOWERS[t].name} />
          ))}
        </div>
        <Button variant="gold" size="lg" icon="swords" onClick={() => go({ name: 'battle', mapId: map.id, survival, nonce: Date.now() })}>
          {survival ? 'Resistir' : prog?.completed ? 'Jogar novamente' : 'Defender'}
        </Button>
      </aside>
    </div>
  );
}
