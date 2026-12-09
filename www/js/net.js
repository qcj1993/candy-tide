(function(){
window.NT = window.NT || {};
const G = NT.G, U = NT.U, C = NT.CFG;
const r1 = v => Math.round(v * 10) / 10;

/* ============ 联机层 ============
 * 拓扑：房间服务器只做中继（NAS/DDNS 都行）；
 * 房主(slot0)跑完整模拟，15Hz 发快照；客人 20Hz 发操作指令，
 * 本地预测自己的英雄 + 其余实体向快照目标点插值。
 * 双方都在天辉队合作打 AI 夜魇。掉线方英雄由 AI 接管。 */
const NET = NT.net = {
  on: false, isHost: false, slot: 0, ws: null, code: '',
  joined: false, peerJoined: false, started: false, over: false,
  myPick: 'gale', peerPick: null,
  lastInpT: 0, lastInp: null, snT: 0, pingT: 0,
  peerLost: false, hostLost: false,
  remoteHero: null,
};

NET.addr = function () {
  try { return localStorage.getItem('ct_net_addr') || ''; } catch (e) { return ''; }
};
NET.saveAddr = function (a) { try { localStorage.setItem('ct_net_addr', a); } catch (e) { } };

NET.connect = function (addr, code, cb) {
  NET.cb = cb;
  addr = String(addr || '').trim().replace(/^https?:\/\//, '').replace(/^ws(s)?:\/\//, '').replace(/\/.*$/, '');
  if (!addr) { cb && cb('请填写服务器地址（域名或IP:端口）'); return; }
  if (!/^[A-Za-z0-9]{3,6}$/.test(code)) { cb && cb('房间号：3-6 位字母或数字'); return; }
  NET.saveAddr(addr);
  const url = (/:\d{2,5}$/.test(addr) || /^[a-z]+\.|^\d+\./.test(addr) ? 'ws://' : 'ws://') + addr + '/ws';
  let ws;
  try { ws = new WebSocket(url); } catch (e) { cb && cb('地址不合法: ' + e.message); return; }
  NET.ws = ws;
  const to = setTimeout(() => { if (!NET.joined) { try { ws.close(); } catch (e) { } cb && cb('连接超时：检查服务器是否在跑、地址端口是否正确（手机流量需服务器有公网）'); } }, 8000);
  ws.onopen = () => ws.send(JSON.stringify({ t: 'join', code: code.toUpperCase() }));
  ws.onmessage = e => { let m; try { m = JSON.parse(e.data); } catch (err) { return; } NET.msg(m); };
  ws.onclose = () => {
    clearTimeout(to);
    if (!NET.started) { NET.joined = false; cb && cb(NET._err || '连接已断开'); NET.ws = null; }
    else if (!NET.isHost) NET.hostGone();
    else NET.peerGone();
  };
  ws.onerror = () => { };
};

NET.send = function (o) { const w = NET.ws; if (w && w.readyState === 1) w.send(JSON.stringify(o)); };

/* ---------- 收到消息 ---------- */
NET.msg = function (m) {
  const NT2 = NT;
  if (m.t === 'joined') {
    if (m.err) { NET._err = m.err; return; }
    NET.joined = true; NET.code = m.code; NET.slot = m.slot; NET.isHost = m.slot === 0;
    NET.cb && NET.cb(null, m); NET.cb = null;
    NT2.ui && NT2.ui.netStatus();
  } else if (m.t === 'peer') {
    NET.peerJoined = true; NET.peerLost = false;
    if (NET.hero && NET.hero.ai) { NET.hero.ai = null; NET.hero.isNet = true; } // 队友归队，停 AI
    // 房主已在局中：把开局信息补给中途归队的队友
    if (NET.isHost && NET.started && G.player) NET.send({ t: 'start', hero: NET.hero.def.id, diff: G.diff });
    NT2.ui && NT2.ui.netStatus();
    if (G.state === 'play') NT2.log('队友已重新连接！', '#a8f0a0');
  } else if (m.t === 'peerleft') {
    NET.peerJoined = false;
    if (!NET.started) { NT2.ui && NT2.ui.netStatus(); }
    else if (NET.isHost) NET.peerGone();
    else NET.hostGone(); // 客人侧：对端就是房主
  } else if (m.t === 'pick') {
    NET.peerPick = m.hero; NT2.ui && NT2.ui.netStatus();
  } else if (m.t === 'start') {
    NET.myPick = m.hero; NET.started = true; NET.isHost = false;
    NET.buildLocal(m);
  } else if (m.t === 'inp' && NET.isHost && NET.hero) {
    NET.onInput(m);
  } else if (m.t === 'cast' && NET.isHost && NET.hero) {
    const t = NET.autoTarget(NET.hero);
    NT.castSkill(NET.hero, m.k, t ? t.x : NET.hero.x + NET.hero.face * 200, t ? t.y : NET.hero.y);
  } else if (m.t === 'act' && NET.isHost && NET.hero) {
    NET.onAct(m.k);
  } else if (m.t === 'buy' && NET.isHost && NET.hero) {
    NT.buy(NET.hero, m.id);
  } else if (m.t === 'snap') {
    NET.applySnap(m);
  } else if (m.t === 'ping') {
    NET.send({ t: 'pong', n: m.n });
  } else if (m.t === 'pong') {
    NET.ping = Math.round(performance.now() - m.n);
    NT2.ui && NT2.ui.netStatus();
  } else if (m.t === 'over') {
    // 客人：房主发来最终统计，本地算分并弹结算
    for (let i = 0; i < 2; i++) {
      const s = m.teams[i], t = G.teams[i];
      if (!s || !t) continue;
      t.candy = s.cd; t.roundWin = s.rw; t.roshKills = s.rk; t.wellsKilled = s.wk; t.vatsLost = s.vl;
      t.score = s.sc;
    }
    G.state = 'over'; NET.over = true; NT.ui && NT.ui.gameOver();
  } else if (m.t === 'reload') {
    location.reload();
  }
};

/* ---------- 开局 ---------- */
// 房主：把队友英雄换进天辉队（替换一名 AI 队友）
NET.hostStart = function (hostHero, peerHero, diff) {
  if (hostHero === peerHero) peerHero = (NT.HEROES.find(h => h.id !== hostHero) || NT.HEROES[1]).id; // 撞英雄则队友顺延换
  NT.newGame(hostHero, diff);
  NET.on = true;
  const def = NT.HEROES.find(h => h.id === peerHero) || NT.HEROES[1];
  const mate = G.heroes.find(h => h.team === 0 && h !== G.player);
  const nh = new NT.Units.Hero(def, 0, mate.x, mate.y, false);
  nh.ai = null; nh.isNet = true; nh.lane = mate.lane;
  nh.level = mate.level; nh._hp = nh.maxHpNow;
  G.heroes[G.heroes.indexOf(mate)] = nh;
  NET.hero = nh;
  NET.started = true; NET.isHost = true;
  NET.send({ t: 'start', hero: peerHero, diff });
  NT.log('联机对局开始：' + NT.TEAM[0].name + '双人小队', '#a8f0a0');
};

// 客人：本地只建渲染骨架（英雄/建筑），实体全由快照驱动
NET.buildLocal = function (m) {
  NET.on = true;
  const def = NT.HEROES.find(h => h.id === NET.myPick) || NT.HEROES[0];
  G.diff = m.diff; G.round = 1; G.time = 0; G.kills = {};
  G.teams = [0, 1].map(i => ({ i, candy: 0, total: [0, 0, 0], roundWin: [0, 0, 0], roshKills: 0, wellsKilled: 0, vatsLost: 0, score: 0 }));
  G.heroes = []; G.creeps = []; G.candies = []; G.fx = []; G.texts = []; G.msgs = [];
  G.camps = []; G.roshan = null; NT.SKILLS.length = 0;
  G.roundOver = 0; G.paused = false;
  const b0 = NT.TEAM[0].base;
  const me = new NT.Units.Hero(def, 0, b0.x + 60, b0.y, true);
  me.isNet = true; me.level = 1; me._hp = me.maxHpNow;
  G.player = me; G.heroes.push(me);
  G.buildings = [];
  for (const v of NT.MAP.vats) G.buildings.push(new NT.Units.Building(Object.assign({}, v, { isVat: true, atk: 55, atkRange: 330, name: v.team ? '夜魇糖罐' : '天辉糖罐' })));
  for (const w of NT.MAP.wells) G.buildings.push(new NT.Units.Building(Object.assign({}, w, { atk: 40, atkRange: 300, name: (w.team ? '夜魇' : '天辉') + '糖井' })));
  NET.heroMap = {}; NET.heroMap[def.id] = me;
  NET.creepPool = []; NET.candyPool = [];
  NET._lastRound = undefined;
  G.cam.x = me.x; G.cam.y = me.y;
  NT.input && NT.input.reset();
  G.state = 'play';
  NT.log('已连接房主，等待快照…', '#8fd3ff');
};

/* ---------- 房主：收操作 ---------- */
NET.onInput = function (m) {
  NET.remoteMv = m.mv || [0, 0];
};
NET.onAct = function (k) {
  const h = NET.hero, U = NT.U;
  if (k === 'dep') { if (!NT.deposit(h)) NT.log('队友想交糖但不在罐旁', 'rgba(255,255,255,.5)'); }
  else if (k === 'feed') NT.feedRosh(h);
  else if (k === 'hand') NT.transfer(h, h);
  else if (k === 'tp') {
    if (h.cd.tp > 0) return;
    const b = NT.TEAM[h.team].base; h.cd.tp = 26; h.x = b.x + 40; h.y = b.y;
    U.resolveWalls(h, h.r); NT.fx('ring', h.x, h.y, 70, '#8fd3ff'); NT.log(h.name + ' 回城', '#8fd3ff');
  } else if (k === 'buyback') NT.buyback(h);
  else if (k === 'blink') NT.useItem(h, 'blink');
};
NET.autoTarget = function (h) {
  let best = null, bd = 700 * 700;
  for (const e of G.heroes) {
    if (e.team === h.team || e.dead || !e.isTargetable(h.team)) continue;
    const d = NT.U.d2(e.x, e.y, h.x, h.y); if (d < bd) { bd = d; best = e; }
  }
  if (G.roshan) { const d = NT.U.d2(G.roshan.x, G.roshan.y, h.x, h.y); if (d < bd) best = G.roshan; }
  return best;
};

/* ---------- 房主：15Hz 发快照 ---------- */
function heroPack(h) {
  const b = h.buff;
  return {
    id: h.def.id, tm: h.team, x: r1(h.x), y: r1(h.y), hp: r1(h._hp), mhp: r1(h.maxHpNow),
    mp: r1(h.mana || 0), lv: h.level, cd: h.candy, g: h.gold | 0, k: h.kills, dep: h.deposited,
    d: h.dead ? 1 : 0, dt: r1(h.deadT), rt: r1(h.respawnT), bb: h.buybacks | 0,
    i: h.items.join(','),
    q: r1(h.cd.q), w: r1(h.cd.w), e: r1(h.cd.e), r: r1(h.cd.r),
    tp: r1(h.cd.tp || 0), it: r1(h.cd.item || 0),
    st: (b.stun > 0 ? 1 : 0) | (b.silence > 0 ? 2 : 0) | (b.invis > 0 ? 4 : 0) | (b.shield > 0 ? 8 : 0),
    f: h.face,
  };
}
function heroUnpack(p, h) {
  h.x = p.x; h.y = p.y; h._hp = p.hp; h._mp = p.mp; h.level = p.lv;
  h.candy = p.cd; h.gold = p.g; h.kills = p.k; h.deposited = p.dep; h.face = p.f || 1;
  h.items = (p.i || '').split(',').filter(Boolean);
  h.cd.q = p.q; h.cd.w = p.w; h.cd.e = p.e; h.cd.r = p.r;
  h.cd.tp = p.tp; h.cd.item = p.it;
  h.buff.stun = (p.st & 1) ? 0.1 : 0; h.buff.silence = (p.st & 2) ? 0.1 : 0;
  h.buff.invis = (p.st & 4) ? 0.1 : 0; h.buff.shield = (p.st & 8) ? 1 : 0;
  if (p.d && !h.dead) { h.dead = true; h.deadT = p.dt; h.respawnT = p.rt; h._hp = 0; }
  else if (!p.d && h.dead) { h.dead = false; h._hp = p.hp; }
  h.deadT = p.dt; h.respawnT = p.rt;
}

NET.buildSnap = function () {
  const s = {
    t: 'snap', r: G.round, T: r1(G.t), tm: G.teams[0].candy, tn: G.teams[1].candy,
    rw: [G.teams[0].roundWin.join(''), G.teams[1].roundWin.join('')],
    h: G.heroes.map(heroPack),
    c: G.creeps.filter(c => !c.dead).map(c => ({ k: c.name === '小兵' ? 0 : c.name === '肉山宝宝' ? 1 : 2, x: r1(c.x), y: r1(c.y), hp: r1(c._hp), mh: r1(c.maxHpNow), tm: c.neutral ? -1 : c.team })),
    b: G.buildings.map(b => ({ x: r1(b.x), y: r1(b.y), hp: r1(b._hp), mh: r1(b.maxHp0), d: b.dead ? 1 : 0, rt: r1(b.respawnT), dt: r1(b.deadT) })),
    cd: G.candies.map(c => ({ x: r1(c.x), y: r1(c.y), t: r1(c.t) })),
    sk: NT.SKILLS.map(s2 => ({ x: r1(s2.x), y: r1(s2.y), vx: r1(s2.vx), vy: r1(s2.vy) })),
    ro: G.roshan ? { x: r1(G.roshan.x), y: r1(G.roshan.y), hp: r1(G.roshan._hp), mh: r1(G.roshan.maxHpNow), en: G.roshan.enraged ? 1 : 0, fd: G.roshan.feed, dm: G.roshan.demand, tg: G.roshan.target ? G.roshan.target.def.id : '' } : null,
    m: G.msgs.slice(-4).map(m => ({ s: m.txt, c: m.color })),
  };
  return s;
};

NET.pushSnap = function () {
  if (!NET.isHost || !NET.started) return;
  NET.send(NET.buildSnap());
};

/* ---------- 客人：收快照，写进本地实体 ---------- */
NET.applySnap = function (s) {
  if (NET.isHost) return;
  G.round = s.r; G.t = s.T;
  G.teams[0].candy = s.tm; G.teams[1].candy = s.tn;
  if (s.rw) { G.teams[0].roundWin = s.rw[0].split('').map(Number); G.teams[1].roundWin = s.rw[1].split('').map(Number); }
  // 英雄：id 映射
  const map = {};
  const myId = G.player && G.player.def.id;
  for (const p of s.h) {
    let h = NET.heroMap[p.id];
    if (!h) {
      const def = NT.HEROES.find(x => x.id === p.id); if (!def) continue;
      const isMe = (p.id === myId);
      h = new NT.Units.Hero(def, p.tm, p.x, p.y, isMe);
      h.isNet = true; h.ai = null;
      if (!isMe) G.heroes.push(h);
      NET.heroMap[p.id] = h;
    }
    map[p.id] = h;
    if (h === G.player) {
      // 我的英雄：只同步非位置状态，位置本地预测 + 偏差校正
      h._hp = p.hp; h._mp = p.mp; h.level = p.lv; h.candy = p.cd; h.gold = p.g;
      h.kills = p.k; h.deposited = p.dep; h.items = (p.i || '').split(',').filter(Boolean);
      h.cd.q = p.q; h.cd.w = p.w; h.cd.e = p.e; h.cd.r = p.r;
      h.cd.tp = p.tp; h.cd.item = p.it;
      h.buybacks = p.bb;
      h.buff.invis = (p.st & 4) ? 0.1 : 0;
      if (p.d && !h.dead) { h.dead = true; h._hp = 0; }
      else if (!p.d && h.dead) { h.dead = false; h._hp = p.hp; h.x = p.x; h.y = p.y; }
      else if (!h.dead) {
        // 本地预测与房主真值的偏差校正：回城/闪现这类大跳变直接拉回，
        // 减速等小漂移轻推，避免肉眼可见的拉扯
        const ex = p.x - h.x, ey = p.y - h.y, e2 = ex * ex + ey * ey;
        if (e2 > 260 * 260) { h.x = p.x; h.y = p.y; }
        else if (e2 > 60 * 60) { h.x += ex * 0.35; h.y += ey * 0.35; }
      }
    } else {
      heroUnpack(p, h);
      h._tx = p.x; h._ty = p.y; // 渲染插值目标
    }
  }
  G.heroes = [G.player].concat(Object.values(map).filter(h => h !== G.player));
  NET.peerHero = map[NET.peerPick] || NET.peerHero;
  // 小兵
  NET.creepPool = s.c.map(e => ({ k: e.k, x: e.x, y: e.y, hp: e.hp, mh: e.mh, tm: e.tm }));
  // 建筑
  G.buildings.forEach((b, i) => { const p = s.b[i]; if (p) { b._hp = p.hp; b.dead = !!p.d; b.deadT = p.dt; b.respawnT = p.rt; } });
  // 糖果
  NET.candyPool = s.cd;
  // 弹道（只用于渲染）
  NT.SKILLS.length = 0;
  for (const p2 of (s.sk || [])) NT.SKILLS.push({ t: 'shot', x: p2.x, y: p2.y, vx: p2.vx, vy: p2.vy });
  // 肉山
  if (s.ro) {
    if (!G.roshan) { G.roshan = new NT.Units.Roshan(s.ro.x, s.ro.y, G.round); }
    const r = G.roshan; r.x = s.ro.x; r.y = s.ro.y; r._hp = s.ro.hp; r.enraged = !!s.ro.en;
    r.feed = s.ro.fd; r.demand = s.ro.dm; r.maxHp = s.ro.mh;
    r._tx = s.ro.x; r._ty = s.ro.y;
    r.target = s.ro.tg ? (map[s.ro.tg] || null) : null;
  } else G.roshan = null;
  // 消息
  if (s.m) G.msgs = s.m.map(m => ({ txt: m.s, color: m.c, t: 4 }));
  NET.lastSnap = performance.now();
  NET.netOk = true;
  // 轮次切换横幅（快照驱动）
  if (NET._lastRound !== undefined && s.r !== NET._lastRound) {
    NT.ui && NT.ui.netRoundBanner(NET._lastRound, s.tm, s.tn);
  }
  NET._lastRound = s.r;
};

/* ---------- 房主每帧：驱动队友英雄（收其摇杆输入）+ 定时快照 ---------- */
NET.hostPre = function (dt) {
  const h = NET.hero;
  if (h && !h.dead && !(h.buff.stun > 0)) {
    const mv = NET.remoteMv || [0, 0];
    const len = Math.hypot(mv[0], mv[1]);
    if (len > 0.12) {
      const k = Math.min(1, len) / len;
      h.x += mv[0] * k * h.spd * dt; h.y += mv[1] * k * h.spd * dt;
      NT.U.resolveWalls(h, h.r);
      h.face = mv[0] >= 0 ? 1 : -1;
    }
  }
  NET.snT -= dt;
  if (NET.snT <= 0) { NET.snT = 1 / 15; NET.pushSnap(); }
};

/* ---------- 客人每帧：本地预测 + 向快照目标插值 ---------- */
NET.clientTick = function (dt) {
  const p = G.player;
  // 掉线检测：2.5s 无快照 = 房主失联
  if (NET.lastSnap && performance.now() - NET.lastSnap > 2500 && !NET.hostLost) NET.hostGone();
  // 队友/敌方英雄插值
  const k = 1 - Math.pow(0.0001, dt);
  for (const h of G.heroes) {
    if (h === p || h._tx == null) continue;
    h.x = U.lerp(h.x, h._tx, k); h.y = U.lerp(h.y, h._ty, k);
  }
  if (G.roshan && G.roshan._tx != null) {
    G.roshan.x = U.lerp(G.roshan.x, G.roshan._tx, k);
    G.roshan.y = U.lerp(G.roshan.y, G.roshan._ty, k);
  }
  // 小兵/糖果：直接对齐快照（数量多、个体小，硬贴无感）
  G.creeps = NET.creepPool.map(e => {
    let c = NET._creepReuse && NET._creepReuse.shift();
    if (!c) c = { kind: 'creep', r: 18, dead: false, items: [], cd: {}, buff: {}, name: ['小兵', '肉山宝宝', '野怪'][e.k] };
    c.x = e.x; c.y = e.y; c._hp = e.hp; c.maxHp = e.mh; c.maxHpNow = e.mh; c.team = e.tm; c.neutral = e.tm === -1;
    c.baby = e.k === 1; c._mp = 0; c.candy = 0;
    return c;
  });
  G.candies = NET.candyPool.map(e => ({ x: e.x, y: e.y, t: e.t, n: 1 }));
  // 镜头跟随自己
  if (p) {
    G.cam.x = U.lerp(G.cam.x, p.x, 1 - Math.pow(0.0016, dt));
    G.cam.y = U.lerp(G.cam.y, p.y, 1 - Math.pow(0.0016, dt));
  }
  G.shake = Math.max(0, G.shake - dt * 40);
  for (const f of G.fx) f.t -= dt;
  G.fx = G.fx.filter(f => f.t > 0);
  for (const t of G.texts) { t.t -= dt; t.y -= 34 * dt; }
  G.texts = G.texts.filter(t => t.t > 0);
  for (const m of G.msgs) m.t -= dt;
  G.msgs = G.msgs.filter(m => m.t > 0);
  NT.ui && NT.ui.update(dt);
  // 20Hz 上报输入
  NET.pingT -= dt;
  if (NET.pingT <= 0) {
    NET.pingT = 1 / 20;
    const mv = NT.input.joy.on ? [r1(NT.input.joy.dx), r1(NT.input.joy.dy)] : [r1(NT.input.move.x), r1(NT.input.move.y)];
    const key = mv.join(',');
    NET.send({ t: 'inp', mv });
    NET.send({ t: 'ping', n: performance.now() });
    NET._lastMv = key;
  }
};

/* ---------- 客人发操作 ---------- */
NET.clientAct = function (key) {
  if (key === 'shop') { NT.ui && NT.ui.toggleShop(); return; }
  NET.send({ t: 'act', k: key });
};
NET.clientCast = function (k) { NET.send({ t: 'cast', k }); };
NET.clientBuy = function (id) { NET.send({ t: 'buy', id }); };

NET.sendOver = function () {
  const ts = G.teams.map(t => ({ cd: t.candy, rw: t.roundWin, rk: t.roshKills, wk: t.wellsKilled, vl: t.vatsLost, sc: t.score }));
  NET.send({ t: 'over', teams: ts });
};
NET.sendReload = function () { NET.send({ t: 'reload' }); };

/* ---------- 断线处理 ---------- */
NET.peerGone = function () { // 房主侧：队友掉线 → AI 接管
  if (NET.peerLost) return;
  NET.peerLost = true; NET.peerJoined = false;
  const h = NET.hero;
  if (h && !h.ai) { h.ai = new NT.HeroAI(h); h.isNet = false; }
  NT.log('队友掉线，AI 已接管其英雄（重连可归队）', '#ffb05e');
  NT.ui && NT.ui.netStatus();
};
NET.hostGone = function () { // 客人侧：房主失联 → 提示
  if (NET.hostLost) return;
  NET.hostLost = true;
  NT.log('与房主失联，等待重连…', '#ff6b6b');
  const d = document.getElementById('netLost');
  if (d) { d.style.display = 'flex'; }
  NT.ui && NT.ui.netStatus();
};

})();
