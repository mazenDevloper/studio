// ⚡ DriveCast TV's shared fetch (/x?u=): the day's matches (winwin) and Stremio addons' manifests and catalogs, read once per
// edge for every TV instead of each TV asking the source itself — one small cached answer, near the TV, and the sources see
// one reader, not a thousand. Only those kinds of link (not an open proxy); a failed read is not cached.
const TTL = [[/^https:\/\/www\.winwin\.com\/api\/component_data\//, 20], [/\/manifest\.json$/, 600], [/\/catalog\/[^?#]+\.json$/, 60]];
export async function xcache(req, ctx, u) {
  const CH = { 'content-type': 'application/json; charset=utf-8', 'access-control-allow-origin': '*' };
  let t; try { t = new URL(u.searchParams.get('u') || ''); } catch (e) { return new Response('', { status: 400, headers: CH }); }
  const ttl = t.protocol === 'https:' || t.protocol === 'http:' ? (TTL.find(([r]) => r.test(t.href.split('?')[0]) || r.test(t.href)) || [])[1] : 0;
  const h = t.hostname;
  if (!ttl || h === 'localhost' || /^(127\.|10\.|192\.168\.|169\.254\.|172\.(1[6-9]|2\d|3[01])\.|0\.)/.test(h) || h.includes(':') || h.endsWith('.local')) return new Response('', { status: 403, headers: CH });
  const cache = caches.default, key = new Request('https://x.cache/' + encodeURIComponent(t.href));
  const hit = await cache.match(key); if (hit) return hit;
  const r = await fetch(t.href, { headers: { 'user-agent': 'Mozilla/5.0 (Linux; Android 11) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120 Safari/537.36', accept: 'application/json' }, redirect: 'follow', cf: { cacheTtl: ttl } }).catch(() => null);
  const body = r && r.ok ? await r.text() : '';
  if (!body || body.length > 4e6 || !/^\s*[[{]/.test(body)) return new Response('', { status: 502, headers: CH });   // JSON only; nothing cached
  const res = new Response(body, { headers: { ...CH, 'cache-control': `public, max-age=${ttl}`, 'x-dctv': '1' } });
  ctx.waitUntil(cache.put(key, res.clone()));
  return res;
}
