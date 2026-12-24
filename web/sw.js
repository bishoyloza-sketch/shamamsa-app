// تشغيل البرنامج من غير نت: السيرفر الأول دايمًا، ولو النت مقطوع أو بطيء بنفتح آخر نسخة محفوظة.
const CACHE = 'shamamsa-v1';
const SLOW_MS = 6000;

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

// 'server' = ملفات البرنامج، 'fixed' = مكتبات وخطوط بعنوان ثابت لكل إصدار، null = مانلمسهاش (قاعدة البيانات والدخول)
function kindOf(url) {
  const u = new URL(url);
  if (u.origin === self.location.origin) {
    if (u.pathname.startsWith('/__/') || u.pathname === '/stamp.txt' || u.pathname === '/sw.js') return null;
    return 'server';
  }
  if (u.hostname === 'fonts.gstatic.com') return 'fixed';
  if (u.hostname === 'www.gstatic.com' && u.pathname.startsWith('/firebasejs/')) return 'fixed';
  return null;
}

function keyOf(url) {
  const u = new URL(url);
  return u.origin === self.location.origin ? u.origin + u.pathname : u.href;
}

async function fetchAndSave(req, key) {
  const res = await fetch(req);
  if (res.ok) await (await caches.open(CACHE)).put(key, res.clone());
  return res;
}

async function serverFirst(e, key) {
  const net = fetchAndSave(e.request, key);
  e.waitUntil(net.catch(() => {}));
  const saved = await (await caches.open(CACHE)).match(key);
  if (!saved) return net;
  const slow = new Promise((ok) => setTimeout(() => ok(saved), SLOW_MS));
  return Promise.race([net.catch(() => saved), slow]);
}

self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || e.request.headers.has('range')) return;
  const kind = kindOf(e.request.url);
  if (!kind) return;
  const key = keyOf(e.request.url);
  if (kind === 'server') {
    e.respondWith(serverFirst(e, key));
  } else {
    e.respondWith(caches.open(CACHE).then((c) => c.match(key)).then((r) => r || fetchAndSave(e.request, key)));
  }
});

// أول مرة البرنامج بيفتح، الصفحة بتبعت الملفات اللي حمّلتها علشان نحفظها
self.addEventListener('message', (e) => {
  if (!e.data || !Array.isArray(e.data.save)) return;
  e.waitUntil((async () => {
    const c = await caches.open(CACHE);
    for (const raw of new Set(e.data.save)) {
      try {
        const url = new URL(raw, self.location.origin).href;
        if (!kindOf(url)) continue;
        const key = keyOf(url);
        if (await c.match(key)) continue;
        const res = await fetch(url, { mode: 'cors', credentials: 'omit' });
        if (res.ok) await c.put(key, res);
      } catch (_) {}
    }
  })());
});
