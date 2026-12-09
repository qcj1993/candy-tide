// 生成应用图标/开屏图（纯 Node，无依赖，无仓库二进制）
// 同一套绘制逻辑渲染任意尺寸，供 iOS AppIcon/Splash 与 Android mipmap/splash 使用
const zlib = require('zlib'), fs = require('fs'), path = require('path');

function renderIcon(S) {
  const buf = Buffer.alloc(S * S * 3);
  function px(x, y, c) { if (x < 0 || y < 0 || x >= S || y >= S) return; const i = (y * S + x) * 3; buf[i] = c[0]; buf[i + 1] = c[1]; buf[i + 2] = c[2]; }
  function lerp(a, b, t) { return a + (b - a) * t; }
  const k = S / 1024; // 相对 1024 基准缩放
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
      const stripe = Math.sin((dx * 0.9 + dy * 0.4) / (22 * k)) * 0.5 + 0.5;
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
  return buf;
}

let T = null;
function crc32(b) { if (!T) { T = []; for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xEDB88320 ^ (c >>> 1) : c >>> 1; T[n] = c >>> 0; } } let c = 0xFFFFFFFF; for (const x of b) c = T[(c ^ x) & 0xFF] ^ (c >>> 8); return (c ^ 0xFFFFFFFF) >>> 0; }
function chunk(type, data) {
  const len = Buffer.alloc(4); len.writeUInt32BE(data.length);
  const td = Buffer.concat([Buffer.from(type), data]);
  const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td) >>> 0);
  return Buffer.concat([len, td, crc]);
}
function toPNG(S, buf) {
  const raw = Buffer.alloc(S * (S * 3 + 1));
  for (let y = 0; y < S; y++) { raw[y * (S * 3 + 1)] = 0; buf.copy(raw, y * (S * 3 + 1) + 1, y * S * 3, (y + 1) * S * 3); }
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(S, 0); ihdr.writeUInt32BE(S, 4); ihdr[8] = 8; ihdr[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ihdr), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}
const cache = {};
function pngAt(S) { if (!cache[S]) cache[S] = toPNG(S, renderIcon(S)); return cache[S]; }
function write(p, data) {
  fs.mkdirSync(path.dirname(p), { recursive: true });
  fs.writeFileSync(p, data);
}

let count = 0;
function out(p, S) { write(p, pngAt(S)); count++; }

// —— 网页端图标
out('www/icons/app-icon.png', 512);

// —— iOS：AppIcon(1024) + Splash
out('ios/App/App/Assets.xcassets/AppIcon.appiconset/AppIcon-512@2x.png', 1024);
for (const n of ['splash-2732x2732.png', 'splash-2732x2732-1.png', 'splash-2732x2732-2.png'])
  out('ios/App/App/Assets.xcassets/Splash.imageset/' + n, 512);

// —— Android：各 dpi 启动图标 + 自适应前景 + 开屏图
const DPI = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
const FG  = { mdpi: 108, hdpi: 162, xhdpi: 216, xxhdpi: 324, xxxhdpi: 432 };
for (const [d, s] of Object.entries(DPI)) {
  out(`android/app/src/main/res/mipmap-${d}/ic_launcher.png`, s);
  out(`android/app/src/main/res/mipmap-${d}/ic_launcher_round.png`, s);
  out(`android/app/src/main/res/mipmap-${d}/ic_launcher_foreground.png`, FG[d]);
}
for (const d of ['drawable', 'drawable-land-hdpi', 'drawable-land-mdpi', 'drawable-land-xhdpi', 'drawable-land-xxhdpi', 'drawable-land-xxxhdpi',
                 'drawable-port-hdpi', 'drawable-port-mdpi', 'drawable-port-xhdpi', 'drawable-port-xxhdpi', 'drawable-port-xxxhdpi'])
  out(`android/app/src/main/res/${d}/splash.png`, 512);

console.log('icons ok,', count, 'files generated');
