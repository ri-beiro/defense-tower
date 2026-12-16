import { useState } from 'react';
import { saveStore, useSave } from '../store';
import { Button, Modal, Panel } from '../components/ui';
import { audio } from '../../game/audio/audio';
import type { Settings } from '../../game/persistence/save';

export function SettingsModal({ onClose, inBattle }: { onClose: () => void; inBattle: boolean }) {
  const save = useSave();
  const s = save.settings;
  const [confirmReset, setConfirmReset] = useState(false);
  const set = <K extends keyof Settings>(k: K, v: Settings[K]) => saveStore.update((d) => void (d.settings[k] = v));
  return (
    <Modal onClose={onClose}>
      <Panel title="Configurações" onClose={onClose} className="settings">
        <label className="setting">
          <span>Música</span>
          <input type="range" min={0} max={1} step={0.05} value={s.music} onChange={(e) => set('music', parseFloat(e.target.value))} />
          <em>{Math.round(s.music * 100)}%</em>
        </label>
        <label className="setting">
          <span>Efeitos sonoros</span>
          <input
            type="range"
            min={0}
            max={1}
            step={0.05}
            value={s.sfx}
            onChange={(e) => set('sfx', parseFloat(e.target.value))}
            onPointerUp={() => audio.play('coin')}
          />
          <em>{Math.round(s.sfx * 100)}%</em>
        </label>
        <Toggle label="Números de dano" value={s.damageNumbers} onChange={(v) => set('damageNumbers', v)} />
        <Toggle label="Tremor de tela" value={s.screenShake} onChange={(v) => set('screenShake', v)} />
        <div className="setting">
          <span>Qualidade gráfica</span>
          <div className="seg">
            <button className={s.quality === 'high' ? 'on' : ''} onClick={() => set('quality', 'high')}>
              Alta
            </button>
            <button className={s.quality === 'low' ? 'on' : ''} onClick={() => set('quality', 'low')}>
              Econômica
            </button>
          </div>
        </div>
        {inBattle && <p className="settings-note">Algumas opções gráficas valem a partir da próxima batalha.</p>}
        <Toggle label="Mostrar tutorial novamente" value={!s.tutorialDone} onChange={(v) => set('tutorialDone', !v)} />
        {!inBattle && (
          <div className="settings-danger">
            {confirmReset ? (
              <>
                <span>Apagar todo o progresso? Esta ação não pode ser desfeita.</span>
                <Button variant="danger" onClick={() => { saveStore.reset(); setConfirmReset(false); }}>
                  Apagar
                </Button>
                <Button onClick={() => setConfirmReset(false)}>Cancelar</Button>
              </>
            ) : (
              <Button variant="ghost" size="sm" onClick={() => setConfirmReset(true)}>
                Apagar progresso
              </Button>
            )}
          </div>
        )}
        <div className="credits">Aetherguard v1.0 · Arte, música e efeitos originais · Fontes Cinzel e Nunito (OFL)</div>
      </Panel>
    </Modal>
  );
}

function Toggle({ label, value, onChange }: { label: string; value: boolean; onChange: (v: boolean) => void }) {
  return (
    <button className="setting toggle-row" onClick={() => { audio.play('click'); onChange(!value); }} role="switch" aria-checked={value}>
      <span>{label}</span>
      <span className={'toggle' + (value ? ' on' : '')}>
        <i />
      </span>
    </button>
  );
}
