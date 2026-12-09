(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, MAP = NT.MAP, TEAM = NT.TEAM, G = NT.G;

/* ================= 英雄 AI ================= */
class HeroAI {
  constructor(hero) {
    this.h = hero;
    this.next = 0.1;
    this.goal = 'farm'; this.tx = hero.x; this.ty = hero.y;
    this.repath = 0; this.repurchase = 20;
    this.skillOrder = ['r', 'e', 'w', 'q'];
  }
  reset() { this.goal = 'farm'; this.next = 0; }
  get D() {
    const d = G.diff;
    return { aim: 0.55 + d * 0.22, react: 0.85 - d * 0.25, dmgMul: 0.8 + d * 0.18, use: 0.5 + d * 0.24 };
  }
  enemies() { return G.heroes.filter(e => e.team !== this.h.team && !e.dead && e.isTargetable(this.h.team)); }
  allies() { return G.heroes.filter(e => e.team === this.h.team && !e.dead); }

  think(dt) {
    const h = this.h;
    if (h.dead) return;
    this.next -= dt;
    if (this.next > 0) { this.steer(dt); return; }
    this.next = this.D.react * (0.7 + Math.random() * 0.6);
    this.decide();
    this.steer(dt);
  }

  decide() {
    const h = this.h, D = this.D;
    const hpR = h._hp / h.maxHpNow;
    const foes = this.enemies();
    const foe = foes.length ? foes.reduce((a, b) => U.dist(h, a) < U.dist(h, b) ? a : b) : null;
    const fd = foe ? U.dist(h, foe) : 9e9;
    const r = G.roshan;

    // 商店
    this.repurchase -= this.next;
    if (h.gold > 300 && U.dist(h, TEAM[h.team].base) < 260) this.shop();

    // 1) 被肉山点名 → 交糖 / 逃
    if (r && r.target === h && !h.dead) {
      if (h.candy >= r.demand - r.feed) { this.goal = 'feed'; return; }
      if (h.candy > 0) {
        const mate = this.allies().filter(a => a !== h && a.candy > h.candy).sort((a, b) => U.dist(h, a) - U.dist(h, b))[0];
        if (mate) { this.goal = 'hand'; this.tx = mate.x; this.ty = mate.y; return; }
      }
      this.goal = 'fleeRosh'; return;
    }
    // 2) 队友被点名且糖不够 → 去接班(前排/辅助)
    if (r && r.target && r.target.team === h.team && r.target !== h && !r.enraged) {
      const t = r.target;
      if ((h.role === '前排' || h.role === '辅助') && h.candy === 0 && U.dist(h, r) < 900 && hpR > 0.6) {
        this.goal = 'tank'; this.tx = r.x; this.ty = r.y; return;
      }
    }
    // 3) 濒死撤退
    const canFight = h.role === '前排' ? 0.28 : 0.42;
    if (hpR < canFight && fd < 520) { this.goal = 'back'; return; }
    // 4) 抢糖井/糖罐
    const well = this.targetWell();
    // 5) 团战
    const strong = foes.filter(f => U.dist(h, f) < 460);
    const mine = this.allies().filter(a => U.dist(h, a) < 520);
    if (foe && fd < 420 && (mine.length >= strong.length || hpR > 0.85) && h.role !== '机动') {
      this.goal = 'fight'; this.tx = foe.x; this.ty = foe.y; return;
    }
    // 6) 运糖
    if (h.candy >= (h.role === '机动' ? 3 : 5)) { this.goal = 'deposit'; return; }
    // 7) 打肉山（第三阶段或血少）
    if (r && !r.enraged && h.role !== '机动' && U.dist(h, r) < 620 && hpR > 0.65) { this.goal = 'rosh'; return; }
    // 8) 推糖井
    if (well && hpR > 0.6) { this.goal = 'siege'; this.tx = well.x; this.ty = well.y; return; }
    // 9) 捡糖
    const cand = nearestCandy(h, 900);
    if (cand) { this.goal = 'candy'; this.tx = cand.x; this.ty = cand.y; return; }
    // 10) 追残血敌英雄
    const weak = foes.filter(f => f._hp / f.maxHpNow < 0.4 && U.dist(h, f) < 620 && f.candy > 0);
    if (weak.length && (h.role === '爆发' || h.role === '团战')) {
      this.goal = 'fight'; this.tx = weak[0].x; this.ty = weak[0].y; return;
    }
    // 11) 打架
    if (foe && fd < 520 && Math.random() < D.use + 0.25) { this.goal = 'fight'; this.tx = foe.x; this.ty = foe.y; return; }
    // 12) 补刀野/兵
    this.goal = 'farm';
    const tgt = nearestFarmable(h, 1400, h.team);
    if (tgt) { this.tx = tgt.x; this.ty = tgt.y; }
  }

  targetWell() {
    const h = this.h;
    const list = G.buildings.filter(b => !b.isVat && b.team !== h.team && !b.dead);
    const vats = G.buildings.filter(b => b.isVat && b.team !== h.team && !b.dead);
    const wellsDown = list.length === 0;
    const pool = wellsDown ? vats : list;
    if (!pool.length) return null;
    return pool.sort((a, b) => U.dist(h, a) - U.dist(h, b))[0];
  }

  steer(dt) {
    const h = this.h, D = this.D;
    let tx = this.tx, ty = this.ty, stop = 0, atk = null;

    switch (this.goal) {
      case 'fight': {
        atk = nearestEnemy(h, h.range + 120, h.team);
        const e = nearestEnemy(h, 1e9, h.team);
        if (e) {
          tx = e.x; ty = e.y;
          stop = (h.range > 200 ? h.range * 0.82 : h.range * 0.7);
          if (h._hp / h.maxHpNow < 0.35 && e._hp / e.maxHpNow > 0.5) { tx = h.x * 2 - e.x; ty = h.y * 2 - e.y; }
        }
        this.trySkills(e, D);
        break;
      }
      case 'siege': {
        const b = G.buildings.filter(x => x.team !== h.team && !x.dead).sort((a, c) => U.dist(h, a) - U.dist(h, c))[0];
        if (b) { atk = b; tx = b.x; ty = b.y; stop = b.r + h.range * 0.85; }
        this.trySkills(b, D);
        break;
      }
      case 'rosh': {
        const r = G.roshan;
        if (r) { atk = r; tx = r.x; ty = r.y; stop = r.r + h.range * 0.85; this.trySkills(r, D); }
        else this.goal = 'farm';
        break;
      }
      case 'feed': {
        const r = G.roshan;
        if (r) {
          const d = U.dist(h, r);
          if (d < 190) { NT.feedRosh(h); return; }
          tx = r.x; ty = r.y;
        } else this.goal = 'farm';
        break;
      }
      case 'hand': {
        if (U.dist(h, { x: tx, y: ty }) < 120) { NT.transfer(h, { x: tx, y: ty }); this.goal = 'back'; return; }
        break;
      }
      case 'tank': {
        const r = G.roshan;
        if (r) {
          if (U.dist(h, r) < 170) { NT.feedRosh(h); return; }
          tx = r.x; ty = r.y;
        } else this.goal = 'farm';
        break;
      }
      case 'fleeRosh': {
        const r = G.roshan;
        if (r) {
          tx = TEAM[h.team].base.x; ty = TEAM[h.team].base.y;
          if (h.isPlayer) { }
          // 顺手交糖给糖罐
          const vat = G.buildings.find(b => b.isVat && b.team === h.team);
          if (vat && U.dist(h, vat) < C.DEPOSIT_RADIUS + vat.r) NT.deposit(h);
        } else this.goal = 'farm';
        break;
      }
      case 'back': {
        const b = TEAM[h.team].base;
        tx = b.x; ty = b.y;
        if (U.dist(h, b) < 240) { h._hp += h.maxHpNow * 0.12 * dt; h.mana += h.maxMana * 0.2 * dt; if (h._hp > h.maxHpNow * 0.92) this.goal = 'farm'; }
        break;
      }
      case 'deposit': {
        const vat = G.buildings.find(b => b.isVat && b.team === h.team && !b.dead);
        if (vat) {
          tx = vat.x; ty = vat.y;
          if (U.dist(h, vat) < C.DEPOSIT_RADIUS + vat.r) { NT.deposit(h); this.goal = 'farm'; }
        } else this.goal = 'farm';
        break;
      }
      case 'candy': break;
      default: {
        const t = nearestFarmable(h, 1500, h.team);
        if (t) { tx = t.x; ty = t.y; if (t.kind === 'creep' && !t.neutral && t.team !== h.team) atk = t._hp < t.maxHpNow ? t : t; }
        const near = nearestEnemy(h, h.range, h.team);
        if (near) atk = near;
        atk = atk || nearestFarmable(h, h.range, h.team, true);
        if (atk) { tx = atk.x; ty = atk.y; stop = (atk.r || 20) + h.range * 0.8; this.trySkills(atk, D); }
        break;
      }
    }

    // 攻击
    if (atk && !atk.dead && U.dist(h, atk) <= h.range + (atk.r || 18)) {
      NT.basicAttack(h, atk);
    }
    // 移动
    const arrived = U.dist(h, { x: tx, y: ty }) < (stop || 30);
    if (!arrived) {
      const sp = h.spd * (this.goal === 'fleeRosh' || this.goal === 'back' ? 1.02 : 1);
      U.moveToward(h, tx, ty, dt, sp);
      U.resolveWalls(h, h.r);
      h.face = tx >= h.x ? 1 : -1;
    }
    // 自动交糖
    const vat = G.buildings.find(b => b.isVat && b.team === h.team);
    if (vat && h.candy > 0 && U.dist(h, vat) < C.DEPOSIT_RADIUS + vat.r) NT.deposit(h);
  }

  trySkills(tgt, D) {
    const h = this.h;
    if (!tgt || !tgt.alive) return;
    if (Math.random() > D.use) return;
    const d = U.dist(h, tgt);
    const def = h.def;
    for (const k of this.skillOrder) {
      const s = def[k]; if (!s) continue;
      if (h.cd[k] > 0 || h.mana < s.mana || h.buff.silence > 0 || h.buff.stun > 0) continue;
      let ok = false;
      if (s.type === 'blink') ok = d > h.range * 0.9 && (d < s.dist * 0.95) && (h._hp / h.maxHpNow > 0.4);
      else if (s.type === 'shot') ok = d < s.range * 0.9 && d > 180;
      else if (s.type === 'strike' || s.type === 'bash') ok = d < s.range * 0.92;
      else if (s.type === 'aoe') ok = d < s.radius * 0.85 && enemiesNear(h, tgt, 200) >= (k === 'r' ? 2 : 1);
      else if (s.type === 'silence') ok = enemiesNear(h, tgt, s.radius) >= 2;
      else if (s.type === 'heal') ok = alliesHurt(h) >= (k === 'r' ? 2 : 1);
      else if (s.type === 'slow') ok = enemiesNear(h, tgt, s.radius) >= 1;
      else if (s.type === 'shield') ok = h._hp / h.maxHpNow < 0.62;
      else if (s.type === 'invis') ok = h._hp / h.maxHpNow > 0.5 && d < 620 && d > 200;
      else if (s.type === 'magnet') ok = G.candies.filter(c => U.d2(c.x, c.y, h.x, h.y) < s.radius * s.radius).length >= 3;
      else if (s.type === 'haste') ok = d < 620 || h.candy >= 5;
      if (ok) { NT.castSkill(h, k, tgt.x, tgt.y); return; }
    }
  }

  shop() {
    const h = this.h, have = h.items;
    const want = [];
    if (h.role === '机动') want.push('boots', 'blink', 'blade');
    else if (h.role === '前排') want.push('ring', 'blade', 'boots');
    else if (h.role === '辅助') want.push('ring', 'ward', 'boots');
    else want.push('blade', 'ring', 'boots');
    want.push('ward');
    for (const id of want) {
      if (have.indexOf(id) >= 0) continue;
      const it = NT.ITEMS.find(i => i.id === id);
      if (h.gold >= it.cost) { h.gold -= it.cost; have.push(id); this.repurchase = 26; return; }
    }
  }
}
function enemiesNear(h, tgt, r) {
  return G.heroes.filter(e => e.team !== h.team && !e.dead && U.d2(e.x, e.y, tgt.x, tgt.y) < r * r).length;
}
function alliesHurt(h) {
  return G.heroes.filter(a => a.team === h.team && !a.dead && a._hp < a.maxHpNow * 0.7).length;
}
function nearestEnemy(h, r, team) {
  let best = null, bd = r * r;
  for (const e of G.heroes) {
    if (e.team === team || e.dead || !e.isTargetable(team)) continue;
    const d = U.d2(h.x, h.y, e.x, e.y); if (d < bd) { bd = d; best = e; }
  }
  return best;
}
function nearestCandy(h, r) {
  let best = null, bd = r * r;
  for (const c of G.candies) { const d = U.d2(h.x, h.y, c.x, c.y); if (d < bd) { bd = d; best = c; } }
  return best;
}
function nearestFarmable(h, r, team, any) {
  let best = null, bd = r * r;
  const chk = (u) => {
    if (u.dead) return;
    const d = U.d2(h.x, h.y, u.x, u.y);
    if (d < bd) { bd = d; best = u; }
  };
  for (const c of G.creeps) if (!c.neutral && c.team !== team) chk(c);
  for (const cp of G.camps) for (const u of cp.units) chk(u);
  if (!any) return best;
  return best;
}
NT.HeroAI = HeroAI;

/* ================= 小兵 AI ================= */
NT.creepAI = function (c, dt) {
  const lane = MAP.lanes[c.lane];
  const goal = lane[c.wp];
  let tgt = null, bd = 460 * 460;
  for (const e of G.creeps) {
    if (e.team === c.team || e.dead) continue;
    const d = U.d2(c.x, c.y, e.x, e.y); if (d < bd) { bd = d; tgt = e; }
  }
  if (!tgt) {
    for (const h of G.heroes) {
      if (h.team === c.team || h.dead || !h.isTargetable(c.team)) continue;
      const d = U.d2(c.x, c.y, h.x, h.y); if (d < 340 * 340 && d < bd) { bd = d; tgt = h; }
    }
  }
  if (!tgt) {
    for (const b of G.buildings) {
      if (b.team === c.team || b.dead) continue;
      const d = U.d2(c.x, c.y, b.x, b.y); if (d < 420 * 420 && d < bd) { bd = d; tgt = b; }
    }
  }
  if (tgt) {
    if (U.dist(c, tgt) > c.range + (tgt.r || 16)) U.moveToward(c, tgt.x, tgt.y, dt, c.spd);
    NT.basicAttack(c, tgt);
    return;
  }
  if (goal) {
    const d = U.moveToward(c, goal[0], goal[1], dt, c.spd);
    if (d < 60 && c.wp < lane.length - 1) c.wp++;
    else if (d < 40) {
      const vat = G.buildings.find(b => b.isVat && b.team !== c.team);
      if (vat && !vat.dead) { U.moveToward(c, vat.x, vat.y, dt, c.spd); NT.basicAttack(c, vat); }
    }
  }
  U.resolveWalls(c, c.r);
};

/* ================= 野怪 AI ================= */
NT.neutralAI = function (u, dt) {
  let tgt = null, bd = 300 * 300;
  for (const h of G.heroes) {
    if (h.dead || !h.isTargetable(-1)) continue;
    const d = U.d2(u.x, u.y, h.x, h.y); if (d < bd) { bd = d; tgt = h; }
  }
  if (!tgt) {
    for (const c of G.creeps) { if (c.dead) continue; const d = U.d2(u.x, u.y, c.x, c.y); if (d < bd) { bd = d; tgt = c; } }
  }
  if (tgt) {
    if (U.dist(u, tgt) > u.range) U.moveToward(u, tgt.x, tgt.y, dt, 150);
    NT.basicAttack(u, tgt);
    for (const m of u.camp) if (!m.dead && m !== u) {
      if (U.dist(m, tgt) > m.range) U.moveToward(m, tgt.x, tgt.y, dt, 120);
      NT.basicAttack(m, tgt);
    }
    return;
  }
  if (u._hp < u.maxHp) u._hp += u.maxHp * 0.05 * dt;
  U.moveToward(u, u.home.x, u.home.y, dt, 90);
};

/* ================= 建筑 AI ================= */
NT.buildingAI = function (b, dt) {
  if (!b.atk) return;
  let tgt = null, bd = b.atkRange * b.atkRange;
  const chk = (u) => { if (u.dead || !u.isTargetable(b.team)) return; const d = U.d2(b.x, b.y, u.x, u.y); if (d < bd) { bd = d; tgt = u; } };
  for (const h of G.heroes) chk(h);
  for (const c of G.creeps) if (!c.neutral) chk(c);
  if (G.roshan) chk(G.roshan);
  if (tgt) { b.atkT = (b.atkT || 0) - dt; if (b.atkT <= 0) { b.atkT = 1.1; tgt.take(b.dmg, b); NT.fx('line', b.x, b.y, 0, '#ffd76b'); NT.G._shot = { x1: b.x, y1: b.y, x2: tgt.x, y2: tgt.y, t: 0.12 }; } }
};

/* ================= 肉山 AI ================= */
NT.roshanAI = function (r, dt) {
  r.stateT -= dt;
  if (r.enraged) {
    if (!r.target || r.target.dead) { NT.pickRoshTarget(); if (!r.target) return; }
    const t = r.target;
    if (U.dist(r, t) > r.range) { U.moveToward(r, t.x, t.y, dt, r.spd * 1.28); U.resolveWalls(r, r.r); }
    else NT.roshHit(r, t);
    return;
  }
  if (!r.target || r.target.dead) { NT.pickRoshTarget(); return; }
  const t = r.target;
  const d = U.dist(r, t);
  if (d > r.range + 20) {
    U.moveToward(r, t.x, t.y, dt, r.spd);
    U.resolveWalls(r, r.r);
    r.auraT = (r.auraT || 0) - dt;
    if (r.auraT <= 0 && d < 260) {
      r.auraT = 2.2;
      for (const h of G.heroes) if (!h.dead && U.dist(h, r) < 240) h.take(60 + G.round * 22, r);
      NT.fx('ring', r.x, r.y, 240, '#ff8a5e');
    }
  } else {
    if (r.stateT <= 0) { r.stateT = 1.4; NT.roshHit(r, t); }
  }
};

NT.roshHit = function (r, t) {
  const d = t.take(r.dmgNow * 0.8, r);
  NT.fx('ring', t.x, t.y, 60, '#ff6b6b');
  if (t.isPlayer) NT.snd && NT.snd('hit');
  if (t.dead) {
    NT.log('肉山处决了 ' + t.name + '！', '#ff5b5b');
    if (t.isPlayer) shakeBig();
    const mates = G.heroes.filter(h => h.team === t.team && !h.dead);
    mates.forEach(m => m.buff.mark = 20);
    r.lastTeam = t.team; r.lastVictim = t;
    NT.pickRoshTarget();
  }
};
function shakeBig() { G.shake = Math.max(G.shake, 22); }

NT.feedRosh = function (h) {
  const r = G.roshan;
  if (!r || r.target !== h || U.dist(r, h) > 220) return false;
  if (h.candy <= 0) { NT.log('你没有糖果可交！', '#ff6b6b'); return false; }
  const n = Math.min(h.candy, r.demand - r.feed);
  h.candy -= n; r.feed += n;
  NT.fxText(r.x, r.y - 60, '-' + n + ' 糖', '#ffd76b');
  if (r.feed >= r.demand) {
    NT.log(TEAM[h.team].short + ' 喂饱肉山（' + r.feed + '/' + r.demand + '）', '#a8f0a0');
    r.lastTeam = h.team; r.lastVictim = h;
    NT.pickRoshTarget();
  }
  NT.snd && NT.snd('feed');
  return true;
};

NT.transfer = function (h, p) {
  if (h.candy <= 0) return;
  const mate = G.heroes.find(a => a !== h && !a.dead && a.team === h.team && U.dist(a, p) < 160);
  if (!mate) return;
  const n = h.candy; h.candy = 0; mate.candy += n;
  NT.fxText(mate.x, mate.y - 40, '+' + n + ' 传球', '#8fd3ff');
};

NT.basicAttack = function (a, t) {
  if (a.dead || t.dead) return;
  if (a.cd.atk > 0) return;
  const rr = a.range + (t.r || 16);
  if (U.dist(a, t) > rr) return;
  a.cd.atk = C.ATK_CD;
  const dmg = a.dmgNow * NT.U.rand(0.9, 1.1);
  t.take(dmg, a);
  if (t.kind === 'hero' && t.isPlayer) NT.snd && NT.snd('hit');
  if (a.kind === 'hero' && a.isPlayer) { NT.fx('hit', t.x, t.y, 26, '#fff'); NT.snd && NT.snd('atk'); }
};

})();
