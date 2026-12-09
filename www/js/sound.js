(function(){
window.NT = window.NT || {};
let AC = null, muted = false;

function ac() {
  // WKWebView(ios) 在无手势/无音频会话时 new AudioContext 可能抛错，
  // 一旦抛出会打断调用它的按钮 handler（例如「开始对局」），必须吞掉。
  if (AC === DEAD) return null;
  if (!AC) {
    try {
      const Ctor = window.AudioContext || window.webkitAudioContext;
      if (!Ctor) { AC = DEAD; return null; }
      AC = new Ctor();
    } catch (e) { AC = DEAD; return null; }
  }
  try { if (AC.state === 'suspended') AC.resume(); } catch (e) { }
  return AC;
}
const DEAD = { dead: true };

const TONES = {
  atk: [420, 0.05, 'square', 0.05],
  hit: [180, 0.09, 'sawtooth', 0.07],
  coin: [880, 0.12, 'triangle', 0.09],
  cast: [620, 0.14, 'sine', 0.09],
  big: [120, 0.3, 'sawtooth', 0.14],
  feed: [520, 0.18, 'triangle', 0.1],
  tp: [700, 0.22, 'sine', 0.1],
};

NT.snd = function (name) {
  if (muted) return;
  const a = ac(); if (!a) return;
  const t = TONES[name]; if (!t) return;
  try {
    const o = a.createOscillator(), g = a.createGain();
    o.type = t[2]; o.frequency.setValueAtTime(t[0], a.currentTime);
    o.frequency.exponentialRampToValueAtTime(Math.max(60, t[0] * 0.6), a.currentTime + t[1]);
    g.gain.setValueAtTime(t[3], a.currentTime);
    g.gain.exponentialRampToValueAtTime(0.0008, a.currentTime + t[1]);
    o.connect(g); g.connect(a.destination);
    o.start(); o.stop(a.currentTime + t[1] + 0.02);
  } catch (e) { }
};
NT.toggleMute = function () { muted = !muted; return muted; };
NT.isMuted = () => muted;
NT.unlockAudio = function () { try { ac(); } catch (e) { } };

})();
