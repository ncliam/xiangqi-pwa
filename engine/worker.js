// Web Worker chay Pikafish WebAssembly cho ban iPhone (PWA).
// Trang gui tung dong UCI qua postMessage; worker tra lai cac dong Pikafish in ra,
// gom theo lo de do ton postMessage khi dang tim nuoc (info depth ... lien tuc).
//
// File NNUE (~50MB) duoc tai roi ghi vao FS cua Emscripten truoc khi main() chay,
// vi Pikafish tu nap "pikafish.nnue" o thu muc lam viec (/), giong ban Android.

// Emscripten tao pthread bang chinh URL cua worker nay (ten "em-pthread"). Khi do
// pikafish.js tu khoi dong o che do pthread; phan duoi chi danh cho worker chinh.
importScripts('pikafish.js')
const inPthread = self.name === 'em-pthread'

let mod = null
const pending = []
let batch = []
let timer = null

function out(line) {
  batch.push(line)
  timer ??= setTimeout(() => {
    postMessage(batch.join('\n'))
    batch = []
    timer = null
  }, 30)
}

const send = (line) => mod.ccall('cothe_push', null, ['string'], [line])

if (!inPthread) onmessage = (e) => (mod ? send(e.data) : pending.push(e.data))

async function start() {
  const res = await fetch('pikafish.nnue')
  if (!res.ok) throw new Error(`tai pikafish.nnue that bai: HTTP ${res.status}`)
  const total = Number(res.headers.get('content-length')) || 0
  const reader = res.body.getReader()
  const chunks = []
  let got = 0
  let lastPct = -1
  for (;;) {
    const { done, value } = await reader.read()
    if (done) break
    chunks.push(value)
    got += value.length
    const pct = total ? Math.floor((got * 100) / total) : -1
    if (pct !== lastPct && pct % 5 === 0) {
      lastPct = pct
      postMessage(`info string cothe-load ${pct}`)
    }
  }
  const net = new Uint8Array(got)
  let off = 0
  for (const c of chunks) {
    net.set(c, off)
    off += c.length
  }

  mod = await createPikafish({
    preRun: [(m) => m.FS.writeFile('/pikafish.nnue', net)],
    print: out,
    printErr: out,
  })
  for (const line of pending.splice(0)) send(line)
}

if (!inPthread) start().catch((err) => postMessage(`info string ERROR: ${err.message || err}`))
