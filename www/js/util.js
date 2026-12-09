(function(){
window.NT = window.NT || {};
const U = NT.U = {
  dist(a, b) { const dx = a.x - b.x, dy = a.y - b.y; return Math.hypot(dx, dy); },
  d2(ax, ay, bx, by) { const dx = ax - bx, dy = ay - by; return dx * dx + dy * dy; },
  clamp(v, a, b) { return v < a ? a : v > b ? b : v; },
  lerp(a, b, t) { return a + (b - a) * t; },
  rand(a, b) { return a + Math.random() * (b - a); },
  irand(a, b) { return Math.floor(U.rand(a, b + 1)); },
  pick(arr) { return arr[Math.floor(Math.random() * arr.length)]; },
  angle(a, b) { return Math.atan2(b.y - a.y, b.x - a.x); },
  moveToward(e, tx, ty, dt, speed) {
    const dx = tx - e.x, dy = ty - e.y, d = Math.hypot(dx, dy);
    if (d < 1) return 0;
    const step = speed * dt;
    if (step >= d) { e.x = tx; e.y = ty; return d; }
    e.x += dx / d * step; e.y += dy / d * step;
    return d;
  },
  resolveWalls(e, r) {
    const W = NT.CFG.WORLD;
    e.x = U.clamp(e.x, r, W.w - r); e.y = U.clamp(e.y, r, W.h - r);
    for (const w of NT.MAP.walls) {
      const cx = U.clamp(e.x, w.x, w.x + w.w), cy = U.clamp(e.y, w.y, w.y + w.h);
      const dx = e.x - cx, dy = e.y - cy, d2 = dx * dx + dy * dy;
      if (d2 < r * r) {
        const d = Math.sqrt(d2) || 0.001;
        const push = r - d;
        if (d > 0.0001) { e.x += dx / d * push; e.y += dy / d * push; }
        else { e.x = w.x - r; }
      }
    }
  },
  inWall(x, y, r) {
    for (const w of NT.MAP.walls) {
      const cx = U.clamp(x, w.x, w.x + w.w), cy = U.clamp(y, w.y, w.y + w.h);
      if (U.d2(x, y, cx, cy) < r * r) return true;
    }
    return false;
  },
  fmt(t) { t = Math.max(0, t | 0); return (t / 60 | 0) + ':' + String(t % 60).padStart(2, '0'); },
};

})();
