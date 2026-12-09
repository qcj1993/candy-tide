(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, G = NT.G, TEAM = NT.TEAM, MAP = NT.MAP;

let cv, ctx, W = 0, H = 0, DPR = 1;
const R = NT.render = {};
R.scale = 1;

R.init = function (canvas) {
  cv = canvas; ctx = canvas.getContext('2d');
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
  R.scale = U.clamp(Math.min(W, H * 1.5) / C.CAM_VIEW, 0.34, 0.9);
};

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
  drawWalls();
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
  ctx.strokeStyle = 'rgba(255,220,150,0.09)'; ctx.lineWidth = 74; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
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
  ctx.strokeStyle = 'rgba(255,255,255,0.045)'; ctx.lineWidth = 1 / s;
  const step = 130;
  ctx.beginPath();
  for (let x = Math.floor(x0 / step) * step; x < x1; x += step) { ctx.moveTo(x, y0); ctx.lineTo(x, y1); }
  for (let y = Math.floor(y0 / step) * step; y < y1; y += step) { ctx.moveTo(x0, y); ctx.lineTo(x1, y); }
  ctx.stroke();

  // 世界边界
  ctx.strokeStyle = 'rgba(255,80,80,0.35)'; ctx.lineWidth = 6 / s;
  ctx.strokeRect(0, 0, C.WORLD.w, C.WORLD.h);
  ctx.restore();
}

function drawWalls() {
  for (const w of NT.MAP.walls) {
    ctx.fillStyle = '#20302a'; ctx.fillRect(w.x, w.y, w.w, w.h);
    ctx.strokeStyle = 'rgba(0,0,0,0.5)'; ctx.lineWidth = 3; ctx.strokeRect(w.x, w.y, w.w, w.h);
    ctx.fillStyle = 'rgba(255,255,255,0.06)'; ctx.fillRect(w.x, w.y, w.w, 8);
  }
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
    // 真眼范围
    ctx.strokeStyle = 'rgba(255,255,255,0.07)'; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.arc(b.x, b.y, b.atkRange, 0, 6.3); ctx.stroke();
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
    ctx.save(); ctx.globalAlpha = 0.35 + a * 0.65;
    const bob = Math.sin(G.time * 5 + c.x) * 3;
    ctx.fillStyle = '#ffe08a';
    ctx.beginPath(); ctx.arc(c.x, c.y + bob, 8, 0, 6.3); ctx.fill();
    ctx.fillStyle = '#ff9ecb';
    ctx.beginPath(); ctx.arc(c.x - 4, c.y + bob - 3, 3.4, 0, 6.3); ctx.fill();
    ctx.restore();
  }
}

function drawCreeps() {
  for (const c of G.creeps) {
    if (c.dead) continue;
    const t = c.neutral ? { color: '#c9b27a' } : TEAM[c.team];
    ctx.fillStyle = 'rgba(0,0,0,0.3)';
    ctx.beginPath(); ctx.ellipse(c.x, c.y + c.r * 0.8, c.r * 0.9, c.r * 0.4, 0, 0, 6.3); ctx.fill();
    ctx.fillStyle = t.color;
    ctx.beginPath(); ctx.arc(c.x, c.y, c.r, 0, 6.3); ctx.fill();
    ctx.strokeStyle = 'rgba(0,0,0,0.55)'; ctx.lineWidth = 2; ctx.stroke();
    if (c.baby) { ctx.fillStyle = '#000'; ctx.font = 'bold 14px sans-serif'; ctx.textAlign = 'center'; ctx.fillText('R', c.x, c.y + 5); }
    hpBar(c.x, c.y - c.r - 12, c.r * 2, c.r, c._hp / c.maxHpNow, c.neutral ? '#c9b27a' : (c.team === 0 ? '#7fd66b' : '#e3604f'));
  }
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
  // 目标指示
  if (r.target && !r.target.dead) {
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
    ctx.beginPath(); ctx.arc(h.x, h.y, 24, 0, 6.3); ctx.stroke();
    ctx.beginPath(); ctx.moveTo(h.x - 14, h.y - 14); ctx.lineTo(h.x + 14, h.y + 14);
    ctx.moveTo(h.x + 14, h.y - 14); ctx.lineTo(h.x - 14, h.y + 14); ctx.stroke();
    ctx.restore();
    return;
  }
  const invis = h.buff.invis > 0;
  const seen = !invis || h.team === (G.player ? G.player.team : 0);
  ctx.save();
  if (invis && !isP) ctx.globalAlpha = 0.32;
  ctx.fillStyle = 'rgba(0,0,0,0.34)';
  ctx.beginPath(); ctx.ellipse(h.x, h.y + h.r * 0.85, h.r * 0.95, h.r * 0.42, 0, 0, 6.3); ctx.fill();

  const g = TEAM[h.team];
  const grd = ctx.createRadialGradient(h.x - 8, h.y - 10, 4, h.x, h.y, h.r);
  grd.addColorStop(0, h.def.id === 'bulwark' ? '#7f8fa8' : g.color);
  grd.addColorStop(1, g.dark);
  ctx.fillStyle = grd;
  ctx.beginPath(); ctx.arc(h.x, h.y, h.r, 0, 6.3); ctx.fill();
  ctx.strokeStyle = isP ? '#fff' : g.color; ctx.lineWidth = isP ? 4 : 2.5; ctx.stroke();

  // 朝向
  ctx.fillStyle = 'rgba(0,0,0,0.55)';
  ctx.beginPath(); ctx.arc(h.x + h.face * 10, h.y - 4, 4.5, 0, 6.3); ctx.fill();
  // 名字/等级
  ctx.fillStyle = '#fff'; ctx.font = 'bold 13px sans-serif'; ctx.textAlign = 'center';
  ctx.fillText(h.level + '', h.x, h.y + 5);
  ctx.font = '12px sans-serif'; ctx.fillStyle = isP ? '#fff' : 'rgba(255,255,255,0.82)';
  ctx.fillText(h.name, h.x, h.y - h.r - 26);
  hpBar(h.x, h.y - h.r - 18, 56, h.r, h._hp / h.maxHpNow, h.team === 0 ? '#7fd66b' : '#e3604f');
  // 魔法
  ctx.fillStyle = 'rgba(0,0,0,0.55)'; ctx.fillRect(h.x - 29, h.y - h.r - 11, 58, 4);
  ctx.fillStyle = '#5fb8ff'; ctx.fillRect(h.x - 29, h.y - h.r - 11, 58 * (h.mana / (h.maxMana || 1)), 4);
  // 持糖
  if (h.candy > 0) {
    ctx.fillStyle = '#ffe08a'; ctx.font = 'bold 14px sans-serif';
    ctx.fillText('🍬' + h.candy, h.x, h.y + h.r + 20);
  }
  if (h.buff.shield > 0) {
    ctx.strokeStyle = 'rgba(127,227,255,0.85)'; ctx.lineWidth = 3;
    ctx.beginPath(); ctx.arc(h.x, h.y, h.r + 8, 0, 6.3); ctx.stroke();
  }
  if (h.buff.stun > 0) {
    ctx.fillStyle = '#ffe08a'; ctx.font = '16px sans-serif';
    ctx.fillText('✦', h.x, h.y - h.r - 36);
  }
  if (h.buff.silence > 0) {
    ctx.fillStyle = '#c58cff'; ctx.font = '14px sans-serif'; ctx.fillText('✖', h.x + 18, h.y - h.r - 30);
  }
  if (isP) {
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
  const mw = Math.min(230, W * 0.34), mh = mw * C.WORLD.h / C.WORLD.w;
  const mx = W - mw - 12, my = 12, k = mw / C.WORLD.w;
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
    ctx.fillStyle = h.isPlayer ? '#fff' : TEAM[h.team].color;
    ctx.beginPath(); ctx.arc(mx + h.x * k, my + h.y * k, h.isPlayer ? 4.5 : 3.2, 0, 6.3); ctx.fill();
    if (h.isPlayer) { ctx.strokeStyle = '#000'; ctx.lineWidth = 1; ctx.stroke(); }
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
