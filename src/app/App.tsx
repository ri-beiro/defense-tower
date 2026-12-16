import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { saveStore, useSave, type Screen } from './store';
import { audio } from '../game/audio/audio';
import { buildTextureBank } from '../game/rendering/textures';
import { MainMenu } from './screens/MainMenu';
import { WorldMap } from './screens/WorldMap';
import { BattleScreen } from './screens/BattleScreen';
import { Encyclopedia } from './screens/Encyclopedia';
import { Achievements } from './screens/Achievements';
import { Upgrades } from './screens/Upgrades';
import { SettingsModal } from './screens/Settings';
import { menuScene } from './art/scenes';
import { onBackButton } from './platform';

function textureScale(quality: 'high' | 'low') {
  if (quality === 'low') return 1;
  const phys = Math.max(window.innerWidth, window.innerHeight) * Math.min(2, window.devicePixelRatio || 1);
  return Math.max(1, Math.min(1.75, (phys / 1640) * 1.4));
}

export function App() {
  const save = useSave();
  const [screen, setScreen] = useState<Screen>({ name: 'loading' });
  const [progress, setProgress] = useState(0);
  const [settingsOpen, setSettingsOpen] = useState(false);
  const backHandler = useRef<(() => boolean) | null>(null);

  // carregamento: rasteriza toda a arte original em texturas
  useEffect(() => {
    let alive = true;
    const quality = saveStore.get().settings.quality;
    const t0 = performance.now();
    void Promise.all([buildTextureBank(textureScale(quality), (p) => alive && setProgress(p)), document.fonts?.ready]).then(() => {
      const wait = Math.max(0, 600 - (performance.now() - t0));
      setTimeout(() => alive && setScreen({ name: 'menu' }), wait);
    });
    return () => {
      alive = false;
    };
  }, []);

  // áudio: desbloqueia no primeiro gesto do jogador
  useEffect(() => {
    const unlock = () => {
      audio.unlock();
      const s = saveStore.get().settings;
      audio.setVolumes(s.music, s.sfx);
    };
    window.addEventListener('pointerdown', unlock, { capture: true });
    window.addEventListener('keydown', unlock, { capture: true });
    return () => {
      window.removeEventListener('pointerdown', unlock, { capture: true });
      window.removeEventListener('keydown', unlock, { capture: true });
    };
  }, []);

  useEffect(() => {
    audio.setVolumes(save.settings.music, save.settings.sfx);
  }, [save.settings.music, save.settings.sfx]);

  useEffect(() => {
    const vis = () => {
      if (document.hidden) audio.suspend();
      else audio.resume();
    };
    document.addEventListener('visibilitychange', vis);
    return () => document.removeEventListener('visibilitychange', vis);
  }, []);

  // música das telas fora da batalha
  useEffect(() => {
    if (screen.name !== 'battle' && screen.name !== 'loading') audio.playMusic('menu');
  }, [screen.name]);

  const go = useCallback((s: Screen) => setScreen(s), []);

  // botão "voltar" do Android
  useEffect(
    () =>
      onBackButton(() => {
        if (settingsOpen) return setSettingsOpen(false);
        if (backHandler.current?.()) return;
        if (screen.name === 'menu') return 'exit';
        if (screen.name === 'battle') return;
        setScreen({ name: 'menu' });
      }),
    [screen.name, settingsOpen],
  );

  const backdrop = useMemo(() => (screen.name === 'loading' ? '' : menuScene()), [screen.name === 'loading']);

  return (
    <div className={`app quality-${save.settings.quality}`}>
      {screen.name !== 'battle' && screen.name !== 'loading' && <div className="backdrop" dangerouslySetInnerHTML={{ __html: backdrop }} />}
      {screen.name === 'loading' && <Loading progress={progress} />}
      {screen.name === 'menu' && <MainMenu go={go} openSettings={() => setSettingsOpen(true)} />}
      {screen.name === 'world' && <WorldMap go={go} survival={screen.survival} />}
      {screen.name === 'battle' && (
        <BattleScreen key={screen.nonce} mapId={screen.mapId} survival={screen.survival} go={go} openSettings={() => setSettingsOpen(true)} backHandler={backHandler} />
      )}
      {screen.name === 'encyclopedia' && <Encyclopedia go={go} />}
      {screen.name === 'achievements' && <Achievements go={go} />}
      {screen.name === 'upgrades' && <Upgrades go={go} />}
      {settingsOpen && <SettingsModal onClose={() => setSettingsOpen(false)} inBattle={screen.name === 'battle'} />}
    </div>
  );
}

function Loading({ progress }: { progress: number }) {
  return (
    <div className="loading">
      <div className="logo logo-small">
        <div className="logo-title">Aetherguard</div>
        <div className="logo-sub">O Último Bastião</div>
      </div>
      <div className="loading-bar">
        <div className="loading-fill" style={{ width: `${Math.round(progress * 100)}%` }} />
      </div>
      <div className="loading-text">Forjando as defesas do reino… {Math.round(progress * 100)}%</div>
    </div>
  );
}
