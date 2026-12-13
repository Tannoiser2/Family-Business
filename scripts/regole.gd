class_name Regole
## Motore di Family Business: stato in un Dictionary serializzabile in JSON, mosse come Dictionary.
##
## Stato S:
##  n, gioc[i] {nome, tipo, livello, fam, mano[], vivo}, maf[54] (-1 fuori gioco, 0 libero, 1 in lista, 2 morto),
##  lista[] (id dei mafiosi, il primo è contro il Muro), mazzo[], scarti[], turno, fase (turno/risposta/fine),
##  guerra (0 pace, 1 ritmo normale, 2 ritmo doppio), pend (carta in attesa di risposte), vinc, giro, mosse,
##  reg[] (diario), ev[] (eventi dell'ultima mossa, per le animazioni), rng, opz {soglia}

const MANO := 5

# ---------------------------------------------------------------- caso (deterministico, salvabile)
static func _rnd(S: Dictionary) -> float:
	var x := int(S["rng"])
	x = (x * 1103515245 + 12345) % 2147483648
	S["rng"] = x
	return float(x) / 2147483648.0

static func _mescola(S: Dictionary, a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := int(_rnd(S) * (i + 1))
		var t = a[i]; a[i] = a[j]; a[j] = t

# ---------------------------------------------------------------- nuova partita
## giocatori: [{nome, tipo, livello, fam}] (fam -1 = a caso)
static func nuova(giocatori: Array, seme: int, opz := {}) -> Dictionary:
	var S := {"n": giocatori.size(), "gioc": [], "maf": [], "lista": [], "mazzo": [], "scarti": [], "turno": 0,
		"fase": "turno", "guerra": 0, "pend": {}, "vinc": -1, "giro": 1, "mosse": 0, "reg": [], "ev": [],
		"rng": (seme * 7919 + 17) % 2147483647, "opz": opz.duplicate(), "rancore": [], "ultimo": {}}
	var libere := [0, 1, 2, 3, 4, 5]
	for g in giocatori:
		if int(g.get("fam", -1)) >= 0:
			libere.erase(int(g["fam"]))
	_mescola(S, libere)
	for i in giocatori.size():
		var g: Dictionary = giocatori[i]
		var f := int(g.get("fam", -1))
		if f < 0:
			f = libere.pop_front()
		S["gioc"].append({"nome": g.get("nome", "Giocatore %d" % (i + 1)), "tipo": g.get("tipo", "ia"),
			"livello": int(g.get("livello", 1)), "fam": f, "mano": [], "vivo": true})
		var r := []
		r.resize(giocatori.size()); r.fill(0)
		S["rancore"].append(r)
	S["maf"].resize(54); S["maf"].fill(-1)
	for g in S["gioc"]:
		for k in 9:
			S["maf"][int(g["fam"]) * 9 + k] = 0
	for c in Dati.CARTE:
		for k in int(Dati.CARTE[c]["n"]):
			S["mazzo"].append(c)
	_mescola(S, S["mazzo"])
	for k in MANO:
		for g in S["gioc"]:
			g["mano"].append(S["mazzo"].pop_back())
	S["turno"] = int(_rnd(S) * S["n"]) if not opz.has("primo") else int(opz["primo"])
	_reg(S, "Le famiglie si siedono al tavolo. Comincia %s." % _nome(S, S["turno"]))
	_inizio_turno(S)
	return S

static func soglia(S: Dictionary) -> int:
	return int(S["opz"].get("soglia", 6))

# ---------------------------------------------------------------- domande sullo stato
static func _nome(S: Dictionary, g: int) -> String:
	return str(S["gioc"][g]["nome"])

static func fam_di(S: Dictionary, g: int) -> int:
	return int(S["gioc"][g]["fam"])

static func padrone(S: Dictionary, id: int) -> int:
	var f := id / 9
	for g in S["n"]:
		if int(S["gioc"][g]["fam"]) == f:
			return g
	return -1

static func liberi(S: Dictionary, g: int) -> Array:
	var r := []
	var f := fam_di(S, g)
	for k in 9:
		if int(S["maf"][f * 9 + k]) == 0:
			r.append(f * 9 + k)
	return r

static func in_lista(S: Dictionary, g: int) -> Array:
	var r := []
	for id in S["lista"]:
		if padrone(S, id) == g:
			r.append(id)
	return r

static func vivi_di(S: Dictionary, g: int) -> int:
	var f := fam_di(S, g)
	var n := 0
	for k in 9:
		var s := int(S["maf"][f * 9 + k])
		if s == 0 or s == 1:
			n += 1
	return n

static func vivi_tot(S: Dictionary) -> int:
	var n := 0
	for s in S["maf"]:
		if int(s) == 0 or int(s) == 1:
			n += 1
	return n

static func giocatori_vivi(S: Dictionary) -> Array:
	var r := []
	for g in S["n"]:
		if S["gioc"][g]["vivo"]:
			r.append(g)
	return r

static func avversari(S: Dictionary, g: int) -> Array:
	var r := []
	for b in giocatori_vivi(S):
		if b != g:
			r.append(b)
	return r

## chi deve decidere adesso
static func attore(S: Dictionary) -> int:
	if S["fase"] == "fine":
		return -1
	if S["fase"] == "risposta":
		var p: Dictionary = S["pend"]
		return int(p["chi"][int(p["k"])])
	return int(S["turno"])

## finestra di risposta: può rispondere chiunque abbia una carta che ferma quella giocata
## (non solo chi è di turno nell'ordine di priorità); vince chi risponde per primo
static func puo_rispondere(S: Dictionary, g: int) -> bool:
	if S["fase"] != "risposta" or g < 0 or g >= int(S["n"]):
		return false
	var p: Dictionary = S["pend"]
	return p["chi"].has(g) and not p.get("passati", []).has(g)

# ---------------------------------------------------------------- diario ed eventi
static func _reg(S: Dictionary, t: String) -> void:
	S["reg"].append(t)
	S["nreg"] = int(S.get("nreg", 0)) + 1
	if S["reg"].size() > 400:
		S["reg"].pop_front()

static func _ev(S: Dictionary, e: Dictionary) -> void:
	S["ev"].append(e)

# ---------------------------------------------------------------- lista nera
static func _metti(S: Dictionary, id: int, in_testa := false) -> void:
	if int(S["maf"][id]) != 0:
		return
	S["maf"][id] = 1
	if in_testa:
		S["lista"].push_front(id)
	else:
		S["lista"].append(id)
	_ev(S, {"k": "lista", "id": id, "testa": in_testa})

static func _libera(S: Dictionary, id: int) -> void:
	if int(S["maf"][id]) != 1:
		return
	S["lista"].erase(id)
	S["maf"][id] = 0
	_ev(S, {"k": "libero", "id": id})

static func _uccidi(S: Dictionary, id: int, come := "guerra") -> void:
	var s := int(S["maf"][id])
	if s != 0 and s != 1:
		return
	if s == 1:
		S["lista"].erase(id)
	S["maf"][id] = 2
	_ev(S, {"k": "morto", "id": id, "come": come})

## mette in lista n mafiosi liberi del giocatore g (scelti a caso fra i liberi: sono tutti uguali)
static func _metti_di(S: Dictionary, g: int, n: int, in_testa := false) -> Array:
	var r := []
	for i in n:
		var l := liberi(S, g)
		if l.is_empty():
			break
		var id: int = l[int(_rnd(S) * l.size())]
		_metti(S, id, in_testa)
		r.append(id)
	return r

static func _nomi_ids(ids: Array) -> String:
	var t := []
	for id in ids:
		t.append(Dati.MAFIOSI[id])
	return ", ".join(t)

# ---------------------------------------------------------------- turno
static func _pesca(S: Dictionary, g: int, fino_a: int) -> void:
	var mano: Array = S["gioc"][g]["mano"]
	while mano.size() < fino_a:
		if S["mazzo"].is_empty():
			if S["scarti"].is_empty():
				return
			S["mazzo"] = S["scarti"]
			S["scarti"] = []
			_mescola(S, S["mazzo"])
			_reg(S, "Il mazzo è finito: si rimescolano gli scarti.")
		mano.append(S["mazzo"].pop_back())

static func _successivo(S: Dictionary, g: int) -> int:
	for k in range(1, S["n"] + 1):
		var x := (g + k) % int(S["n"])
		if S["gioc"][x]["vivo"]:
			return x
	return g

static func _inizio_turno(S: Dictionary) -> void:
	for giro in 12:
		var g := int(S["turno"])
		if not S["gioc"][g]["vivo"]:
			S["turno"] = _successivo(S, g)
			continue
		# guerra: muore chi è contro il Muro
		if int(S["guerra"]) > 0 and not S["lista"].is_empty():
			var morti := []
			for k in int(S["guerra"]):
				if S["lista"].is_empty():
					break
				var id: int = S["lista"][0]
				_uccidi(S, id, "guerra")
				morti.append(id)
			_reg(S, "Guerra di mafia: %s %s contro il Muro." % [_nomi_ids(morti), "cade" if morti.size() == 1 else "cadono"])
		if S["lista"].is_empty() and int(S["guerra"]) > 0:
			S["guerra"] = 0
			_ev(S, {"k": "pace"})
			_reg(S, "La Lista nera è vuota: la guerra è finita.")
		_eliminazioni(S)
		if S["fase"] == "fine":
			return
		if not S["gioc"][g]["vivo"]:
			S["turno"] = _successivo(S, g)
			continue
		break
	_controlla_guerra(S)
	_pesca(S, int(S["turno"]), MANO + 1)
	S["fase"] = "turno"
	S["pend"] = {}

static func _eliminazioni(S: Dictionary) -> void:
	for g in S["n"]:
		if S["gioc"][g]["vivo"] and vivi_di(S, g) == 0:
			S["gioc"][g]["vivo"] = false
			for c in S["gioc"][g]["mano"]:
				S["scarti"].append(c)
			S["gioc"][g]["mano"] = []
			_ev(S, {"k": "eliminato", "g": g})
			_reg(S, "La famiglia %s di %s è stata spazzata via." % [Dati.FAMIGLIE[fam_di(S, g)]["nome"], _nome(S, g)])
	var v := giocatori_vivi(S)
	if v.size() <= 1:
		S["fase"] = "fine"
		S["vinc"] = v[0] if v.size() == 1 else -1
		if v.size() == 1:
			_reg(S, "%s vince: la %s è l'ultima famiglia rimasta in piedi." % [_nome(S, v[0]), Dati.FAMIGLIE[fam_di(S, v[0])]["nome"]])
		else:
			_reg(S, "Nessuna famiglia è sopravvissuta: pareggio.")
		_ev(S, {"k": "fine", "g": S["vinc"]})

## inizio automatico della guerra (6 o più in lista, oppure 6 o meno mafiosi vivi in tutto)
static func _controlla_guerra(S: Dictionary) -> void:
	if S["lista"].is_empty():
		if int(S["guerra"]) > 0:
			S["guerra"] = 0
			_ev(S, {"k": "pace"})
			_reg(S, "La Lista nera è vuota: la guerra è finita.")
		return
	if int(S["guerra"]) == 0 and (S["lista"].size() >= soglia(S) or vivi_tot(S) <= 6):
		S["guerra"] = 1
		_ev(S, {"k": "guerra", "r": 1})
		if S["lista"].size() >= soglia(S):
			_reg(S, "%d mafiosi sulla Lista nera: scoppia la guerra di mafia!" % S["lista"].size())
		else:
			_reg(S, "Restano solo %d mafiosi in tutto: scoppia la guerra di mafia!" % vivi_tot(S))

# ---------------------------------------------------------------- mosse possibili
## carte che il giocatore g può giocare adesso (nel suo turno), con i bersagli possibili
static func giocabile(S: Dictionary, g: int, c: String) -> bool:
	if Dati.CARTE[c]["cat"] == "R":
		return false
	return not opzioni(S, g, c).is_empty()

## elenco delle scelte valide per una carta: [] = non giocabile; [{}] = nessuna scelta
static func opzioni(S: Dictionary, g: int, c: String) -> Array:
	var r := []
	var lista: Array = S["lista"]
	match c:
		"CON", "CON_NP", "CON_NF", "CON_NN", "DOP", "PRI":
			for b in avversari(S, g):
				if not liberi(S, b).is_empty():
					r.append({"b": b})
		"ESE":
			for b in avversari(S, g):
				if vivi_di(S, b) > 0:
					r.append({"b": b})
		"MAS", "RET":
			if not lista.is_empty():
				r.append({})
		"DGI", "VEN":
			for b in avversari(S, g):
				if not liberi(S, b).is_empty():
					r.append({})
					break
		"GUE":
			if int(S["guerra"]) == 0:
				r.append({})
		"AGG":
			if int(S["guerra"]) < 2:
				r.append({})
		"LAT", "PRO":
			for id in lista:
				r.append({"x": id})
		"SOS":
			for id in lista:
				for b in giocatori_vivi(S):
					if b != padrone(S, id) and not liberi(S, b).is_empty():
						r.append({"x": id, "p": b})
				for id2 in lista:
					if id2 != id and padrone(S, id2) != padrone(S, id):
						r.append({"x": id, "y": id2})
		"INT":
			if lista.size() >= 2:
				r.append({"ordine": lista.duplicate()})
		"TRE":
			if int(S["guerra"]) > 0:
				r.append({})
		"BUS":
			var visti := {}
			for id in lista:
				var p := padrone(S, id)
				if not visti.has(p):
					visti[p] = true
					r.append({"b": p})
	return r

## tutte le mosse legali dell'attore (per l'IA e per i test): Intrigo e ordini con l'ordine attuale
static func mosse(S: Dictionary) -> Array:
	var r := []
	var g := attore(S)
	if g < 0:
		return r
	if S["fase"] == "risposta":
		r.append({"t": "passo", "g": g})
		for c in risposte_possibili(S, g):
			r.append({"t": "risposta", "g": g, "c": c})
		return r
	var viste := {}
	for c in S["gioc"][g]["mano"]:
		if viste.has(c):
			continue
		viste[c] = true
		r.append({"t": "scarta", "g": g, "c": c})
		if Dati.CARTE[c]["cat"] == "R":
			continue
		for o in opzioni(S, g, c):
			var m := {"t": "gioca", "g": g, "c": c}
			m.merge(o)
			r.append(m)
	return r

## carte di risposta che g ha in mano e che fermano la carta in attesa
static func risposte_possibili(S: Dictionary, g: int) -> Array:
	var r := []
	if S["fase"] != "risposta":
		return r
	var c: String = S["pend"]["m"]["c"]
	for x in S["gioc"][g]["mano"]:
		if Dati.FERMA.has(x) and c in Dati.FERMA[x] and not r.has(x):
			r.append(x)
	return r

static func _chi_puo_rispondere(S: Dictionary, m: Dictionary) -> Array:
	var c: String = m["c"]
	var g := int(m["g"])
	var tipi := []
	for x in Dati.FERMA:
		if c in Dati.FERMA[x]:
			tipi.append(x)
	if tipi.is_empty():
		return []
	# priorità: il bersaglio (se c'è), poi in senso orario da chi ha giocato
	var ordine := []
	if m.has("b") and int(m["b"]) != g:
		ordine.append(int(m["b"]))
	for k in range(1, S["n"]):
		var x := (g + k) % int(S["n"])
		if not ordine.has(x):
			ordine.append(x)
	var r := []
	for x in ordine:
		if not S["gioc"][x]["vivo"]:
			continue
		for t in tipi:
			if S["gioc"][x]["mano"].has(t):
				r.append(x)
				break
	return r

# ---------------------------------------------------------------- applicazione delle mosse
## applica una mossa; restituisce false se non è valida (lo stato non cambia)
static func applica(S: Dictionary, m: Dictionary) -> bool:
	if S["fase"] == "fine":
		return false
	var g := int(m.get("g", -1))
	var t: String = m.get("t", "")
	if S["fase"] == "risposta" and t in ["risposta", "passo"]:
		if not puo_rispondere(S, g):
			return false
	elif t == "scade":
		if S["fase"] != "risposta":
			return false
	elif g != attore(S):
		return false
	S["ev"] = []
	match m.get("t", ""):
		"scarta":
			var c: String = m.get("c", "")
			if not S["gioc"][g]["mano"].has(c) or S["fase"] != "turno":
				return false
			S["gioc"][g]["mano"].erase(c)
			S["scarti"].append(c)
			_ev(S, {"k": "scarto", "g": g, "c": c})
			_reg(S, "%s scarta una carta." % _nome(S, g))
			S["ultimo"] = {"g": g, "c": "", "t": "scarta"}
			_fine_turno(S, -1)
		"gioca":
			if S["fase"] != "turno":
				return false
			var c: String = m.get("c", "")
			if not S["gioc"][g]["mano"].has(c) or not _valida(S, g, m):
				return false
			S["gioc"][g]["mano"].erase(c)
			S["scarti"].append(c)
			_ev(S, {"k": "carta", "g": g, "c": c, "b": int(m.get("b", -1))})
			_reg(S, _descrivi_gioco(S, m))
			S["ultimo"] = {"g": g, "c": c, "t": "gioca", "b": int(m.get("b", -1))}
			if m.has("b") and int(m["b"]) != g:
				S["rancore"][int(m["b"])][g] = int(S["rancore"][int(m["b"])][g]) + (2 if Dati.CARTE[c]["cat"] == "A" else 0)
			var chi := _chi_puo_rispondere(S, m)
			if chi.is_empty():
				_risolvi(S, m, "", -1)
				_fine_turno(S, -1)
			else:
				S["fase"] = "risposta"
				S["pend"] = {"m": m.duplicate(true), "chi": chi, "k": 0, "passati": [], "id": int(S["mosse"]) + 1}
		"passo":
			if S["fase"] != "risposta":
				return false
			var p: Dictionary = S["pend"]
			if not p.has("passati"):
				p["passati"] = []
			p["passati"].append(g)
			p["k"] = p["chi"].size()
			for i in p["chi"].size():
				if not p["passati"].has(p["chi"][i]):
					p["k"] = i
					break
			if int(p["k"]) >= p["chi"].size():
				var mm: Dictionary = p["m"]
				S["fase"] = "turno"
				_risolvi(S, mm, "", -1)
				_fine_turno(S, -1)
		"risposta":
			if S["fase"] != "risposta":
				return false
			var c: String = m.get("c", "")
			if not risposte_possibili(S, g).has(c):
				return false
			var mm: Dictionary = S["pend"]["m"]
			S["gioc"][g]["mano"].erase(c)
			S["scarti"].append(c)
			_ev(S, {"k": "risposta", "g": g, "c": c, "contro": int(mm["g"])})
			_reg(S, "%s risponde con %s!" % [_nome(S, g), Dati.nome_carta(c).to_upper()])
			S["ultimo"] = {"g": g, "c": c, "t": "risposta"}
			S["rancore"][int(mm["g"])][g] = int(S["rancore"][int(mm["g"])][g]) + 1
			S["fase"] = "turno"
			_risolvi(S, mm, c, g)
			_pesca(S, g, MANO)
			_fine_turno(S, g)
		"scade":
			# tempo scaduto: nessuno ha risposto, la carta ha effetto
			var mm: Dictionary = S["pend"]["m"]
			S["fase"] = "turno"
			_risolvi(S, mm, "", -1)
			_fine_turno(S, -1)
		_:
			return false
	S["mosse"] = int(S["mosse"]) + 1
	return true

static func _valida(S: Dictionary, g: int, m: Dictionary) -> bool:
	var c: String = m["c"]
	var op := opzioni(S, g, c)
	if op.is_empty():
		return false
	match c:
		"INT":
			var o: Array = m.get("ordine", [])
			if o.size() != S["lista"].size():
				return false
			for id in S["lista"]:
				if not o.has(id):
					return false
			return true
		"DGI", "VEN":
			return true
		_:
			for o in op:
				var ok := true
				for k in o:
					if not m.has(k) or int(m[k]) != int(o[k]):
						ok = false
						break
				if ok:
					return true
			return false

static func _fine_turno(S: Dictionary, prossimo: int) -> void:
	_eliminazioni(S)
	if S["fase"] == "fine":
		return
	_controlla_guerra(S)
	var g := int(S["turno"])
	var nuovo := prossimo if prossimo >= 0 and S["gioc"][prossimo]["vivo"] else _successivo(S, g)
	if nuovo <= g and prossimo < 0:
		S["giro"] = int(S["giro"]) + 1
	S["turno"] = nuovo
	_inizio_turno(S)

static func _descrivi_gioco(S: Dictionary, m: Dictionary) -> String:
	var g := int(m["g"])
	var c: String = m["c"]
	var t := "%s gioca %s" % [_nome(S, g), Dati.nome_carta(c).to_upper()]
	if m.has("b"):
		t += " contro %s" % _nome(S, int(m["b"])) if c != "BUS" else " per %s" % _nome(S, int(m["b"]))
	if m.has("x"):
		t += " su %s" % Dati.MAFIOSI[int(m["x"])]
	return t + "."

## ordine predefinito per Doppio Gioco e Vendetta: i più forti per primi
static func ordine_predefinito(S: Dictionary, g: int, c: String) -> Array:
	var avv := avversari(S, g)
	avv.sort_custom(func(a, b): return vivi_di(S, a) > vivi_di(S, b))
	var r := []
	var giri := 2 if c == "VEN" else 1
	for k in giri:
		for b in avv:
			r.append(b)
	return r

## effetto della carta. risp = carta di risposta usata ("" nessuna), chi = chi ha risposto
static func _risolvi(S: Dictionary, m: Dictionary, risp: String, chi: int) -> void:
	var c: String = m["c"]
	var g := int(m["g"])
	var b := int(m.get("b", -1))
	match c:
		"CON", "CON_NP", "CON_NF", "CON_NN", "PRI":
			var testa := c == "PRI"
			if risp == "INF":
				_reg(S, "Il contratto è annullato.")
			elif risp == "POT":
				var ids := _metti_di(S, g, 1, testa)
				_reg(S, "Il contratto si ritorce: %s va sulla Lista nera." % _nomi_ids(ids) if not ids.is_empty() else "Il contratto si ritorce, ma %s non ha mafiosi liberi." % _nome(S, g))
			else:
				var ids := _metti_di(S, b, 1, testa)
				_reg(S, "%s finisce sulla Lista nera%s." % [_nomi_ids(ids), " contro il Muro" if testa else ""])
		"DOP":
			if risp == "INF":
				var ids := _metti_di(S, b, 1)
				_reg(S, "L'Influenza salva il primo: %s va sulla Lista nera." % _nomi_ids(ids))
			elif risp == "POT":
				var a := _metti_di(S, g, 1)
				var ids := _metti_di(S, b, 1)
				_reg(S, "Il primo colpo si ritorce: sulla Lista vanno %s." % _nomi_ids(a + ids))
			else:
				var ids := _metti_di(S, b, 2)
				_reg(S, "Sulla Lista nera vanno %s." % _nomi_ids(ids))
		"ESE":
			var vittime := liberi(S, b)
			var x := int(m.get("x", -1))
			if x < 0 or padrone(S, x) != b or not (int(S["maf"][x]) in [0, 1]):
				x = vittime[int(_rnd(S) * vittime.size())] if not vittime.is_empty() else (in_lista(S, b).back() if not in_lista(S, b).is_empty() else -1)
			if x >= 0:
				_uccidi(S, x, "esecuzione")
				_reg(S, "%s viene giustiziato." % Dati.MAFIOSI[x])
			var mio := _metti_di(S, g, 1)
			if not mio.is_empty():
				_reg(S, "Per l'esecuzione %s va sulla Lista nera." % _nomi_ids(mio))
		"MAS":
			var ids: Array = S["lista"].duplicate()
			for id in ids:
				_uccidi(S, id, "massacro")
			_reg(S, "Massacro di San Valentino: muoiono %s." % _nomi_ids(ids))
			if int(S["guerra"]) > 0:
				S["guerra"] = 0
				_ev(S, {"k": "pace"})
		"DGI", "VEN":
			var ordine: Array = m.get("ordine", [])
			if ordine.is_empty():
				ordine = ordine_predefinito(S, g, c)
			var messi := []
			for x in ordine:
				var p := int(x)
				if p == g or not S["gioc"][p]["vivo"]:
					continue
				if c == "VEN" and risp == "COV" and p == chi:
					continue
				messi += _metti_di(S, p, 1)
			if c == "VEN" and risp == "COV":
				_reg(S, "Il Covo Sicuro protegge la famiglia di %s." % _nome(S, chi))
			if not messi.is_empty():
				_reg(S, "Sulla Lista nera vanno %s." % _nomi_ids(messi))
			if c == "VEN":
				S["guerra"] = 2
				_ev(S, {"k": "guerra", "r": 2})
				_reg(S, "La vendetta scatena la guerra a ritmo doppio!")
		"GUE":
			S["guerra"] = 1
			_ev(S, {"k": "guerra", "r": 1})
			_reg(S, "Scoppia la guerra di mafia!")
		"AGG":
			S["guerra"] = 2
			_ev(S, {"k": "guerra", "r": 2})
			_reg(S, "Agguato: guerra a ritmo doppio!")
		"LAT", "PRO":
			if risp == "SOF":
				_reg(S, "Una soffiata: il latitante viene ritrovato e resta sulla Lista.")
			else:
				var x := int(m["x"])
				_libera(S, x)
				_reg(S, "%s esce dalla Lista nera." % Dati.MAFIOSI[x])
		"SOS":
			var x := int(m["x"])
			if m.has("p"):
				var l := liberi(S, int(m["p"]))
				if not l.is_empty() and int(S["maf"][x]) == 1:
					var y: int = l[int(_rnd(S) * l.size())]
					var pos: int = S["lista"].find(x)
					S["lista"][pos] = y
					S["maf"][x] = 0
					S["maf"][y] = 1
					_ev(S, {"k": "libero", "id": x})
					_ev(S, {"k": "lista", "id": y, "pos": pos})
					_reg(S, "%s prende il posto di %s sulla Lista nera." % [Dati.MAFIOSI[y], Dati.MAFIOSI[x]])
			else:
				var y := int(m["y"])
				var a: int = S["lista"].find(x)
				var bb: int = S["lista"].find(y)
				if a >= 0 and bb >= 0:
					S["lista"][a] = y
					S["lista"][bb] = x
					_ev(S, {"k": "ordine"})
					_reg(S, "%s e %s si scambiano di posto." % [Dati.MAFIOSI[x], Dati.MAFIOSI[y]])
		"INT":
			var o: Array = []
			for id in m["ordine"]:
				o.append(int(id))
			S["lista"] = o
			_ev(S, {"k": "ordine"})
			_reg(S, "Intrigo: la Lista nera cambia ordine.")
		"TRE":
			S["guerra"] = 0
			_ev(S, {"k": "pace"})
			_reg(S, "Tregua: la guerra si ferma.")
		"BUS":
			for id in in_lista(S, b):
				_libera(S, id)
			_reg(S, "La bustarella libera tutti i mafiosi di %s." % _nome(S, b))
		"RET":
			for id in S["lista"].duplicate():
				_libera(S, id)
			_reg(S, "Retata federale: la Lista nera si svuota.")

# ---------------------------------------------------------------- vista per un giocatore (online e telefoni)
## stato senza le mani degli altri (e senza mazzo): per chi guarda o per gli ospiti
static func pubblico(S: Dictionary) -> Dictionary:
	var P := S.duplicate(true)
	P.erase("mazzo")
	P.erase("rng")
	P["nmazzo"] = S["mazzo"].size()
	for g in P["gioc"]:
		g["nmano"] = g["mano"].size()
		g["mano"] = []
	if P["fase"] == "risposta":
		# chi può rispondere resta segreto
		P["pend"] = {"m": S["pend"]["m"], "id": int(S["pend"].get("id", 0))}
	return P
