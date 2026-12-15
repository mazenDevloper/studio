// 🔗 DriveCast TV's «one link» (/lan): each TV posts its home-network address {ip, name, id} every few minutes; a phone on the SAME
// home network (same public address as seen here) reads the list back and opens the TV's own remote. Entries live 2 days.
// Only private 192.168 / 10 / 172.16-31 addresses are accepted, and the list is filed under a hash of the caller's public address.
const H = { 'content-type': 'application/json; charset=utf-8', 'access-control-allow-origin': '*', 'cache-control': 'no-store' };
const PRIV = /^(192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})$/;
async function key(req) {
  const ip = req.headers.get('cf-connecting-ip') || '0';
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode('lan:' + ip));
  return 'lan:' + [...new Uint8Array(d)].slice(0, 12).map(b => b.toString(16).padStart(2, '0')).join('');
}
export async function lan(req, env) {
  const k = await key(req); let l = [];
  try { l = JSON.parse(await env.PUSH.get(k) || '[]'); } catch (e) { }
  const now = Date.now(); l = l.filter(x => x && now - x.t < 172800000);
  if (req.method === 'POST') {
    let b = {}; try { b = await req.json(); } catch (e) { }
    const ip = String(b.ip || ''), id = String(b.id || '').slice(0, 40), name = String(b.name || ip).slice(0, 40);
    if (!PRIV.test(ip)) return new Response(JSON.stringify({ ok: false }), { status: 400, headers: H });
    l = l.filter(x => x.ip !== ip && (!id || x.id !== id)); l.push({ ip, id, name, t: now });
    l = l.slice(-12);
    await env.PUSH.put(k, JSON.stringify(l), { expirationTtl: 172800 });
    return new Response(JSON.stringify({ ok: true }), { headers: H });
  }
  return new Response(JSON.stringify(l.map(x => ({ ip: x.ip, id: x.id, name: x.name }))), { headers: H });
}
