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
    if (NT.net.on && !NT.net.isHost) {
      // 客人：本地预测 + 插值，不做模拟
      NT.input.tick(dt);
      NT.input.update(dt);
      NT.net.clientTick(dt);
    } else {
      NT.input.tick(dt);
      NT.input.update(dt);
      NT.update(dt);
    }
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
  return NT.heroColor(id);
}

/* ---------- 联机大厅 ---------- */
function wireLobby() {
  const $ = id => document.getElementById(id);
  const NET = NT.net;
  if (!$('netBtn') || !NET.connect) return;
  $('netAddr').value = NET.addr();

  // 大厅里选的英雄就是联机用的英雄（复用选人页的 sel）
  function currentSel() {
    const n = document.querySelector('#heroList .hero.sel');
    return n ? n.dataset.id : 'gale';
  }
  function pickInfo() {
    const h = NT.HEROES.find(x => x.id === currentSel());
    $('netPickInfo').innerHTML = '本局使用英雄：<b style="color:#ffd76b">' + (h ? h.name : '—') + '</b>（回选人页可更换）'
      + (NET.peerPick ? ' · 队友：<b style="color:#8fd3ff">' + (NT.HEROES.find(x => x.id === NET.peerPick) || {}).name + '</b>' : ' · 队友未选');
  }

  $('netBtn').onclick = () => {
    $('heroPick').style.display = 'none';
    $('netLobby').style.display = '';
    NET.myPick = currentSel();
    pickInfo();
    if (NET.ws) { try { NET.ws.close(); } catch (e) { } NET.ws = null; NET.joined = false; }
    renderLobbyState();
  };
  $('netBackBtn').onclick = () => {
    if (NET.ws) { try { NET.ws.close(); } catch (e) { } }
    location.reload();
  };
  $('netJoinBtn').onclick = () => {
    $('netStatus').textContent = '连接中…';
    NET.myPick = currentSel();
    NET.connect($('netAddr').value, $('netCode').value, (err, info) => {
      if (err) { $('netStatus').innerHTML = '<span style="color:#ff8a8a">' + err + '</span>'; return; }
      $('netStatus').innerHTML = '已连接 · 房间 <b>' + info.code + '</b> · 你是' + (info.slot === 0 ? '房主' : '客人');
      $('netJoinBtn').style.display = 'none';
      $('netWait').style.display = '';
      NET.send({ t: 'pick', hero: NET.myPick });
      renderLobbyState();
    });
  };
  $('netStartBtn').onclick = () => {
    const diffEl = document.querySelector('#netDiff .d.sel');
    NET.hostStart(NET.myPick, NET.peerPick, diffEl ? +diffEl.dataset.v : 1);
    enterPlay();
  };
  document.querySelectorAll('#netDiff .d').forEach(d => {
    d.onclick = () => document.querySelectorAll('#netDiff .d').forEach(x => x.classList.toggle('sel', x === d));
  });
  if ($('netQuitBtn')) $('netQuitBtn').onclick = () => location.reload();

  function renderLobbyState() {
    const waitMsg = $('netWaitMsg');
    if (!NET.joined) return;
    pickInfo();
    const isHost = NET.slot === 0;
    document.querySelectorAll('#netDiff .d').forEach(d => d.style.pointerEvents = isHost ? '' : 'none');
    if (!NET.peerJoined) {
      waitMsg.innerHTML = isHost ? '等待队友加入房间 <b>' + NET.code + '</b>…（把房间号告诉对方）' : '等待房主开局…';
      $('netStartBtn').style.display = 'none';
    } else {
      waitMsg.innerHTML = '两人已到齐 ✔';
      $('netStartBtn').style.display = isHost ? '' : 'none';
      if (!isHost) waitMsg.innerHTML += ' 等待房主点「开始联机对局」';
    }
  }
  NET.onLobbyChange = renderLobbyState;

  // 客人收到 start：本地搭骨架并进场
  const origBuild = NET.buildLocal.bind(NET);
  NET.buildLocal = m => { origBuild(m); enterPlay(); };
}

function enterPlay() {
  const $ = id => document.getElementById(id);
  $('heroPick').style.display = 'none';
  const nl = $('netLobby'); if (nl) nl.style.display = 'none';
  const ov = $('over'); if (ov) ov.style.display = 'none';
  $('hud').style.display = '';
  NT.ui && NT.ui.netChip();
}

addEventListener('DOMContentLoaded', () => {
  NT.ui.init();
  NT.render.init(document.getElementById('game'));
  NT.input.bind(document.getElementById('game'));
  buildHeroCards();
  wireLobby();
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
