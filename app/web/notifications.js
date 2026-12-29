// Zeigt die Meldungen der Web-App und reicht Klicks darauf weiter. Nur so gibt es Knöpfe wie „Antworten“,
// und Chrome auf Android zeigt Meldungen gar nicht anders. Seiten und Dateien lädt weiter der Browser selbst.
let waiting = null;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const text = e.reply ?? '';
  // Ohne eigenes Eingabefeld führt „Antworten“ in den Chat.
  const action = e.action === 'reply' && !text ? '' : e.action;
  const click = { tag: e.notification.tag, action, text };
  e.waitUntil((async () => {
    const tabs = await self.clients.matchAll({ type: 'window' });
    const tab = tabs.find((t) => t.focused) ?? tabs.find((t) => t.visibilityState === 'visible') ?? tabs[0];
    if (tab) {
      tab.postMessage(click);
      if (!action) await tab.focus();
    } else {
      waiting = click;
      await self.clients.openWindow('./');
    }
  })());
});

// Eine gerade geöffnete Seite holt ab, weshalb sie geöffnet wurde.
self.addEventListener('message', (e) => {
  if (e.data !== 'ready' || !waiting) return;
  e.source.postMessage(waiting);
  waiting = null;
});
