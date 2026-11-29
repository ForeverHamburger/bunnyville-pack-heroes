// Lightweight Engine-Caching Service Worker for Bunnyville Pack Heroes!
// Permanently caches immutable Godot 4.3 runtime files (index.wasm + index.js + audio worklet)
// so repeat visits skip ~8.5 MB of engine downloads and boot in ~1 second!
// Game content (index.html + index.pck) stays network-first so updates land immediately.
const ENGINE_CACHE = 'bunnyville-godot43-engine-v2';

self.addEventListener('install', () => {
	self.skipWaiting();
});

self.addEventListener('activate', (event) => {
	event.waitUntil(
		caches.keys().then((keys) =>
			Promise.all(keys.filter((k) => k !== ENGINE_CACHE).map((k) => caches.delete(k)))
		).then(() => self.clients.claim())
	);
});

self.addEventListener('fetch', (event) => {
	if (event.request.method !== 'GET') return;
	const url = new URL(event.request.url);
	const p = url.pathname;
	if (p.endsWith('/index.wasm') || p.endsWith('/index.js') || p.endsWith('/index.audio.worklet.js')) {
		event.respondWith(
			caches.open(ENGINE_CACHE).then((cache) =>
				cache.match(event.request).then((cached) => {
					if (cached) return cached;
					return fetch(event.request).then((resp) => {
						if (resp && resp.ok) {
							cache.put(event.request, resp.clone());
						}
						return resp;
					});
				})
			)
		);
	}
});
