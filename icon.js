// 生成 1024x1024 应用图标（纯 Node，无依赖）-> PNG
const zlib = require('zlib'), fs = require('fs');
const S = 1024, buf = Buffer.alloc(S * S * 3);
function px(x, y, c) { if (x < 0 || y < 0 || x >= S || y >= S) return; const i = (y * S + x) * 3; buf[i] = c[0]; buf[i + 1] = c[1]; buf[i + 2] = c[2]; }
function lerp(a, b, t) { return a + (b - a) * t; }
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
  const t = y / S;
  let r = lerp(26, 12, t), g = lerp(54, 20, t), b = lerp(34, 26, t);
  const d = Math.hypot(x - S * 0.5, y - S * 0.42) / (S * 0.62);
  const glow = Math.max(0, 1 - d);
  r += glow * 66; g += glow * 40; b += glow * 8;
  px(x, y, [r | 0, g | 0, b | 0]);
}
const cx = S * 0.5, cy = S * 0.52, R = S * 0.20;
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
  const dx = x - cx, dy = y - cy;
  const dist = Math.hypot(dx, dy);
  if (dist < R) {
    const sh = Math.max(0.35, 1 - dist / R * 0.55);
    const stripe = Math.sin((dx * 0.9 + dy * 0.4) / 22) * 0.5 + 0.5;
    px(x, y, [255 * sh * (0.75 + stripe * 0.25), 210 * sh * (0.6 + stripe * 0.4), 90 * sh * (0.5 + stripe * 0.5)].map(v => Math.min(255, v | 0)));
    if (Math.hypot(dx + R * 0.35, dy + R * 0.4) < R * 0.28) px(x, y, [255, 250, 220]);
  }
  for (const s of [-1, 1]) {
    const w = R * 0.62, h = R * 0.55;
    if (Math.abs(dx) > R * 0.98 && Math.abs(dx) < R + w && Math.abs(dy) < h * (1 - (Math.abs(dx) - R) / w)) {
      const sh = 0.75 - Math.abs(dy) / h * 0.35;
      px(x, y, [240 * sh | 0, 120 * sh | 0, 150 * sh | 0]);
    }
  }
}
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
  const i = (y * S + x) * 3, r = buf[i], g = buf[i + 1], b = buf[i + 2];
  const v = Math.hypot(x - S * 0.5, y - S * 0.5) / (S * 0.5);
  if (v > 1) { px(x, y, [6, 10, 8]); continue; }
  const edge = Math.min(1, (1 - v) * S * 0.02);
  if (edge < 1) px(x, y, [(r * edge + 6 * (1 - edge)) | 0, (g * edge + 10 * (1 - edge)) | 0, (b * edge + 8 * (1 - edge)) | 0]);
}
let T = null;
function crc32(b) { if (!T) { T = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; T[n] = c >>> 0; } } let c = 0xFFFFFFFF; for (const x of b) c = T[(c ^ x) & 0xFF] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td) >>> 0);
  return Buffer.concat([len, td, crc]);
}
const raw = Buffer.alloc(S * (S * 3 + 1));
for (let y = 0; y < S; y++) { raw[y * (S * 3 + 1)] = 0; buf.copy(raw, y * (S * 3 + 1) + 1, y * S * 3, (y + 1) * S * 3); }
const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(S, 0); ihdr.writeUInt32BE(S, 4); ihdr[8] = 8; ihdr[9] = 2;
const png = Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
fs.mkdirSync('www/icons', { recursive: true });
fs.writeFileSync('www/icons/app-icon.png', png);

// 同一张图也用作 AppIcon 与 Splash，避免仓库里塞二进制
const sets = [
  'ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png',
  'ios/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732.png',
  'ios/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732-1.png',
  'ios/App/App/Assets.xcassets/Splash.imageset/splash-2732x2732-2.png',
];
for (const p of sets) {
  try { fs.mkdirSync(require('path').dirname(p), { recursive: true }); fs.writeFileSync(p, png); } catch (e) { console.log('skip', p, e.message); }
}
console.log('icon ok', png.length, 'targets', sets.length + 1);
