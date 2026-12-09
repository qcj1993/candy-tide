const fs = require('fs'), path = require('path'), vm = require('vm');
const root = path.join(__dirname, 'www', 'js');
const ctx = { console, Math, Date, setTimeout: () => 0, clearTimeout: () => 0, addEventListener: () => {}, requestAnimationFrame: () => 0, document: null, innerWidth: 900, innerHeight: 500, devicePixelRatio: 1 };
ctx.global = ctx;
vm.createContext(ctx);
ctx.window = ctx;
for (const f of ['config.js', 'util.js', 'entities.js', 'game.js', 'skills.js', 'ai.js', 'input.js']) {
  vm.runInContext(fs.readFileSync(path.join(root, f), 'utf8'), ctx, { filename: f });
}
const NT = ctx.window.NT;
NT.G.render = null;
NT.snd = () => { };

const hero = process.argv[2] || 'gale';
NT.newGame(hero, +(process.argv[3] || 1));
const dt = 1 / 30;
let frames = 0, err = 0;
const G = NT.G;
// 模拟玩家：随机游走 + 随机交糖/放技能
const P = G.player;
for (let i = 0; i < 30 * 60 * 12 && G.state === 'play'; i++) {
  frames++;
  if (i % 30 === 0) {
    const ang = Math.random() * 6.28;
    NT.input.move = { x: Math.cos(ang), y: Math.sin(ang) };
  }
  if (i % 40 === 0) {
    const k = ['q', 'w', 'e', 'r'][Math.floor(Math.random() * 4)];
    NT.castSkill(P, k, P.x + 200, P.y + 100);
  }
  if (i % 90 === 0) NT.deposit(P);
  if (G.roshan && G.roshan.target === P) NT.feedRosh(P);
  try { NT.update(dt); } catch (e) { err++; if (err < 6) console.log('ERR@' + i + ' r' + G.round + ': ' + e.message + '\n' + (e.stack || '').split('\n')[1]); if (err > 30) break; }
}
console.log('--- frames', frames, 'errors', err, 'state', G.state);
console.log('round', G.round, 't', G.t.toFixed(1));
console.log('天辉', G.teams[0].candy, '夜魇', G.teams[1].candy, 'roshKills', G.teams.map(t => t.roshKills));
console.log('heroes', G.heroes.map(h => h.name + ' L' + h.level + ' k' + h.kills + ' hp' + Math.round(h._hp) + (h.dead ? '(死)' : '')).join(' | '));
console.log('creeps', G.creeps.filter(c => !c.dead).length, 'candies', G.candies.length, 'buildings', G.buildings.filter(b => !b.dead).length);
if (G.state === 'over') console.log('score', G.teams.map(t => t.score));
