// Service worker cua ban iPhone (PWA). Hai viec:
//
// 1. Them COOP/COEP vao moi phan hoi de trang thanh crossOriginIsolated, vi Pikafish
//    WebAssembly chay pthread tren SharedArrayBuffer. GitHub Pages khong cho dat header
//    nen phai lam o day (cung y tuong voi coi-serviceworker, viet lai cho gon).
// 2. Chay offline: cache-first cho moi file cung origin. Engine (wasm + NNUE ~50MB) o
//    cache rieng theo phien ban engine, de cap nhat giao dien khong bat tai lai NNUE.
//
// b85e78d220f2 / 7e6204084beb duoc vite.config.js thay luc build.

const APP_CACHE = 'cothe-app-b85e78d220f2'
const ENGINE_CACHE = 'cothe-engine-7e6204084beb'

self.addEventListener('install', () => self.skipWaiting())

self.addEventListener('activate', (e) => {
  e.waitUntil(
    (async () => {
      for (const key of await caches.keys()) {
        if (key !== APP_CACHE && key !== ENGINE_CACHE) await caches.delete(key)
      }
      await self.clients.claim()
    })(),
  )
})

function isolate(res) {
  // phan hoi opaque / loi mang: tra nguyen, khong sua duoc header
  if (!res || res.status === 0 || res.type === 'opaque') return res
  const headers = new Headers(res.headers)
  headers.set('Cross-Origin-Embedder-Policy', 'require-corp')
  headers.set('Cross-Origin-Opener-Policy', 'same-origin')
  headers.set('Cross-Origin-Resource-Policy', 'same-origin')
  return new Response(res.body, { status: res.status, statusText: res.statusText, headers })
}

self.addEventListener('fetch', (e) => {
  const req = e.request
  const url = new URL(req.url)
  if (req.method !== 'GET' || url.origin !== self.location.origin) return

  const cacheName = url.pathname.includes('/engine/') ? ENGINE_CACHE : APP_CACHE
  // Trang chinh luon tra index.html (bo query/hash) de mo offline tu man hinh chinh
  const key = req.mode === 'navigate' ? new URL('./', self.registration.scope).href : req

  e.respondWith(
    (async () => {
      const cache = await caches.open(cacheName)
      const hit = await cache.match(key, { ignoreSearch: req.mode === 'navigate' })
      if (hit) return isolate(hit)
      const res = await fetch(req)
      if (res.ok && res.type === 'basic') await cache.put(key, res.clone())
      return isolate(res)
    })(),
  )
})
