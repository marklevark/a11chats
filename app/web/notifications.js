// Zeigt die Meldungen der Web-App und reicht Klicks darauf weiter. Nur so gibt es Knöpfe wie „Antworten“,
// und Chrome auf Android zeigt Meldungen gar nicht anders. Seiten und Dateien lädt weiter der Browser selbst.
// Nimmt außerdem an, was andere Apps mit der installierten Web-App teilen.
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

// Geteiltes schickt das System an die Adresse „share“ aus manifest.json. Es bleibt hier im Arbeitsspeicher,
// bis die Seite es abholt, und geht weder an den Server noch auf die Platte.
self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'POST' || e.request.url !== new URL('share', self.registration.scope).href) return;
  e.respondWith((async () => {
    try {
      const form = await e.request.formData();
      const field = (name) => String(form.get(name) ?? '').trim();
      const text = field('text'), url = field('url');
      const parts = [text, text.includes(url) ? '' : url].filter((s) => s);
      waiting = { shared: parts.join('\n') || field('title'), files: form.getAll('files').filter((f) => f instanceof File && f.name) };
    } catch {
      // Dann öffnet sich nur die App.
    }
    return Response.redirect('./', 303);
  })());
});

// Eine gerade geöffnete Seite holt ab, weshalb sie geöffnet wurde.
self.addEventListener('message', (e) => {
  if (e.data !== 'ready' || !waiting) return;
  e.source.postMessage(waiting);
  waiting = null;
});
