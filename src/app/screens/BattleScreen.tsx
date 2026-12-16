import { useEffect, useMemo, useRef, useState, type MutableRefObject } from 'react';
import { saveStore, useSave, useSnapshot, type Screen } from '../store';
import { GameController, type BattleSnapshot } from '../../game/bridge/GameController';
import { getMap, MAPS } from '../../game/data/maps';
import { buildModifiers, ABILITIES } from '../../game/data/upgrades';
import { towersForMap, applyBattleResult, type BattleRewards, type BattleSummary } from '../../game/progression/progression';
import { mountGame, startBattle, stopBattle } from '../../game/phaserGame';
import { audio } from '../../game/audio/audio';
import { Button, Icon, Meter } from '../components/ui';
import { BuildMenu, TowerPanel } from '../components/BattlePanels';
import { ResultOverlay } from '../components/ResultOverlay';
import { Tutorial } from '../components/Tutorial';
import { ENEMIES } from '../../game/data/enemies';
import { enemyIconUrl, type IconName } from '../../game/rendering/art/icons';
import { onAppPause } from '../platform';
import type { SimEvent } from '../../game/core/events';

interface Props {
  mapId: string;
  survival: boolean;
  go: (s: Screen) => void;
  openSettings: () => void;
  backHandler: MutableRefObject<(() => boolean) | null>;
}

interface Banner {
  id: number;
  kind: 'wave' | 'boss' | 'phase' | 'info' | 'achievement';
  title: string;
  sub?: string;
}

export function BattleScreen({ mapId, survival, go, openSettings, backHandler }: Props) {
  const save = useSave();
  const map = getMap(mapId);
  const ctl = useMemo(() => {
    const s = saveStore.get();
    return new GameController(map, { modifiers: buildModifiers(s.upgrades), survival, available: towersForMap(s, mapId) });
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [mapId, survival]);
  const snap = useSnapshot(ctl);
  const hostRef = useRef<HTMLDivElement>(null);
  const [result, setResult] = useState<{ summary: BattleSummary; rewards: BattleRewards } | null>(null);
  const [banners, setBanners] = useState<Banner[]>([]);
  const [showWaveInfo, setShowWaveInfo] = useState(false);
  const bannerId = useRef(0);

  const pushBanner = (b: Omit<Banner, 'id'>, ms = 2400) => {
    const id = ++bannerId.current;
    setBanners((list) => [...list.filter((x) => x.kind !== b.kind), { ...b, id }]);
    setTimeout(() => setBanners((list) => list.filter((x) => x.id !== id)), ms);
  };

  // monta o Phaser e inicia a cena
  useEffect(() => {
    const host = hostRef.current!;
    const s = saveStore.get().settings;
    mountGame(host, s.quality);
    startBattle({ controller: ctl, quality: s.quality, damageNumbers: s.damageNumbers, screenShake: s.screenShake });
    audio.playMusic(map.theme);
    ctl.onEnd = (summary) => {
      let rewards!: BattleRewards;
      saveStore.update((d) => {
        rewards = applyBattleResult(d, summary);
        if (map.index === 0 && !survival) d.settings.tutorialDone = true;
      });
      setTimeout(() => setResult({ summary, rewards }), summary.victory ? 1600 : 1200);
    };
    return () => {
      ctl.onEnd = undefined;
      stopBattle();
    };
  }, [ctl, map, survival]);

  // banners a partir de eventos
  useEffect(
    () =>
      ctl.onEvent((e: SimEvent) => {
        if (e.t === 'waveStart') {
          const w = ctl.sim.getWave(e.wave);
          pushBanner({ kind: 'wave', title: `Onda ${e.wave + 1}`, sub: w?.note ?? (w?.bonusWave ? 'Onda bônus: recompensa dobrada!' : undefined) });
        } else if (e.t === 'bossSpawn') {
          pushBanner({ kind: 'boss', title: ENEMIES[e.enemy].name, sub: 'Um chefe emergiu da Fenda!' }, 3600);
        } else if (e.t === 'bossPhase') {
          pushBanner({ kind: 'phase', title: `Fase ${e.phase}`, sub: phaseText(e.enemy, e.phase) }, 2600);
        } else if (e.t === 'earlyBonus') {
          pushBanner({ kind: 'info', title: `+${e.amount} de ouro`, sub: 'Bônus por antecipar a onda' }, 1600);
        }
      }),
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [ctl],
  );

  // pausa automática ao sair do app
  useEffect(() => onAppPause(() => ctl.sim.phase === 'running' && ctl.setPaused(true)), [ctl]);

  // Android "voltar": fecha painéis, depois pausa
  useEffect(() => {
    backHandler.current = () => {
      if (ctl.targeting) ctl.cancelTargeting();
      else if (ctl.selection) ctl.select(null);
      else ctl.setPaused(!ctl.paused);
      return true;
    };
    return () => {
      backHandler.current = null;
    };
  }, [ctl, backHandler]);

  // erros curtos (ouro insuficiente etc.)
  const [err, setErr] = useState<string | null>(null);
  useEffect(() => {
    const e = ctl.lastError;
    if (!e) return;
    audio.play('error');
    setErr(e.msg);
    ctl.lastError = null;
    const t = setTimeout(() => setErr(null), 1600);
    return () => clearTimeout(t);
  }, [snap, ctl]);

  const restart = () => go({ name: 'battle', mapId, survival, nonce: Date.now() });
  const nextMap = MAPS[map.index + 1];

  return (
    <div className="screen battle">
      <div className="phaser-host" ref={hostRef} />
      <TopBar snap={snap} ctl={ctl} onWaveInfo={() => setShowWaveInfo((v) => !v)} />
      {snap.boss && <BossBar boss={snap.boss} />}
      {(showWaveInfo || snap.phase === 'ready') && snap.nextWave && !result && !snap.selection && !snap.targeting && <WavePreview snap={snap} ctl={ctl} onClose={() => setShowWaveInfo(false)} />}
      <AbilityBar snap={snap} ctl={ctl} />
      {snap.selection?.kind === 'slot' && <BuildMenu snap={snap} ctl={ctl} />}
      {snap.tower && <TowerPanel snap={snap} ctl={ctl} />}
      {snap.targeting && (
        <div className="targeting-hint">
          {snap.targeting.kind === 'rally' ? 'Toque no caminho para posicionar os guardiões' : `Toque no mapa para lançar: ${ABILITIES[snap.targeting.id].name}`}
          <Button size="sm" icon="close" onClick={() => ctl.cancelTargeting()}>
            Cancelar
          </Button>
        </div>
      )}
      <div className="banners">
        {banners.map((b) => (
          <div key={b.id} className={`banner banner-${b.kind}`}>
            {b.kind === 'boss' && <Icon name="boss" size={44} />}
            <div className="banner-title">{b.title}</div>
            {b.sub && <div className="banner-sub">{b.sub}</div>}
          </div>
        ))}
      </div>
      {err && <div className="toast-error">{err}</div>}
      {snap.timePulse > 0 && <div className="time-pulse-vignette" />}
      {snap.lives <= Math.max(3, snap.maxLives * 0.2) && snap.phase === 'running' && <div className="danger-vignette" />}
      {map.index === 0 && !survival && !save.settings.tutorialDone && !result && <Tutorial snap={snap} />}
      {snap.paused && !result && (
        <PauseMenu
          onResume={() => ctl.setPaused(false)}
          onRestart={restart}
          onSettings={openSettings}
          onQuit={() => go({ name: 'world', survival })}
        />
      )}
      {result && (
        <ResultOverlay
          summary={result.summary}
          rewards={result.rewards}
          map={map}
          onRetry={restart}
          onNext={nextMap && result.summary.victory && !survival ? () => go({ name: 'battle', mapId: nextMap.id, survival: false, nonce: Date.now() }) : undefined}
          onMap={() => go({ name: 'world', survival })}
          onUpgrades={() => go({ name: 'upgrades' })}
        />
      )}
      <div className="rotate-hint">
        <Icon name="retry" size={40} />
        Gire o aparelho para jogar na horizontal
      </div>
    </div>
  );
}

function phaseText(enemy: string, phase: number) {
  if (enemy === 'rootMother') return phase === 2 ? 'Raízes despertam e prendem torres!' : 'A Mãe das Raízes enfurece!';
  if (enemy === 'ashWorm') return phase === 2 ? 'O Verme mergulha com mais frequência!' : 'Tremores incessantes!';
  return phase === 2 ? 'O escudo se reconstrói. Use magia!' : 'Raios do Vazio desativam torres!';
}

function TopBar({ snap, ctl, onWaveInfo }: { snap: BattleSnapshot; ctl: GameController; onWaveInfo: () => void }) {
  const total = snap.survival ? '∞' : snap.totalWaves;
  const counting = snap.phase === 'running' && Number.isFinite(snap.countdown);
  const lowLives = snap.lives <= Math.max(3, snap.maxLives * 0.25);
  return (
    <div className="topbar">
      <div className="hud-group">
        <div className={'hud-stat' + (lowLives ? ' danger' : '')} title="Vidas">
          <Icon name="heart" size={28} />
          <span>{snap.lives}</span>
        </div>
        <div className="hud-stat gold" title="Ouro">
          <Icon name="coin" size={28} />
          <span>{snap.gold}</span>
        </div>
        <button className="hud-stat wave" title="Próxima onda" onClick={onWaveInfo}>
          <Icon name="wave" size={26} />
          <span>
            {Math.max(snap.wave, 0)}
            <small>/{total}</small>
          </span>
        </button>
      </div>
      <div className="hud-group">
        {snap.canCallWave && (
          <button className={'call-wave' + (snap.phase === 'ready' ? ' pulse-btn' : '')} onClick={() => ctl.callWave()}>
            {counting && (
              <svg className="call-ring" viewBox="0 0 44 44">
                <circle cx="22" cy="22" r="19" pathLength="1" strokeDasharray={`${Math.max(0, snap.countdown / snap.countdownMax)} 1`} />
              </svg>
            )}
            <Icon name={snap.nextWave?.boss ? 'boss' : 'skull'} size={26} />
            <span className="call-label">{snap.phase === 'ready' ? 'Iniciar' : snap.earlyBonus > 0 ? `+${snap.earlyBonus}` : 'Chamar'}</span>
          </button>
        )}
        <button className="hud-btn" aria-label="Velocidade" onClick={() => ctl.cycleSpeed()}>
          <Icon name="speed" size={24} />
          <span>{snap.speed}x</span>
        </button>
        <button className="hud-btn" aria-label="Pausar" onClick={() => ctl.setPaused(!snap.paused)}>
          <Icon name={snap.paused ? 'play' : 'pause'} size={24} />
        </button>
      </div>
    </div>
  );
}

function BossBar({ boss }: { boss: NonNullable<BattleSnapshot['boss']> }) {
  return (
    <div className="boss-bar">
      <img src={enemyIconUrl(boss.id)} alt="" />
      <div className="boss-info">
        <div className="boss-name">
          {boss.name}
          <span className="boss-phase">
            {[1, 2, 3].map((p) => (
              <i key={p} className={p <= boss.phase ? 'on' : ''} />
            ))}
          </span>
          {boss.burrowed && <span className="boss-tag">submerso</span>}
        </div>
        <Meter value={boss.hp} max={boss.maxHp} className="boss-hp" />
        {boss.maxShield > 0 && <Meter value={boss.shield} max={boss.maxShield} className="boss-shield" />}
      </div>
    </div>
  );
}

function WavePreview({ snap, ctl, onClose }: { snap: BattleSnapshot; ctl: GameController; onClose: () => void }) {
  const nw = snap.nextWave!;
  return (
    <div className={'wave-preview' + (nw.boss ? ' boss' : '')}>
      <div className="wp-head">
        <strong>Próxima onda: {snap.wave + 1}</strong>
        <span className="danger-meter" title="Perigo">
          {Array.from({ length: 5 }, (_, i) => (
            <Icon key={i} name="skull" size={16} style={{ opacity: i < nw.danger ? 1 : 0.2 }} />
          ))}
        </span>
        {snap.phase !== 'ready' && (
          <button className="icon-btn" aria-label="Fechar" onClick={onClose}>
            <Icon name="close" size={18} />
          </button>
        )}
      </div>
      {nw.boss && <div className="wp-boss">Alerta: chefe nesta onda!</div>}
      {nw.bonus && <div className="wp-note">Onda bônus</div>}
      <div className="wp-enemies">
        {nw.enemies.map((e) => (
          <div key={e.enemy + e.elite} className={'wp-enemy' + (e.elite ? ' elite' : '')} title={ENEMIES[e.enemy].name}>
            <img src={enemyIconUrl(e.enemy)} alt="" />
            <span>×{e.count}</span>
            {ENEMIES[e.enemy].flying && <em>voa</em>}
          </div>
        ))}
      </div>
      {nw.note && <div className="wp-note">{nw.note}</div>}
      {snap.phase === 'ready' && (
        <Button variant="gold" icon="swords" onClick={() => ctl.callWave()}>
          Iniciar batalha
        </Button>
      )}
    </div>
  );
}

const ABILITY_ICON: Record<string, IconName> = { meteor: 'meteor', timePulse: 'time', reinforcements: 'swords' };

function AbilityBar({ snap, ctl }: { snap: BattleSnapshot; ctl: GameController }) {
  return (
    <div className="ability-bar">
      {snap.abilities.map((a) => {
        const def = ABILITIES[a.id];
        const ready = a.cooldown <= 0 && snap.phase === 'running';
        const active = snap.targeting?.kind === 'ability' && snap.targeting.id === a.id;
        const frac = a.max > 0 ? a.cooldown / a.max : 0;
        return (
          <button
            key={a.id}
            className={`ability ${ready ? 'ready' : ''} ${active ? 'active' : ''}`}
            onClick={() => ctl.beginAbility(a.id)}
            aria-label={def.name}
            title={`${def.name} (${def.hotkey}) — ${def.description}`}
          >
            <Icon name={ABILITY_ICON[a.id]} size={34} />
            {a.cooldown > 0 && (
              <>
                <span className="ability-cd" style={{ background: `conic-gradient(rgba(10,8,20,.78) ${frac * 360}deg, transparent 0)` }} />
                <span className="ability-time">{Math.ceil(a.cooldown)}</span>
              </>
            )}
            <span className="hotkey">{def.hotkey}</span>
          </button>
        );
      })}
    </div>
  );
}

function PauseMenu({ onResume, onRestart, onSettings, onQuit }: { onResume: () => void; onRestart: () => void; onSettings: () => void; onQuit: () => void }) {
  return (
    <div className="modal-backdrop">
      <div className="panel pause-panel">
        <h2 className="panel-title">Pausado</h2>
        <Button variant="gold" size="lg" icon="play" onClick={onResume}>
          Continuar
        </Button>
        <Button icon="retry" onClick={onRestart}>
          Reiniciar fase
        </Button>
        <Button icon="gear" onClick={onSettings}>
          Configurações
        </Button>
        <Button icon="flag" onClick={onQuit}>
          Sair para o mapa
        </Button>
        <div className="pause-keys">Atalhos: Espaço pausa · F velocidade · N chama onda · Q/W/E habilidades · 1–9 construir · U melhorar</div>
      </div>
    </div>
  );
}
