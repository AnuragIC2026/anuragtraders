// Minimal service worker so phones can install the app. It caches nothing:
// every request goes to the network, so staff always get the latest version.
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', e => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', () => {});
