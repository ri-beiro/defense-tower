import { useSave, type Screen } from '../store';
import { Button, Icon } from '../components/ui';
import { MAPS } from '../../game/data/maps';
import { isMapUnlocked, survivalUnlocked, totalStars } from '../../game/progression/progression';
import { ACHIEVEMENTS } from '../../game/progression/progression';

export function MainMenu({ go, openSettings }: { go: (s: Screen) => void; openSettings: () => void }) {
  const save = useSave();
  const started = Object.keys(save.maps).length > 0;
  const survival = survivalUnlocked(save);
  // "Continuar": próxima fase não concluída, ou a última jogada
  const nextMap = MAPS.find((m) => isMapUnlocked(save, m.id) && !save.maps[m.id]?.completed) ?? MAPS.find((m) => m.id === save.lastMap) ?? MAPS[0];
  const achCount = Object.keys(save.achievements).length;

  return (
    <div className="screen menu">
      <div className="menu-top">
        <div className="chip" title="Cristais de Éter">
          <Icon name="crystal" size={22} /> {save.crystals}
        </div>
        <div className="chip" title="Estrelas">
          <Icon name="star" size={22} /> {totalStars(save)}/9
        </div>
        <button className="icon-btn round" aria-label="Configurações" onClick={openSettings}>
          <Icon name="gear" size={26} />
        </button>
      </div>

      <div className="logo">
        <div className="logo-crest">
          <Icon name="shield" size={64} />
        </div>
        <h1 className="logo-title">Aetherguard</h1>
        <div className="logo-sub">O Último Bastião</div>
      </div>

      <nav className="menu-buttons">
        <Button variant="gold" size="lg" icon="play" onClick={() => go({ name: 'battle', mapId: nextMap.id, survival: false, nonce: Date.now() })}>
          {started ? 'Continuar' : 'Começar Jornada'}
          <small>{nextMap.name}</small>
        </Button>
        <Button size="lg" icon="flag" onClick={() => go({ name: 'world', survival: false })}>
          Campanha
        </Button>
        <Button size="lg" icon={survival ? 'skull' : 'lock'} disabled={!survival} onClick={() => go({ name: 'world', survival: true })}>
          Sobrevivência
          {!survival && <small>Conclua a campanha</small>}
        </Button>
        <div className="menu-row">
          <Button icon="book" onClick={() => go({ name: 'encyclopedia' })}>
            Enciclopédia
          </Button>
          <Button icon="upgrade" onClick={() => go({ name: 'upgrades' })}>
            Melhorias
          </Button>
          <Button icon="trophy" onClick={() => go({ name: 'achievements' })}>
            Conquistas <small>{achCount}/{ACHIEVEMENTS.length}</small>
          </Button>
        </div>
      </nav>
      <div className="menu-foot">Uma fenda se abriu nos céus. Construa, evolua e resista.</div>
    </div>
  );
}
