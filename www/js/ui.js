(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, G = NT.G, TEAM = NT.TEAM;

const UI = NT.ui = {};
let el = {};

UI.init = function () {
  ['heroPick', 'diff', 'startBtn', 'hud', 'score', 'r1', 'r2', 'r3', 'timer', 'round',
    'joy', 'joyKnob', 'log', 'banner', 'over', 'overBox', 'shop', 'shopList', 'shopGold',
    'respawn', 'muteBtn', 'pauseBtn', 'pauseMenu', 'resumeBtn', 'quitBtn',
    'depN', 'roshTip'].forEach(id => el[id] = document.getElementById(id));
  el.dep = document.querySelector('[data-act="dep"]');
  el.skills = document.querySelectorAll('.skill');
  el.skills.forEach(s => { s.dataset.k = s.dataset.act; });
};

UI.show = function (id, on) { const e = el[id]; if (e) e.style.display = on ? '' : 'none'; };

/* ---------- 摇杆视觉 ---------- */
UI.showJoy = function (x, y) {
  if (!el.joy) return;
  el.joy.style.display = 'block';
  el.joy.style.left = (x - 62) + 'px'; el.joy.style.top = (y - 62) + 'px';
  el.joyKnob.style.transform = 'translate(0px,0px)';
};
UI.moveJoy = function (dx, dy) {
  if (!el.joyKnob) return;
  const d = Math.hypot(dx, dy), R = NT.input.R;
  const k = d > R ? R / d : 1;
  el.joyKnob.style.transform = 'translate(' + (dx * k) + 'px,' + (dy * k) + 'px)';
};
UI.hideJoy = function () { if (el.joy) el.joy.style.display = 'none'; };

/* ---------- 每帧 HUD ---------- */
UI.update = function (dt) {
  const p = G.player;
  if (el.timer) el.timer.textContent = U.fmt(G.t);
  if (el.round) el.round.textContent = '第 ' + G.round + '/' + C.ROUNDS + ' 轮';
  if (el.score) {
    el.score.innerHTML = '<b style="color:#7fd66b">' + G.teams[0].candy + '</b><span>糖果</span><b style="color:#e3604f">' + G.teams[1].candy + '</b>';
  }
  if (el.r1) {
    for (let i = 0; i < 3; i++) {
      const a = G.teams[0].roundWin[i], b = G.teams[1].roundWin[i];
      const e = el['r' + (i + 1)];
      e.className = 'rp' + (a ? ' w0' : b ? ' w1' : '');
    }
  }
  if (el.depN) el.depN.textContent = p ? p.candy : 0;
  // 技能 CD
  el.skills.forEach(s => {
    const k = s.dataset.act;
    if (['q', 'w', 'e', 'r'].indexOf(k) < 0) return;
    const def = p && p.def[k];
    if (!def) { s.style.display = 'none'; return; }
    s.style.display = '';
    s.querySelector('.nm').textContent = def.name;
    const cd = p ? p.cd[k] : 0;
    const max = def.cd;
    s.classList.toggle('cd', cd > 0);
    s.classList.toggle('nomana', p ? p.mana < def.mana : false);
    let mask = s.querySelector('.mask');
    if (!mask) { mask = document.createElement('div'); mask.className = 'mask'; s.appendChild(mask); }
    mask.style.height = (cd > 0 ? (cd / max * 100) : 0) + '%';
    let t = s.querySelector('.cdt');
    if (!t) { t = document.createElement('div'); t.className = 'cdt'; s.appendChild(t); }
    t.textContent = cd > 0.1 ? Math.ceil(cd) : '';
  });
  // 肉山提示
  if (el.roshTip) {
    const r = G.roshan;
    if (r && r.target === G.player) {
      el.roshTip.style.display = 'block';
      el.roshTip.textContent = r.enraged ? '肉山在追杀你！跑回糖罐或等队友接班' : '肉山点名你：走近按 交糖 ' + r.feed + '/' + r.demand;
    } else if (r && r.target) {
      el.roshTip.style.display = 'block';
      el.roshTip.textContent = '肉山点名 ' + r.target.name + '（' + TEAM[r.target.team].name + '）' + (r.target.team === 0 ? ' · 可靠近按交糖接班' : ' · 别让它死太快');
    } else el.roshTip.style.display = 'none';
  }
  // 死亡遮罩
  if (el.respawn) {
    if (p && p.dead) {
      el.respawn.style.display = 'flex';
      const left = Math.max(0, p.respawnT - p.deadT);
      el.respawn.querySelector('.rt').textContent = Math.ceil(left) + 's';
      el.respawn.querySelector('.bb').style.display = p.buybacks > 0 ? '' : 'none';
    } else el.respawn.style.display = 'none';
  }
  // 日志
  if (el.log) {
    const html = G.msgs.map(m => '<div style="color:' + m.color + ';opacity:' + U.clamp(m.t, 0, 1) + '">' + m.txt + '</div>').join('');
    if (el.log.dataset.h !== G.msgs.map(m => m.txt).join('|')) { el.log.innerHTML = html; el.log.dataset.h = G.msgs.map(m => m.txt).join('|'); }
  }
  // 商店
  if (el.shop && el.shop.style.display !== 'none') renderShop();
};

UI.roundBanner = function (r) {
  if (!el.banner) return;
  el.banner.style.display = 'block';
  el.banner.innerHTML = '<div class="bt">第 ' + r.round + ' 轮结束</div><div class="bs">'
    + '<span style="color:#7fd66b">天辉 ' + r.a + '</span> · <span style="color:#e3604f">夜魇 ' + r.b + '</span>'
    + (r.w < 0 ? ' 平局' : ' ' + TEAM[r.w].name + '胜') + '</div>';
  setTimeout(() => { el.banner.style.display = 'none'; }, 4200);
};

UI.playerDied = function (h) { };

/* ---------- 商店 ---------- */
UI.toggleShop = function (force) {
  const on = force != null ? force : el.shop.style.display === 'none';
  el.shop.style.display = on ? 'flex' : 'none';
  if (on) renderShop();
};
function renderShop() {
  const p = G.player; if (!p) return;
  el.shopGold.textContent = p.gold;
  el.shopList.innerHTML = NT.ITEMS.map(it => {
    const has = p.hasItem(it.id);
    const ok = !has && p.gold >= it.cost;
    return '<div class="item' + (has ? ' have' : ok ? '' : ' off') + '" data-item="' + it.id + '">'
      + '<div class="in">' + it.name + '</div><div class="id">' + it.desc + '</div>'
      + '<div class="ic">' + (has ? '已拥有' : it.cost + ' 金') + '</div></div>';
  }).join('') + '<div class="item" data-item="_close"><div class="in">关闭</div><div class="id">回到战场</div><div class="ic">—</div></div>';
  el.shopList.querySelectorAll('[data-item]').forEach(n => {
    n.onclick = () => {
      const id = n.dataset.item;
      if (id === '_close') { UI.toggleShop(false); return; }
      if (NT.net.on && !NT.net.isHost) NT.net.clientBuy(id);
      else NT.buy(p, id);
      renderShop();
    };
  });
}
NT.buy = function (p, id) {
  const it = NT.ITEMS.find(i => i.id === id);
  if (!it || p.hasItem(id)) return;
  if (U.dist(p, TEAM[p.team].base) > 300) { NT.log('需要回到己方泉水', '#ff8a8a'); return; }
  if (p.gold < it.cost) { NT.log('金币不足', '#ff8a8a'); return; }
  p.gold -= it.cost; p.items.push(id);
  NT.log('购买 ' + it.name, '#ffe08a'); NT.snd && NT.snd('coin');
};
NT.buyback = function (p) {
  if (!p.dead || p.buybacks <= 0) return;
  const cost = 200 + p.level * 40;
  if (p.gold < cost) { NT.log('买活需要 ' + cost + ' 金', '#ff8a8a'); return; }
  p.gold -= cost; p.buybacks--; p.deadT = p.respawnT;
  NT.log('买活成功', '#ffe08a');
};

/* ---------- 结算 ---------- */
UI.gameOver = function () {
  const t0 = G.teams[0], t1 = G.teams[1];
  const win = t0.score >= t1.score;
  const rows = ['提交糖果', '轮次胜利', '肉山击杀', '摧毁糖井', '糖罐被抢', '总积分'].map((k, i) => {
    const va = [t0.candy, t0.roundWin.filter(Boolean).length, t0.roshKills, t0.wellsKilled, t0.vatsLost, t0.score][i];
    const vb = [t1.candy, t1.roundWin.filter(Boolean).length, t1.roshKills, t1.wellsKilled, t1.vatsLost, t1.score][i];
    const hl = k === '总积分' ? ' style="font-weight:700;border-top:1px solid rgba(255,255,255,.25)"' : '';
    return '<tr' + hl + '><td>' + k + '</td><td>' + va + '</td><td>' + vb + '</td></tr>';
  }).join('');
  el.overBox.innerHTML = '<h2 style="color:' + (win ? '#a8f0a0' : '#ff9a8f') + '">' + (win ? '天辉胜利！' : '夜魇胜利') + '</h2>'
    + '<p style="opacity:.8;margin:2px 0 10px">你操控的英雄：' + G.player.name + ' · 击杀 ' + G.player.kills
    + ' · 个人提交 ' + G.player.deposited + ' 糖</p>'
    + '<table class="sc"><tr><th></th><th style="color:#7fd66b">天辉</th><th style="color:#e3604f">夜魇</th></tr>' + rows + '</table>'
    + '<div class="btnrow">' + (NT.net.on ? (NT.net.isHost ? '<button class="big" id="againBtn">再来一局</button>' : '<button class="big" id="waitHostBtn" disabled>等待房主再来一局…</button>') : '<button class="big" id="againBtn">再来一局</button>') + '<button class="ghost" id="menuBtn">返回选人</button></div>';
  el.over.style.display = 'flex';
  const again = document.getElementById('againBtn'), back = document.getElementById('menuBtn');
  if (again) again.onclick = () => {
    el.over.style.display = 'none';
    if (NT.net.on && NT.net.isHost) {
      // 房主重开：重建局并把客人拉回来（客人收到 start 会重建骨架）
      NT.net.hostStart(NT.net.hero ? NT.net.hero.def.id : NT.net.myPick, NT.net.peerPick, G.diff);
      NT.net.peerLost = false;
      return;
    }
    NT.newGame(G.player.def.id, G.diff);
  };
  if (back) back.onclick = () => location.reload();
  NT.log(win ? '胜利！加权总积分 ' + t0.score + ' : ' + t1.score : '惜败 ' + t0.score + ' : ' + t1.score, win ? '#a8f0a0' : '#ff9a8f');
};

UI.pause = function (on) {
  G.paused = !!on;
  if (el.pauseMenu) el.pauseMenu.style.display = on ? 'flex' : 'none';
};

/* ---------- 联机状态 ---------- */
UI.netStatus = function () {
  const NET = NT.net;
  if (!NET.on) { if (NET.onLobbyChange) NET.onLobbyChange(); return; }
  UI.netChip();
};
UI.netChip = function () {
  const NET = NT.net, c = document.getElementById('netChip');
  if (!c) return;
  if (!NET.on) { c.style.display = 'none'; return; }
  c.style.display = '';
  const lost = NET.peerLost || NET.hostLost;
  c.innerHTML = (NET.isHost ? '房主' : '客人') + ' · '
    + (lost ? '<span style="color:#ff8a8a">失联</span>' : '<span style="color:#8fd3ff">' + (NET.ping != null ? NET.ping + 'ms' : '连接中') + '</span>');
};
UI.netRoundBanner = function (round, a, b) {
  if (!el.banner) return;
  el.banner.style.display = 'block';
  el.banner.innerHTML = '<div class="bt">第 ' + round + ' 轮结束</div><div class="bs">'
    + '<span style="color:#7fd66b">天辉 ' + a + '</span> · <span style="color:#e3604f">夜魇 ' + b + '</span></div>';
  setTimeout(() => { el.banner.style.display = 'none'; }, 4200);
};

})();
