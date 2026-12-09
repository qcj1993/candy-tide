// 糖果暗潮 · 联机房间服务器（零依赖，Node 16+）
// 用法: node room-server.js [端口]   默认 8573
// 同时是网页版入口: 浏览器打开 http://主机IP:8573 也能进房玩
// 部署到 NAS / DDNS 域名均可：客户端里填 域名:端口 即可，不限局域网
'use strict';
const http = require('http'), fs = require('fs'), path = require('path'), crypto = require('crypto');
const PORT = +(process.argv[2] || 8573);
const ROOT = path.join(__dirname, 'www');
const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.png': 'image/png', '.json': 'application/json', '.svg': 'image/svg+xml', '.ico': 'image/x-icon' };

/* ---------- WebSocket (RFC6455 最小实现，够本游戏用) ---------- */
const GUID = '258EAFA5-E914-47DA-95CA-C5AB0DC85B11';
function wsFrame(str) {
  const p = Buffer.from(str); let h;
  if (p.length < 126) h = Buffer.from([0x81, p.length]);
  else if (p.length < 65536) { h = Buffer.alloc(4); h[0] = 0x81; h[1] = 126; h.writeUInt16BE(p.length, 2); }
  else { h = Buffer.alloc(10); h[0] = 0x81; h[1] = 127; h.writeBigUInt64BE(BigInt(p.length), 2); }
  return Buffer.concat([h, p]);
}
function attachWS(sock) {
  sock.setNoDelay(true);
  let buf = Buffer.alloc(0); let dead = false;
  const c = { sock, alive: true, send(o) { if (!dead && sock.writable) sock.write(wsFrame(typeof o === 'string' ? o : JSON.stringify(o))); } };
  const hb = setInterval(() => { if (dead) return; try { sock.write(Buffer.from([0x89, 0x00])); } catch (e) { } }, 25000);
  sock.on('data', d => {
    buf = Buffer.concat([buf, d]);
    for (;;) {
      if (buf.length < 2) break;
      const op = buf[0] & 15, masked = buf[1] & 0x80; let len = buf[1] & 127, off = 2;
      if (len === 126) { if (buf.length < 4) break; len = buf.readUInt16BE(2); off = 4; }
      else if (len === 127) { if (buf.length < 10) break; len = Number(buf.readBigUInt64BE(2)); off = 10; }
      let mask = null;
      if (masked) { if (buf.length < off + 4) break; mask = buf.slice(off, off + 4); off += 4; }
      if (buf.length < off + len) break;
      let pay = buf.slice(off, off + len); buf = buf.slice(off + len);
      if (mask) { const u = Buffer.from(pay); for (let i = 0; i < u.length; i++) u[i] ^= mask[i & 3]; pay = u; }
      if (op === 8) { close(); return; }
      if (op === 9) { try { sock.write(Buffer.concat([Buffer.from([0x8a, pay.length]), pay])); } catch (e) { } continue; }
      if (op === 10) continue;
      if (op === 1 && c.onmsg) { try { c.onmsg(JSON.parse(pay.toString('utf8'))); } catch (e) { } }
    }
  });
  function close() { if (dead) return; dead = true; clearInterval(hb); try { sock.destroy(); } catch (e) { } if (c.onclose) c.onclose(); }
  sock.on('error', close); sock.on('close', close); sock.on('end', close);
  return c;
}

/* ---------- 房间（最多 2 人一房，纯中继不模拟） ---------- */
const rooms = new Map(); // code -> {players:[c|null, c|null]}
function roomAdd(code, c) {
  code = String(code || '').toUpperCase().replace(/[^A-Z0-9]/g, '').slice(0, 6);
  if (code.length < 3) return { err: '房间号至少 3 位字母数字' };
  let r = rooms.get(code);
  if (!r) { r = { players: [null, null] }; rooms.set(code, r); }
  const slot = r.players[0] ? (r.players[1] ? -1 : 1) : 0;
  if (slot < 0) return { err: '房间已满（最多 2 人）' };
  r.players[slot] = c; c.room = code; c.slot = slot;
  return { code, slot };
}
function relay(c, msg) {
  const r = rooms.get(c.room); if (!r) return;
  const other = r.players[c.slot === 0 ? 1 : 0];
  if (other && other.alive) other.send(Object.assign({ from: c.slot }, msg));
}
function drop(c) {
  const r = rooms.get(c.room); if (!r) return;
  r.players[c.slot] = null;
  const other = r.players[c.slot === 0 ? 1 : 0];
  if (other && other.alive) other.send({ t: 'peerleft' });
  if (!r.players[0] && !r.players[1]) rooms.delete(c.room);
}

/* ---------- HTTP：静态托管 www/ + 健康检查 ---------- */
const server = http.createServer((req, res) => {
  if (req.url === '/healthz') { res.end('ok ' + rooms.size); return; }
  let p = decodeURIComponent((req.url || '/').split('?')[0]);
  if (p === '/') p = '/index.html';
  const f = path.normalize(path.join(ROOT, p));
  if (f.indexOf(ROOT) !== 0) { res.statusCode = 403; res.end(); return; }
  fs.readFile(f, (e, d) => {
    if (e) { res.statusCode = 404; res.end('not found'); return; }
    res.setHeader('Content-Type', MIME[path.extname(f)] || 'application/octet-stream');
    res.setHeader('Cache-Control', 'no-store');
    res.end(d);
  });
});

/* ---------- WebSocket 握手 + 消息循环 ---------- */
server.on('upgrade', (req, sock) => {
  if (!/^\/ws\b/.test(req.url || '') || req.headers.upgrade !== 'websocket') { sock.destroy(); return; }
  const key = req.headers['sec-websocket-key'];
  if (!key) { sock.destroy(); return; }
  const accept = crypto.createHash('sha1').update(key + GUID).digest('base64');
  sock.write('HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ' + accept + '\r\n\r\n');
  const c = attachWS(sock);
  c.onmsg = m => {
    if (!m || typeof m !== 'object') return;
    if (m.t === 'join' && !c.room) {
      const r = roomAdd(m.code, c);
      if (r.err) { c.send({ t: 'joined', err: r.err }); return; }
      c.send({ t: 'joined', code: r.code, slot: r.slot });
      const other = rooms.get(r.code).players[r.slot === 0 ? 1 : 0];
      if (other && other.alive) other.send({ t: 'peer' });
      console.log(new Date().toISOString().slice(11, 19), 'join', r.code, 'slot', r.slot);
    } else if (c.room) relay(c, m);
  };
  c.onclose = () => drop(c);
});

server.listen(PORT, '0.0.0.0', () => {
  console.log('糖果暗潮房间服务器已启动');
  console.log('  网页版:   http://本机IP:' + PORT);
  console.log('  联机地址: 本机IP 或 DDNS域名:' + PORT);
  console.log('  两台设备填同一地址 + 同一房间号即可组队');
});
