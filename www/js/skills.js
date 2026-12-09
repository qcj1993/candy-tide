(function(){
window.NT = window.NT || {};
const C = NT.CFG, U = NT.U, G = NT.G;

const SKILLS = NT.SKILLS = [];

NT.castSkill = function (h, key, tx, ty) {
  const def = h.def[key];
  if (!def) return false;
  if (h.dead || h.buff.stun > 0 || h.buff.silence > 0) return false;
  if (h.cd[key] > 0) { if (h.isPlayer) NT.log('技能冷却中', '#ffd76b'); return false; }
  if (h.mana < def.mana) { if (h.isPlayer) NT.log('魔法不足', '#8fd3ff'); return false; }
  h.mana -= def.mana;
  h.cd[key] = def.cd * (h.isPlayer ? 1 : 1.1);
  h.face = tx >= h.x ? 1 : -1;
  const S = NT.SKILL_IMPL[def.type];
  if (S) S(h, def, tx, ty);
  if (h.isPlayer) NT.snd && NT.snd('cast');
  return true;
};

NT.SKILL_IMPL = {
  blink(h, def, tx, ty) {
    const a = Math.atan2(ty - h.y, tx - h.x);
    const d = Math.min(def.dist, U.dist(h, { x: tx, y: ty }) || def.dist);
    const nx = h.x + Math.cos(a) * d, ny = h.y + Math.sin(a) * d;
    if (!U.inWall(nx, ny, h.r)) {
      NT.fx('ring', h.x, h.y, 40, '#9ad8ff');
      h.x = nx; h.y = ny; U.resolveWalls(h, h.r);
      NT.fx('ring', h.x, h.y, 46, '#9ad8ff');
    } else NT.fxText(h.x, h.y - 40, '受阻', '#ff8a8a');
  },
  shot(h, def, tx, ty) {
    const a = Math.atan2(ty - h.y, tx - h.x);
    SKILLS.push({ t: 'shot', x: h.x, y: h.y, vx: Math.cos(a) * def.speed, vy: Math.sin(a) * def.speed, range: def.range, dmg: def.dmg, src: h, dist: 0, r: 18 });
  },
  strike(h, def, tx, ty) {
    const e = nearestHeroAt(h, tx, ty, def.range + 90);
    if (!e) { NT.fxText(h.x, h.y - 40, '无目标', '#aaa'); h.cd[def.name] = 0; return; }
    const d = e.take(def.dmg * (1 + (h.level - 1) * 0.03), h);
    NT.fx('ring', e.x, e.y, 56, def.burst ? '#ff5ec4' : '#ffd76b');
    NT.fxText(e.x, e.y - 46, Math.round(d), '#ffd76b');
    if (def.burst) { e.stun(0.5); NT.snd && NT.snd('big'); }
  },
  bash(h, def, tx, ty) {
    const e = nearestHeroAt(h, tx, ty, def.range + 90);
    if (!e) return;
    e.take(def.dmg, h); e.stun(1.2);
    const a = Math.atan2(e.y - h.y, e.x - h.x);
    U.moveToward(e, e.x + Math.cos(a) * 90, e.y + Math.sin(a) * 90, 0.12, 900);
    NT.fx('ring', e.x, e.y, 50, '#ffe08a');
  },
  aoe(h, def, tx, ty) {
    const cx = tx, cy = ty;
    NT.fx('ring', cx, cy, def.radius, '#ff9a4d');
    if (def.stun) G.shake = Math.max(G.shake, 10);
    for (const e of G.heroes) {
      if (e.team === h.team || e.dead || !e.isTargetable(h.team)) continue;
      if (U.d2(e.x, e.y, cx, cy) < (def.radius + e.r) * (def.radius + e.r)) {
        const d = e.take(def.dmg * (1 + (h.level - 1) * 0.03), h);
        NT.fxText(e.x, e.y - 46, Math.round(d), '#ffb27a');
        if (def.stun) e.stun(def.stun);
      }
    }
    for (const c of G.creeps) {
      if (c.team === h.team || c.dead) continue;
      if (U.d2(c.x, c.y, cx, cy) < def.radius * def.radius) c.take(def.dmg * 0.7, h);
    }
    if (G.roshan && U.d2(G.roshan.x, G.roshan.y, cx, cy) < (def.radius + 50) ** 2) {
      G.roshan.take(def.dmg, h); G.roshan.roshDmg += def.dmg;
    }
    for (const b of G.buildings) {
      if (b.team === h.team || b.dead) continue;
      if (U.d2(b.x, b.y, cx, cy) < (def.radius + b.r) * (def.radius + b.r)) b.take(def.dmg * 0.6, h);
    }
  },
  silence(h, def, tx, ty) {
    NT.fx('ring', tx, ty, def.radius, '#c58cff');
    for (const e of G.heroes) {
      if (e.team === h.team || e.dead) continue;
      if (U.d2(e.x, e.y, tx, ty) < (def.radius + e.r) ** 2) { e.buff.silence = def.dur; e.take(def.dmg, h); }
    }
  },
  slow(h, def, tx, ty) {
    NT.fx('ring', tx, ty, def.radius, '#6fd0c0');
    for (const e of G.heroes) {
      if (e.team === h.team || e.dead) continue;
      if (U.d2(e.x, e.y, tx, ty) < (def.radius + e.r) ** 2) { e.slow(0.45, def.dur); e.take(def.dmg, h); }
    }
  },
  shield(h, def) {
    h.buff.shield = def.amount; h.buff.shieldT = def.dur;
    if (def.dr) h.buff.dr = def.dr, h.buff.shieldT = Math.max(h.buff.shieldT, def.dur);
    NT.fx('ring', h.x, h.y, 60, '#7fe3ff');
  },
  heal(h, def, tx, ty) {
    const cx = def.tp ? tx : (U.dist(h, { x: tx, y: ty }) < def.radius ? tx : h.x);
    const cy = def.tp ? ty : (U.dist(h, { x: tx, y: ty }) < def.radius ? ty : h.y);
    NT.fx('ring', cx, cy, def.radius, '#8fffa8');
    for (const a of G.heroes) {
      if (a.team !== h.team || a.dead) continue;
      if (U.d2(a.x, a.y, cx, cy) < (def.radius + a.r) ** 2) {
        a._hp = Math.min(a.maxHpNow, a._hp + def.amount);
        NT.fxText(a.x, a.y - 46, '+' + def.amount, '#8fffa8');
      }
    }
    if (def.tp) {
      for (const a of G.heroes) {
        if (a.team !== h.team || a.dead || a === h) continue;
        if (U.d2(a.x, a.y, cx, cy) < (def.radius + a.r) ** 2) {
          const b = NT.TEAM[a.team].base;
          a.x = b.x + U.rand(-40, 40); a.y = b.y + U.rand(-90, 90);
          U.resolveWalls(a, a.r);
          NT.fx('ring', a.x, a.y, 50, '#8fffa8');
        }
      }
    }
  },
  invis(h, def) {
    h.buff.invis = def.dur;
    NT.fx('ring', h.x, h.y, 46, '#b9a6ff');
  },
  magnet(h, def) {
    NT.fx('ring', h.x, h.y, def.radius, '#ffd76b');
    for (const c of G.candies) {
      if (U.d2(c.x, c.y, h.x, h.y) < def.radius * def.radius) { c.fly = h; }
    }
  },
  haste(h, def) {
    h.buff.haste = def.dur; h.buff.hasteSpd = def.spd || 0;
    if (def.dr) h.buff.dr = def.dr, h.buff.shieldT = Math.max(h.buff.shieldT, def.dur);
    NT.fx('ring', h.x, h.y, 56, '#ffe08a');
  },
};

function nearestHeroAt(h, tx, ty, r) {
  let best = null, bd = r * r;
  for (const e of G.heroes) {
    if (e.team === h.team || e.dead || !e.isTargetable(h.team)) continue;
    const d = U.d2(e.x, e.y, tx, ty); if (d < bd) { bd = d; best = e; }
  }
  if (!best) for (const e of G.creeps) {
    if (e.team === h.team || e.dead) continue;
    const d = U.d2(e.x, e.y, tx, ty); if (d < bd) { bd = d; best = e; }
  }
  if (!best && G.roshan) {
    const e = G.roshan;
    const d = U.d2(e.x, e.y, tx, ty); if (d < (r + 50) * (r + 50)) best = e;
  }
  return best;
}

NT.skillsUpdate = function (dt) {
  for (let i = SKILLS.length - 1; i >= 0; i--) {
    const s = SKILLS[i];
    if (s.t !== 'shot') { SKILLS.splice(i, 1); continue; }
    const step = Math.hypot(s.vx, s.vy) * dt;
    s.x += s.vx * dt; s.y += s.vy * dt; s.dist += step;
    NT.fx('trail', s.x, s.y, 12, '#ffe9a8');
    let hit = null;
    for (const e of G.heroes) {
      if (e.team === s.src.team || e.dead || !e.isTargetable(s.src.team)) continue;
      if (U.d2(e.x, e.y, s.x, s.y) < (e.r + s.r) ** 2) { hit = e; break; }
    }
    if (!hit) for (const c of G.creeps) {
      if (c.team === s.src.team || c.dead) continue;
      if (U.d2(c.x, c.y, s.x, s.y) < (c.r + s.r) ** 2) { hit = c; break; }
    }
    if (hit) {
      const d = hit.take(s.dmg, s.src);
      NT.fxText(hit.x, hit.y - 46, Math.round(d), '#ffe9a8');
      NT.fx('ring', s.x, s.y, 34, '#ffe9a8');
      SKILLS.splice(i, 1); continue;
    }
    if (s.dist > s.range) SKILLS.splice(i, 1);
  }
};

/* 装备主动技能 */
NT.useItem = function (h, id) {
  if (h.dead || !h.hasItem(id)) return;
  if (id === 'blink') {
    if (h.cd.item > 0) return;
    h.cd.item = 14;
    const p = NT.input.aimWorld(h);
    NT.SKILL_IMPL.blink(h, { dist: 480 }, p.x, p.y);
  }
};

})();
