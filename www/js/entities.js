(function(){
window.NT = window.NT || {};
const C = NT.CFG;

/* ---------- 单位基类 ---------- */
class Unit {
  constructor(o) {
    this.items = []; this.level = 1; this.xp = 0; this.gold = 600; this.candy = 0;
    this._hp = o.maxHp || 1; this.buff = { stun: 0, silence: 0, slow: 0, slowT: 0, haste: 0, hasteSpd: 0, dr: 0, shield: 0, shieldT: 0, invis: 0, mark: 0 };
    Object.assign(this, o);
    this.dead = false; this.deadT = 0;
    this.cd = { q: 0, w: 0, e: 0, r: 0, atk: 0, tp: 0, item: 0 };
    this.kills = 0; this.roshDmg = 0; this.deposited = 0;
    this.face = 1;
    this._hp = o.maxHp;
  }
  get alive() { return !this.dead; }
  get spd() {
    let s = this.spd0;
    if (this.buff.slowT > 0) s *= (1 - this.buff.slow);
    if (this.buff.haste > 0) s *= (1 + this.buff.hasteSpd);
    if (this.hasItem('boots')) s *= 1.14;
    return s;
  }
  get maxHpNow() {
    let m = this.maxHp + (this.level - 1) * 46 + (this.hasItem('ring') ? 220 : 0);
    m *= Math.max(0.12, 1 - this.candy * C.CARRY_HP_PENALTY);
    return m;
  }
  get dmgNow() {
    let d = this.dmg0 + (this.level - 1) * 5;
    if (this.hasItem('blade')) d += 20;
    return d;
  }
  get hp() { return this._hp; }
  set hp(v) { this._hp = Math.min(v, this.maxHpNow); }
  get mana() { return this._mp == null ? 0 : this._mp; }
  set mana(v) { this._mp = Math.max(0, Math.min(v, this.maxMana)); }
  get maxMana() { return this.mana0 || 0; }
  hasItem(id) { return this.items.indexOf(id) >= 0; }
  isTargetable(byTeam) { return this.alive && !(this.buff.invis > 0 && byTeam !== this.team); }
  tick(dt) {
    for (const k in this.cd) this.cd[k] = Math.max(0, this.cd[k] - dt);
    const b = this.buff;
    for (const k of ['stun', 'silence', 'haste', 'invis', 'mark']) b[k] = Math.max(0, b[k] - dt);
    if (b.slowT > 0) { b.slowT -= dt; if (b.slowT <= 0) b.slow = 0; }
    if (b.shieldT > 0) { b.shieldT -= dt; if (b.shieldT <= 0) { b.shield = 0; if (b.haste <= 0) b.dr = 0; } }
    if (b.haste > 0 && b.dr && b.shieldT <= 0) b.dr = 0;
    if (this._mp < this.maxMana) this._mp += (3 + this.level * 0.4) * dt;
    if (this._hp < this.maxHpNow) this._hp += (2.5 + this.level * 0.5) * dt;
  }
  take(dmg, src) {
    if (this.dead) return 0;
    const b = this.buff;
    let d = dmg * (1 - (b.dr || 0));
    if (b.shield > 0) { const a = Math.min(b.shield, d); b.shield -= a; d -= a; }
    this._hp -= d;
    if (b.invis > 0 && dmg > 0) b.invis = 0;
    if (this._hp <= 0) NT.G.kill(this, src);
    return d;
  }
  stun(t) { this.buff.stun = Math.max(this.buff.stun, t); }
  slow(v, t) { this.buff.slow = Math.max(this.buff.slow, v); this.buff.slowT = Math.max(this.buff.slowT, t); }
  gainXp(v) {
    if (this.level >= C.LEVEL_CAP[NT.G.round]) return;
    this.xp += v;
    while (this.xp >= this.xpNext && this.level < C.LEVEL_CAP[NT.G.round]) {
      this.xp -= this.xpNext; this.level++;
      this._hp += 46; NT.fxText(this.x, this.y - 40, 'Lv' + this.level, '#ffe08a');
    }
  }
  get xpNext() { return 90 + this.level * 55; }
}

/* ---------- 英雄 ---------- */
class Hero extends Unit {
  constructor(def, team, x, y, isPlayer) {
    super({
      kind: 'hero', def, team, x, y, r: 26,
      maxHp: def.hp, dmg0: def.dmg, spd0: def.spd * (isPlayer ? 1 : 0.97),
      range: def.range, mana0: def.mana, isPlayer: !!isPlayer, name: def.name,
    });
    this._mp = def.mana;
    this.home = { x, y };
    this.ai = isPlayer ? null : new NT.HeroAI(this);
    this.role = def.role;
  }
  respawn() {
    this.dead = false;
    const b = NT.TEAM[this.team].base;
    this.x = b.x + NT.U.rand(-60, 60); this.y = b.y + NT.U.rand(-90, 90);
    this._hp = this.maxHpNow; this._mp = this.maxMana;
    this.buff.stun = this.buff.slow = 0; this.buff.slowT = 0;
  }
  dropCandy(all) {
    const n = all ? this.candy : Math.min(this.candy, NT.U.irand(2, 5));
    for (let i = 0; i < n; i++) {
      NT.G.candies.push({ x: this.x + NT.U.rand(-40, 40), y: this.y + NT.U.rand(-40, 40), n: 1, t: 40, vx: NT.U.rand(-40, 40), vy: NT.U.rand(-40, 40) });
    }
    this.candy -= n;
  }
}

/* ---------- 小兵 / 中立 ---------- */
class Creep extends Unit {
  constructor(o) {
    super(Object.assign({ kind: 'creep', r: 18, mana0: 0 }, o));
    this._mp = 0;
    this.wave = o.wave || 0;
    this.candyDrop = o.candyDrop != null ? o.candyDrop : 1;
    this.lane = o.lane || 0;
    this.wp = 0;
  }
  respawn() { this.dead = true; }
}

/* ---------- 建筑 ---------- */
class Building extends Unit {
  constructor(o) {
    o = Object.assign({ kind: 'bld', mana0: 0, spd0: 0, maxHp: o.hp, dmg0: o.atk || 0, dmg: o.atk || 0 }, o);
    super(o);
    this._mp = 0;
    this.maxHp0 = o.hp;
    this.spawnHp = o.hp;
    this.isVat = !!o.isVat;
    this.lane = o.lane != null ? o.lane : -1;
  }
  reset() {
    this.dead = false; this._hp = this.maxHp0;
  }
  respawn() { if (!this.isVat) { this.dead = false; this._hp = this.maxHp0; } }
}

/* ---------- 肉山 ---------- */
class Roshan extends Unit {
  constructor(x, y, round) {
    super({
      kind: 'rosh', team: -1, x, y, r: 46, mana0: 0,
      maxHp: 2200 + round * 1200, dmg0: 110 + round * 40, spd0: 205, range: 210,
    });
    this._mp = 0;
    this.demand = 0; this.feed = 0; this.target = null; this.enraged = false;
    this.state = 'walk'; this.stateT = 0; this.auraT = 0;
  }
}
NT.Units = { Unit, Hero, Creep, Building, Roshan };

})();
