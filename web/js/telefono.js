// Il telefono del boss (modalità TV e telefoni): si entra con il QR code del proprio posto, si vede la propria
// mano segreta, si giocano le carte scegliendo il bersaglio e si risponde fuori turno (Influenza di Famiglia,
// Potere Mafioso, Soffiata, Covo Sicuro) senza mostrare niente a nessuno.
// La TV (il gioco Godot) tiene la partita: il telefono riceve lo stato pubblico più la parte privata (velata con
// la propria chiave: mano, carte giocabili con i bersagli, risposte possibili) e manda la mossa scelta.
import { creaRete, RADICE, svela } from './rete.js';
import { suona, sbloccaAudio } from './suoni.js';

const q = new URLSearchParams(location.search);
const app = document.getElementById('app');
const FAM = [
  { nome: 'New York Mob', col: '#3a6ee0' }, { nome: 'Murder Inc.', col: '#c0353a' }, { nome: 'Capone Mob', col: '#a9b4c2' },
  { nome: 'Bank Robbers', col: '#e07a2c' }, { nome: 'Purple Gang', col: '#9a52d6' }, { nome: 'Moran Gang', col: '#3aa856' },
];
const CARTE = {
  CON: ['Contratto', 'Un mafioso libero dell\'avversario in fondo alla Lista nera. Risposte: Influenza o Potere Mafioso.'],
  CON_NP: ['Contratto (no Potere Mafioso)', 'Come il Contratto, ma si ferma solo con Influenza di Famiglia.'],
  CON_NF: ['Contratto (no Influenza)', 'Come il Contratto, ma si risponde solo con Potere Mafioso.'],
  CON_NN: ['Contratto (senza risposta)', 'Come il Contratto: nessuna carta lo ferma.'],
  DOP: ['Doppio Contratto', 'Due mafiosi liberi dello stesso avversario in fondo alla Lista. Una risposta salva solo il primo.'],
  PRI: ['Contratto Prioritario', 'Il mafioso va in testa alla Lista, contro il Muro.'],
  ESE: ['Esecuzione', 'Elimina subito un mafioso dell\'avversario; poi uno dei tuoi va in fondo alla Lista.'],
  MAS: ['Massacro di San Valentino', 'Muoiono tutti i mafiosi della Lista nera (anche i tuoi). Fine della guerra.'],
  DGI: ['Doppio Gioco', 'Un mafioso libero di ogni avversario sulla Lista, nell\'ordine che scegli.'],
  GUE: ['Guerra di Mafia', 'Scoppia la guerra: a ogni inizio turno muore il primo della Lista.'],
  AGG: ['Agguato', 'Guerra a ritmo doppio: due morti a ogni inizio turno.'],
  VEN: ['Vendetta', 'Due mafiosi liberi di ogni avversario sulla Lista e guerra a ritmo doppio. Risposta: Covo Sicuro.'],
  LAT: ['Latitanza', 'Togli un mafioso dalla Lista nera. Risposta: Soffiata.'],
  PRO: ['Protezione della Polizia', 'Togli un mafioso dalla Lista nera. Nessuna risposta.'],
  SOS: ['Sostituzione', 'Un mafioso della Lista prende il posto di un altro (libero o in lista).'],
  INT: ['Intrigo', 'Rimetti in ordine la Lista nera come vuoi.'],
  TRE: ['Tregua', 'Ferma la guerra (riparte se ci sono ancora le condizioni).'],
  BUS: ['Bustarella', 'Tutti i mafiosi di una famiglia escono dalla Lista.'],
  RET: ['Retata Federale', 'Tutti i mafiosi della Lista tornano liberi.'],
  INF: ['Influenza di Famiglia', 'Fuori turno: annulla un Contratto o un Prioritario (del Doppio, il primo).'],
  POT: ['Potere Mafioso', 'Fuori turno: il Contratto si ritorce su chi l\'ha giocato.'],
  SOF: ['Soffiata', 'Fuori turno: annulla una Latitanza.'],
  COV: ['Covo Sicuro', 'Fuori turno: i tuoi non vanno in Lista per la Vendetta.'],
};
// cognomi dei 54 mafiosi (per la Lista nera in piccolo)
const COGNOMI = ['Anastasia', 'Siegel', 'Bonanno', 'Schultz', 'Genovese', 'Luciano', 'Costello', 'Valachi', 'Lansky',
  'Levine', 'Strauss', 'Tannenbaum', 'Goldstein', 'Abbandando', 'Maione', 'Reles', 'Nitzberg', 'Maffetore',
  'Ricca', 'McGurn', 'Accardo', 'Fischetti', 'Nitti', 'Humphries', 'Guzik', 'White', 'Capone',
  'Kelly', 'Ma Barker', 'Floyd', 'Karpis', 'D. Barker', 'Barrow', 'Parker', 'Nelson', 'Dillinger',
  'Massel', 'Fletcher', 'Licavoli', 'H. Fleisher', 'L. Fleisher', 'J. Bernstein', 'B. Bernstein', 'Zerilli', 'Cohen',
  'Weiss', 'Weinshank', 'May', 'Marks', 'Heyer', 'P. Gusenberg', 'F. Gusenberg', 'Clark', 'Moran'];

let rete = null;
let codice = (q.get('s') || '').toUpperCase().slice(0, 4);
let posto = q.has('p') ? Number(q.get('p')) : -1;
let nome = carica('fb_nome');
let errore = '';
let entrato = false;
let dati = null;
let priv = {};
let sala = null;
let sel = '';          // carta selezionata
let scelta = null;     // {c, k:'b'|'x'|'y'|'ordine'|'famiglie', ...}
let inviato = false;
let stacca = [];
let vista = '';
let finId = null;
let finInizio = 0;
setInterval(aggiornaTempo, 100);
function durataRisposta() { return Number(S()?.opz?.tempo || 0); }
function aggiornaTempo() {
  const b = document.querySelector('.tempo');
  if (!b || !durataRisposta()) return;
  const f = Math.max(0, 1 - (Date.now() - finInizio) / 1000 / durataRisposta());
  b.firstElementChild.style.width = `${f * 100}%`;
  b.classList.toggle('poco', f < 0.34);
  const s = document.querySelector('.secondi');
  if (s) s.textContent = `${Math.ceil(f * durataRisposta())} s`;
}
let selfie = carica('fb_selfie');

function carica(k) { try { return localStorage.getItem(k) || ''; } catch (e) { return ''; } }
function salva(k, v) { try { localStorage.setItem(k, v); } catch (e) { /* ok */ } }
const esc = (s) => String(s ?? '').replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const fam = (id) => Math.floor(id / 9);

// ---------------------------------------------------------------- ingresso
function disegnaIngresso() {
  const posti = sala?.posti || [];
  const scelte = posti.length ? posti.map((p, i) => ({ i, p })).filter((x) => x.p.tipo === 'telefono') : [0, 1, 2, 3, 4, 5].map((i) => ({ i, p: null }));
  app.innerHTML = `
  <div class="ingresso">
    <div class="logo">FAMILY BUSINESS</div>
    <div class="sotto">la tua mano segreta</div>
    <div class="colori">
      ${scelte.map(({ i, p }) => {
        const f = p && p.fam >= 0 ? FAM[p.fam] : null;
        return `<button class="colore ${i === posto ? 'scelto' : ''}" data-g="${i}" ${p?.preso && i !== posto ? 'disabled' : ''}><div class="disco" style="background:${f ? f.col : '#c9a24e'}"></div>${f ? esc(f.nome) : 'Posto ' + (i + 1)}</button>`;
      }).join('')}
    </div>
    <div class="riga-selfie">${selfie ? `<img class="selfie" src="${selfie}" alt="">` : '<div class="selfie vuoto">foto</div>'}<button id="foto" class="bottone">${selfie ? 'Rifai il selfie' : 'Selfie (facoltativo)'}</button></div>
    <input id="nome" class="campo" maxlength="14" placeholder="Il tuo nome" value="${esc(nome)}" autocomplete="off">
    <input id="codice" class="campo" maxlength="4" placeholder="CODICE" value="${esc(codice)}" autocomplete="off" autocapitalize="characters" style="letter-spacing:8px">
    <button id="entra" class="bottone rosso grande">ENTRA</button>
    <div class="errore">${esc(errore)}</div>
    <div class="piccolo">Il tavolo è sulla TV. Qui vedi le tue carte, le giochi e rispondi fuori turno.</div>
  </div>`;
  app.querySelectorAll('.colore').forEach((b) => b.addEventListener('click', () => { posto = Number(b.dataset.g); disegnaIngresso(); }));
  document.getElementById('nome').addEventListener('input', (e) => { nome = e.target.value; });
  document.getElementById('codice').addEventListener('input', (e) => { codice = e.target.value.toUpperCase(); });
  document.getElementById('entra').addEventListener('click', entra);
  document.getElementById('foto').addEventListener('click', scattaSelfie);
}

// selfie: la faccia del boss sul tavolo della TV (un cerchio davanti all'area della famiglia)
function scattaSelfie() {
  const inp = document.createElement('input');
  inp.type = 'file';
  inp.accept = 'image/*';
  inp.setAttribute('capture', 'user');
  inp.onchange = () => {
    const f = inp.files && inp.files[0];
    if (!f) return;
    const img = new Image();
    img.onload = () => {
      const c = document.createElement('canvas');
      c.width = 192; c.height = 192;
      const lato = Math.min(img.width, img.height);
      c.getContext('2d').drawImage(img, (img.width - lato) / 2, (img.height - lato) / 2, lato, lato, 0, 0, 192, 192);
      selfie = c.toDataURL('image/jpeg', 0.82);
      salva('fb_selfie', selfie);
      URL.revokeObjectURL(img.src);
      mandaSelfie();
      if (!entrato) disegnaIngresso(); else disegna();
    };
    img.src = URL.createObjectURL(f);
  };
  inp.click();
}

function mandaSelfie() {
  if (!selfie || !rete || !entrato || posto < 0) return;
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k: 'foto', v: selfie }).catch(() => {});
}

async function entra() {
  sbloccaAudio();
  nome = (nome || '').trim().slice(0, 14);
  codice = (codice || '').trim().toUpperCase();
  if (!nome) { errore = 'Scrivi il tuo nome.'; return disegnaIngresso(); }
  if (codice.length !== 4) { errore = 'Scrivi il codice di 4 lettere che vedi sulla TV.'; return disegnaIngresso(); }
  if (posto < 0) { errore = 'Scegli il tuo posto.'; return disegnaIngresso(); }
  errore = '';
  salva('fb_nome', nome);
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const host = await rete.get(`${RADICE}/${codice}/host`);
    if (!host) throw new Error('Stanza non trovata: controlla il codice.');
    const s = await rete.get(`${RADICE}/${codice}/seats/${posto}`);
    if (s && s.uid && s.uid !== rete.uid) throw new Error(`Questo posto è già preso da ${s.name}: scegline un altro.`);
    await rete.set(`${RADICE}/${codice}/seats/${posto}`, { uid: rete.uid, name: nome });
    rete.set(`${RADICE}/${codice}/members/${rete.uid}`, true).catch(() => {});
    entrato = true;
    mandaSelfie();
    for (const f of stacca) f();
    stacca = [rete.on(`${RADICE}/${codice}/game`, (v) => { if (v && v.d) ricevi(v.d); })];
    disegna();
  } catch (e) {
    errore = String(e?.message || e);
    disegnaIngresso();
  }
}

async function leggiSala() {
  if (!codice || codice.length !== 4) return;
  try {
    if (!rete) { rete = creaRete(); await rete.init(); }
    const g = await rete.get(`${RADICE}/${codice}/game`);
    if (g && g.d) { const d = JSON.parse(g.d); if (d.fase === 'sala') { sala = d; if (!entrato) disegnaIngresso(); } }
  } catch (e) { /* ok */ }
}

function ricevi(testo) {
  let d;
  try { d = typeof testo === 'string' ? JSON.parse(testo) : testo; } catch (e) { return; }
  if (!d) return;
  if (d.fase === 'sala') { sala = d; dati = null; disegna(); return; }
  if (d.fase !== 'gioco') return;
  const chiave = String(d.v);
  if (chiave === vista) return;
  const primaTocca = toccaAMe() || devoRispondere();
  dati = d;
  vista = chiave;
  priv = {};
  const pv = d.priv?.[String(posto)];
  if (pv) { try { priv = JSON.parse(svela(pv, rete.uid + codice)); } catch (e) { priv = {}; } }
  inviato = false;
  scelta = null;
  if (sel && !(priv.mano || []).includes(sel)) sel = '';
  const puoi = toccaAMe() || (devoRispondere() && priv.risp.length > 0);
  if (puoi && !primaTocca) {
    suona('turno');
    try { navigator.vibrate?.(devoRispondere() ? [120, 80, 120] : 150); } catch (e) { /* ok */ }
  }
  // tempo per rispondere: parte quando arriva la finestra
  const id = d.S?.fase === 'risposta' ? d.S.pend?.id : null;
  if (id !== finId) { finId = id; finInizio = Date.now(); }
  disegna();
}

// ---------------------------------------------------------------- stato
function S() { return dati?.S; }
function mioG() { return priv.g ?? -1; }
function toccaAMe() { const s = S(); return !!s && s.fase === 'turno' && s.turno === mioG() && mioG() >= 0; }
function devoRispondere() { return !!S() && S().fase === 'risposta' && Array.isArray(priv.risp); }
function nomeG(g) { return S()?.gioc?.[g]?.nome || '?'; }
function colG(g) { const f = S()?.gioc?.[g]?.fam; return f >= 0 ? FAM[f].col : '#c9a24e'; }
function padrone(id) { const s = S(); return s.gioc.findIndex((g) => g.fam === fam(id)); }
function vivi(g) { const s = S(); const f = s.gioc[g].fam; let n = 0; for (let k = 0; k < 9; k++) { const x = s.maf[f * 9 + k]; if (x === 0 || x === 1) n++; } return n; }
function inLista(g) { return S().lista.filter((id) => padrone(id) === g).length; }
function img(c) { return `img/azioni/${c}.webp`; }

// ---------------------------------------------------------------- disegno
function disegna() {
  if (!entrato) return disegnaIngresso();
  const s = S();
  if (!s) {
    app.innerHTML = `<div class="ingresso"><div class="logo piccolo-logo">FAMILY BUSINESS</div><div class="sotto">Sei al tavolo come <b>${esc(nome)}</b>.</div><div class="piccolo">Aspetta che la partita cominci sulla TV.</div></div>`;
    return;
  }
  const g = mioG();
  const f = g >= 0 ? s.gioc[g].fam : -1;
  let stato = '';
  if (s.fase === 'fine') stato = s.vinc >= 0 ? (s.vinc === g ? 'HAI VINTO!' : `Vince ${esc(nomeG(s.vinc))}`) : 'Pareggio';
  else if (devoRispondere()) stato = inviato ? 'Hai lasciato correre' : (priv.risp.length ? 'PUOI RISPONDERE' : 'Carta giocata');
  else if (toccaAMe()) stato = inviato ? 'Mossa inviata...' : 'TOCCA A TE';
  else stato = s.fase === 'risposta' ? 'Si aspettano le risposte' : `Turno di ${esc(nomeG(s.turno))}`;
  const guerra = s.guerra > 0 ? `<span class="guerra">GUERRA${s.guerra === 2 ? ' x2' : ''}</span>` : '';
  const lista = s.lista.map((id, i) => `<span class="chip ${s.guerra > 0 && i < s.guerra ? 'muro' : ''}" style="border-color:${FAM[fam(id)].col}"><b>${i + 1}</b> ${esc(COGNOMI[id])}</span>`).join('');
  const famiglie = s.gioc.map((x, i) => `<span class="fam ${i === s.turno ? 'turno' : ''} ${x.vivo ? '' : 'morta'}" style="border-color:${colG(i)}">${esc(x.nome)} <b>${x.vivo ? vivi(i) : 'fuori'}</b>${inLista(i) ? ` <i>(${inLista(i)} in lista)</i>` : ''}</span>`).join('');
  app.innerHTML = `
  <div class="testa" style="border-color:${f >= 0 ? FAM[f].col : '#c9a24e'}">
    <div class="chi">${selfie ? `<img class="selfie piccolo-selfie" src="${selfie}" alt="" data-az="selfie">` : `<span class="pallino" style="background:${f >= 0 ? FAM[f].col : '#c9a24e'}"></span>`}${esc(nome)}<small>${f >= 0 ? esc(FAM[f].nome) : ''}</small></div>
    <div class="stato ${toccaAMe() || devoRispondere() ? 'mio' : ''}">${stato} ${guerra}</div>
  </div>
  <div class="riga-lista"><span class="et">LISTA NERA</span>${lista || '<span class="vuota">vuota</span>'}</div>
  <div class="riga-fam">${famiglie}</div>
  <div class="mano">${(priv.mano || []).map((c, i) => cartaHtml(c, i)).join('')}</div>
  <div class="azioni">${pannello()}</div>
  <div class="diario">${esc((s.reg || []).slice(-1)[0] || '')}</div>
  ${devoRispondere() ? finestraRisposta() : ''}
  ${scelta ? finestraScelta() : ''}`;
  app.querySelectorAll('[data-carta]').forEach((b) => b.addEventListener('click', () => toccaCarta(b.dataset.carta)));
  app.querySelectorAll('[data-az]').forEach((b) => b.addEventListener('click', () => azione(b.dataset.az, b.dataset.v)));
}

function cartaHtml(c, i) {
  const s = S();
  const giocabile = toccaAMe() && priv.op && priv.op[c];
  const spenta = (toccaAMe() && !giocabile) || (devoRispondere() && !priv.risp.includes(c));
  const primo = (priv.mano || []).indexOf(c) === i;
  const buona = devoRispondere() && priv.risp.includes(c) && !inviato;
  return `<button class="carta ${sel === c && primo ? 'sel' : ''} ${spenta ? 'spenta' : ''} ${buona ? 'buona' : ''}" data-carta="${c}" ><img src="${img(c)}" alt="${esc(CARTE[c]?.[0] || c)}">${buona ? '<span class="nastro">RISPONDI</span>' : ''}</button>`;
}

function pannello() {
  const s = S();
  if (s.fase === 'fine') return '<div class="testo">Partita finita: guarda la TV.</div>';
  if (!sel) {
    if (toccaAMe()) return '<div class="testo">Tocca una carta: si alza. Toccala di nuovo per giocarla (o tocca la famiglia bersaglio).</div>';
    return '<div class="testo grigio">Le tue carte restano segrete. Quando qualcuno gioca una carta che puoi fermare, il telefono vibra.</div>';
  }
  const [titolo, testo] = CARTE[sel] || [sel, ''];
  let b = '';
  if (toccaAMe() && !inviato) {
    const op = priv.op?.[sel];
    if (op && (sel === 'DGI' || sel === 'VEN')) {
      b = `<button class="bottone" data-az="ordina">Scegli tu l'ordine</button>`;
    } else if (op && BERSAGLIO.includes(sel)) {
      // tocca la famiglia: è già la conferma
      return `<div class="testo"><b>${esc(titolo)}</b>: ${esc(testo)}</div><div class="testo">Tocca la famiglia${sel === 'BUS' ? ' da liberare' : ' bersaglio'}:</div><div class="famb-riga">${op.map((o) => `<button class="bottone famb" style="border-color:${colG(o.b)}" data-az="b" data-v="${o.b}">${esc(nomeG(o.b))}<small>${vivi(o.b)} vivi</small></button>`).join('')}</div><div class="bottoni"><button class="bottone" data-az="scarta">Scarta</button></div>`;
    }
    b += `<button class="bottone" data-az="scarta">Scarta</button>`;
  }
  const op = toccaAMe() && priv.op?.[sel];
  const aiuto = op && op.length ? '<div class="testo oro">Tocca di nuovo la carta per giocarla.</div>' : '';
  return `<div class="testo"><b>${esc(titolo)}</b>: ${esc(testo)}</div>${aiuto}<div class="bottoni">${b}</div>`;
}

function finestraRisposta() {
  const s = S();
  const m = s.pend?.m || {};
  const contro = m.b !== undefined && m.b >= 0 ? (m.b === mioG() ? ' contro di te' : ` contro ${esc(nomeG(m.b))}`) : '';
  return `<div class="velo"><div class="finestra">
    <div class="titolo">${esc(nomeG(m.g))} gioca</div>
    <img class="giocata" src="${img(m.c)}" alt="">
    ${durataRisposta() ? '<div class="tempo"><div></div></div><div class="secondi piccolo"></div>' : ''}
    <div class="testo"><b>${esc(CARTE[m.c]?.[0] || m.c)}</b>${contro}. ${inviato ? 'Hai lasciato correre: si aspettano gli altri.' : (priv.risp.length ? 'Tocca la carta per rispondere (vince chi risponde per primo):' : 'Non hai carte per fermarla.')}</div>
    ${!inviato && priv.risp.length ? `<div class="risposte">${priv.risp.map((c) => `<button class="carta buona" data-az="risp" data-v="${c}"><img src="${img(c)}" alt="${esc(CARTE[c][0])}"><span class="nastro">RISPONDI</span></button>`).join('')}</div>` : ''}
    ${inviato ? '' : '<button class="bottone grande" data-az="passo">Lascia correre</button>'}
  </div></div>`;
}

const BERSAGLIO = ['CON', 'CON_NP', 'CON_NF', 'CON_NN', 'DOP', 'PRI', 'ESE', 'BUS'];

function finestraScelta() {
  const s = S();
  const c = scelta.c;
  let corpo = '';
  if (scelta.k === 'b') {
    corpo = `<div class="testo">Scegli la famiglia${c === 'BUS' ? ' da liberare' : ' bersaglio'}:</div><div class="scelte">${scelta.validi.map((g) => `<button class="bottone famb" style="border-color:${colG(g)}" data-az="b" data-v="${g}">${esc(nomeG(g))}<small>${vivi(g)} vivi</small></button>`).join('')}</div>`;
  } else if (scelta.k === 'x' || scelta.k === 'y' || scelta.k === 'ordine') {
    let ids = [];
    let fams = [];
    let t = '';
    if (scelta.k === 'x') { ids = scelta.validi; t = c === 'SOS' ? 'Chi esce dalla Lista?' : 'Chi togli dalla Lista nera?'; }
    if (scelta.k === 'y') {
      t = `${COGNOMI[scelta.x]} esce: chi prende il suo posto?`;
      for (const o of scelta.op) if (o.x === scelta.x) { if (o.y !== undefined) ids.push(o.y); if (o.p !== undefined) fams.push(o.p); }
    }
    if (scelta.k === 'ordine') { ids = s.lista; t = `Tocca nel nuovo ordine (il primo va contro il Muro): ${scelta.fatto.length}/${s.lista.length}`; }
    corpo = `<div class="testo">${esc(t)}</div><div class="scelte">${ids.map((id) => {
      const fatto = scelta.fatto ? scelta.fatto.indexOf(id) : -1;
      return `<button class="chip grande-chip ${fatto >= 0 ? 'fatto' : ''}" style="border-color:${FAM[fam(id)].col}" data-az="id" data-v="${id}" ${fatto >= 0 ? 'disabled' : ''}><b>${fatto >= 0 ? 'nuovo ' + (fatto + 1) : s.lista.indexOf(id) + 1}</b> ${esc(COGNOMI[id])}</button>`;
    }).join('')}${fams.map((g) => `<button class="bottone famb" style="border-color:${colG(g)}" data-az="p" data-v="${g}">Libero di ${esc(nomeG(g))}</button>`).join('')}</div>`;
  } else if (scelta.k === 'famiglie') {
    const volte = c === 'VEN' ? 2 : 1;
    corpo = `<div class="testo">Tocca le famiglie nell'ordine in cui vanno sulla Lista${volte === 2 ? ' (due volte ognuna)' : ''}: ${scelta.fatto.map((g) => esc(nomeG(g))).join(', ') || '-'}</div><div class="scelte">${scelta.avv.map((g) => `<button class="bottone famb" style="border-color:${colG(g)}" data-az="f" data-v="${g}" ${scelta.fatto.filter((x) => x === g).length >= scelta.max[g] ? 'disabled' : ''}>${esc(nomeG(g))}</button>`).join('')}</div>`;
  }
  return `<div class="velo"><div class="finestra"><div class="titolo">${esc(CARTE[c]?.[0] || c)}</div>${corpo}<button class="bottone" data-az="annulla">Annulla</button></div></div>`;
}

// ---------------------------------------------------------------- azioni
function toccaCarta(c) {
  if (devoRispondere() && !inviato && priv.risp.includes(c)) return manda({ t: 'risposta', c });
  suona('tocca');
  // secondo tocco sulla carta alzata: la si gioca
  if (sel === c && toccaAMe() && !inviato) {
    const op = priv.op?.[c];
    if (op && op.length && !BERSAGLIO.includes(c)) return gioca(false);
    if (op && op.length === 1 && BERSAGLIO.includes(c) && c !== 'BUS') return manda({ t: 'gioca', c, b: op[0].b });
    return;
  }
  sel = c;
  scelta = null;
  disegna();
}

function manda(m) {
  if (inviato) return;
  inviato = true;
  m.g = mioG();
  rete.push(`${RADICE}/${codice}/acts`, { s: posto, k: 'm', v: JSON.stringify(m) }).catch(() => { inviato = false; });
  suona('tocca');
  sel = '';
  scelta = null;
  disegna();
}

function gioca(ordina) {
  const c = sel;
  const op = priv.op?.[c];
  if (!op || !op.length) return;
  const s = S();
  if (['CON', 'CON_NP', 'CON_NF', 'CON_NN', 'DOP', 'PRI', 'ESE', 'BUS'].includes(c)) {
    const validi = op.map((o) => o.b);
    if (validi.length === 1 && c !== 'BUS') return manda({ t: 'gioca', c, b: validi[0] });
    scelta = { c, k: 'b', validi };
  } else if (c === 'LAT' || c === 'PRO') {
    scelta = { c, k: 'x', validi: op.map((o) => o.x) };
  } else if (c === 'SOS') {
    scelta = { c, k: 'x', validi: [...new Set(op.map((o) => o.x))], op };
  } else if (c === 'INT') {
    scelta = { c, k: 'ordine', fatto: [] };
  } else if (c === 'DGI' || c === 'VEN') {
    if (!ordina) return manda({ t: 'gioca', c, ordine: priv.ordine?.[c] || [] });
    const avv = [];
    const max = {};
    const volte = c === 'VEN' ? 2 : 1;
    s.gioc.forEach((x, i) => {
      if (i === mioG() || !x.vivo) return;
      let lib = 0;
      for (let k = 0; k < 9; k++) if (s.maf[x.fam * 9 + k] === 0) lib++;
      if (lib > 0) { avv.push(i); max[i] = Math.min(volte, lib); }
    });
    scelta = { c, k: 'famiglie', fatto: [], avv, max };
  } else {
    return manda({ t: 'gioca', c });
  }
  disegna();
}

function azione(az, v) {
  suona('tocca');
  const s = S();
  if (az === 'gioca') return gioca(false);
  if (az === 'ordina') return gioca(true);
  if (az === 'scarta') return manda({ t: 'scarta', c: sel });
  if (az === 'risp') return manda({ t: 'risposta', c: v });
  if (az === 'passo') return manda({ t: 'passo' });
  if (az === 'annulla') { scelta = null; return disegna(); }
  if (az === 'selfie') return scattaSelfie();
  if (az === 'b' && !scelta) return manda({ t: 'gioca', c: sel, b: Number(v) });
  if (!scelta) return;
  const c = scelta.c;
  if (az === 'b') return manda({ t: 'gioca', c, b: Number(v) });
  if (az === 'p') return manda({ t: 'gioca', c, x: scelta.x, p: Number(v) });
  if (az === 'id') {
    const id = Number(v);
    if (scelta.k === 'x') {
      if (c === 'SOS') { scelta.x = id; scelta.k = 'y'; return disegna(); }
      return manda({ t: 'gioca', c, x: id });
    }
    if (scelta.k === 'y') return manda({ t: 'gioca', c, x: scelta.x, y: id });
    if (scelta.k === 'ordine') {
      scelta.fatto.push(id);
      if (scelta.fatto.length === s.lista.length) return manda({ t: 'gioca', c, ordine: scelta.fatto });
      return disegna();
    }
  }
  if (az === 'f') {
    scelta.fatto.push(Number(v));
    const serve = Object.values(scelta.max).reduce((a, b) => a + b, 0);
    if (scelta.fatto.length >= serve) return manda({ t: 'gioca', c, ordine: scelta.fatto });
    return disegna();
  }
}

disegnaIngresso();
leggiSala();
