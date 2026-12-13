class_name IA
## Giocatore artificiale di Family Business.
## Valuta ogni carta simulandone l'effetto (anche con le possibili risposte degli avversari) su una funzione
## di posizione: mafiosi vivi, pericolo di chi è in Lista (secondo la posizione e la guerra), forza degli avversari.
## Consigli dei giocatori esperti raccolti in rete, usati qui:
##  - tenere le carte di risposta (Influenza, Potere Mafioso) per difendersi: sono la vera ricchezza della mano;
##  - colpire chi è più forte e chi ti ha colpito (rancore), ma finire chi è quasi fuori quando conviene;
##  - le carte rare (Massacro, Tregua, Retata, Bustarella, Intrigo) si giocano al momento giusto, non subito;
##  - far partire la guerra quando contro il Muro ci sono gli altri, fermarla quando ci sono i tuoi;
##  - Vendetta e Doppio Gioco colpiscono tutti: ottimi quando nessuno dei tuoi è in testa alla Lista.
## Livelli: 0 facile, 1 normale, 2 esperto.

const TIENI := {
	"INF": 2.4, "POT": 2.8, "SOF": 0.9, "COV": 1.0, "MAS": 1.6, "TRE": 1.2, "RET": 1.2, "BUS": 1.1, "INT": 1.1,
	"PRO": 1.1, "LAT": 0.9, "SOS": 0.9, "VEN": 1.4, "DGI": 0.9, "ESE": 1.0, "AGG": 0.5, "GUE": 0.4,
	"CON": 0.45, "CON_NP": 0.6, "CON_NF": 0.6, "CON_NN": 0.8, "DOP": 0.8, "PRI": 0.7,
}

static func copia(S: Dictionary) -> Dictionary:
	var r := {}
	for k in S:
		if k == "reg" or k == "ev":
			r[k] = []
		elif S[k] is Array or S[k] is Dictionary:
			r[k] = S[k].duplicate(true)
		else:
			r[k] = S[k]
	return r

# ---------------------------------------------------------------- valutazione
static func pericolo(S: Dictionary, pos: int) -> float:
	var g := int(S["guerra"])
	var n: int = max(2, Regole.giocatori_vivi(S).size())
	if g > 0:
		var turni := float(pos) / float(g)   # inizi turno prima di morire
		if turni < 1.0:
			return 0.97
		return clamp(0.95 - 0.55 * (turni - 1.0) / float(n), 0.25, 0.95)
	var vicino := float(Regole.soglia(S) - S["lista"].size())
	var base := 0.55 if vicino <= 1 else (0.45 if vicino <= 2 else 0.35)
	return clamp(base - 0.03 * pos, 0.15, 0.6)

static func forza(S: Dictionary, p: int) -> float:
	if not S["gioc"][p]["vivo"]:
		return 0.0
	var f := float(Regole.vivi_di(S, p))
	var lista: Array = S["lista"]
	for i in lista.size():
		if Regole.padrone(S, lista[i]) == p:
			f -= pericolo(S, i)
	return max(f, 0.05) if Regole.vivi_di(S, p) > 0 else 0.0

static func valuta(S: Dictionary, me: int) -> float:
	if S["fase"] == "fine":
		return 1000.0 if int(S["vinc"]) == me else -1000.0
	var fm := forza(S, me)
	if not S["gioc"][me]["vivo"]:
		return -1000.0
	var opp := Regole.avversari(S, me)
	if opp.is_empty():
		return 1000.0
	var mx := 0.01
	var fs := {}
	for p in opp:
		fs[p] = forza(S, p)
		mx = max(mx, fs[p])
	var somma := 0.0
	for p in opp:
		var w: float = 0.55 + 0.45 * fs[p] / mx
		somma += w * fs[p]
	var v := 1.6 * fm - somma / sqrt(float(opp.size()))
	# bonus: famiglie eliminate
	for p in S["n"]:
		if p != me and not S["gioc"][p]["vivo"]:
			v += 1.0
	# pericolo grave: un mio mafioso è il prossimo a morire
	if fm < 2.0:
		v += (fm - 2.0) * 1.2
	return v

# ---------------------------------------------------------------- probabilità di risposta
static func _prob_risposta(S: Dictionary, me: int, tipo: String) -> float:
	var tot := 0
	for c in Dati.CARTE:
		if c == tipo:
			tot = int(Dati.CARTE[c]["n"])
	var visti := 0
	for c in S["scarti"]:
		if c == tipo:
			visti += 1
	for c in S["gioc"][me]["mano"]:
		if c == tipo:
			visti += 1
	var resto := tot - visti
	if resto <= 0:
		return 0.0
	var ignote: int = S["mazzo"].size()
	var in_mano := 0
	for p in Regole.avversari(S, me):
		in_mano += S["gioc"][p]["mano"].size()
	ignote += in_mano
	if ignote <= 0:
		return 0.0
	var f := float(resto) / float(ignote)
	return clamp(1.0 - pow(1.0 - f, in_mano), 0.0, 0.85)

static func _simula(S: Dictionary, m: Dictionary, risp: String, chi: int) -> Dictionary:
	var T := copia(S)
	T["gioc"][int(m["g"])]["mano"].erase(m["c"])
	Regole._risolvi(T, m, risp, chi)
	Regole._eliminazioni(T)
	if T["fase"] != "fine":
		Regole._controlla_guerra(T)
	return T

## valore atteso della mossa per il giocatore me
static func valore(S: Dictionary, m: Dictionary, me: int, livello: int) -> float:
	var c: String = m["c"]
	if m["t"] == "scarta":
		return valuta(S, me) - TIENI.get(c, 0.5) * (0.6 if livello == 0 else 1.0)
	var v0 := valuta(_simula(S, m, "", -1), me)
	var tipi := []
	for x in Dati.FERMA:
		if c in Dati.FERMA[x]:
			tipi.append(x)
	var v := v0
	if livello >= 1 and not tipi.is_empty():
		var resto := 1.0
		v = 0.0
		for t in tipi:
			var p := _prob_risposta(S, me, t) * (0.8 if t == "INF" or t == "POT" else 0.6)
			p = min(p, resto)
			resto -= p
			var chi := int(m.get("b", -1))
			if t == "COV":
				chi = Regole.avversari(S, me)[0]
			v += p * valuta(_simula(S, m, t, chi), me)
		v += resto * v0
	return v - TIENI.get(c, 0.5) * (0.4 if livello == 0 else 1.0)

# ---------------------------------------------------------------- scelta
static func _candidati(S: Dictionary, me: int, livello: int) -> Array:
	var r := []
	for m in Regole.mosse(S):
		var c: String = m.get("c", "")
		if m["t"] == "gioca":
			match c:
				"INT":
					m["ordine"] = ordine_intrigo(S, me)
					if m["ordine"] == S["lista"]:
						continue
				"DGI", "VEN":
					m["ordine"] = Regole.ordine_predefinito(S, me, c)
				"SOS":
					# solo per togliere un mio mafioso, o (esperto) per mettere in testa il più forte
					if Regole.padrone(S, int(m["x"])) != me:
						continue
					if m.has("y") and Regole.padrone(S, int(m["y"])) == me:
						continue
				"LAT", "PRO":
					if livello >= 1 and Regole.padrone(S, int(m["x"])) != me and not _alleato(S, me, Regole.padrone(S, int(m["x"]))):
						continue
		r.append(m)
	return r

static func _alleato(_S: Dictionary, _me: int, _p: int) -> bool:
	return false

## ordine dell'Intrigo: in testa i mafiosi dei più forti (e di chi ci ha colpito), in fondo i miei
static func ordine_intrigo(S: Dictionary, me: int) -> Array:
	var o: Array = S["lista"].duplicate()
	var peso := {}
	for id in o:
		var p := Regole.padrone(S, id)
		if p == me:
			peso[id] = -100.0 + o.find(id) * 0.01
		else:
			peso[id] = forza(S, p) + 0.3 * float(S["rancore"][me][p]) + o.find(id) * 0.001
	o.sort_custom(func(a, b): return peso[a] > peso[b])
	return o

static func scegli(S: Dictionary, livello: int, rng: RandomNumberGenerator) -> Dictionary:
	var me := Regole.attore(S)
	if me < 0:
		return {}
	if S["fase"] == "risposta":
		return rispondi(S, me, livello, rng)
	var cand := _candidati(S, me, livello)
	if cand.is_empty():
		return Regole.mosse(S)[0]
	var migliore := {}
	var vm := -1e9
	var valori := []
	for m in cand:
		var v := valore(S, m, me, livello)
		# rancore: preferisce colpire chi lo ha colpito
		if m.has("b") and Dati.CARTE[m["c"]]["cat"] == "A" and livello >= 1:
			v += 0.06 * float(S["rancore"][me][int(m["b"])])
		if livello == 0:
			v += rng.randf_range(-0.9, 0.9)
		elif livello == 1:
			v += rng.randf_range(-0.25, 0.25)
		valori.append([v, m])
		if v > vm:
			vm = v
			migliore = m
	return migliore

static func rispondi(S: Dictionary, me: int, livello: int, rng: RandomNumberGenerator) -> Dictionary:
	var mm: Dictionary = S["pend"]["m"]
	var v_no := valuta(_simula(S, mm, "", -1), me)
	var best := {"t": "passo", "g": me}
	var bv := v_no + 0.15
	for c in Regole.risposte_possibili(S, me):
		var v: float = valuta(_simula(S, mm, c, me), me) - TIENI.get(c, 1.0) * (0.5 if livello >= 2 else 0.7) + 0.4
		if livello == 0:
			v += rng.randf_range(-0.6, 0.6)
		if v > bv:
			bv = v
			best = {"t": "risposta", "g": me, "c": c}
	return best

## consiglio per l'umano (stesso ragionamento dell'esperto) con una spiegazione breve
static func consiglio(S: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var m := scegli(S, 2, rng)
	return m
