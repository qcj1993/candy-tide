(function(){
window.NT = window.NT || {};
let AC = null, muted = false;

function ac() {
  if (!AC) { const Ctor = window.AudioContext || window.webkitAudioContext; if (!Ctor) return null; AC = new Ctor(); }
  if (AC.state === 'suspended') AC.resume();
  return AC;
}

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
NT.unlockAudio = function () { ac(); };

})();
