const V='mata-v5';
const FILES=['./','index.html','manifest.webmanifest','icon-192.png','icon-512.png',
  'rpn/','rpn/index.html','rpn/manifest.webmanifest','rpn/icon-192.png','rpn/icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(FILES)));self.skipWaiting()});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==V).map(k=>caches.delete(k)))));self.clients.claim()});
// Netværk først (så nye versioner kommer med), cache hvis offline
self.addEventListener('fetch',e=>{if(e.request.method!=='GET')return;
  e.respondWith(fetch(e.request).then(r=>{const c=r.clone();caches.open(V).then(ca=>ca.put(e.request,c));return r}).catch(()=>caches.match(e.request,{ignoreSearch:true})))});
