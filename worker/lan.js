// 🔗 DriveCast TV's «one link» (/lan): each TV posts its home-network address {ip, name, id} every few minutes; a phone on the SAME
// home network (same public address as seen here) reads the list back and opens the TV's own remote. Entries live 2 days.
// Only private 192.168 / 10 / 172.16-31 addresses are accepted, and the list is filed under a hash of the caller's public address.
const H = { 'content-type': 'application/json; charset=utf-8', 'access-control-allow-origin': '*', 'cache-control': 'no-store' };
const PRIV = /^(192\.168\.\d{1,3}\.\d{1,3}|10\.\d{1,3}\.\d{1,3}\.\d{1,3}|172\.(1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})$/;
async function key(req) {
  let ip = req.headers.get('cf-connecting-ip') || '0';
  if (ip.includes(':')) ip = 'v6:' + ip.split(':').slice(0, 4).join(':');   // IPv6: the home's /64 (its devices rotate temporary addresses inside it)
  const d = await crypto.subtle.digest('SHA-256', new TextEncoder().encode('lan:' + ip));
  return 'lan:' + [...new Uint8Array(d)].slice(0, 12).map(b => b.toString(16).padStart(2, '0')).join('');
}
// each TV its own entry (lan:<home>:<tv>): TVs posting at the same moment no longer overwrite each other's line of one shared list
// (the TX went missing that way); the old shared list is still read until it expires
export async function lan(req, env) {
  const k = await key(req), now = Date.now();
  if (req.method === 'POST') {
    let b = {}; try { b = await req.json(); } catch (e) { }
    const ip = String(b.ip || ''), id = String(b.id || '').slice(0, 40), name = String(b.name || ip).slice(0, 40);
    if (!PRIV.test(ip)) return new Response(JSON.stringify({ ok: false }), { status: 400, headers: H });
    await env.PUSH.put(k + ':' + (id || ip), JSON.stringify({ ip, id, name, t: now }), { expirationTtl: 172800 });
    // 🔗 a home reached over IPv4 and IPv6 (the TX went out over IPv6, the others over IPv4): a TV that reports both ways (it
    // reports once forced over IPv4, once as it likes) ties the IPv6 home to the IPv4 one, so a phone on either sees every TV
    const v6 = (req.headers.get('cf-connecting-ip') || '').includes(':');
    if (id && !v6) await env.PUSH.put('lanid:' + id, k, { expirationTtl: 172800 });
    if (id && v6) { const k4 = await env.PUSH.get('lanid:' + id); if (k4) await env.PUSH.put('lanlink:' + k, k4, { expirationTtl: 172800 }); }
    return new Response(JSON.stringify({ ok: true }), { headers: H });
  }
  const k4 = (req.headers.get('cf-connecting-ip') || '').includes(':') ? await env.PUSH.get('lanlink:' + k) : null;
  const names = [...new Set([...(await env.PUSH.list({ prefix: k + ':', limit: 20 })).keys, ...(k4 ? (await env.PUSH.list({ prefix: k4 + ':', limit: 20 })).keys : [])].map(x => x.name))];
  let l = (await Promise.all(names.map(n => env.PUSH.get(n).then(v => { try { return JSON.parse(v); } catch (e) { return null; } })))).filter(Boolean);
  try { for (const x of JSON.parse(await env.PUSH.get(k) || '[]')) if (x && now - x.t < 172800000 && !l.some(y => (x.id && y.id === x.id) || y.ip === x.ip)) l.push(x); } catch (e) { }
  // one address, one TV: the newest report wins when two TVs ever claimed the same address
  l = l.sort((a, b) => b.t - a.t).filter((x, i, a) => a.findIndex(y => y.ip === x.ip) === i);
  return new Response(JSON.stringify(l.map(x => ({ ip: x.ip, id: x.id, name: x.name }))), { headers: H });
}
