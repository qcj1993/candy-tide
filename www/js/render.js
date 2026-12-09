(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, G = NT.G, TEAM = NT.TEAM, MAP = NT.MAP;

let cv, ctx, W = 0, H = 0, DPR = 1;
const R = NT.render = {};
R.scale = 1;

R.init = function (canvas) {
  cv = canvas; ctx = canvas.getContext('2d');
  buildDecor();
  R.resize();
  addEventListener('resize', R.resize);
};
R.resize = function () {
  // 跟随设备原生像素比（iPhone Pro Max 为 3，即 1284x2778 原生渲染），
  // 上限放宽到 3 保证 ≥1080p 清晰画面；再高会吃内存且肉眼无差别
  DPR = Math.max(1, Math.min(3, devicePixelRatio || 1));
  W = cv.clientWidth = innerWidth; H = cv.clientHeight = innerHeight;
  cv.width = W * DPR; cv.height = H * DPR;
  ctx.setTransform(DPR, 0, 0, DPR, 0, 0);
  R.scale = U.clamp(Math.min(W, H * 1.6) / C.CAM_VIEW, 0.45, 1.1);
};

function rr(x, y, w, h, r) {
  ctx.beginPath();
  ctx.moveTo(x + r, y);
  ctx.arcTo(x + w, y, x + w, y + h, r); ctx.arcTo(x + w, y + h, x, y + h, r);
  ctx.arcTo(x, y + h, x, y, r); ctx.arcTo(x, y, x + w, y, r);
  ctx.closePath();
}
function tri(x, y, r) {
  ctx.beginPath(); ctx.moveTo(x, y - r); ctx.lineTo(x - r * 0.85, y + r * 0.62); ctx.lineTo(x + r * 0.85, y + r * 0.62); ctx.closePath();
}

function w2s(x, y) {
  const s = R.scale;
  return [(x - G.cam.x) * s + W / 2, (y - G.cam.y) * s + H / 2];
}
R.world2screen = w2s;
R.screen2world = function (x, y) {
  const s = R.scale;
  return { x: (x - W / 2) / s + G.cam.x, y: (y - H / 2) / s + G.cam.y };
};

R.draw = function () {
  if (!ctx) return;
  const s = R.scale;
  ctx.save();
  if (G.shake > 0) ctx.translate(U.rand(-G.shake, G.shake) * 0.4, U.rand(-G.shake, G.shake) * 0.4);
  // 背景
  ctx.fillStyle = '#0d1410'; ctx.fillRect(-40, -40, W + 80, H + 80);
  drawGround(s);
  ctx.translate(W / 2, H / 2); ctx.scale(s, s); ctx.translate(-G.cam.x, -G.cam.y);
  drawBases();
  drawBushes();
  drawWalls();
  drawDecor();
  drawStructures();
  drawCamps();
  drawCandies();
  drawCreeps();
  if (G.roshan) drawRosh(G.roshan);
  for (const h of G.heroes) if (h !== G.player) drawHero(h);
  if (G.player && !G.player.dead) drawHero(G.player, true);
  drawSkills();
  drawFx();
  drawTexts();
  ctx.restore();
  drawMinimap();
};

function drawGround(s) {
  const x0 = G.cam.x - W / 2 / s, y0 = G.cam.y - H / 2 / s, x1 = G.cam.x + W / 2 / s, y1 = G.cam.y + H / 2 / s;
  const g = ctx.createLinearGradient(x0 * s + W / 2 - G.cam.x * s, 0, x1 * s + W / 2 - G.cam.x * s, 0);
  g.addColorStop(0, '#16281a'); g.addColorStop(0.5, '#141d18'); g.addColorStop(1, '#2a1614');
  ctx.fillStyle = g; ctx.fillRect(-60, -60, W + 120, H + 120);

  ctx.save();
  ctx.translate(W / 2, H / 2); ctx.scale(s, s); ctx.translate(-G.cam.x, -G.cam.y);

  // 兵线路径
  ctx.strokeStyle = 'rgba(214,186,140,0.16)'; ctx.lineWidth = 92; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
  for (const lane of MAP.lanes) {
    ctx.beginPath();
    ctx.moveTo(TEAM[0].base.x, lane[0][1]);
    for (const p of lane) ctx.lineTo(p[0], p[1]);
    ctx.lineTo(TEAM[1].base.x, lane[lane.length - 1][1]);
    ctx.stroke();
  }
  // 肉山坑
  ctx.fillStyle = 'rgba(60,20,20,0.5)';
  ctx.beginPath(); ctx.arc(MAP.roshanPit.x, MAP.roshanPit.y, 120, 0, 6.3); ctx.fill();
  ctx.strokeStyle = 'rgba(255,120,80,0.25)'; ctx.lineWidth = 4; ctx.stroke();

  // 网格
  ctx.strokeStyle = 'rgba(255,255,255,0.028)'; ctx.lineWidth = 1 / s;
  const step = 130;
  ctx.beginPath();
  for (let x = Math.floor(x0 / step) * step; x < x1; x += step) { ctx.moveTo(x, y0); ctx.lineTo(x, y1); }
  for (let y = Math.floor(y0 / step) * step; y < y1; y += step) { ctx.moveTo(x0, y); ctx.lineTo(x1, y); }
  ctx.stroke();

  // 世界边界（深色厚墙，不再是刺眼红线）
  ctx.strokeStyle = 'rgba(10,14,10,0.9)'; ctx.lineWidth = 26 / s;
  ctx.strokeRect(-13 / s, -13 / s, C.WORLD.w + 26 / s, C.WORLD.h + 26 / s);
  ctx.restore();
}

/* 场景装饰（树/石/草丛）：init 时用固定种子生成一次，绘制时只画视野内的 */
let decor = [];
function buildDecor() {
  decor = [];
  let seed = 20241209;
  const rnd = () => (seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff;
  const blocked = (x, y) => {
    for (const w of NT.MAP.walls) if (x > w.x - 60 && x < w.x + w.w + 60 && y > w.y - 60 && y < w.y + w.h + 60) return true;
    for (const lane of NT.MAP.lanes) for (let i = 0; i < lane.length - 1; i++) {
      const a = lane[i], b = lane[i + 1];
      for (let s = 0; s <= 1; s += 0.1) {
        const px = a[0] + (b[0] - a[0]) * s, py = a[1] + (b[1] - a[1]) * s;
        if (Math.hypot(x - px, y - py) < 130) return true;
      }
    }
    for (const v of NT.MAP.vats) if (Math.hypot(x - v.x, y - v.y) < 300) return true;
    if (Math.hypot(x - NT.MAP.roshanPit.x, y - NT.MAP.roshanPit.y) < 210) return true;
    return false;
  };
  for (let i = 0; i < 170; i++) {
    const x = 60 + rnd() * (C.WORLD.w - 120), y = 60 + rnd() * (C.WORLD.h - 120);
    if (blocked(x, y)) continue;
    const t = rnd();
    decor.push({ x, y, type: t < 0.42 ? 'tree' : t < 0.72 ? 'rock' : 'grass', r: 13 + rnd() * 12, s: rnd() });
  }
}

function inView(x, y, pad) {
  const s = R.scale;
  return x > G.cam.x - W / 2 / s - pad && x < G.cam.x + W / 2 / s + pad &&
    y > G.cam.y - H / 2 / s - pad && y < G.cam.y + H / 2 / s + pad;
}

function drawWalls() {
  for (const w of NT.MAP.walls) {
    if (!inView(w.x + w.w / 2, w.y + w.h / 2, Math.max(w.w, w.h))) continue;
    // 圆角岩壁：投影 + 渐变岩面 + 裂纹
    ctx.fillStyle = 'rgba(0,0,0,0.5)';
    rr(w.x + 8, w.y + 12, w.w, w.h, 16); ctx.fill();
    const g = ctx.createLinearGradient(w.x, w.y, w.x, w.y + w.h);
    g.addColorStop(0, '#465a4e'); g.addColorStop(1, '#222e27');
    ctx.fillStyle = g; rr(w.x, w.y, w.w, w.h, 16); ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.6)'; ctx.lineWidth = 3; ctx.stroke();
    ctx.fillStyle = 'rgba(255,255,255,0.10)'; rr(w.x + 6, w.y + 5, w.w - 12, 8, 4); ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.28)'; ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(w.x + w.w * 0.3, w.y + 10); ctx.lineTo(w.x + w.w * 0.42, w.y + w.h * 0.55); ctx.lineTo(w.x + w.w * 0.3, w.y + w.h - 8);
    ctx.moveTo(w.x + w.w * 0.7, w.y + 12); ctx.lineTo(w.x + w.w * 0.6, w.y + w.h * 0.5);
    ctx.stroke();
  }
}

function drawBushes() {
  for (const b of NT.MAP.bushes) {
    if (!inView(b.x, b.y, 140)) continue;
    for (let i = 0; i < 7; i++) {
      const a = i * 0.9 + b.x * 0.01, rr = 34 + (i % 3) * 12;
      const x = b.x + Math.cos(a) * rr * 1.2, y = b.y + Math.sin(a) * rr * 0.75;
      const g = ctx.createRadialGradient(x - 6, y - 8, 4, x, y, 30);
      g.addColorStop(0, '#2f6b3f'); g.addColorStop(1, '#173322');
      ctx.fillStyle = g;
      ctx.beginPath(); ctx.arc(x, y, 28, 0, 6.3); ctx.fill();
    }
    ctx.fillStyle = 'rgba(255,224,138,0.35)'; ctx.font = 'bold 15px sans-serif'; ctx.textAlign = 'center';
    ctx.fillText('糖丛', b.x, b.y + 5);
  }
}

function drawDecor() {
  for (const d of decor) {
    if (!inView(d.x, d.y, 80)) continue;
    if (d.type === 'tree') {
      // 松树：深暗三角塔形，和亮色圆球单位一眼区分
      ctx.fillStyle = 'rgba(0,0,0,0.35)';
      ctx.beginPath(); ctx.ellipse(d.x + 6, d.y + d.r * 0.8, d.r * 0.8, d.r * 0.3, 0, 0, 6.3); ctx.fill();
      ctx.fillStyle = '#33261a'; ctx.fillRect(d.x - 3, d.y + d.r * 0.3, 6, d.r * 0.55);
      ctx.fillStyle = '#1c4229'; tri(d.x, d.y + d.r * 0.05, d.r * 0.95); ctx.fill();
      ctx.fillStyle = '#245533'; tri(d.x, d.y - d.r * 0.5, d.r * 0.7); ctx.fill();
      ctx.strokeStyle = 'rgba(0,0,0,0.35)'; ctx.lineWidth = 2; ctx.stroke();
    } else if (d.type === 'rock') {
      ctx.fillStyle = 'rgba(0,0,0,0.3)';
      ctx.beginPath(); ctx.ellipse(d.x + 5, d.y + d.r * 0.55, d.r * 0.8, d.r * 0.3, 0, 0, 6.3); ctx.fill();
      ctx.fillStyle = d.s > 0.5 ? '#4a5560' : '#5a5148';
      ctx.beginPath();
      ctx.moveTo(d.x - d.r * 0.8, d.y + d.r * 0.4);
      ctx.lineTo(d.x - d.r * 0.4, d.y - d.r * 0.7);
      ctx.lineTo(d.x + d.r * 0.5, d.y - d.r * 0.5);
      ctx.lineTo(d.x + d.r * 0.85, d.y + d.r * 0.4);
      ctx.closePath(); ctx.fill();
      ctx.strokeStyle = 'rgba(0,0,0,0.45)'; ctx.lineWidth = 2; ctx.stroke();
    } else {
      ctx.strokeStyle = 'rgba(120,170,110,0.35)'; ctx.lineWidth = 2;
      ctx.beginPath();
      for (let i = -1; i <= 1; i++) { ctx.moveTo(d.x + i * 6, d.y + 6); ctx.lineTo(d.x + i * 6 + 3, d.y - 8); }
      ctx.stroke();
    }
  }
}

function drawBases() {
  for (const t of [0, 1]) {
    const b = TEAM[t].base;
    if (!inView(b.x, b.y, 420)) continue;
    const g = ctx.createRadialGradient(b.x, b.y, 40, b.x, b.y, 300);
    g.addColorStop(0, t === 0 ? 'rgba(121,214,107,0.12)' : 'rgba(227,96,79,0.12)');
    g.addColorStop(1, 'rgba(0,0,0,0)');
    ctx.fillStyle = g;
    ctx.beginPath(); ctx.arc(b.x, b.y, 300, 0, 6.3); ctx.fill();
    ctx.fillStyle = 'rgba(255,255,255,0.38)'; ctx.font = 'bold 18px sans-serif'; ctx.textAlign = 'center';
    ctx.fillText(TEAM[t].name + '泉水', b.x, b.y + 150);
  }
}

// 把 hex 色压暗（t=保留比例）
function shade(hex, t) {
  const n = parseInt(hex.slice(1), 16);
  const r = ((n >> 16) & 255) * t | 0, g = ((n >> 8) & 255) * t | 0, b = (n & 255) * t | 0;
  return 'rgb(' + r + ',' + g + ',' + b + ')';
}

function hpBar(x, y, w, r, p, col) {
  ctx.fillStyle = 'rgba(0,0,0,0.62)'; ctx.fillRect(x - w / 2 - 1, y - 1, w + 2, 7);
  ctx.fillStyle = col; ctx.fillRect(x - w / 2, y, w * U.clamp(p, 0, 1), 5);
}

function drawStructures() {
  for (const b of G.buildings) {
    const t = TEAM[b.team];
    if (b.dead) {
      ctx.save(); ctx.globalAlpha = 0.35;
      ctx.strokeStyle = '#666'; ctx.lineWidth = 3;
      ctx.beginPath(); ctx.arc(b.x, b.y, b.r * 0.7, 0, 6.3); ctx.stroke();
      ctx.fillStyle = '#888'; ctx.font = '16px sans-serif'; ctx.textAlign = 'center';
      ctx.fillText('重建 ' + Math.max(0, Math.ceil(b.respawnT - b.deadT)) + 's', b.x, b.y + 5);
      ctx.restore(); continue;
    }
    const pulse = 1 + Math.sin(G.time * 2 + b.x) * 0.03;
    // 底座
    ctx.fillStyle = t.dark; ctx.beginPath(); ctx.arc(b.x, b.y, b.r + 10, 0, 6.3); ctx.fill();
    ctx.fillStyle = b.isVat ? '#3a2b18' : '#2b2b34';
    ctx.beginPath(); ctx.arc(b.x, b.y, b.r * pulse, 0, 6.3); ctx.fill();
    ctx.strokeStyle = t.color; ctx.lineWidth = b.isVat ? 5 : 3.5; ctx.stroke();
    // 糖果堆
    const candy = G.teams[b.team].candy;
    const n = Math.min(14, Math.ceil(candy / 4));
    for (let i = 0; i < n; i++) {
      const a = i * 2.4, rr = b.r * 0.45 * (i % 3 ? 1 : 0.55);
      ctx.fillStyle = ['#ff9ecb', '#ffe08a', '#9ad8ff', '#b6ff9e'][i % 4];
      ctx.beginPath(); ctx.arc(b.x + Math.cos(a) * rr, b.y + Math.sin(a) * rr * 0.7, 7, 0, 6.3); ctx.fill();
    }
    ctx.fillStyle = '#fff'; ctx.font = 'bold ' + (b.isVat ? 22 : 17) + 'px sans-serif'; ctx.textAlign = 'center';
    ctx.fillText(candy, b.x, b.y + 7);
    hpBar(b.x, b.y - b.r - 16, b.r * 1.7, b.r, b._hp / b.maxHp0, b.team === 0 ? '#7fd66b' : '#e3604f');
    ctx.fillStyle = 'rgba(255,255,255,0.8)'; ctx.font = '13px sans-serif';
    ctx.fillText(b.name, b.x, b.y - b.r - 24);
  }
}

function drawCamps() {
  for (const c of G.camps) {
    if (!c.alive) {
      ctx.fillStyle = 'rgba(255,255,255,0.35)'; ctx.font = '12px sans-serif'; ctx.textAlign = 'center';
      ctx.fillText('复活 ' + Math.max(0, Math.ceil(c.respawn)), c.x, c.y);
    }
  }
}

function drawCandies() {
  for (const c of G.candies) {
    const a = U.clamp(c.t / 6, 0, 1);
    ctx.save(); ctx.globalAlpha = 0.45 + a * 0.55;
    const bob = Math.sin(G.time * 5 + c.x) * 3;
    // 光晕让糖果在暗色地面上显眼
    const gl = ctx.createRadialGradient(c.x, c.y + bob, 2, c.x, c.y + bob, 22);
    gl.addColorStop(0, 'rgba(255,224,138,0.5)'); gl.addColorStop(1, 'rgba(255,224,138,0)');
    ctx.fillStyle = gl;
    ctx.beginPath(); ctx.arc(c.x, c.y + bob, 22, 0, 6.3); ctx.fill();
    ctx.fillStyle = '#ffe08a';
    ctx.beginPath(); ctx.arc(c.x, c.y + bob, 12, 0, 6.3); ctx.fill();
    ctx.strokeStyle = 'rgba(120,70,10,0.7)'; ctx.lineWidth = 2; ctx.stroke();
    ctx.fillStyle = '#ff9ecb';
    ctx.beginPath(); ctx.arc(c.x - 5, c.y + bob - 4, 5, 0, 6.3); ctx.fill();
    ctx.restore();
  }
}

function hexPath(x, y, r) {
  ctx.beginPath();
  for (let i = 0; i < 6; i++) {
    const a = -Math.PI / 2 + i * Math.PI / 3;
    const px = x + Math.cos(a) * r, py = y + Math.sin(a) * r;
    i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
  }
  ctx.closePath();
}

function drawCreeps() {
  for (const c of G.creeps) {
    if (c.dead) continue;
    const t = c.neutral ? { color: '#c9b27a' } : TEAM[c.team];
    const br = c.r * 1.35;
    ctx.fillStyle = 'rgba(0,0,0,0.35)';
    ctx.beginPath(); ctx.ellipse(c.x, c.y + br * 0.8, br * 0.9, br * 0.4, 0, 0, 6.3); ctx.fill();
    const grd = ctx.createRadialGradient(c.x - br * 0.3, c.y - br * 0.35, br * 0.15, c.x, c.y, br);
    grd.addColorStop(0, '#ffffff'); grd.addColorStop(0.35, t.color); grd.addColorStop(1, c.neutral ? '#6b5a38' : (c.team === 0 ? '#33552c' : '#5a2a22'));
    ctx.fillStyle = grd;
    // 形状区分：近战=六边形，远程=菱形，肉山宝宝=圆带R——和圆球英雄/三角树不再撞脸
    if (c.baby) ctx.beginPath(), ctx.arc(c.x, c.y, br, 0, 6.3);
    else if (c.ranged || c.lane === 2) diamond(c.x, c.y, br * 1.1);
    else hexPath(c.x, c.y, br);
    ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.6)'; ctx.lineWidth = 2; ctx.stroke();
    if (c.baby) { ctx.fillStyle = '#000'; ctx.font = 'bold 16px sans-serif'; ctx.textAlign = 'center'; ctx.fillText('R', c.x, c.y + 6); }
    hpBar(c.x, c.y - br - 12, br * 2, br, c._hp / c.maxHpNow, c.neutral ? '#c9b27a' : (c.team === 0 ? '#7fd66b' : '#e3604f'));
  }
}

function diamond(x, y, r) {
  ctx.beginPath();
  ctx.moveTo(x, y - r); ctx.lineTo(x + r * 0.82, y); ctx.lineTo(x, y + r); ctx.lineTo(x - r * 0.82, y);
  ctx.closePath();
}

function drawRosh(r) {
  const bob = Math.sin(G.time * 3) * 4;
  ctx.fillStyle = 'rgba(0,0,0,0.42)';
  ctx.beginPath(); ctx.ellipse(r.x, r.y + r.r * 0.85, r.r, r.r * 0.4, 0, 0, 6.3); ctx.fill();
  const grd = ctx.createRadialGradient(r.x - 12, r.y + bob - 12, 8, r.x, r.y + bob, r.r);
  grd.addColorStop(0, '#8a5a3a'); grd.addColorStop(1, '#3d2418');
  ctx.fillStyle = grd;
  ctx.beginPath(); ctx.arc(r.x, r.y + bob, r.r, 0, 6.3); ctx.fill();
  ctx.strokeStyle = r.enraged ? '#ff3b3b' : '#ffb05e'; ctx.lineWidth = 5; ctx.stroke();
  // 眼
  ctx.fillStyle = r.enraged ? '#ff5b5b' : '#ffd76b';
  ctx.beginPath(); ctx.arc(r.x - 14, r.y + bob - 8, 6, 0, 6.3); ctx.arc(r.x + 14, r.y + bob - 8, 6, 0, 6.3); ctx.fill();
  hpBar(r.x, r.y - r.r - 26, 150, r.r, r._hp / r.maxHpNow, '#ff7b5e');
  ctx.fillStyle = '#fff'; ctx.font = 'bold 15px sans-serif'; ctx.textAlign = 'center';
  ctx.fillText('肉山', r.x, r.y - r.r - 34);
  // 索要
  const box = '要糖 ' + r.feed + '/' + r.demand;
  ctx.font = 'bold 16px sans-serif';
  const w = ctx.measureText(box).width + 20;
  ctx.fillStyle = 'rgba(20,10,10,0.85)'; ctx.fillRect(r.x - w / 2, r.y - r.r - 62, w, 26);
  ctx.strokeStyle = '#ffb05e'; ctx.lineWidth = 2; ctx.strokeRect(r.x - w / 2, r.y - r.r - 62, w, 26);
  ctx.fillStyle = '#ffd76b'; ctx.fillText(box, r.x, r.y - r.r - 44);
  // 目标指示（只提示肉山盯上了你，别人被追不刷屏）
  if (r.target && r.target === G.player && !r.target.dead) {
    ctx.strokeStyle = r.enraged ? 'rgba(255,60,60,0.9)' : 'rgba(255,190,90,0.75)';
    ctx.lineWidth = 3; ctx.setLineDash([10, 8]);
    ctx.beginPath(); ctx.moveTo(r.x, r.y); ctx.lineTo(r.target.x, r.target.y); ctx.stroke();
    ctx.setLineDash([]);
    ctx.beginPath(); ctx.arc(r.target.x, r.target.y, r.target.r + 12 + Math.sin(G.time * 6) * 3, 0, 6.3); ctx.stroke();
  }
}

function drawHero(h, isP) {
  if (h.dead) {
    const g = TEAM[h.team];
    ctx.save(); ctx.globalAlpha = 0.4;
    ctx.strokeStyle = g.color; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(h.x, h.y, 32, 0, 6.3); ctx.stroke();
    ctx.beginPath(); ctx.moveTo(h.x - 18, h.y - 18); ctx.lineTo(h.x + 18, h.y + 18);
    ctx.moveTo(h.x + 18, h.y - 18); ctx.lineTo(h.x - 18, h.y + 18); ctx.stroke();
    ctx.restore();
    return;
  }
  const invis = h.buff.invis > 0;
  const br = h.r * 1.5; // 英雄视觉半径（比碰撞半径大一截，手机上看得清）
  ctx.save();
  if (invis && !isP) ctx.globalAlpha = 0.32;
  ctx.fillStyle = 'rgba(0,0,0,0.4)';
  ctx.beginPath(); ctx.ellipse(h.x, h.y + br * 0.85, br, br * 0.42, 0, 0, 6.3); ctx.fill();

  const g = TEAM[h.team];
  // 玩家高亮光晕
  if (isP) {
    const halo = ctx.createRadialGradient(h.x, h.y, br, h.x, h.y, br + 26);
    halo.addColorStop(0, 'rgba(255,255,255,0.30)'); halo.addColorStop(1, 'rgba(255,255,255,0)');
    ctx.fillStyle = halo;
    ctx.beginPath(); ctx.arc(h.x, h.y, br + 26, 0, 6.3); ctx.fill();
  }
  // 本体用英雄专属色（每个英雄颜色不同，一眼区分），描边用队伍色
  const hc = NT.heroColor(h.def.id);
  const grd = ctx.createRadialGradient(h.x - br * 0.35, h.y - br * 0.4, br * 0.15, h.x, h.y, br);
  grd.addColorStop(0, '#ffffff');
  grd.addColorStop(0.3, hc);
  grd.addColorStop(1, shade(hc, 0.38));
  ctx.fillStyle = grd;
  ctx.beginPath(); ctx.arc(h.x, h.y, br, 0, 6.3); ctx.fill();
  ctx.strokeStyle = 'rgba(0,0,0,0.65)'; ctx.lineWidth = 3; ctx.stroke();
  ctx.strokeStyle = isP ? '#fff' : g.color; ctx.lineWidth = isP ? 5 : 3.5; ctx.stroke();

  // 朝向（大眼睛）
  ctx.fillStyle = '#fff';
  ctx.beginPath(); ctx.arc(h.x + h.face * br * 0.42, h.y - br * 0.15, br * 0.26, 0, 6.3); ctx.fill();
  ctx.fillStyle = '#111';
  ctx.beginPath(); ctx.arc(h.x + h.face * br * 0.5, h.y - br * 0.15, br * 0.13, 0, 6.3); ctx.fill();
  // 名字/等级
  ctx.fillStyle = '#fff'; ctx.font = 'bold 17px sans-serif'; ctx.textAlign = 'center';
  ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.lineWidth = 3;
  ctx.strokeText(h.level, h.x, h.y + 6);
  ctx.fillText(h.level, h.x, h.y + 6);
  ctx.font = 'bold 14px sans-serif'; ctx.fillStyle = isP ? '#ffe08a' : 'rgba(255,255,255,0.85)';
  ctx.strokeText(h.name, h.x, h.y - br - 30);
  ctx.fillText(h.name, h.x, h.y - br - 30);
  hpBar(h.x, h.y - br - 22, 64, br, h._hp / h.maxHpNow, h.team === 0 ? '#7fd66b' : '#e3604f');
  // 魔法
  ctx.fillStyle = 'rgba(0,0,0,0.55)'; ctx.fillRect(h.x - 33, h.y - br - 14, 66, 5);
  ctx.fillStyle = '#5fb8ff'; ctx.fillRect(h.x - 33, h.y - br - 14, 66 * (h.mana / (h.maxMana || 1)), 5);
  // 持糖
  if (h.candy > 0) {
    ctx.fillStyle = '#ffe08a'; ctx.font = 'bold 16px sans-serif';
    ctx.strokeStyle = 'rgba(0,0,0,0.7)'; ctx.lineWidth = 3;
    ctx.strokeText('🍬' + h.candy, h.x, h.y + br + 24);
    ctx.fillText('🍬' + h.candy, h.x, h.y + br + 24);
  }
  if (h.buff.shield > 0) {
    ctx.strokeStyle = 'rgba(127,227,255,0.85)'; ctx.lineWidth = 4;
    ctx.beginPath(); ctx.arc(h.x, h.y, br + 8, 0, 6.3); ctx.stroke();
  }
  if (h.buff.stun > 0) {
    ctx.fillStyle = '#ffe08a'; ctx.font = '18px sans-serif';
    ctx.fillText('✦', h.x, h.y - br - 42);
  }
  if (h.buff.silence > 0) {
    ctx.fillStyle = '#c58cff'; ctx.font = '16px sans-serif'; ctx.fillText('✖', h.x + 20, h.y - br - 34);
  }
  if (isP) {
    // 呼吸圈 + 头顶箭头：一眼找到“我”
    const pr = br + 12 + Math.sin(G.time * 4) * 3;
    ctx.strokeStyle = 'rgba(255,255,255,0.55)'; ctx.lineWidth = 2.5;
    ctx.beginPath(); ctx.arc(h.x, h.y, pr, 0, 6.3); ctx.stroke();
    const ay = h.y - br - 48 + Math.sin(G.time * 5) * 4;
    ctx.fillStyle = '#ffd76b';
    ctx.beginPath(); ctx.moveTo(h.x, ay + 14); ctx.lineTo(h.x - 10, ay); ctx.lineTo(h.x + 10, ay); ctx.closePath(); ctx.fill();
    ctx.strokeStyle = 'rgba(255,255,255,0.35)'; ctx.lineWidth = 2; ctx.setLineDash([6, 8]);
    ctx.beginPath(); ctx.arc(h.x, h.y, h.range, 0, 6.3); ctx.stroke(); ctx.setLineDash([]);
    const vat = G.buildings.find(b => b.isVat && b.team === h.team);
    if (vat && h.candy > 0 && U.dist(h, vat) < C.DEPOSIT_RADIUS + vat.r) {
      ctx.strokeStyle = 'rgba(255,215,107,0.8)'; ctx.lineWidth = 4;
      ctx.beginPath(); ctx.arc(vat.x, vat.y, vat.r + 16 + Math.sin(G.time * 5) * 4, 0, 6.3); ctx.stroke();
    }
  }
  ctx.restore();
}

function drawSkills() {
  for (const s of NT.SKILLS) {
    if (s.t === 'shot') {
      ctx.save();
      ctx.translate(s.x, s.y); ctx.rotate(Math.atan2(s.vy, s.vx));
      ctx.fillStyle = '#ffe9a8';
      ctx.beginPath(); ctx.moveTo(16, 0); ctx.lineTo(-12, -7); ctx.lineTo(-6, 0); ctx.lineTo(-12, 7); ctx.closePath(); ctx.fill();
      ctx.restore();
    }
  }
}

function drawFx() {
  for (const f of G.fx) {
    const p = f.t / f.t0;
    ctx.save(); ctx.globalAlpha = p * 0.85;
    if (f.type === 'ring') {
      ctx.strokeStyle = f.color || '#fff'; ctx.lineWidth = 4 * p + 1;
      ctx.beginPath(); ctx.arc(f.x, f.y, f.a * (1 - p * 0.6), 0, 6.3); ctx.stroke();
    } else if (f.type === 'boom') {
      ctx.fillStyle = f.color || '#ffb347';
      ctx.beginPath(); ctx.arc(f.x, f.y, f.a * (1 - p), 0, 6.3); ctx.fill();
    } else if (f.type === 'hit') {
      ctx.fillStyle = '#fff';
      ctx.beginPath(); ctx.arc(f.x, f.y, 8 * p, 0, 6.3); ctx.fill();
    } else if (f.type === 'trail') {
      ctx.fillStyle = f.color; ctx.beginPath(); ctx.arc(f.x, f.y, 6 * p, 0, 6.3); ctx.fill();
    }
    ctx.restore();
  }
  if (G._shot) {
    G._shot.t -= 0.016;
    ctx.save(); ctx.globalAlpha = 0.5; ctx.strokeStyle = '#ffd76b'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.moveTo(G._shot.x1, G._shot.y1); ctx.lineTo(G._shot.x2, G._shot.y2); ctx.stroke(); ctx.restore();
    if (G._shot.t <= 0) G._shot = null;
  }
}

function drawTexts() {
  ctx.textAlign = 'center';
  for (const t of G.texts) {
    ctx.save(); ctx.globalAlpha = U.clamp(t.t, 0, 1);
    ctx.font = 'bold 17px sans-serif';
    ctx.fillStyle = 'rgba(0,0,0,0.6)'; ctx.fillText(t.txt, t.x + 1, t.y + 1);
    ctx.fillStyle = t.color; ctx.fillText(t.txt, t.x, t.y);
    ctx.restore();
  }
}

/* ---------- 小地图 ---------- */
function drawMinimap() {
  const mw = Math.min(210, W * 0.32), mh = mw * C.WORLD.h / C.WORLD.w;
  // 往下让开右上角的暂停/静音按钮（之前叠在一起互相挡点击）
  const mx = W - mw - 12, my = 52, k = mw / C.WORLD.w;
  ctx.save();
  ctx.fillStyle = 'rgba(6,10,8,0.82)'; ctx.fillRect(mx, my, mw, mh);
  ctx.strokeStyle = 'rgba(255,255,255,0.25)'; ctx.lineWidth = 1.5; ctx.strokeRect(mx, my, mw, mh);
  for (const w of NT.MAP.walls) { ctx.fillStyle = 'rgba(255,255,255,0.16)'; ctx.fillRect(mx + w.x * k, my + w.y * k, w.w * k, w.h * k); }
  for (const b of G.buildings) {
    ctx.fillStyle = b.dead ? '#555' : TEAM[b.team].color;
    const r = b.isVat ? 5 : 3.5;
    ctx.beginPath(); ctx.arc(mx + b.x * k, my + b.y * k, r, 0, 6.3); ctx.fill();
  }
  for (const c of G.candies) { ctx.fillStyle = '#ffe08a'; ctx.fillRect(mx + c.x * k - 1, my + c.y * k - 1, 2, 2); }
  for (const c of G.creeps) { if (c.dead) continue; ctx.fillStyle = c.neutral ? '#c9b27a' : TEAM[c.team].color; ctx.fillRect(mx + c.x * k - 1, my + c.y * k - 1, 2.4, 2.4); }
  if (G.roshan) { ctx.fillStyle = '#ff7b5e'; ctx.beginPath(); ctx.arc(mx + G.roshan.x * k, my + G.roshan.y * k, 5, 0, 6.3); ctx.fill(); }
  for (const h of G.heroes) {
    if (h.dead || h.buff.invis > 0) continue;
    ctx.fillStyle = NT.heroColor(h.def.id);
    ctx.beginPath(); ctx.arc(mx + h.x * k, my + h.y * k, h.isPlayer ? 5 : 3.4, 0, 6.3); ctx.fill();
    ctx.strokeStyle = h.isPlayer ? '#fff' : 'rgba(0,0,0,0.6)'; ctx.lineWidth = h.isPlayer ? 2 : 1; ctx.stroke();
  }
  // 视野框
  const s = R.scale;
  ctx.strokeStyle = 'rgba(255,255,255,0.4)'; ctx.lineWidth = 1;
  ctx.strokeRect(mx + (G.cam.x - W / 2 / s) * k, my + (G.cam.y - H / 2 / s) * k, (W / s) * k, (H / s) * k);
  ctx.restore();
  R._mini = { mx, my, mw, mh, k };
}

R.minimapTap = function (x, y) {
  const m = R._mini; if (!m) return false;
  if (x < m.mx || x > m.mx + m.mw || y < m.my || y > m.my + m.mh) return false;
  NT.log('小地图仅供观察', 'rgba(255,255,255,0.6)');
  return true;
};

})();
