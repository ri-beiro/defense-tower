import { useEffect, useState } from 'react';
import type { BattleSnapshot, GameController } from '../../game/bridge/GameController';
import type { TargetPriority, TowerId, TowerStats } from '../../game/core/types';
import { TOWERS, TOWER_ORDER, damageTypeLabel } from '../../game/data/towers';
import { towerIconUrl } from '../../game/rendering/art/icons';
import { audio } from '../../game/audio/audio';
import { Button, Icon } from './ui';

const pct = (n: number) => `${Math.round(n * 100)}%`;

/** Linhas de atributos legíveis a partir dos números da torre. */
export function statLines(st: TowerStats): { label: string; value: string; key: string; num?: number }[] {
  const out: { label: string; value: string; key: string; num?: number }[] = [];
  if (st.soldiers) {
    const s = st.soldiers;
    out.push({ key: 'sold', label: 'Guardiões', value: `${s.count} × ${s.hp} vida`, num: s.count * s.hp });
    out.push({ key: 'sdmg', label: 'Dano', value: `${s.damage} a cada ${s.cooldown.toFixed(1)}s`, num: s.damage / s.cooldown });
    out.push({ key: 'arm', label: 'Armadura', value: pct(s.armor), num: s.armor });
  } else if (st.aura) {
    out.push({ key: 'aura', label: 'Aura de dano', value: `+${pct(st.aura.damageMult)}`, num: st.aura.damageMult });
    if (st.aura.rateMult) out.push({ key: 'auraR', label: 'Aura de cadência', value: `+${pct(st.aura.rateMult)}`, num: st.aura.rateMult });
    if (st.aura.rangeMult) out.push({ key: 'auraG', label: 'Aura de alcance', value: `+${pct(st.aura.rangeMult)}`, num: st.aura.rangeMult });
  } else {
    out.push({ key: 'dmg', label: 'Dano', value: `${Math.round(st.damage)}${st.multishot ? ` ×${st.multishot}` : ''}`, num: st.damage * (st.multishot ?? 1) });
    out.push({ key: 'rate', label: 'Ataques/s', value: (1 / st.cooldown).toFixed(2), num: 1 / st.cooldown });
  }
  out.push({ key: 'range', label: 'Alcance', value: `${Math.round(st.range)}`, num: st.range });
  if (!st.aura) out.push({ key: 'type', label: 'Tipo', value: damageTypeLabel(st.dmgType) + (st.hitsAir ? ' · aéreo' : ' · só solo') });
  const fx: string[] = [];
  if (st.splash) fx.push(`área ${st.splash}`);
  if (st.chains) fx.push(`salta ${st.chains}×`);
  if (st.bounces) fx.push(`ricocheteia ${st.bounces}×`);
  if (st.pierce) fx.push(`perfura ${st.pierce}`);
  if (st.critChance) fx.push(`crítico ${pct(st.critChance)}`);
  if (st.slow) fx.push(`lentidão ${pct(st.slow.amount)}`);
  if (st.freezeChance) fx.push(`congela ${pct(st.freezeChance)}`);
  if (st.freezeEvery) fx.push(`congelamento em massa`);
  if (st.poison) fx.push(`veneno ${st.poison.dps}/s`);
  if (st.rootChance) fx.push(`enraíza ${pct(st.rootChance)}`);
  if (st.stunChance) fx.push(`atordoa ${pct(st.stunChance)}`);
  if (st.burnZone) fx.push(`chamas ${st.burnZone.dps}/s`);
  if (st.armorShred) fx.push(`-${pct(st.armorShred.amount)} armadura`);
  if (st.armorPen) fx.push(`ignora ${pct(st.armorPen)} armadura`);
  if (st.magicPen) fx.push(`ignora ${pct(st.magicPen)} res. mágica`);
  if (st.markOnHit) fx.push(`marca +${pct(st.markOnHit.amount)}`);
  if (st.bossBonus) fx.push(`+${pct(st.bossBonus)} vs chefes`);
  if (fx.length) out.push({ key: 'fx', label: 'Efeitos', value: fx.join(' · ') });
  return out;
}

function StatTable({ stats, next }: { stats: TowerStats; next?: TowerStats }) {
  const cur = statLines(stats);
  const nxt = next ? statLines(next) : null;
  return (
    <div className="stat-table">
      {cur.map((l) => {
        const n = nxt?.find((x) => x.key === l.key);
        const better = n && n.num !== undefined && l.num !== undefined && n.num > l.num + 1e-6;
        return (
          <div key={l.key} className={'stat-row' + (l.key === 'fx' ? ' wide' : '')}>
            <span className="stat-label">{l.label}</span>
            <span className="stat-value">
              {l.value}
              {better && <em className="stat-up"> → {n!.value}</em>}
            </span>
          </div>
        );
      })}
      {nxt
        ?.filter((n) => !cur.some((c) => c.key === n.key))
        .map((n) => (
          <div key={n.key} className="stat-row wide">
            <span className="stat-label">{n.label}</span>
            <em className="stat-up">{n.value}</em>
          </div>
        ))}
    </div>
  );
}

export function BuildMenu({ snap, ctl }: { snap: BattleSnapshot; ctl: GameController }) {
  const [preview, setPreview] = useState<TowerId | null>(null);
  useEffect(() => {
    setPreview(null);
  }, [snap.selection]);
  const choose = (id: TowerId) => {
    if (preview === id) {
      ctl.build(id);
      return;
    }
    audio.play('click');
    setPreview(id);
    ctl.previewTower = id;
    ctl.invalidate();
  };
  const def = preview ? TOWERS[preview] : null;
  return (
    <div className="bottom-sheet build-menu">
      <div className="sheet-head">
        <span>Construir torre</span>
        <button className="icon-btn" aria-label="Fechar" onClick={() => ctl.select(null)}>
          <Icon name="close" size={20} />
        </button>
      </div>
      <div className="build-list">
        {TOWER_ORDER.map((id, i) => {
          const avail = snap.available.includes(id);
          const cost = snap.costs[id] ?? TOWERS[id].tiers[0].cost;
          const afford = snap.gold >= cost;
          return (
            <button
              key={id}
              className={`build-card ${preview === id ? 'selected' : ''} ${avail ? '' : 'locked'} ${afford ? '' : 'poor'}`}
              disabled={!avail}
              onClick={() => avail && choose(id)}
              aria-label={TOWERS[id].name}
            >
              <img src={towerIconUrl(id)} alt="" draggable={false} />
              <span className="build-name">{TOWERS[id].name}</span>
              {avail ? (
                <span className="cost">
                  <Icon name="coin" size={16} />
                  {cost}
                </span>
              ) : (
                <span className="cost">
                  <Icon name="lock" size={16} />
                </span>
              )}
              <span className="hotkey">{i + 1}</span>
            </button>
          );
        })}
      </div>
      {def && (
        <div className="build-detail">
          <div className="bd-text">
            <strong>{def.name}</strong> <span className="role">{def.role}</span>
            <p>{def.description}</p>
          </div>
          <StatTable stats={def.tiers[0].stats} />
          <Button variant="gold" icon="coin" disabled={snap.gold < (snap.costs[def.id] ?? 0)} onClick={() => ctl.build(def.id)}>
            Construir · {snap.costs[def.id]}
          </Button>
        </div>
      )}
      {!def && <div className="build-hint">Toque em uma torre para ver detalhes e toque novamente para construir.</div>}
    </div>
  );
}

const PRIORITIES: { id: TargetPriority; label: string }[] = [
  { id: 'first', label: 'Primeiro' },
  { id: 'last', label: 'Último' },
  { id: 'strong', label: 'Mais forte' },
  { id: 'close', label: 'Mais próximo' },
];

export function TowerPanel({ snap, ctl }: { snap: BattleSnapshot; ctl: GameController }) {
  const t = snap.tower!;
  const def = TOWERS[t.id];
  const [confirmSell, setConfirmSell] = useState(false);
  useEffect(() => setConfirmSell(false), [t.uid]);
  const nextStats = t.nextCost !== null ? def.tiers[t.tier + 1].stats : undefined;
  const isBarracks = def.style === 'barracks';
  const isAura = def.style === 'aura';
  return (
    <div className="bottom-sheet tower-panel">
      <div className="sheet-head">
        <img className="tp-icon" src={towerIconUrl(t.id, t.tier, t.spec)} alt="" />
        <div className="tp-title">
          <strong>{t.stageName}</strong>
          <span>
            {def.name} · {t.spec >= 0 ? 'Especialização' : `Nível ${t.tier + 1}/4`}
          </span>
        </div>
        <div className="tp-kills" title="Abates / dano causado">
          <Icon name="skull" size={16} /> {t.kills}
          <Icon name="swords" size={16} /> {t.damageDealt.toLocaleString('pt-BR')}
        </div>
        <button className="icon-btn" aria-label="Fechar" onClick={() => ctl.select(null)}>
          <Icon name="close" size={20} />
        </button>
      </div>
      {t.disabled > 0 && <div className="tp-disabled">Desativada por {Math.ceil(t.disabled)}s</div>}
      <div className="tp-body">
        <div className="tp-col">
          <StatTable stats={t.stats} next={nextStats} />
          {(t.aura.damageMult > 0 || t.aura.rateMult > 0) && !isAura && (
            <div className="tp-aura">
              <Icon name="star" size={16} /> Fortalecida pelo Obelisco: +{pct(t.aura.damageMult)} dano
            </div>
          )}
          {!isBarracks && !isAura && (
            <div className="priority-row">
              <Icon name="target" size={18} />
              {PRIORITIES.map((p) => (
                <button key={p.id} className={'chip-btn' + (t.priority === p.id ? ' on' : '')} onClick={() => ctl.setPriority(p.id)}>
                  {p.label}
                </button>
              ))}
            </div>
          )}
        </div>
        <div className="tp-actions">
          {t.nextCost !== null && (
            <Button variant="gold" icon="upgrade" disabled={snap.gold < t.nextCost} onClick={() => ctl.upgrade()}>
              {def.tiers[t.tier + 1].name}
              <small>
                <Icon name="coin" size={14} /> {t.nextCost}
              </small>
            </Button>
          )}
          {t.nextCost !== null && <p className="tp-next">{def.tiers[t.tier + 1].description}</p>}
          {t.specCosts && (
            <div className="spec-choice">
              {def.specs.map((s, i) => (
                <button key={s.name} className="spec-card" disabled={snap.gold < s.cost} onClick={() => ctl.upgrade(i as 0 | 1)}>
                  <img src={towerIconUrl(t.id, 3, i)} alt="" />
                  <strong>{s.name}</strong>
                  <span className="cost">
                    <Icon name="coin" size={14} /> {s.cost}
                  </span>
                  <p>{s.description}</p>
                </button>
              ))}
            </div>
          )}
          {t.spec >= 0 && <p className="tp-next">{def.specs[t.spec].description}</p>}
          <div className="tp-row">
            {isBarracks && (
              <Button icon="flag" onClick={() => ctl.beginRally()}>
                Reunir
              </Button>
            )}
            <Button
              variant={confirmSell ? 'danger' : 'dark'}
              icon="sell"
              onClick={() => {
                if (confirmSell) ctl.sell();
                else setConfirmSell(true);
              }}
            >
              {confirmSell ? 'Confirmar' : 'Vender'} <small>+{t.sellValue}</small>
            </Button>
          </div>
        </div>
      </div>
    </div>
  );
}
