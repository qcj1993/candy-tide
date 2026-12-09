(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, G = NT.G;

const IN = NT.input = {
  joy: { on: false, id: null, ox: 0, oy: 0, x: 0, y: 0, dx: 0, dy: 0 },
  aim: { x: 0, y: 0 }, keys: {}, move: { x: 0, y: 0 },
  R: 62,
  reset() { this.joy.on = false; this.joy.dx = this.joy.dy = 0; this.move = { x: 0, y: 0 }; },

  aimWorld(h) {
    const p = h || G.player || { x: 1300, y: 850 };
    let x = this.aim.x, y = this.aim.y;
    if (!x && !y) { const t = nearestTarget(p); if (t) { x = t.x - p.x; y = t.y - p.y; } else { x = p.face; y = 0; } }
    return { x: p.x + x, y: p.y + y };
  },
};

function nearestTarget(p) {
  let best = null, bd = 700 * 700;
  for (const e of G.heroes) {
    if (e.team === p.team || e.dead || !e.isTargetable(p.team)) continue;
    const d = U.d2(e.x, e.y, p.x, p.y); if (d < bd) { bd = d; best = e; }
  }
  if (G.roshan) { const d = U.d2(G.roshan.x, G.roshan.y, p.x, p.y); if (d < bd) best = G.roshan; }
  return best;
}

/* ---------- 摇杆移动 ---------- */
IN.update = function (dt) {
  const p = G.player;
  if (!p || p.dead) return;
  let mx = this.move.x, my = this.move.y;
  if (this.joy.on) { mx = this.joy.dx; my = this.joy.dy; }
  const len = Math.hypot(mx, my);
  if (len > 0.12) {
    const k = Math.min(1, len) / len;
    p.x += mx * k * p.spd * dt; p.y += my * k * p.spd * dt;
    U.resolveWalls(p, p.r);
    p.face = mx >= 0 ? 1 : -1;
  }
};

/* ---------- 触摸 ---------- */
IN.bind = function (canvas) {
  const btns = {};
  document.querySelectorAll('[data-act]').forEach(el => btns[el.dataset.act] = el);
  IN.btns = btns;

  const active = new Map();

  function down(e) {
    if (G.state !== 'play') return;
    for (const t of e.changedTouches) {
      const x = t.clientX, y = t.clientY;
      if (NT.render.minimapTap(x, y)) { active.set(t.identifier, 'mini'); continue; }
      const b = hitBtn(x, y);
      if (b) { active.set(t.identifier, b); press(b); continue; }
      if (!IN.joy.on && x < innerWidth * 0.55 && y > innerHeight * 0.35) {
        IN.joy.on = true; IN.joy.id = t.identifier; IN.joy.ox = x; IN.joy.oy = y;
        IN.joy.x = x; IN.joy.y = y; IN.joy.dx = 0; IN.joy.dy = 0;
        active.set(t.identifier, 'joy');
        NT.ui && NT.ui.showJoy(x, y);
      }
    }
    e.preventDefault();
  }
  function move(e) {
    for (const t of e.changedTouches) {
      if (active.get(t.identifier) === 'joy' && t.identifier === IN.joy.id) {
        IN.joy.x = t.clientX; IN.joy.y = t.clientY;
        let dx = t.clientX - IN.joy.ox, dy = t.clientY - IN.joy.oy;
        const d = Math.hypot(dx, dy);
        if (d > IN.R) { dx = dx / d * IN.R; dy = dy / d * IN.R; }
        IN.joy.dx = dx / IN.R; IN.joy.dy = dy / IN.R;
        NT.ui && NT.ui.moveJoy(dx, dy);
      }
    }
    e.preventDefault();
  }
  function up(e) {
    for (const t of e.changedTouches) {
      const k = active.get(t.identifier);
      if (k === 'joy' && t.identifier === IN.joy.id) {
        IN.joy.on = false; IN.joy.dx = IN.joy.dy = 0; IN.joy.id = null;
        NT.ui && NT.ui.hideJoy();
      } else if (k && k !== 'mini') release(k);
      active.delete(t.identifier);
    }
    e.preventDefault();
  }
  canvas.addEventListener('touchstart', down, { passive: false });
  canvas.addEventListener('touchmove', move, { passive: false });
  canvas.addEventListener('touchend', up, { passive: false });
  canvas.addEventListener('touchcancel', up, { passive: false });

  // 鼠标（桌面调试）
  canvas.addEventListener('mousedown', e => {
    if (G.state !== 'play') return;
    if (NT.render.minimapTap(e.clientX, e.clientY)) return;
    IN.move = { x: 0, y: 0 };
    IN.joy.on = true; IN.joy.id = 'm'; IN.joy.ox = e.clientX; IN.joy.oy = e.clientY;
    IN.joy.x = e.clientX; IN.joy.y = e.clientY; IN.joy.dx = 0; IN.joy.dy = 0;
    NT.ui && NT.ui.showJoy(e.clientX, e.clientY);
  });
  addEventListener('mousemove', e => {
    if (!IN.joy.on || IN.joy.id !== 'm') return;
    let dx = e.clientX - IN.joy.ox, dy = e.clientY - IN.joy.oy;
    const d = Math.hypot(dx, dy); if (d > IN.R) { dx = dx / d * IN.R; dy = dy / d * IN.R; }
    IN.joy.dx = dx / IN.R; IN.joy.dy = dy / IN.R;
    NT.ui && NT.ui.moveJoy(dx, dy);
  });
  addEventListener('mouseup', () => {
    if (IN.joy.id === 'm') { IN.joy.on = false; IN.joy.id = null; IN.joy.dx = IN.joy.dy = 0; NT.ui && NT.ui.hideJoy(); }
  });
  canvas.addEventListener('contextmenu', e => e.preventDefault());

  // 键盘
  addEventListener('keydown', e => {
    const k = e.key.toLowerCase();
    IN.keys[k] = 1;
    if (G.state !== 'play') return;
    if (k === 'q' || k === 'w' || k === 'e' || k === 'r') cast(k);
    if (k === ' ') { e.preventDefault(); act('dep'); }
    if (k === 'f') act('feed');
    if (k === 'g') act('hand');
    if (k === 't') act('tp');
    if (k === 'b') act('buyback');
    if (k === '1') act('blink');
  });
  addEventListener('keyup', e => { IN.keys[e.key.toLowerCase()] = 0; });

  for (const key in btns) {
    const b = btns[key];
    b.addEventListener('touchstart', e => { e.preventDefault(); e.stopPropagation(); press(key); }, { passive: false });
    b.addEventListener('touchend', e => { e.preventDefault(); e.stopPropagation(); release(key); }, { passive: false });
    b.addEventListener('mousedown', e => { e.preventDefault(); press(key); });
    b.addEventListener('mouseup', e => { e.preventDefault(); release(key); });
  }

  function hitBtn(x, y) {
    for (const key in btns) {
      const r = btns[key].getBoundingClientRect();
      if (x >= r.left - 8 && x <= r.right + 8 && y >= r.top - 8 && y <= r.bottom + 8) return key;
    }
    return null;
  }
  function press(key) {
    const el = btns[key]; if (el) el.classList.add('on');
    if (['q', 'w', 'e', 'r'].indexOf(key) >= 0) cast(key);
    else act(key);
  }
  function release(key) { const el = btns[key]; if (el) el.classList.remove('on'); }

  function cast(k) {
    if (NT.net.on && !NT.net.isHost) { NT.net.clientCast(k); return; }
    const p = G.player; if (!p || p.dead) return;
    const tgt = nearestTarget(p);
    const def = p.def[k];
    let tx = p.x, ty = p.y;
    if (tgt) { tx = tgt.x; ty = tgt.y; }
    else { const a = IN.aimWorld(p); tx = a.x; ty = a.y; }
    if (def && (def.type === 'shield' || def.type === 'invis' || def.type === 'haste')) { tx = p.x; ty = p.y; }
    if (def && def.type === 'heal' && !tgt) { tx = p.x; ty = p.y; }
    NT.castSkill(p, k, tx, ty);
  }
  function act(key) {
    if (NT.net.on && !NT.net.isHost) { NT.net.clientAct(key); return; }
    const p = G.player; if (!p || p.dead) return;
    if (key === 'dep') {
      const n = NT.deposit(p);
      if (!n) NT.log('走到己方糖罐旁才能交糖', '#ffd76b');
    } else if (key === 'feed') {
      if (!NT.feedRosh(p)) NT.log('需要靠近肉山且有糖果', '#ffd76b');
    } else if (key === 'hand') {
      NT.transfer(p, p);
    } else if (key === 'tp') {
      if (p.cd.tp > 0) { NT.log('回城冷却 ' + Math.ceil(p.cd.tp) + 's', '#8fd3ff'); return; }
      const b = NT.TEAM[p.team].base;
      p.cd.tp = 26;
      p.x = b.x + 40; p.y = b.y; U.resolveWalls(p, p.r);
      NT.fx('ring', p.x, p.y, 70, '#8fd3ff'); NT.snd && NT.snd('tp');
      NT.log('已回城', '#8fd3ff');
    } else if (key === 'buyback') {
      NT.buyback(p);
    } else if (key === 'blink') {
      NT.useItem(p, 'blink');
    } else if (key === 'shop') {
      NT.ui && NT.ui.toggleShop();
    }
  }
};

/* 键盘方向补充 + 回城 CD */
IN.tick = function (dt) {
  const p = G.player; if (!p) return;
  const k = this.keys;
  let x = 0, y = 0;
  if (k['arrowleft']) x -= 1;
  if (k['arrowright']) x += 1;
  if (k['arrowdown']) y += 1;
  if (k['arrowup']) y -= 1;
  if (x || y) this.move = { x, y }; else if (!this.joy.on) this.move = { x: 0, y: 0 };
  p.cd.tp = Math.max(0, (p.cd.tp || 0) - dt);
  p.cd.item = Math.max(0, (p.cd.item || 0) - dt);
};

})();
