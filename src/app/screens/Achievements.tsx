import { useSave, type Screen } from '../store';
import { Button, Icon, Meter, fmt, fmtTime } from '../components/ui';
import { ACHIEVEMENTS } from '../../game/progression/progression';
import { MAPS } from '../../game/data/maps';

export function Achievements({ go }: { go: (s: Screen) => void }) {
  const save = useSave();
  const st = save.stats;
  return (
    <div className="screen page">
      <div className="page-head">
        <Button icon="home" onClick={() => go({ name: 'menu' })}>
          Menu
        </Button>
        <h2 className="screen-title">Conquistas e Recordes</h2>
        <div className="chip">
          <Icon name="trophy" size={22} /> {Object.keys(save.achievements).length}/{ACHIEVEMENTS.length}
        </div>
      </div>
      <div className="page-body two-col">
        <div className="ach-list">
          {ACHIEVEMENTS.map((a) => {
            const done = !!save.achievements[a.id];
            const p = a.progress?.(save);
            return (
              <div key={a.id} className={'ach' + (done ? ' done' : '')}>
                <Icon name={done ? 'trophy' : 'lock'} size={34} />
                <div className="ach-text">
                  <strong>{a.name}</strong>
                  <span>{a.description}</span>
                  {p && !done && <Meter value={p[0]} max={p[1]} />}
                </div>
                <div className="ach-reward">
                  <Icon name="crystal" size={18} />
                  {a.reward}
                </div>
              </div>
            );
          })}
        </div>
        <div className="panel stats-panel">
          <h3>Estatísticas</h3>
          <div className="stat-row"><span className="stat-label">Vitórias</span><span className="stat-value">{st.wins}</span></div>
          <div className="stat-row"><span className="stat-label">Derrotas</span><span className="stat-value">{st.losses}</span></div>
          <div className="stat-row"><span className="stat-label">Vitórias perfeitas</span><span className="stat-value">{st.flawless}</span></div>
          <div className="stat-row"><span className="stat-label">Inimigos derrotados</span><span className="stat-value">{fmt(st.totalKills)}</span></div>
          <div className="stat-row"><span className="stat-label">Chefes derrotados</span><span className="stat-value">{st.bossKills}</span></div>
          <div className="stat-row"><span className="stat-label">Torres construídas</span><span className="stat-value">{st.towersBuilt}</span></div>
          <div className="stat-row"><span className="stat-label">Especializações</span><span className="stat-value">{st.specs}</span></div>
          <div className="stat-row"><span className="stat-label">Habilidades usadas</span><span className="stat-value">{st.abilitiesUsed}</span></div>
          <div className="stat-row"><span className="stat-label">Ondas antecipadas</span><span className="stat-value">{st.earlyCalls}</span></div>
          <div className="stat-row"><span className="stat-label">Ouro obtido</span><span className="stat-value">{fmt(st.goldEarned)}</span></div>
          <div className="stat-row"><span className="stat-label">Tempo de jogo</span><span className="stat-value">{fmtTime(st.playTimeSec)}</span></div>
          <h3>Recordes</h3>
          {MAPS.map((m) => (
            <div key={m.id} className="stat-row">
              <span className="stat-label">{m.region}</span>
              <span className="stat-value">
                {fmt(save.maps[m.id]?.bestScore ?? 0)} pts · sobrev. {st.survivalBest[m.id] ?? 0}
              </span>
            </div>
          ))}
        </div>
      </div>
    </div>
  );
}
