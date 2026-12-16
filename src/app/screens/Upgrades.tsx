import { saveStore, useSave, type Screen } from '../store';
import { Button, Icon } from '../components/ui';
import { PERMANENT_UPGRADES, UPGRADE_LINES, canBuyUpgrade } from '../../game/data/upgrades';
import { buyUpgrade, refundUpgrades } from '../../game/progression/progression';
import { audio } from '../../game/audio/audio';
import type { IconName } from '../../game/rendering/art/icons';

const LINE_ICON: Record<string, IconName> = { economy: 'economy', defense: 'shield', energy: 'bolt' };

export function Upgrades({ go }: { go: (s: Screen) => void }) {
  const save = useSave();
  const spent = save.upgrades.reduce((a, id) => a + (PERMANENT_UPGRADES.find((u) => u.id === id)?.cost ?? 0), 0);
  return (
    <div className="screen page">
      <div className="page-head">
        <Button icon="home" onClick={() => go({ name: 'menu' })}>
          Menu
        </Button>
        <h2 className="screen-title">Melhorias Permanentes</h2>
        <div className="chip big">
          <Icon name="crystal" size={26} /> {save.crystals}
        </div>
      </div>
      <p className="page-intro">Cristais de Éter são obtidos ao vencer fases pela primeira vez, conquistar estrelas, bater recordes e completar conquistas.</p>
      <div className="upgrade-lines">
        {UPGRADE_LINES.map((line) => (
          <section key={line.id} className="upgrade-line" style={{ ['--line' as string]: line.color }}>
            <header>
              <Icon name={LINE_ICON[line.id]} size={34} />
              <div>
                <h3>{line.name}</h3>
                <span>{line.description}</span>
              </div>
            </header>
            {PERMANENT_UPGRADES.filter((u) => u.line === line.id).map((u) => {
              const owned = save.upgrades.includes(u.id);
              const can = canBuyUpgrade(u.id, save.upgrades, save.crystals);
              const prevOwned = u.rank === 1 || save.upgrades.includes(PERMANENT_UPGRADES.find((x) => x.line === u.line && x.rank === u.rank - 1)!.id);
              return (
                <button
                  key={u.id}
                  className={`upgrade-node ${owned ? 'owned' : can ? 'buyable' : prevOwned ? 'poor' : 'locked'}`}
                  disabled={owned || !can}
                  onClick={() => {
                    saveStore.update((d) => {
                      if (buyUpgrade(d, u.id)) audio.play('upgrade');
                    });
                  }}
                >
                  <span className="rank">{u.rank}</span>
                  <span className="un-text">
                    <strong>{u.name}</strong>
                    <span>{u.description}</span>
                  </span>
                  <span className="un-cost">
                    {owned ? (
                      'Adquirida'
                    ) : (
                      <>
                        <Icon name={prevOwned ? 'crystal' : 'lock'} size={18} /> {u.cost}
                      </>
                    )}
                  </span>
                </button>
              );
            })}
          </section>
        ))}
      </div>
      <div className="page-foot">
        <Button
          icon="retry"
          disabled={spent === 0}
          onClick={() => saveStore.update((d) => refundUpgrades(d))}
        >
          Redistribuir ({spent} cristais)
        </Button>
      </div>
    </div>
  );
}
