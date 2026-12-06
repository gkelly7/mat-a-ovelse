const V='mata-v12';
const FILES=['./','index.html','manifest.webmanifest','icon-192.png','icon-512.png',
  'rpn/','rpn/index.html','rpn/manifest.webmanifest','rpn/icon-192.png','rpn/icon-512.png'];
self.addEventListener('install',e=>{e.waitUntil(caches.open(V).then(c=>c.addAll(FILES.map(f=>new Request(f,{cache:'reload'})))));self.skipWaiting()});
self.addEventListener('activate',e=>{e.waitUntil(caches.keys().then(ks=>Promise.all(ks.filter(k=>k!==V).map(k=>caches.delete(k)))));self.clients.claim()});
// Netværk først og altid spørg serveren (no-cache = billig 304 med ETag), så nye versioner kommer med med det samme.
// Uden net: brug cachen.
self.addEventListener('fetch',e=>{if(e.request.method!=='GET')return;
  const req=e.request.mode==='navigate'?new Request(e.request.url,{cache:'no-cache',credentials:'same-origin'}):new Request(e.request,{cache:'no-cache'});
  e.respondWith(fetch(req).then(r=>{if(r.ok){const c=r.clone();caches.open(V).then(ca=>ca.put(e.request,c))}return r})
    .catch(()=>caches.match(e.request,{ignoreSearch:true})))});
