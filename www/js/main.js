(function(){
window.NT = window.NT || {};
const G = NT.G;

let last = 0, started = false;

function loop(ts) {
  requestAnimationFrame(loop);
  if (!last) last = ts;
  let dt = (ts - last) / 1000; last = ts;
  if (dt > 0.05) dt = 0.05;
  if (G.state === 'play' && !G.paused) {
    NT.input.tick(dt);
    NT.input.update(dt);
    NT.update(dt);
  }
  NT.render.draw();
}

function buildHeroCards() {
  const box = document.getElementById('heroList');
  if (!box) return; // harness pages (shot.html) without a picker
  box.innerHTML = NT.HEROES.map(h =>
    '<div class="hero" data-id="' + h.id + '">'
    + '<div class="av" style="background:' + avColor(h.id) + '">' + h.name.slice(0, 1) + '</div>'
    + '<div class="hn">' + h.name + '</div>'
    + '<div class="hr">' + h.role + '</div>'
    + '<div class="hd">' + h.desc + '</div>'
    + '<div class="hk">Q ' + h.q.name + ' · W ' + h.w.name + '<br>E ' + h.e.name + ' · R ' + h.r.name + '</div>'
    + '</div>').join('');
  let sel = 'gale';
  box.querySelectorAll('.hero').forEach(n => {
    n.classList.toggle('sel', n.dataset.id === sel);
    n.onclick = () => {
      sel = n.dataset.id;
      box.querySelectorAll('.hero').forEach(x => x.classList.toggle('sel', x === n));
      try { NT.snd('coin'); } catch (e) { }
    };
  });
  document.getElementById('startBtn').onclick = () => {
    // 顺序很重要：先真正开局，再碰音频。
    // WKWebView 里 AudioContext 相关调用偶发抛错，放在前面会让整个 handler 中断，
    // 表现就是 iPhone 上点「开始对局」毫无反应（卡在选人）。
    const diffEl = document.querySelector('#diff .d.sel');
    const diff = diffEl ? +diffEl.dataset.v : 1;
    document.getElementById('heroPick').style.display = 'none';
    document.getElementById('hud').style.display = '';
    NT.newGame(sel, diff);
    try { NT.unlockAudio(); NT.snd('big'); } catch (e) { }
  };
  document.querySelectorAll('#diff .d').forEach(d => {
    d.onclick = () => { document.querySelectorAll('#diff .d').forEach(x => x.classList.toggle('sel', x === d)); };
  });
}
function avColor(id) {
  return { gale: '#3f7f5c', shade: '#4a3f7a', ember: '#8a4a2a', bulwark: '#3f5f7a', mist: '#2f7a72' }[id] || '#555';
}

addEventListener('DOMContentLoaded', () => {
  NT.ui.init();
  NT.render.init(document.getElementById('game'));
  NT.input.bind(document.getElementById('game'));
  buildHeroCards();
  document.getElementById('pauseBtn').onclick = () => NT.ui.pause(true);
  document.getElementById('resumeBtn').onclick = () => NT.ui.pause(false);
  document.getElementById('quitBtn').onclick = () => location.reload();
  document.getElementById('muteBtn').onclick = (e) => { e.target.textContent = NT.toggleMute() ? '🔇' : '🔊'; };
  document.addEventListener('contextmenu', e => e.preventDefault());
  document.addEventListener('gesturestart', e => e.preventDefault());
  document.addEventListener('dblclick', e => e.preventDefault());
  requestAnimationFrame(loop);
});

})();
