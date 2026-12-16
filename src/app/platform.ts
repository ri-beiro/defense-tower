import { Capacitor } from '@capacitor/core';
import { App as CapApp } from '@capacitor/app';

/** true quando roda como aplicativo Android (Capacitor). */
export const isNative = Capacitor.isNativePlatform();

/**
 * Registra o tratamento do botão "voltar" do Android. O handler devolve 'exit'
 * para fechar o app; qualquer outro retorno consome o evento.
 */
export function onBackButton(handler: () => void | 'exit') {
  if (!isNative) return () => {};
  const p = CapApp.addListener('backButton', () => {
    if (handler() === 'exit') void CapApp.exitApp();
  });
  return () => {
    void p.then((h) => h.remove());
  };
}

/** Pausa automática quando o app vai para segundo plano. */
export function onAppPause(handler: () => void) {
  const vis = () => document.hidden && handler();
  document.addEventListener('visibilitychange', vis);
  let native: Promise<{ remove: () => Promise<void> }> | null = null;
  if (isNative) native = CapApp.addListener('pause', handler);
  return () => {
    document.removeEventListener('visibilitychange', vis);
    void native?.then((h) => h.remove());
  };
}
