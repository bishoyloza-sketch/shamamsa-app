// تشغيل البرنامج من غير نت: السيرفر الأول دايمًا، ولو النت مقطوع أو بطيء بنفتح آخر نسخة محفوظة.
const CACHE = 'shamamsa-v1';
const SLOW_MS = 2500;
// لو ملف واحد اتأخر، باقي الملفات بتتفتح من المحفوظ على طول بدل ما كل ملف يستنى لوحده (كانت بتسيب الشاشة فاضية)
const SLOW_FOR_MS = 30000;
let slowUntil = 0;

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

// الحفظ بيتم في الخلفية: لو فشل (الذاكرة مليانة مثلًا) البرنامج يفتح عادي
async function fetchAndSave(e, key) {
  const res = await fetch(e.request);
  if (res.ok) {
    const copy = res.clone();
    e.waitUntil(caches.open(CACHE).then((c) => c.put(key, copy)).catch(() => {}));
  }
  return res;
}

async function savedCopy(key) {
  try {
    return await (await caches.open(CACHE)).match(key);
  } catch (_) {
    return undefined;
  }
}

async function serverFirst(e, key) {
  const saved = await savedCopy(key);
  if (!saved) return fetchAndSave(e, key);
  if (Date.now() < slowUntil) return saved;
  const useSaved = () => {
    slowUntil = Date.now() + SLOW_FOR_MS;
    return saved;
  };
  let timer;
  const slow = new Promise((ok) => { timer = setTimeout(() => ok(null), SLOW_MS); });
  const net = fetchAndSave(e, key).catch(() => null);
  e.waitUntil(net);
  const res = await Promise.race([net, slow]);
  clearTimeout(timer);
  return res && res.ok ? res : useSaved();
}

self.addEventListener('fetch', (e) => {
  if (e.request.method !== 'GET' || e.request.headers.has('range')) return;
  const kind = kindOf(e.request.url);
  if (!kind) return;
  const key = keyOf(e.request.url);
  if (kind === 'server') {
    const done = serverFirst(e, key);
    e.waitUntil(done.catch(() => {}));
    e.respondWith(done);
  } else {
    e.respondWith(savedCopy(key).then((r) => r || fetchAndSave(e, key)));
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
