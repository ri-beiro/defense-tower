import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.aetherguard.bastiao',
  appName: 'Aetherguard',
  webDir: 'dist',
  backgroundColor: '#0c0a14',
  android: {
    backgroundColor: '#0c0a14',
    allowMixedContent: false,
  },
};

export default config;
