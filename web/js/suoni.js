// Piccoli suoni sintetici (niente file audio): carte, raffiche di mitra, guerra, turno, vittoria.
let ctx = null;
export function sbloccaAudio() {
  try {
    if (!ctx) ctx = new (window.AudioContext || window.webkitAudioContext)();
    if (ctx.state === 'suspended') ctx.resume();
  } catch (e) { /* ok */ }
}
function nota(freq, da, durata, tipo = 'sine', vol = 0.12) {
  if (!ctx) return;
  const o = ctx.createOscillator();
  const g = ctx.createGain();
  o.type = tipo;
  o.frequency.value = freq;
  const t = ctx.currentTime + da;
  g.gain.setValueAtTime(0, t);
  g.gain.linearRampToValueAtTime(vol, t + 0.015);
  g.gain.exponentialRampToValueAtTime(0.001, t + durata);
  o.connect(g); g.connect(ctx.destination);
  o.start(t); o.stop(t + durata + 0.05);
}
function legno(da, vol = 0.22, filtro = 1600) {
  if (!ctx) return;
  const n = Math.floor(ctx.sampleRate * 0.08);
  const buf = ctx.createBuffer(1, n, ctx.sampleRate);
  const d = buf.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.pow(1 - i / n, 6);
  const src = ctx.createBufferSource();
  src.buffer = buf;
  const f = ctx.createBiquadFilter();
  f.type = 'bandpass';
  f.frequency.value = filtro;
  const g = ctx.createGain();
  g.gain.value = vol;
  src.connect(f); f.connect(g); g.connect(ctx.destination);
  src.start(ctx.currentTime + da);
}
function raffica(colpi = 9, passo = 0.075) {
  // mitra Thompson: colpi secchi di rumore filtrato
  for (let i = 0; i < colpi; i++) { legno(i * passo, 0.5, 700 + Math.random() * 500); nota(70, i * passo, 0.06, 'square', 0.04); }
}
function fruscio(da = 0, vol = 0.12) {
  if (!ctx) return;
  const n = Math.floor(ctx.sampleRate * 0.18);
  const buf = ctx.createBuffer(1, n, ctx.sampleRate);
  const d = buf.getChannelData(0);
  for (let i = 0; i < n; i++) d[i] = (Math.random() * 2 - 1) * Math.sin(Math.PI * i / n) * 0.6;
  const src = ctx.createBufferSource();
  src.buffer = buf;
  const f = ctx.createBiquadFilter();
  f.type = 'highpass'; f.frequency.value = 2500;
  const g = ctx.createGain(); g.gain.value = vol;
  src.connect(f); f.connect(g); g.connect(ctx.destination);
  src.start(ctx.currentTime + da);
}
const SUONI = {
  tocca: () => nota(880, 0, 0.05, 'triangle', 0.05),
  carta: () => fruscio(0, 0.16),
  lista: () => { legno(0, 0.3, 500); nota(110, 0, 0.12, 'sine', 0.07); },
  risposta: () => { fruscio(0, 0.12); nota(523, 0.05, 0.12, 'triangle', 0.07); nota(784, 0.15, 0.2, 'triangle', 0.07); },
  raffica: () => raffica(),
  sparo: () => { raffica(1); nota(55, 0, 0.18, 'sine', 0.08); },
  guerra: () => { [392, 370, 349, 330].forEach((f, i) => nota(f, i * 0.16, 0.3, 'sawtooth', 0.05)); },
  turno: () => { nota(660, 0, 0.12, 'sine', 0.09); nota(990, 0.12, 0.22, 'sine', 0.09); },
  vittoria: () => { [523, 659, 784, 1046].forEach((f, i) => nota(f, i * 0.14, 0.5, 'triangle', 0.1)); },
};
export function suona(n) { try { sbloccaAudio(); SUONI[n]?.(); } catch (e) { /* ok */ } }
