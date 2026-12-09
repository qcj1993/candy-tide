(function(){
window.NT = window.NT || {};
const C = NT.CFG, MAP = NT.MAP, U = NT.U, TEAM = NT.TEAM;
const { Hero, Creep, Building, Roshan } = NT.Units;

const G = NT.G = {
  state: 'menu', round: 1, t: C.ROUND_TIME, diff: 1, roundOver: 0,
  player: null, heroes: [], creeps: [], buildings: [], camps: [],
  candies: [], fx: [], texts: [], msgs: [],
  roshan: null, roshSpawned: false, roshKiller: null,
  cam: { x: 1300, y: 850 }, shake: 0, time: 0, waveT: 0, waveN: 0,
  teams: [null, null], kills: {}, heroById: {}, roundResult: null,
};

NT.log = function (txt, color) {
  G.msgs.push({ txt, color: color || '#fff', t: 4.5 });
  if (G.msgs.length > 6) G.msgs.shift();
};
NT.fxText = function (x, y, txt, color) { G.texts.push({ x, y, txt, color: color || '#ffd76b', t: 1.15 }); };
NT.fx = function (type, x, y, a, color) { G.fx.push({ type, x, y, a: a || 60, color, t: 0.34, t0: 0.34 }); };
function shake(v) { G.shake = Math.max(G.shake, v); }

/* ================= 初始化 ================= */
NT.newGame = function (heroId, diff) {
  G.diff = diff == null ? 1 : diff;
  G.round = 1; G.time = 0; G.kills = {};
  G.teams = [0, 1].map(i => ({
    i, candy: 0, total: [0, 0, 0], roundWin: [0, 0, 0],
    roshKills: 0, wellsKilled: 0, vatsLost: 0, score: 0,
  }));
  G.heroes = []; G.creeps = []; G.candies = []; G.fx = []; G.texts = []; G.msgs = [];
  G.camps = []; G.roshan = null; G.roshSpawned = false; G.waveN = 0; G.waveT = 6; G.bushT = 4;

  const pool = NT.HEROES.filter(h => h.id !== heroId);
  for (let i = pool.length - 1; i > 0; i--) { const j = U.irand(0, i); const t = pool[i]; pool[i] = pool[j]; pool[j] = t; }

  const pdef = NT.HEROES.find(h => h.id === heroId);
  const b0 = TEAM[0].base;
  G.player = new Hero(pdef, 0, b0.x + 60, b0.y, true);
  G.heroes.push(G.player);

  const allies = [0, 1], enemies = [0, 1, 2, 3];
  for (let i = 0; i < 2; i++) {
    const h = new Hero(pool[i], 0, b0.x + U.rand(-30, 70), b0.y + (i ? 150 : -150), false);
    h.lane = allies[i]; G.heroes.push(h);
  }
  const b1 = TEAM[1].base;
  for (let i = 0; i < 4; i++) {
    const h = new Hero(pool[2 + i], 1, b1.x + U.rand(-70, 30), b1.y + (i - 1.5) * 110, false);
    h.lane = enemies[i] % 2; G.heroes.push(h);
  }
  G.heroes.forEach(h => { if (h.lane == null) h.lane = U.irand(0, 1); });

  G.buildings = [];
  for (const v of MAP.vats) G.buildings.push(new Building({ ...v, isVat: true, atk: 55, atkRange: 330, name: v.team ? '夜魇糖罐' : '天辉糖罐' }));
  for (const w of MAP.wells) G.buildings.push(new Building({ ...w, atk: 40, atkRange: 300, name: (w.team ? '夜魇' : '天辉') + '糖井' }));

  for (const c of MAP.camps) {
    const arr = [];
    for (let i = 0; i < c.n; i++) {
      arr.push(new Creep({
        kind: 'creep', neutral: true, team: -1, name: '野怪',
        x: c.x + U.rand(-46, 46), y: c.y + U.rand(-40, 40), home: { x: c.x, y: c.y },
        maxHp: 300, dmg0: 26, spd0: 0, range: 120, candyDrop: U.irand(2, 5), camp: arr,
      }));
    }
    arr.forEach(u => u.camp = arr);
    G.camps.push({ x: c.x, y: c.y, units: arr, alive: true, respawn: 0 });
  }

  G.cam.x = G.player.x; G.cam.y = G.player.y;
  NT.input && NT.input.reset();
  startRound(1);
  G.state = 'play';
};

function startRound(n) {
  G.round = n; G.t = C.ROUND_TIME; G.roundOver = 0;
  G.candies.length = 0; G.creeps.length = 0; G.roshan = null; G.roshSpawned = false;
  G.waveN = 0; G.waveT = 5; G.roshKiller = null; G.bushT = 2;
  G.buildings.forEach(b => { b.dead = false; b._hp = b.maxHp0; });
  G.camps.forEach(c => {
    c.alive = true; c.respawn = 0;
    c.units.forEach(u => { u.dead = false; u._hp = u.maxHp; u.x = u.home.x + U.rand(-40, 40); u.y = u.home.y + U.rand(-36, 36); });
  });
  G.heroes.forEach(h => {
    h.dead = false; h.deadT = 0; h.candy = 0; h.buff = { stun: 0, silence: 0, slow: 0, slowT: 0, haste: 0, hasteSpd: 0, dr: 0, shield: 0, shieldT: 0, invis: 0, mark: 0 };
    h.level = [1, 9, 15][n - 1] || 1;
    h.xp = 0; h.buybacks = C.BUYBACK_PER_ROUND;
    const b = TEAM[h.team].base;
    h.x = b.x + U.rand(-40, 60); h.y = b.y + U.rand(-140, 140);
    h._hp = h.maxHpNow; h._mp = h.maxMana;
    if (!h.isPlayer) h.ai && h.ai.reset();
  });
  NT.log('第 ' + n + ' 轮开始 · 等级上限 ' + C.LEVEL_CAP[n - 1], '#8fd3ff');
  NT.log('把糖果送进己方糖罐，小心 45 秒后出场的肉山', '#ffd76b');
}

/* ================= 击杀 / 奖励 ================= */
function flyCandy(x, y, unit, n) {
  for (let i = 0; i < n; i++) {
    G.candies.push({ x: x + U.rand(-30, 30), y: y + U.rand(-30, 30), n: 1, t: 60, vx: 0, vy: 0, fly: unit });
  }
}
NT.flyCandy = flyCandy;

G.kill = function (u, src) {
  if (u.dead) return;
  u.dead = true; u.deadT = 0;
  if (u.kind === 'hero') {
    if (u.candy > 0) { u.dropCandy(true); }
    shake(9);
    NT.log((src ? src.name : '未知') + ' 击杀了 ' + TEAM[u.team].short + '·' + u.name, u.team === 0 ? '#ff9a8f' : '#a8f0a0');
    if (src) { src.kills++; src.gold += 140 + u.level * 8; src.gainXp(120 + u.level * 12); NT.fx('ring', u.x, u.y, 70, '#fff'); }
    u.respawnT = C.RESPAWN_BASE + u.level * C.RESPAWN_PER_LVL;
    u._hp = 0;
    if (u.isPlayer) NT.ui && NT.ui.playerDied(u);
  } else if (u.kind === 'creep') {
    if (u.neutral) {
      if (src) flyCandy(u.x, u.y, src, u.candyDrop);
      const camp = G.camps.find(c => c.units.indexOf(u) >= 0);
      if (camp && camp.units.every(k => k.dead)) { camp.alive = false; camp.respawn = 26; }
      if (src) { src.gold += 45; src.gainXp(45); }
    } else {
      if (src) flyCandy(u.x, u.y, src, u.candyDrop);
      if (src) { src.gold += 30; src.gainXp(26); }
      u.respawnT = 999;
    }
  } else if (u.kind === 'bld') {
    shake(14);
    const foe = u.team === 0 ? 1 : 0;
    if (u.isVat) {
      const steal = Math.min(20, G.teams[u.team].candy);
      G.teams[u.team].candy -= steal; G.teams[foe].candy += steal;
      G.teams[foe].vatsLost++;
      NT.log(TEAM[foe].short + ' 抢走糖罐 ' + steal + ' 颗糖果！', foe === 0 ? '#a8f0a0' : '#ff9a8f');
      if (src) src.gold += 260;
      u.respawnT = 0; u.dead = false; u._hp = u.maxHp0 * 0.55;
    } else {
      const steal = C.WELL_STEAL;
      const have = G.teams[u.team].candy;
      const got = Math.min(steal, have);
      G.teams[u.team].candy -= got; G.teams[foe].candy += got;
      G.teams[foe].wellsKilled++;
      NT.log(TEAM[foe].short + ' 摧毁' + (u.team ? '夜魇' : '天辉') + '糖井，抢夺 ' + got + ' 颗', foe === 0 ? '#a8f0a0' : '#ff9a8f');
      if (src) { src.gold += 200; src.gainXp(90); }
      u.respawnT = 18;
    }
    NT.fx('boom', u.x, u.y, 90, '#ffb347');
  } else if (u.kind === 'rosh') {
    const t = src && src.team >= 0 ? src.team : -1;
    if (t >= 0) {
      G.teams[t].roshKills++; G.teams[t].candy += 25;
      NT.log(TEAM[t].name + ' 击杀肉山！+25 糖果 · ' + C.ROSH_SCORE + ' 结算分', t === 0 ? '#a8f0a0' : '#ff9a8f');
      G.heroes.filter(h => h.team === t).forEach(h => { h.gainXp(220); h.gold += 220; });
    }
    G.roshKiller = t;
    G.roshan = null;
    NT.fx('boom', u.x, u.y, 160, '#ff6b6b');
    shake(20);
  }
};

/* ================= 主循环 ================= */
NT.update = function (dt) {
  if (G.state !== 'play') return;
  const NET = NT.net;
  if (NET.on && NET.isHost) NET.hostPre(dt); // 驱动队友英雄 + 发快照
  G.time += dt;
  G.shake = Math.max(0, G.shake - dt * 40);

  if (G.roundOver > 0) {
    G.roundOver -= dt;
    if (G.roundOver <= 0) nextRound();
  } else if (!G.paused) {
    G.t -= dt;
    if (G.t <= 0) endRound();
  }

  // 兵线
  G.waveT -= dt;
  if (G.waveT <= 0 && G.t > 12) { G.waveT = C.CREEP_WAVE; spawnWave(); }

  // 糖丛刷新（地图糖果来源）
  G.bushT -= dt;
  if (G.bushT <= 0) { G.bushT = 9; spawnBush(); }

  // 单位
  for (const h of G.heroes) { if (h.dead) { h.deadT += dt; if (h.deadT >= h.respawnT) h.respawn(); } else { h.tick(dt); if (h.ai) h.ai.think(dt); } }
  for (const c of G.creeps) { if (c.dead) continue; c.tick(dt); NT.creepAI(c, dt); }
  G.creeps = G.creeps.filter(c => !c.dead || c.respawnT < 900);
  for (const b of G.buildings) {
    if (b.dead) { b.deadT += dt; if (b.respawnT && b.deadT >= b.respawnT) b.respawn(); continue; }
    b.tick(dt); NT.buildingAI(b, dt);
  }
  for (const c of G.camps) {
    if (!c.alive) { c.respawn -= dt; if (c.respawn <= 0) { c.alive = true; c.units.forEach(u => { u.dead = false; u._hp = u.maxHp; }); } }
    for (const u of c.units) if (!u.dead) { u.tick(dt); NT.neutralAI(u, dt); }
  }

  // 肉山
  if (!G.roshSpawned && G.t <= C.ROSTHAN_AT) {
    G.roshSpawned = true;
    G.roshan = new Roshan(MAP.roshanPit.x, MAP.roshanPit.y, G.round);
    pickRoshTarget();
    NT.log('肉山出山！被点名的英雄快交糖或找人接班', '#ff7b5e');
    shake(12);
  }
  if (G.roshan) {
    const r = G.roshan; r.tick(dt);
    if (r._hp < r.maxHpNow) r._hp += r.maxHpNow * 0.004 * dt;
    NT.roshanAI(r, dt);
  }

  NT.updateCandies(dt);
  NT.skillsUpdate(dt);

  // 特效
  for (const f of G.fx) f.t -= dt;
  G.fx = G.fx.filter(f => f.t > 0);
  for (const t of G.texts) { t.t -= dt; t.y -= 34 * dt; }
  G.texts = G.texts.filter(t => t.t > 0);
  for (const m of G.msgs) m.t -= dt;
  G.msgs = G.msgs.filter(m => m.t > 0);

  // 镜头
  const p = G.player;
  G.cam.x = U.lerp(G.cam.x, p.x, 1 - Math.pow(0.0016, dt));
  G.cam.y = U.lerp(G.cam.y, p.y, 1 - Math.pow(0.0016, dt));

  NT.ui && NT.ui.update(dt);
};

function spawnBush() {
  const live = G.candies.filter(c => !c.fly).length;
  if (live > 46) return;
  const b = U.pick(MAP.bushes);
  const n = U.irand(2, C.CANDY_BUSH > 5 ? 4 : C.CANDY_BUSH);
  for (let i = 0; i < n; i++) {
    G.candies.push({ x: b.x + U.rand(-70, 70), y: b.y + U.rand(-60, 60), n: 1, t: 26, vx: 0, vy: 0 });
  }
  NT.fx('ring', b.x, b.y, 60, '#ffe08a');
}

function spawnWave() {
  G.waveN++;
  const mul = 1 + (G.round - 1) * 0.22 + G.waveN * 0.05;
  for (const team of [0, 1]) {
    for (let lane = 0; lane < 2; lane++) {
      const b = TEAM[team].base;
      for (let i = 0; i < 3; i++) {
        G.creeps.push(new Creep({
          team, lane, wave: G.waveN, name: '小兵',
          x: b.x + U.rand(-40, 40), y: b.y + (lane ? 190 : -190) + U.rand(-24, 24),
          maxHp: 190 * mul, dmg0: 20 * mul, spd0: 168, range: 130, candyDrop: 1,
        }));
      }
      if (G.waveN % 3 === 0) {
        G.creeps.push(new Creep({
          team, lane, wave: G.waveN, name: '肉山宝宝', baby: true,
          x: b.x + U.rand(-30, 30), y: b.y + (lane ? 210 : -210),
          maxHp: 620 * mul, dmg0: 46 * mul, spd0: 150, range: 150, candyDrop: 2,
        }));
      }
    }
  }
}

function pickRoshTarget() {
  const r = G.roshan; if (!r) return;
  const alive = G.heroes.filter(h => !h.dead);
  if (!alive.length) return;
  let best = null, bs = -1;
  for (const h of alive) {
    const s = h.candy + G.teams[h.team].candy * 0.06 + (r.lastVictim === h ? -999 : 0) + (r.lastTeam === h.team ? -30 : 0);
    if (s > bs) { bs = s; best = h; }
  }
  r.target = best;
  const lead = Math.abs(G.teams[0].candy - G.teams[1].candy);
  const t = best ? best.team : 0;
  r.demand = NT.ROSH_DEMAND(G.round, lead) + (t === 0 ? 0 : 1);
  r.feed = 0; r.enraged = false; r.state = 'walk'; r.stateT = 0;
  if (best && best.isPlayer) { NT.log('肉山盯上了你！按 E 交糖或找人接班', '#ff5b5b'); shake(6); }
  else if (best) NT.log('肉山盯上了 ' + best.name, '#ffb05e');
}
NT.pickRoshTarget = pickRoshTarget;

function endRound() {
  const a = G.teams[0].candy, b = G.teams[1].candy;
  const w = a === b ? -1 : (a > b ? 0 : 1);
  if (w >= 0) G.teams[w].roundWin[G.round - 1] = 1;
  G.roundResult = { round: G.round, a, b, w };
  G.roundOver = 5.2;
  NT.log('第 ' + G.round + ' 轮结束：天辉 ' + a + ' · 夜魇 ' + b + (w < 0 ? '（平局）' : ' 胜：' + TEAM[w].name), w === 0 ? '#a8f0a0' : '#ff9a8f');
  G.buildings.forEach(x => { x.dead = false; x._hp = x.maxHp0; });
  NT.ui && NT.ui.roundBanner(G.roundResult);
}

function nextRound() {
  const r = G.round;
  G.teams[0].total[r - 1] = G.teams[0].candy;
  G.teams[1].total[r - 1] = G.teams[1].candy;
  if (r >= C.ROUNDS) { finish(); return; }
  const carry = Math.floor(G.teams[0].candy * 0.35), carry1 = Math.floor(G.teams[1].candy * 0.35);
  startRound(r + 1);
  G.teams[0].candy = carry; G.teams[1].candy = carry1;
  if (carry || carry1) NT.log('上轮优势结转：天辉 +' + carry + ' · 夜魇 +' + carry1, '#8fd3ff');
}

function finish() {
  for (const t of G.teams) {
    t.score = t.candy * C.SCORE_PER_CANDY + t.roshKills * C.ROSH_SCORE
      + t.roundWin.filter(Boolean).length * 120 + t.wellsKilled * 30 - t.vatsLost * 60;
  }
  G.state = 'over';
  if (NT.net.on && NT.net.isHost) NT.net.sendOver();
  NT.ui && NT.ui.gameOver();
}
NT.finish = finish;

/* ================= 糖果 ================= */
NT.updateCandies = function (dt) {
  const arr = G.candies;
  for (let i = arr.length - 1; i >= 0; i--) {
    const c = arr[i];
    c.t -= dt;
    if (c.fly && !c.fly.dead) {
      const d = U.moveToward(c, c.fly.x, c.fly.y, dt, 620);
      if (d < 26) { c.fly.candy++; c.fly.gainXp(6); c.fly.gold += 6; arr.splice(i, 1); continue; }
    } else if (c.fly) { c.fly = null; }
    if (c.vx) { c.x += c.vx * dt; c.y += c.vy * dt; c.vx *= 0.9; c.vy *= 0.9; }
    if (c.t <= 0) { arr.splice(i, 1); continue; }
    // 拾取
    for (const h of G.heroes) {
      if (h.dead) continue;
      if (U.d2(c.x, c.y, h.x, h.y) < 44 * 44) {
        h.candy++; h.gainXp(4); h.gold += 5;
        arr.splice(i, 1); break;
      }
    }
  }
};

NT.deposit = function (h) {
  if (h.dead || h.candy <= 0) return 0;
  const vat = G.buildings.find(b => b.isVat && b.team === h.team && !b.dead);
  if (!vat) return 0;
  if (U.dist(h, vat) > C.DEPOSIT_RADIUS + vat.r) return 0;
  const n = h.candy; h.candy = 0;
  G.teams[h.team].candy += n; h.deposited += n;
  h.gold += n * 12; h.gainXp(n * 9);
  NT.fx('ring', vat.x, vat.y, vat.r + 30, TEAM[h.team].color);
  NT.fxText(vat.x, vat.y - 70, '+' + n, TEAM[h.team].color);
  if (h.isPlayer) NT.snd && NT.snd('coin');
  return n;
};

})();
