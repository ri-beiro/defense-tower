import { useSyncExternalStore } from 'react';
import { SaveStore, type SaveData } from '../game/persistence/save';
import type { BattleSnapshot, GameController } from '../game/bridge/GameController';

export const saveStore = new SaveStore();

export function useSave(): SaveData {
  return useSyncExternalStore(
    (cb) => saveStore.subscribe(cb),
    () => saveStore.get(),
  );
}

export function useSnapshot(ctl: GameController): BattleSnapshot {
  return useSyncExternalStore(
    (cb) => ctl.subscribe(cb),
    () => ctl.snapshot(),
  );
}

export type Screen =
  | { name: 'loading' }
  | { name: 'menu' }
  | { name: 'world'; survival: boolean }
  | { name: 'battle'; mapId: string; survival: boolean; nonce: number }
  | { name: 'encyclopedia' }
  | { name: 'achievements' }
  | { name: 'upgrades' };
