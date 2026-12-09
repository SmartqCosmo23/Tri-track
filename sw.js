/* Tri-track service worker: the app opens with no connection.
   The page is fetched fresh when online (so updates arrive) and served from the cache when offline.
   Food lookups (Open Food Facts, USDA) always go to the network and are never cached here. */
var CACHE='tritrack-v4';
var SHELL=['./','index.html','manifest.webmanifest','apple-touch-icon.png','icons/icon-192.png','icons/icon-512.png',
  'fonts/dm-sans-latin-400-normal.woff2','fonts/dm-sans-latin-500-normal.woff2','fonts/dm-sans-latin-600-normal.woff2','fonts/dm-sans-latin-700-normal.woff2','fonts/fraunces-latin-opsz-normal.woff2',
  'fonts/barlow-condensed-latin-500-normal.woff2','fonts/barlow-condensed-latin-600-normal.woff2','fonts/barlow-latin-400-normal.woff2','fonts/barlow-latin-500-normal.woff2','fonts/barlow-latin-600-normal.woff2','fonts/ibm-plex-mono-latin-400-normal.woff2','fonts/ibm-plex-mono-latin-500-normal.woff2','fonts/instrument-sans-latin-variable-normal.woff2','fonts/newsreader-latin-variable-normal.woff2'];
self.addEventListener('install',function(e){
  e.waitUntil(caches.open(CACHE).then(function(c){return c.addAll(SHELL)}).then(function(){return self.skipWaiting()}));
});
self.addEventListener('activate',function(e){
  e.waitUntil(caches.keys().then(function(ks){return Promise.all(ks.filter(function(k){return k!==CACHE}).map(function(k){return caches.delete(k)}))}).then(function(){return self.clients.claim()}));
});
self.addEventListener('fetch',function(e){
  var r=e.request;if(r.method!=='GET')return;
  var u=new URL(r.url);if(u.origin!==self.location.origin)return;
  if(r.mode==='navigate'||/\/(index\.html)?$/.test(u.pathname)){
    /* network first with a short timeout, cache fallback */
    e.respondWith(new Promise(function(res){
      var done=false,fromCache=function(){caches.match('index.html').then(function(m){if(!done){done=true;res(m||Response.error())}})};
      var t=setTimeout(fromCache,3500);
      fetch(r).then(function(n){
        if(n&&n.ok){var cp=n.clone();caches.open(CACHE).then(function(c){c.put('index.html',cp)})}
        clearTimeout(t);if(!done){done=true;res(n)}
      }).catch(function(){clearTimeout(t);fromCache()});
    }));
    return;
  }
  e.respondWith(caches.match(r).then(function(m){return m||fetch(r).then(function(n){
    if(n&&n.ok){var cp=n.clone();caches.open(CACHE).then(function(c){c.put(r,cp)})}return n})}));
});
