extends Control
## Family Business - interfaccia: menu, nuova partita, sala online/TV, tavolo (2D e 3D), mano, risposte
## fuori turno, tutorial, regolamento, diario, replay finale.

const NOTTE := Color("120b0c")
const PANNELLO := Color("22161a")
const PANNELLO2 := Color("33222a")
const ORO := Color("c9a24e")
const ORO2 := Color("f0d38a")
const AVORIO := Color("f1ead8")
const GRIGIO := Color("a39a92")
const ROSSO := Color("a8262c")
const ROSSO2 := Color("ff6a5a")
const VERDE := Color("2f6b45")
const BLU := Color("2b5f9a")

var font_t: Font      # Limelight (titoli art déco)
var font_d: Font      # Federo (scritte déco)
var font_b: Font      # Barlow Semi Condensed
var font_m: Font
var radice: Control
var strato_tavolo: Control
var t2d: Tavolo2D
var t3d: Tavolo3D
var vista3d := true
var rete: Rete
var schermo := "menu"
var sporco := true
var par := {}

# configurazione
var modo := "locale"          # locale, online, tv
var posti_cfg: Array = []     # {"nome", "tipo": umano/ia/casa/telefono, "livello", "fam"}
var soglia_due := true        # in due la guerra parte a 5
var tempo_risposta := 8        # secondi per rispondere a una carta (0 = si chiede a uno alla volta)
const TEMPI := [5, 8, 12, 20, 0]
## finestra di risposta in corso: {id, t (secondi passati), durata, ai {g: [quando, carta]}, passati {g: true}}
var fin := {}
var barra_tempo: Control = null
var barra_tempo_w := 0.0

# partita
var S: Dictionary = {}
var vista := -1
var sel_carta := ""
var scelta := {}              # carta in attesa di bersaglio: {c, k, ...}
var attesa := 0.0
var overlay := ""
var overlay_dati := {}
var banner := ""
var banner_t := 0.0
var mostra_carta := {}        # carta appena giocata, mostrata in grande per un momento
var pagina_regole := 0
var salvato := ""
var versione := 0
var storia: Array = []        # istantanee per il replay finale
var replay := {}
var tutorial := -1
var passa_a := -1
var visto_da := -1
var consiglio_m := {}
var consiglio_t := ""
var rng := RandomNumberGenerator.new()
var da_adattare := false
var ultimo_testo := ""         # l'ultima cosa successa, scritta in chiaro nella barra in alto
var attendi := false           # dopo una mossa del computer si aspetta il tasto Avanti
var passo_passo := false       # (tolto) niente tasto Avanti: il gioco scorre da solo
var nreg_visti := 0
var dim_tavolo := Vector2.ZERO

# online
var stanza_posti := {}
var ospite := false
var ospite_codice := ""
var ospite_nome := ""
var ospite_stato := ""
var ospite_slot := -1
var ospite_priv := {}
var inviato := false
var prova_tv := false

func _ready() -> void:
	# nel browser (TV, telefono) 45 fotogrammi al secondo bastano: le animazioni restano fluide e la GPU lavora meno
	if OS.has_feature("web"):
		Engine.max_fps = 45
	rng.randomize()
	font_t = load("res://assets/font/Limelight-Regular.ttf")
	font_d = load("res://assets/font/Federo-Regular.ttf")
	font_b = load("res://assets/font/BarlowSemiCondensed-Medium.ttf")
	font_m = load("res://assets/font/BarlowSemiCondensed-SemiBold.ttf")
	var th := Theme.new()
	th.default_font = font_b
	th.default_font_size = 20
	theme = th
	strato_tavolo = Control.new()
	strato_tavolo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(strato_tavolo)
	t2d = Tavolo2D.new()
	strato_tavolo.add_child(t2d)
	t2d.mafioso_toccato.connect(_mafioso_toccato)
	t3d = Tavolo3D.new()
	strato_tavolo.add_child(t3d)
	t3d.mafioso_toccato.connect(_mafioso_toccato)
	t3d.famiglia_toccata.connect(_famiglia_toccata)
	t3d.suono.connect(func(n): rete.suono(n))
	radice = Control.new()
	radice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(radice)
	rete = Rete.new()
	add_child(rete)
	rete.evento.connect(_evento)
	par = rete.parametri()
	for a in OS.get_cmdline_user_args():
		if a.contains("="):
			par[a.get_slice("=", 0)] = a.get_slice("=", 1)
		else:
			par[a] = "1"
	salvato = rete.carica("fb_salvato") if rete.web else _leggi_file("user://salvato.json")
	var imp := rete.carica("fb_impostazioni") if rete.web else _leggi_file("user://impostazioni.json")
	var ji = JSON.parse_string(imp) if imp != "" else null
	if ji is Dictionary:
		vista3d = bool(ji.get("3d", true))
		passo_passo = false
		tempo_risposta = int(ji.get("tempo", 8))
	posti_cfg = [
		{"nome": "Stefano", "tipo": "umano", "livello": 1, "fam": -1},
		{"nome": "Lucky", "tipo": "ia", "livello": 1, "fam": -1},
		{"nome": "Bugsy", "tipo": "ia", "livello": 1, "fam": -1},
		{"nome": "Dutch", "tipo": "ia", "livello": 1, "fam": -1},
	]
	var nome_salvato := rete.carica("fb_nome") if rete.web else ""
	if nome_salvato != "":
		posti_cfg[0]["nome"] = nome_salvato
	if par.has("s"):
		ospite_codice = str(par["s"]).to_upper().left(4)
		ospite_nome = rete.carica("fb_nome")
		schermo = "entra"
	if rete.web:
		rete.inizia()
	get_viewport().size_changed.connect(_cambio_dimensioni)
	_cambio_dimensioni()
	if par.has("prova"):
		_prova.call_deferred(str(par["prova"]))
	if par.has("s") and par.has("nome"):
		_entra_subito.call_deferred()

func _entra_subito() -> void:
	ospite_nome = str(par["nome"]).left(14)
	while rete.web and not rete.pronto_rete():
		await get_tree().create_timer(0.3).timeout
	ospite = true
	ospite_stato = "Mi collego..."
	rete.entra(ospite_codice, ospite_nome, -1)
	sporco = true

## in verticale la base diventa 1000 x 1440: i testi restano leggibili
func _cambio_dimensioni() -> void:
	var fin := get_window()
	var dim := fin.size
	var voluta := Vector2i(1000, 1440) if dim.y > dim.x * 1.05 else Vector2i(1440, 1000)
	if fin.content_scale_size != voluta:
		fin.content_scale_size = voluta
	sporco = true

func _salva_impostazioni() -> void:
	var j := JSON.stringify({"3d": vista3d, "passo": passo_passo, "tempo": tempo_risposta})
	if rete.web:
		rete.salva("fb_impostazioni", j)
	else:
		_scrivi_file("user://impostazioni.json", j)

func _leggi_file(p: String) -> String:
	if not FileAccess.file_exists(p):
		return ""
	return FileAccess.get_file_as_string(p)

func _scrivi_file(p: String, t: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f:
		f.store_string(t)

# ============================================================================ ciclo

func _process(d: float) -> void:
	if banner_t > 0.0:
		banner_t -= d
		if banner_t <= 0.0:
			banner = ""
			sporco = true
	if not mostra_carta.is_empty():
		mostra_carta["t"] = float(mostra_carta["t"]) - d
		if float(mostra_carta["t"]) <= 0.0:
			mostra_carta = {}
			sporco = true
	if not replay.is_empty():
		_passo_replay(d)
	elif schermo == "partita" and not ospite and not S.is_empty() and passa_a < 0 and (overlay == "" or overlay == "risposta_attesa"):
		if _a_tempo():
			_gestisci_finestra(d)
		else:
			_controllo(d)
	elif schermo == "partita" and ospite and _a_tempo():
		_tempo_ospite(d)
	_aggiorna_tempo()
	if sporco:
		sporco = false
		_ridisegna()

# ============================================================================ finestra di risposta a tempo
## quando qualcuno gioca una carta che si può fermare parte il tempo: chiunque abbia la carta giusta
## può rispondere (vince il primo); se nessuno risponde entro il tempo la carta ha effetto.
## Nel tutorial e quando più umani si passano lo stesso schermo si chiede invece a uno alla volta.
func _a_tempo() -> bool:
	if S.is_empty() or S["fase"] != "risposta" or tutorial >= 0:
		return false
	if int(S["opz"].get("tempo", 0)) <= 0:
		return false
	return _umani_schermo() < 2

func _umani_schermo() -> int:
	var n := 0
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "umano" and S["gioc"][g]["vivo"]:
			n += 1
	return n

func _durata() -> float:
	return float(S["opz"].get("tempo", 8))

func _chi_ha_giocato() -> int:
	return int(S["pend"]["m"]["g"]) if S["fase"] == "risposta" else -1

## gli umani (allo schermo, ai telefoni, online) che possono ancora lasciar correre
func _umani_in_attesa() -> Array:
	var r := []
	for g in int(S["n"]):
		if g == _chi_ha_giocato() or not S["gioc"][g]["vivo"] or S["gioc"][g]["tipo"] == "ia":
			continue
		if not fin.get("passati", {}).has(g):
			r.append(g)
	return r

func _apri_finestra(id: int) -> void:
	fin = {"id": id, "t": 0.0, "durata": _durata(), "ai": {}, "passati": {}}
	attendi = false
	var p: Dictionary = S["pend"]
	var umani := 0
	for g in int(S["n"]):
		if g != _chi_ha_giocato() and S["gioc"][g]["vivo"] and S["gioc"][g]["tipo"] != "ia":
			umani += 1
	var i := 0
	for g in p["chi"]:
		g = int(g)
		if S["gioc"][g]["tipo"] == "ia":
			var r := IA.rispondi(S, g, int(S["gioc"][g].get("livello", 1)), rng)
			if r.get("t", "") == "risposta":
				# il computer ci pensa un attimo (il bersaglio è un po' più svelto)
				var quando := rng.randf_range(1.0, 2.3) + i * 0.3
				fin["ai"][g] = [minf(quando, fin["durata"] * 0.75), r["c"]]
		i += 1
	# un solo umano che non ha niente per rispondere: non lo si fa aspettare
	if umani == 1:
		for g in int(S["n"]):
			if g != _chi_ha_giocato() and S["gioc"][g]["vivo"] and S["gioc"][g]["tipo"] == "umano" and not Regole.puo_rispondere(S, g):
				fin["passati"][g] = true

func _gestisci_finestra(d: float) -> void:
	var id := int(S["pend"].get("id", 0))
	if int(fin.get("id", -1)) != id:
		_apri_finestra(id)
		sporco = true
	if t3d.occupato() and vista3d:
		return
	fin["t"] = float(fin["t"]) + d
	var tt := float(fin["t"])
	for g in fin["ai"].keys():
		if tt >= float(fin["ai"][g][0]):
			var c: String = fin["ai"][g][1]
			fin["ai"].erase(g)
			if _esegui({"t": "risposta", "g": g, "c": c}):
				fin = {}
				return
	var minimo := 0.9 if not par.has("veloce") else 0.0
	if (_umani_in_attesa().is_empty() and fin["ai"].is_empty() and tt >= minimo) or tt >= float(fin["durata"]):
		fin = {}
		_esegui({"t": "scade", "g": -1})

func _tempo_ospite(d: float) -> void:
	var id := int(S["pend"].get("id", 0))
	if int(fin.get("id", -1)) != id:
		fin = {"id": id, "t": 0.0, "durata": _durata(), "ai": {}, "passati": {}}
		sporco = true
	fin["t"] = minf(float(fin["t"]) + d, float(fin["durata"]))

## quanto resta (1 = tutto, 0 = scaduto); -1 se non c'è una finestra
func frazione_tempo() -> float:
	if not _a_tempo() or fin.is_empty():
		return -1.0
	return clampf(1.0 - float(fin["t"]) / maxf(float(fin["durata"]), 0.1), 0.0, 1.0)

func _aggiorna_tempo() -> void:
	var f := frazione_tempo()
	t3d.tempo_freccia(f)
	if barra_tempo != null and is_instance_valid(barra_tempo):
		barra_tempo.visible = f >= 0.0
		barra_tempo.size.x = barra_tempo_w * maxf(f, 0.0)
		barra_tempo.color = ROSSO2 if f < 0.34 else ORO2

## computer e attese
func _controllo(d: float) -> void:
	if S["fase"] == "fine":
		return
	var a := Regole.attore(S)
	if a < 0:
		return
	var tipo: String = S["gioc"][a]["tipo"]
	if tipo != "ia":
		return
	if t3d.occupato() and vista3d:
		return
	if attendi:
		return
	attesa += d
	var pausa := 0.8 if S["fase"] == "risposta" else 1.25
	if tutorial >= 0:
		pausa += 0.6
	if par.has("veloce"):
		pausa = 0.02
	if attesa < pausa:
		return
	attesa = 0.0
	var m := {}
	if tutorial >= 0:
		m = Guida.mossa_tutorial(self, S, a)
		if m.has("blocca"):
			return
	if m.is_empty():
		m = IA.scegli(S, int(S["gioc"][a].get("livello", 1)), rng)
	if m.is_empty():
		return
	_esegui(m)

func _esegui(m: Dictionary) -> bool:
	var chi := int(m.get("g", -1))
	# con la finestra a tempo «lascia correre» non chiude niente: si aspetta il tempo o gli altri
	if not ospite and _a_tempo() and m.get("t", "") == "passo":
		if chi < 0 or chi >= int(S["n"]) or chi == _chi_ha_giocato():
			return false
		if fin.is_empty():
			_apri_finestra(int(S["pend"].get("id", 0)))
		fin["passati"][chi] = true
		sporco = true
		return true
	if not Regole.applica(S, m):
		return false
	_dopo_mossa()
	if _a_tempo():
		attendi = false
		return true
	# dopo una mossa del computer che ha cambiato qualcosa, si aspetta Avanti (se c'è un umano davanti allo schermo)
	if passo_passo and chi >= 0 and chi < int(S["n"]) and S["gioc"][chi]["tipo"] == "ia" and S["fase"] != "fine" \
			and not _umani_locali().is_empty() and ultimo_testo != "" and not par.has("veloce"):
		var a := Regole.attore(S)
		# se ora tocca a un umano, decide lui (la mossa resta scritta nella barra)
		attendi = not (a >= 0 and S["gioc"][a]["tipo"] == "umano")
	return true

## le righe del diario nate dall'ultima mossa (anche le morti a inizio turno)
func _aggiorna_ultimo() -> void:
	var tot := int(S.get("nreg", 0))
	var nuove := tot - nreg_visti
	nreg_visti = tot
	if nuove <= 0:
		ultimo_testo = ""
		return
	var r: Array = S["reg"]
	ultimo_testo = " ".join(r.slice(maxi(0, r.size() - mini(nuove, 4))))

func _avanti() -> void:
	attendi = false
	attesa = 0.0
	sporco = true

func _unhandled_input(e: InputEvent) -> void:
	if attendi and e is InputEventKey and e.pressed and (e.keycode == KEY_SPACE or e.keycode == KEY_ENTER):
		_avanti()

func _dopo_mossa() -> void:
	versione += 1
	_aggiorna_ultimo()
	attesa = 0.0
	sel_carta = ""
	scelta = {}
	consiglio_m = {}
	consiglio_t = ""
	_eventi(S["ev"])
	storia.append({"maf": S["maf"].duplicate(), "lista": S["lista"].duplicate(), "guerra": S["guerra"], "r": S["reg"][-1] if not S["reg"].is_empty() else ""})
	_aggiorna_vista()
	_aggiorna_tavolo()
	_salva()
	_pubblica()
	if tutorial >= 0:
		Guida.dopo_mossa(self)
	if S["fase"] == "fine":
		rete.suono("vittoria")
		overlay = "fine"
	sporco = true

## suoni e carta mostrata in grande per gli eventi dell'ultima mossa
func _eventi(ev: Array) -> void:
	for e in ev:
		match e["k"]:
			"carta":
				rete.suono("carta")
				var t := "%s gioca" % S["gioc"][int(e["g"])]["nome"]
				if int(e.get("b", -1)) >= 0:
					t += " contro %s" % S["gioc"][int(e["b"])]["nome"]
				mostra_carta = {"c": e["c"], "testo": t, "t": 3.2}
				if vista3d and not par.has("veloce"):
					t3d.lancia_carta(int(e["g"]), e["c"], int(e.get("b", -1)), tex_carta(e["c"]))
			"risposta":
				rete.suono("risposta")
				mostra_carta = {"c": e["c"], "testo": "%s risponde!" % S["gioc"][int(e["g"])]["nome"], "t": 3.2}
				if vista3d and not par.has("veloce"):
					t3d.rispondi_carta(int(e["g"]), e["c"], tex_carta(e["c"]))
			"lista":
				rete.suono("lista")
			"guerra":
				rete.suono("guerra")
				_banner("GUERRA DI MAFIA" + (" a ritmo doppio!" if int(e["r"]) == 2 else "!"), 3.0)
			"pace":
				_banner("La guerra è finita.", 2.5)
			"morto":
				if not vista3d or ospite:
					rete.suono("raffica")
			"eliminato":
				_banner("La famiglia di %s è stata spazzata via." % S["gioc"][int(e["g"])]["nome"], 3.5)

func _aggiorna_tavolo() -> void:
	t2d.imposta(S)
	t3d.imposta(S)
	var ev := []
	if not scelta.is_empty() and scelta.get("k", "") == "b":
		ev = scelta.get("validi", [])
	t3d.evidenzia_famiglie(ev)

## il punto di vista: l'umano che deve decidere (o l'unico umano); -1 per la TV
func _aggiorna_vista() -> void:
	if S.is_empty():
		return
	if ospite:
		vista = ospite_g()
		return
	var umani := _umani_locali()
	if umani.is_empty():
		vista = -1
		return
	if umani.size() == 1:
		vista = umani[0]
		return
	var a := Regole.attore(S)
	if a in umani and S["fase"] != "fine":
		if a != vista:
			if visto_da != a:
				passa_a = a
			vista = a
	if S["fase"] == "fine":
		vista = -1

func _umani_locali() -> Array:
	var r := []
	if S.is_empty():
		return r
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "umano" and S["gioc"][g]["vivo"]:
			r.append(g)
	if r.is_empty():
		for g in int(S["n"]):
			if S["gioc"][g]["tipo"] == "umano":
				r.append(g)
	return r

func ospite_g() -> int:
	if S.is_empty():
		return -1
	for g in int(S["n"]):
		if S["gioc"][g]["tipo"] == "casa" and int(S["gioc"][g].get("slot", -1)) == ospite_slot:
			return g
	return -1

func _io_decido() -> bool:
	if S.is_empty() or S["fase"] == "fine" or not replay.is_empty():
		return false
	if ospite:
		if inviato or vista < 0:
			return false
		if S["fase"] == "risposta":
			return ospite_priv.has("risp")
		return int(S["turno"]) == vista
	if _a_tempo():
		return vista >= 0 and S["gioc"][vista]["tipo"] == "umano" and S["gioc"][vista]["vivo"] \
			and vista != _chi_ha_giocato() and not fin.get("passati", {}).has(vista) and passa_a < 0
	var a := Regole.attore(S)
	return a >= 0 and S["gioc"][a]["tipo"] == "umano" and a == vista and passa_a < 0

func _mia_mano() -> Array:
	if S.is_empty() or vista < 0:
		return []
	if ospite:
		return ospite_priv.get("mano", [])
	return S["gioc"][vista]["mano"]

# ============================================================================ salvataggi

func _salva() -> void:
	if ospite or S.is_empty() or tutorial >= 0:
		return
	var j := ""
	if S["fase"] != "fine":
		j = JSON.stringify({"S": S, "modo": modo, "codice": rete.codice})
	salvato = j
	if rete.web:
		rete.salva("fb_salvato", j)
		rete.salva_remoto(j)
	else:
		_scrivi_file("user://salvato.json", j)

func _riprendi() -> void:
	var d = JSON.parse_string(salvato)
	if not d is Dictionary:
		return
	S = _ripara(d["S"])
	modo = str(d.get("modo", "locale"))
	storia = []
	_inizia_schermo_partita()
	if modo != "locale" and rete.web:
		rete.avvia(str(d.get("codice", "")))

func _ripara(x):
	if x is Dictionary:
		var r := {}
		for k in x:
			r[k] = _ripara(x[k])
		return r
	if x is Array:
		var r := []
		for v in x:
			r.append(_ripara(v))
		return r
	if x is float and x == floor(x) and absf(x) < 1e15:
		return int(x)
	return x

# ============================================================================ nuova partita

func _nuova_partita() -> void:
	var gioc := []
	for p in posti_cfg:
		gioc.append(p.duplicate())
	for i in gioc.size():
		gioc[i]["slot"] = i
	var opz := {}
	if gioc.size() == 2 and soglia_due:
		opz["soglia"] = 5
	opz["tempo"] = tempo_risposta
	S = Regole.nuova(gioc, rng.randi() % 1000000, opz)
	for i in gioc.size():
		S["gioc"][i]["slot"] = i
	tutorial = -1
	storia = []
	t3d.foto = {}
	for g in int(S["n"]):
		var tf := _foto_di(g)
		if tf:
			t3d.foto[g] = tf
	_inizia_schermo_partita()

func _inizia_schermo_partita() -> void:
	schermo = "partita"
	overlay = ""
	attendi = false
	nreg_visti = int(S.get("nreg", 0))
	ultimo_testo = S["reg"][-1] if not S["reg"].is_empty() else ""
	sel_carta = ""
	scelta = {}
	replay = {}
	passa_a = -1
	visto_da = -1
	mostra_carta = {}
	t3d.veloce = false
	t3d.imposta(S, true)
	da_adattare = true
	t2d.imposta(S)
	t2d.adatta()
	if storia.is_empty():
		storia.append({"maf": S["maf"].duplicate(), "lista": S["lista"].duplicate(), "guerra": S["guerra"], "r": ""})
	_aggiorna_vista()
	_salva()
	_pubblica()
	sporco = true

# ============================================================================ online

func _pubblica() -> void:
	if ospite or not rete.web or rete.codice == "" or S.is_empty():
		return
	rete.stato(_pacchetto())

func _pacchetto() -> Dictionary:
	var pub := Regole.pubblico(S)
	var reg: Array = pub["reg"]
	pub["reg"] = reg.slice(maxi(0, reg.size() - 24))
	var priv := {}
	for g in int(S["n"]):
		var gi: Dictionary = S["gioc"][g]
		if not (gi["tipo"] in ["casa", "telefono"]):
			continue
		var slot := int(gi.get("slot", g))
		var uid: String = stanza_posti.get(slot, {}).get("uid", "")
		if uid == "":
			continue
		priv[str(slot)] = vela(JSON.stringify(_privato(g)), uid + rete.codice)
	return {"fase": "gioco", "v": versione, "S": pub, "priv": priv}

## quello che solo il giocatore g vede: la sua mano, le carte giocabili con i bersagli, le risposte possibili
func _privato(g: int) -> Dictionary:
	var r := {"g": g, "mano": S["gioc"][g]["mano"].duplicate()}
	if S["fase"] == "turno" and int(S["turno"]) == g:
		var op := {}
		for c in S["gioc"][g]["mano"]:
			if not op.has(c) and Regole.giocabile(S, g, c):
				op[c] = Regole.opzioni(S, g, c)
		r["op"] = op
		r["ordine"] = {"DGI": Regole.ordine_predefinito(S, g, "DGI"), "VEN": Regole.ordine_predefinito(S, g, "VEN")}
	if S["fase"] == "risposta":
		if _a_tempo():
			# tutti vedono la finestra (con o senza carte per rispondere): così non si scopre chi le ha
			if g != _chi_ha_giocato() and S["gioc"][g]["vivo"]:
				r["risp"] = Regole.risposte_possibili(S, g) if Regole.puo_rispondere(S, g) else []
		elif Regole.attore(S) == g:
			r["risp"] = Regole.risposte_possibili(S, g)
	return r

static func vela(testo: String, chiave: String) -> String:
	var b := testo.to_utf8_buffer()
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	var o := PackedByteArray()
	o.resize(b.size())
	for i in b.size():
		o[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return Marshalls.raw_to_base64(o)

static func svela(velato: String, chiave: String) -> String:
	var b := Marshalls.base64_to_raw(velato)
	var k := (chiave if chiave != "" else "x").to_utf8_buffer()
	for i in b.size():
		b[i] = b[i] ^ k[i % k.size()] ^ ((i * 7 + 13) & 255)
	return b.get_string_from_utf8()

func _evento(e: Dictionary) -> void:
	match e.get("e"):
		"pronto":
			if salvato == "" and str(e.get("salvato", "")) != "":
				salvato = str(e["salvato"])
			sporco = true
		"stanza":
			sporco = true
			if not S.is_empty():
				_pubblica()
			else:
				rete.stato({"fase": "sala", "posti": _posti_sala()})
		"posto":
			stanza_posti[int(e["s"])] = {"uid": str(e["uid"]), "nome": str(e["nome"])}
			if not S.is_empty():
				var s := int(e["s"])
				for g in int(S["n"]):
					if int(S["gioc"][g].get("slot", -1)) == s and S["gioc"][g]["tipo"] in ["casa", "telefono"]:
						S["gioc"][g]["nome"] = str(e["nome"]).left(14)
				_pubblica()
			else:
				for i in posti_cfg.size():
					if i == int(e["s"]) and posti_cfg[i]["tipo"] in ["casa", "telefono"]:
						posti_cfg[i]["nome"] = str(e["nome"]).left(14)
				rete.stato({"fase": "sala", "posti": _posti_sala()})
				var servono := 0
				for q in posti_cfg:
					if q["tipo"] in ["casa", "telefono"]:
						servono += 1
				if prova_tv and stanza_posti.size() >= servono:
					_nuova_partita()
			rete.suono("lista")
			sporco = true
		"via":
			stanza_posti.erase(int(e["s"]))
			sporco = true
		"atto":
			_atto_rete(int(e["s"]), str(e["k"]), str(e["v"]))
		"seduto":
			ospite_slot = int(e["slot"])
			ospite_stato = "seduto"
			sporco = true
		"gioco":
			_ricevi_gioco(str(e["d"]))
		"cacciato":
			ospite_stato = "La partita è stata chiusa da chi l'ha creata."
			sporco = true
		"errore_stanza", "errore":
			ospite_stato = str(e.get("msg", "errore"))
			sporco = true

func _posti_sala() -> Array:
	var l := []
	for i in posti_cfg.size():
		var p: Dictionary = posti_cfg[i]
		l.append({"nome": p["nome"], "tipo": p["tipo"], "preso": stanza_posti.has(i), "fam": int(p.get("fam", -1))})
	return l

func _atto_rete(slot: int, k: String, v: String) -> void:
	if ospite:
		return
	if k == "foto":
		_ricevi_foto(slot, v)
		return
	if S.is_empty() or k != "m":
		return
	var m = JSON.parse_string(v)
	if not m is Dictionary:
		return
	m = _ripara(m)
	var g := -1
	for i in int(S["n"]):
		if int(S["gioc"][i].get("slot", -1)) == slot and S["gioc"][i]["tipo"] in ["casa", "telefono"]:
			g = i
	if g < 0:
		return
	m["g"] = g
	if not _esegui(m):
		_pubblica()

## selfie dal telefono: ritaglio tondo, poi sul tavolo 3D davanti all'area della famiglia e nel pannello
var foto_slot := {}

func _ricevi_foto(slot: int, v: String) -> void:
	var b64 := v.get_slice(",", 1) if v.begins_with("data:") else v
	var raw := Marshalls.base64_to_raw(b64)
	var img := Image.new()
	if img.load_jpg_from_buffer(raw) != OK and img.load_png_from_buffer(raw) != OK:
		return
	var tex := _tex_tonda(img)
	foto_slot[slot] = tex
	if not S.is_empty():
		for g in int(S["n"]):
			if int(S["gioc"][g].get("slot", -1)) == slot:
				t3d.imposta_foto(g, tex)
	sporco = true

func _tex_tonda(img: Image) -> ImageTexture:
	img = img.duplicate()
	if img.is_compressed():
		img.decompress()
	var lato := mini(img.get_width(), img.get_height())
	img = img.get_region(Rect2i((img.get_width() - lato) / 2, (img.get_height() - lato) / 2, lato, lato))
	img.resize(160, 160, Image.INTERPOLATE_BILINEAR)
	img.convert(Image.FORMAT_RGBA8)
	for y in 160:
		for x in 160:
			if Vector2(x - 79.5, y - 79.5).length() > 79.5:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)

func _foto_di(g: int) -> Texture2D:
	if S.is_empty():
		return null
	return foto_slot.get(int(S["gioc"][g].get("slot", -1)), null) if S["gioc"][g]["tipo"] in ["telefono", "casa"] else null

func _ricevi_gioco(d: String) -> void:
	var j = JSON.parse_string(d)
	if not j is Dictionary or j.get("fase") != "gioco":
		return
	var nuovo: Dictionary = _ripara(j["S"])
	var priv := {}
	var pv: String = j.get("priv", {}).get(str(ospite_slot), "")
	if pv != "":
		var p = JSON.parse_string(svela(pv, rete.uid + rete.codice))
		if p is Dictionary:
			priv = _ripara(p)
	ospite_priv = priv
	var prima := S.is_empty()
	var vecchia_v := versione
	versione = int(j.get("v", 0))
	# la mano propria nello stato (per l'interfaccia)
	var g := int(priv.get("g", -1))
	if g >= 0:
		nuovo["gioc"][g]["mano"] = priv.get("mano", [])
	if nuovo["fase"] == "risposta":
		nuovo["pend"]["chi"] = [g if priv.has("risp") else -1]
		nuovo["pend"]["k"] = 0
	S = nuovo
	inviato = false
	if prima or schermo != "partita":
		storia = []
		_inizia_schermo_partita()
	else:
		if versione != vecchia_v:
			_aggiorna_ultimo()
			_eventi(S.get("ev", []))
			storia.append({"maf": S["maf"].duplicate(), "lista": S["lista"].duplicate(), "guerra": S["guerra"], "r": S["reg"][-1] if not S["reg"].is_empty() else ""})
		_aggiorna_vista()
		_aggiorna_tavolo()
	if S["fase"] == "fine" and overlay == "":
		overlay = "fine"
	if _io_decido():
		rete.suono("turno")
	sporco = true

## manda la mossa: la esegue chi tiene la partita, oppure la spedisce alla stanza
func _manda(m: Dictionary) -> void:
	attendi = false
	sel_carta = ""
	scelta = {}
	if overlay in ["scegli", "ordine", "risposta"]:
		overlay = ""
	if ospite:
		if inviato:
			return
		inviato = true
		rete.atto(ospite_slot, "m", JSON.stringify(m))
		rete.suono("tocca")
		sporco = true
		return
	if not _esegui(m):
		_banner("Mossa non permessa.")
	sporco = true

func _crea_stanza() -> void:
	stanza_posti = {}
	if rete.web:
		rete.avvia("")
	schermo = "sala"
	sporco = true

# ============================================================================ scelte dell'umano

func _tocca_carta(c: String) -> void:
	if not _io_decido():
		sel_carta = c if sel_carta != c else ""
		sporco = true
		return
	if S["fase"] == "risposta":
		var possibili: Array = ospite_priv.get("risp", []) if ospite else (Regole.risposte_possibili(S, vista) if Regole.puo_rispondere(S, vista) or not _a_tempo() else [])
		if c in possibili:
			_manda({"t": "risposta", "g": vista, "c": c})
		else:
			_banner("Questa carta non ferma %s." % Dati.nome_carta(S["pend"]["m"]["c"]).to_upper())
		return
	# secondo tocco sulla carta alzata: la si gioca
	if sel_carta == c and S["fase"] == "turno":
		_secondo_tocco(c)
		return
	scelta = {}
	sel_carta = c
	# carta con bersaglio: si illuminano le famiglie e toccarne una è già la conferma
	if sel_carta != "" and c in BERSAGLIO and S["fase"] == "turno":
		var validi := []
		for o in _opzioni_carta(c):
			validi.append(int(o["b"]))
		if not validi.is_empty():
			scelta = {"c": c, "k": "b", "validi": validi}
	_aggiorna_tavolo()
	sporco = true

func _secondo_tocco(c: String) -> void:
	var op := _opzioni_carta(c)
	if Dati.CARTE[c]["cat"] == "R":
		_banner("Una risposta nel tuo turno si può solo scartare.")
		return
	if op.is_empty():
		_banner("Adesso questa carta non ha effetto: puoi solo scartarla.")
		return
	if c in BERSAGLIO:
		var validi: Array = scelta.get("validi", [])
		if validi.size() == 1 and c != "BUS":
			_famiglia_toccata(int(validi[0]))
		else:
			_banner("Tocca la famiglia bersaglio: quella illuminata o una sua miniatura.")
		return
	_gioca_selezionata(false)

const BERSAGLIO := ["CON", "CON_NP", "CON_NF", "CON_NN", "DOP", "PRI", "ESE", "BUS"]

func _opzioni_carta(c: String) -> Array:
	if ospite:
		return ospite_priv.get("op", {}).get(c, [])
	return Regole.opzioni(S, vista, c) if Regole.giocabile(S, vista, c) else []

func _gioca_selezionata(ordine_manuale := false) -> void:
	var c := sel_carta
	var op := _opzioni_carta(c)
	if op.is_empty():
		_banner("Adesso questa carta non si può giocare.")
		return
	var m := {"t": "gioca", "g": vista, "c": c}
	match c:
		"CON", "CON_NP", "CON_NF", "CON_NN", "DOP", "PRI", "ESE", "BUS":
			var validi := []
			for o in op:
				validi.append(int(o["b"]))
			if validi.size() == 1 and c != "BUS":
				m["b"] = validi[0]
				_manda(m)
				return
			scelta = {"c": c, "k": "b", "validi": validi}
			_aggiorna_tavolo()
		"LAT", "PRO":
			var ids := []
			for o in op:
				ids.append(int(o["x"]))
			scelta = {"c": c, "k": "x", "validi": ids}
			overlay = "scegli"
		"SOS":
			var ids := []
			for o in op:
				if not ids.has(int(o["x"])):
					ids.append(int(o["x"]))
			scelta = {"c": c, "k": "x", "validi": ids, "op": op}
			overlay = "scegli"
		"INT":
			scelta = {"c": c, "k": "ordine", "fatto": []}
			overlay = "scegli"
		"DGI", "VEN":
			if not ordine_manuale:
				m["ordine"] = ospite_priv.get("ordine", {}).get(c, []) if ospite else Regole.ordine_predefinito(S, vista, c)
				_manda(m)
				return
			scelta = {"c": c, "k": "famiglie", "fatto": []}
			overlay = "ordine"
		_:
			_manda(m)
			return
	sporco = true

func _famiglia_toccata(g: int) -> void:
	if scelta.is_empty() or scelta.get("k", "") != "b":
		return
	if not (g in scelta["validi"]):
		_banner("Qui non si può: scegli una delle famiglie illuminate.")
		return
	_manda({"t": "gioca", "g": vista, "c": scelta["c"], "b": g})

func _mafioso_toccato(id: int) -> void:
	if not scelta.is_empty() and scelta.get("k", "") == "b":
		var p := Regole.padrone(S, id)
		if p >= 0:
			_famiglia_toccata(p)
		return
	if not scelta.is_empty() and overlay == "scegli":
		_scegli_mafioso(id)
		return
	if id >= 0 and int(S["maf"][id]) >= 0:
		_banner("%s (%s)" % [Dati.MAFIOSI[id], Dati.FAMIGLIE[id / 9]["nome"]], 2.5)

func _scegli_mafioso(id: int) -> void:
	var c: String = scelta["c"]
	match scelta["k"]:
		"x":
			if not (id in scelta["validi"]):
				return
			if c == "SOS":
				scelta["x"] = id
				scelta["k"] = "y"
				sporco = true
				return
			_manda({"t": "gioca", "g": vista, "c": c, "x": id})
		"y":
			for o in scelta["op"]:
				if int(o["x"]) == int(scelta["x"]) and o.has("y") and int(o["y"]) == id:
					_manda({"t": "gioca", "g": vista, "c": c, "x": int(scelta["x"]), "y": id})
					return
		"ordine":
			var f: Array = scelta["fatto"]
			if f.has(id):
				return
			f.append(id)
			if f.size() == S["lista"].size():
				_manda({"t": "gioca", "g": vista, "c": c, "ordine": f.duplicate()})
				return
			sporco = true

func _consiglio() -> void:
	if S.is_empty() or not _io_decido() or ospite:
		return
	var m := IA.consiglio(S)
	if S["fase"] == "risposta" and _a_tempo():
		var rr := RandomNumberGenerator.new()
		rr.seed = 1
		m = IA.rispondi(S, vista, 2, rr) if Regole.puo_rispondere(S, vista) else {"t": "passo", "g": vista}
	consiglio_m = m
	consiglio_t = _spiega(m)
	if m.get("t", "") == "gioca" or m.get("t", "") == "scarta":
		sel_carta = m["c"]
	sporco = true

func _spiega(m: Dictionary) -> String:
	match m.get("t", ""):
		"passo":
			return "Consiglio: lascia correre, la tua carta vale di più dopo."
		"risposta":
			return "Consiglio: rispondi con %s." % Dati.nome_carta(m["c"]).to_upper()
		"scarta":
			return "Consiglio: niente di utile da giocare, scarta %s." % Dati.nome_carta(m["c"]).to_upper()
		"gioca":
			var t := "Consiglio: gioca %s" % Dati.nome_carta(m["c"]).to_upper()
			if m.has("b"):
				t += " contro %s" % S["gioc"][int(m["b"])]["nome"] if m["c"] != "BUS" else " per %s" % S["gioc"][int(m["b"])]["nome"]
			if m.has("x"):
				t += " su %s" % Dati.MAFIOSI[int(m["x"])]
			return t + "."
	return ""

func _banner(t: String, durata := 4.0) -> void:
	banner = t
	banner_t = durata
	sporco = true

# ============================================================================ replay

func _avvia_replay() -> void:
	if storia.size() < 2:
		return
	overlay = ""
	replay = {"i": 0, "t": 0.0, "S": S.duplicate(true)}
	t3d.veloce = false
	_mostra_istantanea(0)
	sporco = true

func _mostra_istantanea(i: int) -> void:
	var R: Dictionary = replay["S"]
	var st: Dictionary = storia[i]
	R["maf"] = st["maf"].duplicate()
	R["lista"] = st["lista"].duplicate()
	R["guerra"] = st["guerra"]
	if i == 0:
		t3d.imposta(R, true)
	else:
		t3d.imposta(R)
	t2d.imposta(R)

func _passo_replay(d: float) -> void:
	replay["t"] = float(replay["t"]) + d
	# continuo: un passo ogni mezzo secondo, gli spari non fermano il film
	if float(replay["t"]) < 0.55:
		return
	replay["t"] = 0.0
	var i := int(replay["i"]) + 1
	if i >= storia.size():
		_chiudi_replay()
		return
	replay["i"] = i
	t3d.veloce = true
	_mostra_istantanea(i)
	sporco = true

func _chiudi_replay() -> void:
	S = replay["S"]
	replay = {}
	t3d.veloce = false
	t3d.imposta(S, true)
	t2d.imposta(S)
	overlay = "fine"
	sporco = true

# ============================================================================ disegno

func _ridisegna() -> void:
	for n in radice.get_children():
		n.queue_free()
	var w := size.x
	var h := size.y
	var in_partita := schermo == "partita"
	t2d.visible = in_partita and not vista3d
	t3d.visible = in_partita and vista3d
	match schermo:
		"menu":
			_menu(w, h)
		"nuova":
			_schermo_nuova(w, h)
		"sala":
			_sala(w, h)
		"entra":
			_entra(w, h)
		"partita":
			_partita(w, h)
	if overlay != "":
		_overlay(w, h)
	if banner != "" and schermo != "partita":
		var bw := minf(w - 40, 900.0)
		var p := _pan(radice, (w - bw) / 2, 70, bw, 64, Color(0.1, 0.05, 0.05, 0.95), ORO, 2, 10)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := _lab(p, 16, 16, bw - 32, banner, 22, ORO2, font_m, HORIZONTAL_ALIGNMENT_CENTER)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _stile(sf: Color, bordo: Color, spess: int, rag: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = sf
	s.border_color = bordo
	s.set_border_width_all(spess)
	s.set_corner_radius_all(rag)
	return s

func _pan(padre: Control, x: float, y: float, w: float, h: float, sf: Color, bordo: Color, spess := 2, rag := 8) -> Panel:
	var p := Panel.new()
	p.position = Vector2(x, y)
	p.size = Vector2(w, h)
	p.add_theme_stylebox_override("panel", _stile(sf, bordo, spess, rag))
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	padre.add_child(p)
	return p

func _lab(padre: Control, x: float, y: float, w: float, testo: String, dim := 20, col := AVORIO, f: Font = null, allinea := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = testo
	l.position = Vector2(x, y)
	l.size = Vector2(w, dim * 1.4)
	l.custom_minimum_size = Vector2(w, 0)
	l.add_theme_font_size_override("font_size", dim)
	l.add_theme_color_override("font_color", col)
	l.add_theme_font_override("font", f if f else font_b)
	l.horizontal_alignment = allinea
	l.clip_text = true
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(l)
	return l

func _rtl(padre: Control, x: float, y: float, w: float, h: float, testo: String, dim := 19, col := AVORIO) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.position = Vector2(x, y)
	r.size = Vector2(w, h)
	r.custom_minimum_size = Vector2(w, 10)
	r.scroll_active = false
	r.fit_content = false
	r.add_theme_font_size_override("normal_font_size", dim)
	r.add_theme_font_size_override("bold_font_size", dim)
	r.add_theme_font_size_override("italics_font_size", dim)
	r.add_theme_font_override("normal_font", font_b)
	r.add_theme_font_override("bold_font", font_m)
	r.add_theme_color_override("default_color", col)
	r.text = testo
	r.mouse_filter = Control.MOUSE_FILTER_PASS
	padre.add_child(r)
	return r

func _btn(padre: Control, x: float, y: float, w: float, h: float, testo: String, cb: Callable, sf := PANNELLO2, dim := 20, attivo := true, bordo := ORO) -> Button:
	var b := Button.new()
	b.text = testo
	b.position = Vector2(x, y)
	b.size = Vector2(w, h)
	b.custom_minimum_size = Vector2(w, h)
	b.clip_text = true
	b.add_theme_font_override("font", font_m)
	b.add_theme_font_size_override("font_size", dim)
	b.add_theme_color_override("font_color", AVORIO)
	b.add_theme_color_override("font_hover_color", ORO2)
	b.add_theme_color_override("font_disabled_color", Color(0.5, 0.47, 0.45))
	b.add_theme_stylebox_override("normal", _stile(sf, bordo, 2, 8))
	b.add_theme_stylebox_override("hover", _stile(sf.lightened(0.12), ORO2, 2, 8))
	b.add_theme_stylebox_override("pressed", _stile(sf.darkened(0.2), ORO2, 2, 8))
	b.add_theme_stylebox_override("disabled", _stile(sf.darkened(0.35), Color(0.35, 0.3, 0.28), 2, 8))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.disabled = not attivo
	b.pressed.connect(func():
		rete.suono("tocca")
		cb.call())
	padre.add_child(b)
	return b

func _img(padre: Control, tex: Texture2D, x: float, y: float, w: float, h: float, mod := Color.WHITE) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.position = Vector2(x, y)
	t.size = Vector2(w, h)
	t.modulate = mod
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	padre.add_child(t)
	return t

## una carta (azione o mafioso) cliccabile
func _carta(padre: Control, tex: Texture2D, x: float, y: float, w: float, cb: Callable, evid := false, spenta := false, sollevata := false) -> Control:
	var h := w * 1.41
	var c := Button.new()
	c.position = Vector2(x, y - (24.0 if sollevata or evid else 0.0))
	c.size = Vector2(w, h)
	c.flat = true
	c.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
	c.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	padre.add_child(c)
	if evid or sollevata:
		var bordo := Panel.new()
		var sp := 10.0 if evid else 6.0
		bordo.position = Vector2(-sp, -sp)
		bordo.size = Vector2(w + sp * 2, h + sp * 2)
		var st := _stile(Color(0.94, 0.75, 0.3, 0.28) if evid else Color(0, 0, 0, 0), ORO2, 6 if evid else 4, 16)
		if evid:
			st.shadow_color = Color(1.0, 0.8, 0.3, 0.75)
			st.shadow_size = 18
		bordo.add_theme_stylebox_override("panel", st)
		bordo.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(bordo)
		if evid:
			# carta che può rispondere: bordo d'oro che pulsa
			var tw := bordo.create_tween().set_loops()
			tw.tween_property(bordo, "modulate:a", 0.45, 0.55)
			tw.tween_property(bordo, "modulate:a", 1.0, 0.55)
	var t := _img(c, tex, 0, 0, w, h, Color(0.4, 0.38, 0.37) if spenta else Color.WHITE)
	t.stretch_mode = TextureRect.STRETCH_SCALE
	if evid:
		var nastro := _pan(c, 0, h - 34, w, 34, Color(0.55, 0.06, 0.06, 0.92), ORO2, 2, 6)
		nastro.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_lab(nastro, 0, 3, w, "RISPONDI", 20, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	c.pressed.connect(func():
		rete.suono("tocca")
		cb.call())
	return c

func tex_carta(c: String) -> Texture2D:
	return t2d.tex_carta(c)

func _sfondo(w: float, h: float) -> void:
	var tr := TextureRect.new()
	tr.texture = load("res://assets/img/tavolo/mattoni.webp")
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_TILE
	tr.position = Vector2.ZERO
	tr.size = Vector2(w, h)
	tr.modulate = Color(0.42, 0.36, 0.38)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	radice.add_child(tr)

# ---------------------------------------------------------------- menu

func _menu(w: float, h: float) -> void:
	_sfondo(w, h)
	var cop: Texture2D = load("res://assets/img/copertina.webp")
	var cw := minf(560.0, w - 60)
	var ch := cw * 429.0 / 600.0
	_img(radice, cop, (w - cw) / 2, maxf(20.0, h * 0.04), cw, ch)
	var pw := minf(560.0, w - 40)
	var x := (w - pw) / 2
	var y := maxf(20.0, h * 0.04) + ch + 24
	var bh := 60.0
	if salvato != "":
		_btn(radice, x, y, pw, bh, "Riprendi la partita", _riprendi, VERDE, 24)
		y += bh + 12
	_btn(radice, x, y, pw, bh, "Nuova partita", func():
		schermo = "nuova"
		sporco = true, ROSSO, 24)
	y += bh + 12
	_btn(radice, x, y, pw, bh, "Tutorial passo passo", func(): Guida.avvia_tutorial(self), PANNELLO2, 22)
	y += bh + 12
	_btn(radice, x, y, pw, bh, "Regolamento", func():
		overlay = "regole"
		sporco = true, PANNELLO2, 22)
	y += bh + 12
	_btn(radice, x, y, pw, bh, "Entra in una partita online (codice)", func():
		schermo = "entra"
		sporco = true, PANNELLO2, 22)
	_lab(radice, 0, h - 40, w, "Gioco di David B. Bromley (Mayfair Games, 1982-1989). Versione digitale per la ludoteca.", 16, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)

const TIPI_LOCALE := ["umano", "ia0", "ia1", "ia2"]
const TIPI_ONLINE := ["casa", "ia0", "ia1", "ia2"]
const TIPI_TV := ["telefono", "ia0", "ia1", "ia2"]
const NOMI_IA := ["Lucky", "Bugsy", "Dutch", "Meyer", "Frankie", "Vito"]

func _nome_tipo(p: Dictionary) -> String:
	match p["tipo"]:
		"umano":
			return "Umano"
		"casa":
			return "Online (da casa)"
		"telefono":
			return "Telefono"
	return "Computer " + ["facile", "normale", "esperto"][int(p.get("livello", 1))]

func _cod_tipo(p: Dictionary) -> String:
	return "ia%d" % int(p.get("livello", 1)) if p["tipo"] == "ia" else p["tipo"]

func _cicla_tipo(i: int) -> void:
	var l: Array = TIPI_LOCALE if modo == "locale" else TIPI_ONLINE if modo == "online" else TIPI_TV
	var p: Dictionary = posti_cfg[i]
	var j := l.find(_cod_tipo(p))
	var nuovo: String = l[(j + 1) % l.size()]
	if i == 0 and modo == "online":
		nuovo = "umano"
	if nuovo.begins_with("ia"):
		p["tipo"] = "ia"
		p["livello"] = int(nuovo.substr(2))
	else:
		p["tipo"] = nuovo
	sporco = true

func _cicla_famiglia(i: int) -> void:
	var p: Dictionary = posti_cfg[i]
	var f := int(p.get("fam", -1))
	for k in 7:
		f += 1
		if f > 5:
			f = -1
		if f == -1:
			break
		var presa := false
		for j in posti_cfg.size():
			if j != i and int(posti_cfg[j].get("fam", -1)) == f:
				presa = true
		if not presa:
			break
	p["fam"] = f
	sporco = true

func _schermo_nuova(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(1040.0, w - 30)
	var ph := minf(900.0, h - 30)
	var x0 := (w - pw) / 2
	var y0 := (h - ph) / 2
	var p := _pan(radice, x0, y0, pw, ph, Color(0.08, 0.05, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 12, pw, "Nuova partita", 42, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 80.0
	var x := 30.0
	var cw := pw - 60
	_lab(p, x, y, 300, "Dove si gioca", 22, ORO2, font_d)
	y += 34
	var modi := [["locale", "Su questo dispositivo"], ["online", "Online con un link"], ["tv", "TV e telefoni"]]
	var mw := (cw - 20) / 3
	for i in 3:
		var m: String = modi[i][0]
		_btn(p, x + i * (mw + 10), y, mw, 50, modi[i][1], func():
			modo = m
			_adatta_posti()
			sporco = true, VERDE if modo == m else PANNELLO2, 20)
	y += 62
	var spieg := {"locale": "Tutti davanti allo stesso schermo, con le famiglie del computer. Se ci sono più umani il dispositivo passa di mano e le carte restano coperte.",
		"online": "Crei una stanza e mandi il link: ognuno gioca dal suo computer, tablet o telefono, con la sua mano segreta.",
		"tv": "Il tavolo sulla TV (o un monitor). Ognuno inquadra il QR code: sul telefono vede la sua mano, gioca le carte e risponde fuori turno."}
	_rtl(p, x, y, cw, 54, spieg[modo], 18, GRIGIO)
	y += 58
	_lab(p, x, y, 400, "Famiglie al tavolo (da 2 a 6)", 22, ORO2, font_d)
	_btn(p, x + cw - 250, y - 4, 120, 40, "Togli", func():
		if posti_cfg.size() > 2:
			posti_cfg.pop_back()
		sporco = true, PANNELLO2, 18, posti_cfg.size() > 2)
	_btn(p, x + cw - 120, y - 4, 120, 40, "Aggiungi", func():
		if posti_cfg.size() < 6:
			posti_cfg.append({"nome": NOMI_IA[posti_cfg.size() % NOMI_IA.size()], "tipo": "ia", "livello": 1, "fam": -1})
		sporco = true, PANNELLO2, 18, posti_cfg.size() < 6)
	y += 46
	var rh := minf(56.0, (ph - y - 210) / 6.0)
	for i in posti_cfg.size():
		var pc: Dictionary = posti_cfg[i]
		var f := int(pc.get("fam", -1))
		var col: Color = Dati.FAMIGLIE[f]["colore"] if f >= 0 else GRIGIO
		var riga := _pan(p, x, y, cw, rh - 6, PANNELLO, col, 2, 8)
		var le := LineEdit.new()
		le.text = pc["nome"]
		le.max_length = 14
		le.position = Vector2(10, 4)
		le.size = Vector2(minf(260, cw * 0.28), rh - 14)
		le.add_theme_font_size_override("font_size", 20)
		var ii := i
		le.text_changed.connect(func(t): posti_cfg[ii]["nome"] = t)
		riga.add_child(le)
		var fw := minf(300, cw * 0.32)
		_btn(riga, cw * 0.31, 4, fw, rh - 14, Dati.FAMIGLIE[f]["nome"] if f >= 0 else "Famiglia a caso", func(): _cicla_famiglia(ii), PANNELLO2, 19, true, col)
		var bw := minf(300, cw * 0.32)
		_btn(riga, cw - bw - 10, 4, bw, rh - 14, _nome_tipo(pc), func(): _cicla_tipo(ii), PANNELLO2, 19)
		y += rh
	y += 6
	if posti_cfg.size() == 2:
		_btn(p, x, y, 520, 42, "In due la guerra parte con 5 in Lista: " + ("sì" if soglia_due else "no"), func():
			soglia_due = not soglia_due
			sporco = true, VERDE if soglia_due else PANNELLO2, 18)
		y += 50
	_btn(p, x, y, 520, 42, "Tempo per rispondere alle carte: " + ("%d secondi" % tempo_risposta if tempo_risposta > 0 else "nessun limite (uno alla volta)"), func():
		tempo_risposta = TEMPI[(TEMPI.find(tempo_risposta) + 1) % TEMPI.size()]
		_salva_impostazioni()
		sporco = true, PANNELLO2, 18)
	y += 50
	_rtl(p, x, y, cw, 80, "Tocca la famiglia per sceglierla (o lasciala a caso) e il tipo di giocatore per cambiarlo. Il computer gioca in tre livelli: facile, normale ed esperto.", 17, GRIGIO)
	_btn(p, x, ph - 74, 220, 56, "Indietro", func():
		schermo = "menu"
		sporco = true, PANNELLO2, 22)
	var etichetta := "Inizia" if modo == "locale" else "Crea la stanza"
	_btn(p, pw - 30 - 300, ph - 74, 300, 56, etichetta, func():
		for q in posti_cfg:
			if str(q["nome"]).strip_edges() == "":
				q["nome"] = "Boss"
		rete.salva("fb_nome", str(posti_cfg[0]["nome"]))
		if modo == "locale":
			_nuova_partita()
		else:
			_crea_stanza(), ROSSO, 24)

func _adatta_posti() -> void:
	for i in posti_cfg.size():
		var p: Dictionary = posti_cfg[i]
		if i == 0:
			p["tipo"] = "umano" if modo != "tv" else "telefono"
			continue
		if p["tipo"] in ["umano", "casa", "telefono"]:
			p["tipo"] = "umano" if modo == "locale" else "casa" if modo == "online" else "telefono"

# ---------------------------------------------------------------- sala d'attesa online / TV

func _sala(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(1280.0, w - 30)
	var ph := minf(900.0, h - 30)
	var x0 := (w - pw) / 2
	var y0 := (h - ph) / 2
	var p := _pan(radice, x0, y0, pw, ph, Color(0.08, 0.05, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 12, pw, "Stanza " + (rete.codice if rete.codice != "" else "..."), 42, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var y := 80.0
	if not rete.web:
		_rtl(p, 30, y, pw - 60, 60, "Il gioco online funziona nella versione web (nel browser).", 20)
	elif modo == "online":
		_rtl(p, 30, y, pw - 60, 60, "Manda questo link agli altri boss: [b]%s[/b]" % rete.url_casa, 20)
		_btn(p, pw - 250, y + 54, 220, 44, "Copia il link", func():
			rete.copia(rete.url_casa)
			_banner("Link copiato."), PANNELLO2, 19)
		y += 110
	else:
		_rtl(p, 30, y, pw - 60, 60, "Ognuno inquadra il QR code del suo posto con il telefono (oppure apre [b]%s[/b] e scrive il codice %s)." % [rete.url_tel.get_slice("?", 0), rete.codice], 19)
		y += 70
	var telefoni := []
	for i in posti_cfg.size():
		if posti_cfg[i]["tipo"] in ["telefono", "casa"]:
			telefoni.append(i)
	var qs := minf(180.0, (pw - 60) / maxf(telefoni.size(), 1) - 34)
	var xx := 30.0
	for i in posti_cfg.size():
		var pc: Dictionary = posti_cfg[i]
		var preso := stanza_posti.has(i)
		var f := int(pc.get("fam", -1))
		var col: Color = Dati.FAMIGLIE[f]["colore"] if f >= 0 else ORO
		if pc["tipo"] in ["telefono", "casa"]:
			var bw := qs + 24
			var b := _pan(p, xx, y, bw, qs + 110, PANNELLO, col, 3, 10)
			_lab(b, 0, 6, bw, pc["nome"] if preso else "Posto %d" % (i + 1), 20, AVORIO, font_m, HORIZONTAL_ALIGNMENT_CENTER)
			if modo == "tv" and rete.url_tel != "":
				_qr(b, rete.url_tel + "&p=%d" % i, 12, 40, qs)
			elif modo == "online":
				_lab(b, 0, 60, bw, "in attesa..." if not preso else "collegato", 18, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
			_lab(b, 0, qs + 70, bw, "pronto" if preso else "libero", 18, Color("7fe0a0") if preso else GRIGIO, font_m, HORIZONTAL_ALIGNMENT_CENTER)
			xx += bw + 12
	y += qs + 130
	var nomi := []
	for i in posti_cfg.size():
		if posti_cfg[i]["tipo"] == "ia" or posti_cfg[i]["tipo"] == "umano":
			nomi.append("%s (%s)" % [posti_cfg[i]["nome"], _nome_tipo(posti_cfg[i]).to_lower()])
	if not nomi.is_empty():
		_rtl(p, 30, y, pw - 60, 40, "Al tavolo anche: " + ", ".join(nomi), 18, GRIGIO)
	var pronti := true
	for i in telefoni:
		if not stanza_posti.has(i):
			pronti = false
	_btn(p, 30, ph - 74, 220, 56, "Annulla", func():
		schermo = "nuova"
		sporco = true, PANNELLO2, 22)
	_btn(p, pw - 360, ph - 74, 330, 56, "Inizia la partita" if pronti else "Inizia (posti liberi al computer)", func():
		for i in posti_cfg.size():
			if posti_cfg[i]["tipo"] in ["telefono", "casa"] and not stanza_posti.has(i):
				posti_cfg[i]["tipo"] = "ia"
				posti_cfg[i]["livello"] = 1
		_nuova_partita(), ROSSO, 20)

func _qr(padre: Control, testo: String, x: float, y: float, lato: float) -> void:
	var bits := rete.qr(testo)
	_pan(padre, x - 6, y - 6, lato + 12, lato + 12, Color.WHITE, Color(0, 0, 0, 0), 0, 4)
	if bits == "":
		return
	var n := int(round(sqrt(bits.length())))
	var img := Image.create(n, n, false, Image.FORMAT_L8)
	for yy in n:
		for xx in n:
			img.set_pixel(xx, yy, Color.BLACK if bits[yy * n + xx] == "1" else Color.WHITE)
	var tr := TextureRect.new()
	tr.texture = ImageTexture.create_from_image(img)
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.position = Vector2(x, y)
	tr.size = Vector2(lato, lato)
	padre.add_child(tr)

func _entra(w: float, h: float) -> void:
	_sfondo(w, h)
	var pw := minf(620.0, w - 30)
	var ph := 470.0
	var p := _pan(radice, (w - pw) / 2, (h - ph) / 2, pw, ph, Color(0.08, 0.05, 0.06, 0.97), ORO, 2, 12)
	_lab(p, 0, 16, pw, "Partita online", 38, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var nome := LineEdit.new()
	nome.placeholder_text = "Il tuo nome"
	nome.text = ospite_nome
	nome.max_length = 14
	nome.position = Vector2(40, 100)
	nome.size = Vector2(pw - 80, 52)
	nome.add_theme_font_size_override("font_size", 24)
	nome.text_changed.connect(func(t): ospite_nome = t)
	p.add_child(nome)
	var cod := LineEdit.new()
	cod.placeholder_text = "CODICE"
	cod.text = ospite_codice
	cod.max_length = 4
	cod.position = Vector2(40, 170)
	cod.size = Vector2(pw - 80, 52)
	cod.add_theme_font_size_override("font_size", 28)
	cod.alignment = HORIZONTAL_ALIGNMENT_CENTER
	cod.text_changed.connect(func(t): ospite_codice = t.to_upper())
	p.add_child(cod)
	_rtl(p, 40, 240, pw - 80, 60, ("[color=#ff9a8a]%s[/color]" % ospite_stato) if ospite_stato != "" and ospite_stato != "seduto" else "Scrivi il tuo nome e il codice di 4 lettere della stanza.", 18, GRIGIO)
	_btn(p, 40, ph - 90, 200, 56, "Indietro", func():
		schermo = "menu"
		sporco = true, PANNELLO2, 22)
	_btn(p, pw - 280, ph - 90, 240, 56, "Entra", func():
		if ospite_nome.strip_edges() == "" or ospite_codice.length() != 4:
			ospite_stato = "Servono il nome e il codice di 4 lettere."
			sporco = true
			return
		rete.salva("fb_nome", ospite_nome)
		ospite = true
		ospite_stato = "Mi collego..."
		rete.entra(ospite_codice, ospite_nome.strip_edges(), -1)
		sporco = true, ROSSO, 24)
	if ospite and ospite_stato == "seduto" and S.is_empty():
		_rtl(p, 40, 300, pw - 80, 60, "Sei nella stanza: aspetta che chi l'ha creata cominci la partita.", 19, Color("7fe0a0"))

# ---------------------------------------------------------------- il tavolo

const ALTO := 84.0

func _partita(w: float, h: float) -> void:
	if S.is_empty():
		schermo = "menu"
		sporco = true
		return
	var verticale := h > w
	var mano := _mia_mano()
	var con_mano := vista >= 0 and replay.is_empty()
	var basso := 0.0
	if con_mano:
		basso = clampf(h * 0.27, 230.0, 330.0)
	else:
		basso = 150.0
	# barra in alto
	var barra := _pan(radice, 0, 0, w, ALTO, Color(0.07, 0.04, 0.05, 0.96), ORO, 0, 0)
	_lab(barra, 14, 8, 300, "FAMILY BUSINESS", 30, ORO2, font_t)
	var bx := w - 10
	for b in [["Menu", func():
			overlay = "menu"
			sporco = true], ["Regole", func():
			overlay = "regole"
			sporco = true], ["Diario", func():
			overlay = "diario"
			sporco = true], ["2D" if vista3d else "3D", func():
			vista3d = not vista3d
			_salva_impostazioni()
			sporco = true]]:
		var bw := 92.0 if b[0] != "Diario" else 98.0
		bx -= bw + 8
		_btn(barra, bx, 8, bw, 42, b[0], b[1], PANNELLO2, 19)
	# nella barra in alto: l'ultima cosa successa scritta in chiaro, lo stato del turno e il tasto Avanti.
	# Niente riquadri sopra il tavolo.
	var x0 := 300.0 if w > 1100 else 14.0
	if w <= 1100:
		# in verticale il titolo lascia il posto alla riga dell'ultima mossa
		for c in barra.get_children():
			if c is Label and c.text == "FAMILY BUSINESS":
				c.queue_free()
	var aw := 150.0 if attendi else 0.0
	var box_w := bx - x0 - 12 - aw
	var box := _pan(barra, x0, 6, box_w, ALTO - 12, Color(0.13, 0.08, 0.08), ORO if attendi else Color(0.35, 0.25, 0.25), 2, 8)
	var riga1: String = banner if banner != "" else (ultimo_testo if ultimo_testo != "" else _testo_stato())
	_rtl(box, 10, 4, box_w - 20, 46, riga1, 18, ORO2 if (banner != "" or attendi) else AVORIO)
	_lab(box, 10, ALTO - 38, box_w - 20, _testo_stato() if (banner != "" or ultimo_testo != "") else "", 15, ROSSO2 if int(S["guerra"]) > 0 else GRIGIO, font_m)
	# il tempo per rispondere scorre sotto la scritta
	var fondo := ColorRect.new()
	fondo.color = Color(0.25, 0.15, 0.15)
	fondo.position = Vector2(8, ALTO - 20)
	fondo.size = Vector2(box_w - 16, 6)
	fondo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(fondo)
	var bt := ColorRect.new()
	bt.color = ORO2
	bt.position = Vector2.ZERO
	bt.size = Vector2(box_w - 16, 6)
	bt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fondo.add_child(bt)
	barra_tempo = bt
	barra_tempo_w = box_w - 16
	fondo.visible = _a_tempo()
	if attendi:
		box.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				_avanti())
		_btn(barra, bx - aw - 4, 8, aw, ALTO - 16, "Avanti", _avanti, ROSSO, 24)
	# famiglie
	var n := int(S["n"])
	var tav := Rect2()
	if verticale:
		var cols := 3 if n > 4 else 2
		var righe := int(ceil(float(n) / cols))
		var ph := 122.0
		var pw := (w - 20 - (cols - 1) * 8) / cols
		for g in n:
			_pannello_famiglia(g, 10 + (g % cols) * (pw + 8), ALTO + 8 + (g / cols) * (ph + 8), pw, ph)
		var top := ALTO + 8 + righe * (ph + 8)
		tav = Rect2(0, top, w, h - top - basso)
	else:
		var lw := 262.0
		var sinistra := int(ceil(n / 2.0))
		var destra := n - sinistra
		var area_h := h - ALTO - basso - 16
		var ph_s := minf(area_h / maxf(sinistra, 1) - 8, 215.0)
		var ph_d := minf(area_h / maxf(destra, 1) - 8, 215.0)
		for i in sinistra:
			_pannello_famiglia(i, 8, ALTO + 8 + i * (ph_s + 8), lw - 8, ph_s)
		for i in destra:
			_pannello_famiglia(sinistra + i, w - lw, ALTO + 8 + i * (ph_d + 8), lw - 8, ph_d)
		tav = Rect2(lw + 4, ALTO, w - 2 * lw - 8, h - ALTO - basso)
	t2d.position = tav.position
	t2d.size = tav.size
	t3d.position = tav.position
	t3d.size = tav.size
	# all'inizio e quando cambia la forma della vista (iPad girato) il tavolo si rimette tutto in vista
	if da_adattare or (dim_tavolo != Vector2.ZERO and (tav.size - dim_tavolo).length() > 40.0):
		da_adattare = false
		t3d.adatta()
	dim_tavolo = tav.size
	# in basso: diario, mano e azioni
	_parte_bassa(w, h, basso, mano, con_mano)
	if not replay.is_empty():
		var rb := _pan(radice, tav.position.x + 20, tav.position.y + 12, 420, 50, Color(0.05, 0.03, 0.03, 0.9), ORO, 2, 10)
		_lab(rb, 14, 10, 260, "Replay: %d / %d" % [int(replay["i"]) + 1, storia.size()], 22, ORO2, font_m)
		_btn(rb, 290, 5, 120, 40, "Chiudi", _chiudi_replay, PANNELLO2, 18)
	if tutorial >= 0:
		Guida.riquadro_tutorial(self, tav)
	if passa_a >= 0:
		_passa(w, h)

func _testo_stato() -> String:
	if not replay.is_empty():
		return storia[int(replay["i"])]["r"]
	if S["fase"] == "fine":
		var v := int(S["vinc"])
		return ("Vince %s" % S["gioc"][v]["nome"]) if v >= 0 else "Pareggio"
	var t := ""
	if S["fase"] == "risposta":
		t = "Qualcuno risponde?"
	else:
		var g := int(S["turno"])
		t = "Tocca a te" if (g == vista and vista >= 0) else "Turno di %s" % S["gioc"][g]["nome"]
	if int(S["guerra"]) > 0:
		t += "   -   GUERRA" + (" x2" if int(S["guerra"]) == 2 else "")
	return t

func _pannello_famiglia(g: int, x: float, y: float, w: float, h: float) -> void:
	var gi: Dictionary = S["gioc"][g]
	var f := int(gi["fam"])
	var col: Color = Dati.FAMIGLIE[f]["colore"]
	var di_turno: bool = int(S["turno"]) == g and S["fase"] != "fine"
	var scegli: bool = not scelta.is_empty() and scelta.get("k", "") == "b" and g in scelta.get("validi", [])
	var bordo := ORO2 if scegli else (col if not di_turno else AVORIO)
	var sf := Color(0.09, 0.05, 0.06, 0.94) if gi["vivo"] else Color(0.05, 0.04, 0.04, 0.9)
	var p := _pan(radice, x, y, w, h, sf, bordo, 4 if (di_turno or scegli) else 2, 10)
	var compatto := h < 160
	# ritratto del boss della famiglia (l'ultimo della famiglia: il capo)
	var rt := minf(h - 16, 74.0) if not compatto else h - 16
	var boss: Texture2D = t2d.tex_mafioso(f * 9 + 8)
	var selfie := _foto_di(g)
	var ri := _img(p, selfie if selfie else boss, 8, 8, rt * 0.71, rt, Color.WHITE if gi["vivo"] else Color(0.35, 0.3, 0.3))
	ri.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if selfie else TextureRect.STRETCH_SCALE
	var tx := 8 + rt * 0.71 + 8
	var tw := w - tx - 8
	_lab(p, tx, 4, tw, gi["nome"], 22, AVORIO, font_m)
	_lab(p, tx, 32, tw, Dati.FAMIGLIE[f]["nome"], 18, col.lightened(0.25), font_d)
	var tipo: String = "Computer " + ["facile", "normale", "esperto"][int(gi.get("livello", 1))] if gi["tipo"] == "ia" else ("Telefono" if gi["tipo"] == "telefono" else ("Online" if gi["tipo"] == "casa" else "Umano"))
	if not compatto:
		_lab(p, tx, 56, tw, tipo, 16, GRIGIO)
	# mafiosi: pallini (libero), anello rosso con il numero (in lista), croce (morto)
	var py := (rt + 16) if not compatto else 58.0
	var px := tx if compatto else 10.0
	var spazio := w - px - 10
	var d := minf(spazio / 9.0, 26.0)
	if not compatto and h - py > 70:
		d = minf(spazio / 9.0, 26.0)
	for k in 9:
		var id := f * 9 + k
		var s := int(S["maf"][id])
		var c := Vector2(px + d * k + d / 2, py + d / 2)
		var pal := _Pallino.new()
		pal.position = c - Vector2(d / 2, d / 2)
		pal.size = Vector2(d, d)
		pal.colore = col
		pal.stato = s
		pal.numero = (S["lista"].find(id) + 1) if s == 1 else 0
		pal.font = font_m
		pal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(pal)
	var info_y := py + d + 6
	var info_x := px if compatto else 10.0
	if info_y + 22 < h:
		var vivi := Regole.vivi_di(S, g)
		var inl := Regole.in_lista(S, g).size()
		var nm := int(gi.get("nmano", gi["mano"].size()))
		var t := "Vivi %d   In lista %d   Carte %d" % [vivi, inl, nm] if gi["vivo"] else "Eliminata"
		_lab(p, info_x, info_y, w - info_x - 8, t, 17, AVORIO if gi["vivo"] else ROSSO2)
	if di_turno and compatto:
		_lab(p, w - 110, 6, 100, "DI TURNO", 15, ORO2, font_t, HORIZONTAL_ALIGNMENT_RIGHT)
	elif di_turno and info_y + 46 < h:
		_lab(p, 10, info_y + 22, w - 20, "DI TURNO", 16, ORO2, font_t)
	if scegli or (not scelta.is_empty() and scelta.get("k", "") == "b"):
		var gg := g
		p.gui_input.connect(func(e):
			if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
				_famiglia_toccata(gg))

class _Pallino extends Control:
	var colore := Color.WHITE
	var stato := 0
	var numero := 0
	var font: Font
	func _draw() -> void:
		var r := size.x / 2 - 2
		var c := size / 2
		match stato:
			0:
				draw_circle(c, r, colore)
				draw_arc(c, r, 0, TAU, 20, Color(0, 0, 0, 0.6), 1.5, true)
			1:
				draw_circle(c, r, Color(0.25, 0.05, 0.05))
				draw_arc(c, r, 0, TAU, 20, Color(1, 0.3, 0.25), 2.5, true)
				if font and numero > 0:
					draw_string(font, c + Vector2(-r, r * 0.45), str(numero), HORIZONTAL_ALIGNMENT_CENTER, r * 2, int(r * 1.3), Color.WHITE)
			2:
				draw_circle(c, r, Color(0.12, 0.1, 0.1))
				draw_line(c - Vector2(r, r) * 0.6, c + Vector2(r, r) * 0.6, Color(0.6, 0.55, 0.5), 2.0)
				draw_line(c + Vector2(-r, r) * 0.6, c + Vector2(r, -r) * 0.6, Color(0.6, 0.55, 0.5), 2.0)

func _righe_diario(n: int) -> Array:
	var r: Array = S["reg"]
	return r.slice(maxi(0, r.size() - n))

func _parte_bassa(w: float, h: float, basso: float, mano: Array, con_mano: bool) -> void:
	var y := h - basso
	var p := _pan(radice, 0, y, w, basso, Color(0.07, 0.04, 0.05, 0.97), ORO, 0, 0)
	if not con_mano:
		# TV o replay: la carta appena giocata a sinistra, il diario largo accanto
		var dx := 20.0
		if not mostra_carta.is_empty():
			dx = _carta_giocata(p, 14, 8, basso - 16, 300.0) + 30
		var righe := _righe_diario(5)
		_rtl(p, dx, 10, w - dx - 20, basso - 20, "\n".join(righe), 19, AVORIO)
		return
	var verticale := h > w
	var dw := 0.0 if verticale else minf(300.0, w * 0.2)
	var aw := minf(330.0, w * 0.24) if not verticale else w * 0.36
	if dw > 0:
		if not mostra_carta.is_empty():
			_carta_giocata(p, 10, 8, basso - 16, dw - 20)
		else:
			_lab(p, 14, 8, dw - 20, "Diario", 18, ORO2, font_d)
			_rtl(p, 14, 34, dw - 20, basso - 40, "\n".join(_righe_diario(6)), 15, AVORIO)
	# la mano: le carte sono i comandi
	var mx := dw + 10
	var mw := w - dw - aw - 20
	var n := mano.size()
	var ch := basso - 44
	var cw := ch / 1.41
	var passo := cw + 12
	if n > 0 and passo * n > mw:
		passo = (mw - cw) / maxf(n - 1, 1)
	var x0 := mx + (mw - (passo * (n - 1) + cw)) / 2 if n > 0 else mx
	var decido := _io_decido()
	var risp := []
	if S["fase"] == "risposta" and decido:
		risp = ospite_priv.get("risp", []) if ospite else (Regole.risposte_possibili(S, vista) if Regole.puo_rispondere(S, vista) or not _a_tempo() else [])
	for i in n:
		var c: String = mano[i]
		var cc := c
		var spenta := false
		if decido and S["fase"] == "risposta":
			spenta = not (c in risp)
		var su := sel_carta == c and (i == mano.find(c))
		_carta(p, tex_carta(c), x0 + i * passo, 34, cw, func(): _tocca_carta(cc), (c in risp), spenta, su)
	# riquadro azioni
	var ax := w - aw - 10
	var az := _pan(p, ax, 10, aw, basso - 20, PANNELLO, Color(0.35, 0.25, 0.25), 1, 10)
	_azioni(az, aw, basso - 20)

func risposte_vista() -> Array:
	if ospite:
		return ospite_priv.get("risp", [])
	if _a_tempo() and not Regole.puo_rispondere(S, vista):
		return []
	return Regole.risposte_possibili(S, vista)

func h_verticale() -> bool:
	return size.y > size.x

## la carta appena giocata, nella barra in basso (mai sopra il tavolo); restituisce la larghezza usata
func _carta_giocata(p: Control, x: float, y: float, h: float, larg: float) -> float:
	var ch := h * 0.82
	var cw := ch / 1.41
	_img(p, tex_carta(mostra_carta["c"]), x, y, cw, ch).stretch_mode = TextureRect.STRETCH_SCALE
	var tw := maxf(larg - cw - 12, 90.0)
	_rtl(p, x + cw + 10, y + 4, tw, h - 8, "[color=#f0d38a]%s[/color]\n[b]%s[/b]" % [mostra_carta["testo"], Dati.nome_carta(mostra_carta["c"]).to_upper()], 17, AVORIO)
	return cw + 10 + tw

func _azioni(az: Control, aw: float, ah: float) -> void:
	var decido := _io_decido()
	var y := 10.0
	if S["fase"] == "fine":
		_rtl(az, 12, y, aw - 24, 80, "Partita finita.", 20, ORO2)
		_btn(az, 12, ah - 56, aw - 24, 46, "Risultato e replay", func():
			overlay = "fine"
			sporco = true, ROSSO, 20)
		return
	if not decido and not mostra_carta.is_empty() and h_verticale():
		_carta_giocata(az, 10, 10, ah - 20, aw - 20)
		return
	if not decido:
		var t := "Aspetta il tuo turno."
		if ospite and inviato:
			t = "Mossa inviata..."
		elif S["fase"] == "risposta":
			t = "%s ha giocato %s: si aspettano le risposte." % [S["gioc"][int(S["pend"]["m"]["g"])]["nome"], Dati.nome_carta(S["pend"]["m"]["c"]).to_upper()]
			if _a_tempo():
				t += " Se nessuno risponde entro il tempo, la carta ha effetto."
		_rtl(az, 12, y, aw - 24, ah - 20, t, 19, GRIGIO)
		if sel_carta != "":
			_rtl(az, 12, 90, aw - 24, ah - 100, "[b]%s[/b]\n%s" % [Dati.nome_carta(sel_carta), Dati.CARTE[sel_carta]["testo"]], 17, AVORIO)
		return
	if S["fase"] == "risposta":
		var mm: Dictionary = S["pend"]["m"]
		var t := "[b]%s[/b] gioca [b]%s[/b]" % [S["gioc"][int(mm["g"])]["nome"], Dati.nome_carta(mm["c"]).to_upper()]
		if mm.has("b"):
			t += " contro [b]%s[/b]" % ("di te" if int(mm["b"]) == vista else S["gioc"][int(mm["b"])]["nome"])
		if risposte_vista().is_empty():
			t += ". Non hai carte per fermarla."
		else:
			t += ". Tocca la carta illuminata per rispondere" + (": vince chi risponde per primo." if _a_tempo() else ".")
		_rtl(az, 12, y, aw - 24, ah - 120, t.replace("contro [b]di te[/b]", "contro [b]di te[/b]"), 18, AVORIO)
		_btn(az, 12, ah - 108, aw - 24, 46, "Lascia correre", func(): _manda({"t": "passo", "g": vista}), PANNELLO2, 20)
		_btn(az, 12, ah - 56, aw - 24, 46, "Consiglio", _consiglio, BLU, 18)
		if consiglio_t != "":
			_rtl(az, 12, ah - 170, aw - 24, 60, consiglio_t, 16, ORO2)
		return
	if not scelta.is_empty() and scelta.get("k", "") == "b":
		var c: String = scelta["c"]
		_rtl(az, 12, y, aw - 24, ah - 80, "[b]%s[/b]\n%s\n[color=#f0d38a]Tocca la famiglia %s (pannello illuminato o una sua miniatura): la carta parte subito.[/color]" % [Dati.nome_carta(c).to_upper(), Dati.CARTE[c]["testo"], "bersaglio" if c != "BUS" else "da liberare"], 16, AVORIO)
		_btn(az, 12, ah - 56, aw - 24, 46, "Scarta", func(): _manda({"t": "scarta", "g": vista, "c": c}), PANNELLO2, 20)
		return
	if sel_carta == "":
		_rtl(az, 12, y, aw - 24, ah - 130, "Tocca una carta: si alza. Toccala di nuovo per giocarla (o tocca la famiglia bersaglio).", 19, AVORIO)
		if consiglio_t != "":
			_rtl(az, 12, ah - 170, aw - 24, 60, consiglio_t, 16, ORO2)
		_btn(az, 12, ah - 56, aw - 24, 46, "Consiglio", _consiglio, BLU, 18)
		return
	var c := sel_carta
	var giocabile := not _opzioni_carta(c).is_empty()
	var cat: String = Dati.CARTE[c]["cat"]
	var testo: String = Dati.CARTE[c]["testo"]
	if cat == "R":
		testo += "\n[color=#a39a92]Nel tuo turno si può solo scartare.[/color]"
	elif not giocabile:
		testo += "\n[color=#ff9a8a]Adesso non ha effetto: puoi solo scartarla.[/color]"
	if giocabile and cat != "R":
		testo += "\n[color=#f0d38a]Tocca di nuovo la carta per giocarla%s.[/color]" % (" (ordine automatico)" if c in ["DGI", "VEN"] else "")
	var bh := 44.0
	var nb := 1 + (1 if c in ["DGI", "VEN"] and giocabile else 0)
	_rtl(az, 12, y, aw - 24, ah - nb * (bh + 6) - 16, "[b]%s[/b]\n%s" % [Dati.nome_carta(c).to_upper(), testo], 16, AVORIO)
	var by := ah - 10 - nb * (bh + 6)
	if c in ["DGI", "VEN"] and giocabile:
		_btn(az, 12, by, aw - 24, bh, "Scegli tu l'ordine", func(): _gioca_selezionata(true), PANNELLO2, 18)
		by += bh + 6
	_btn(az, 12, by, aw - 24, bh, "Scarta", func(): _manda({"t": "scarta", "g": vista, "c": c}), PANNELLO2, 20)

func _passa(w: float, h: float) -> void:
	var p := _pan(radice, 0, 0, w, h, Color(0.06, 0.03, 0.04, 0.985), ORO, 0, 0)
	var g := passa_a
	var f := int(S["gioc"][g]["fam"])
	_img(p, t2d.tex_mafioso(f * 9 + 8), w / 2 - 90, h * 0.16, 180, 254).stretch_mode = TextureRect.STRETCH_SCALE
	_lab(p, 0, h * 0.16 + 280, w, "Passa il dispositivo a", 26, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
	_lab(p, 0, h * 0.16 + 320, w, S["gioc"][g]["nome"], 54, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	var t := "Gli altri non guardino: stai per vedere le tue carte."
	if S["fase"] == "risposta":
		t = "Puoi rispondere a una carta appena giocata. Gli altri non guardino."
	_lab(p, 0, h * 0.16 + 400, w, t, 22, AVORIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
	_btn(p, w / 2 - 200, h * 0.16 + 460, 400, 64, "Sono %s: mostra le carte" % S["gioc"][g]["nome"], func():
		visto_da = passa_a
		passa_a = -1
		sporco = true, ROSSO, 22)

# ============================================================================ finestre

func _overlay(w: float, h: float) -> void:
	match overlay:
		"regole":
			_ov_regole(w, h)
		"diario":
			_ov_diario(w, h)
		"fine":
			_ov_fine(w, h)
		"menu":
			_ov_menu(w, h)
		"scegli":
			_ov_scegli(w, h)
		"ordine":
			_ov_ordine(w, h)

func _finestra(w: float, h: float, pw: float, ph: float, titolo: String) -> Panel:
	var velo := _pan(radice, 0, 0, w, h, Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 0)
	velo.mouse_filter = Control.MOUSE_FILTER_STOP
	var p := _pan(radice, (w - pw) / 2, (h - ph) / 2, pw, ph, Color(0.08, 0.05, 0.06, 0.98), ORO, 2, 12)
	_lab(p, 0, 12, pw, titolo, 34, ORO2, font_t, HORIZONTAL_ALIGNMENT_CENTER)
	return p

func _ov_regole(w: float, h: float) -> void:
	var pagine: Array = Guida.regole()
	pagina_regole = clampi(pagina_regole, 0, pagine.size() - 1)
	var pw := minf(1240.0, w - 20)
	var ph := minf(940.0, h - 20)
	var pg: Dictionary = pagine[pagina_regole]
	var p := _finestra(w, h, pw, ph, pg["titolo"])
	var dim := 21 if w > h else 18
	if pg.has("col2"):
		var cw := (pw - 70) / 2
		_rtl(p, 25, 64, cw, ph - 150, pg["testo"], dim)
		_rtl(p, 45 + cw, 64, cw, ph - 150, pg["col2"], dim)
	else:
		_rtl(p, 25, 64, pw - 50, ph - 150, pg["testo"], dim)
	if pg.has("carte"):
		var cs: Array = pg["carte"]
		var cw2 := minf(110.0, (pw - 50) / cs.size() - 10)
		for i in cs.size():
			_img(p, tex_carta(cs[i]), 25 + i * (cw2 + 10), ph - 84 - cw2 * 1.41, cw2, cw2 * 1.41).stretch_mode = TextureRect.STRETCH_SCALE
	_lab(p, 0, ph - 66, pw, "Pagina %d di %d" % [pagina_regole + 1, pagine.size()], 18, GRIGIO, font_b, HORIZONTAL_ALIGNMENT_CENTER)
	_btn(p, 20, ph - 72, 170, 54, "Indietro", func():
		pagina_regole -= 1
		sporco = true, PANNELLO2, 20, pagina_regole > 0)
	_btn(p, pw - 380, ph - 72, 170, 54, "Avanti", func():
		pagina_regole += 1
		sporco = true, PANNELLO2, 20, pagina_regole < pagine.size() - 1)
	_btn(p, pw - 190, ph - 72, 170, 54, "Chiudi", func():
		overlay = ""
		sporco = true, ROSSO, 20)

func _ov_diario(w: float, h: float) -> void:
	var pw := minf(1000.0, w - 20)
	var ph := minf(900.0, h - 20)
	var p := _finestra(w, h, pw, ph, "Diario")
	var righe := int((ph - 150) / 25.0)
	_rtl(p, 25, 64, pw - 50, ph - 150, "\n".join(_righe_diario(righe)), 18)
	_btn(p, pw - 190, ph - 72, 170, 54, "Chiudi", func():
		overlay = ""
		sporco = true, ROSSO, 20)

func _ov_fine(w: float, h: float) -> void:
	var pw := minf(860.0, w - 20)
	var ph := minf(620.0, h - 20)
	var v := int(S["vinc"])
	var p := _finestra(w, h, pw, ph, "Fine della guerra")
	if v >= 0:
		var f := int(S["gioc"][v]["fam"])
		_img(p, t2d.tex_mafioso(f * 9 + 8), 40, 80, 200, 282).stretch_mode = TextureRect.STRETCH_SCALE
		_lab(p, 270, 90, pw - 300, S["gioc"][v]["nome"], 48, ORO2, font_t)
		_lab(p, 270, 160, pw - 300, Dati.FAMIGLIE[f]["nome"], 28, Dati.FAMIGLIE[f]["colore"].lightened(0.3), font_d)
		_rtl(p, 270, 210, pw - 300, 160, "La sua famiglia è l'ultima rimasta in piedi, con %d %s ancora vivi.\nPartita di %d giri." % [Regole.vivi_di(S, v), "mafioso" if Regole.vivi_di(S, v) == 1 else "mafiosi", int(S["giro"])], 21)
	else:
		_rtl(p, 40, 100, pw - 80, 100, "Nessuna famiglia è sopravvissuta: pareggio.", 24)
	var by := ph - 74
	_btn(p, 20, by, 220, 54, "Replay", _avvia_replay, PANNELLO2, 20, storia.size() > 1 and not ospite)
	_btn(p, 250, by, 200, 54, "Vedi il tavolo", func():
		overlay = ""
		sporco = true, PANNELLO2, 20)
	_btn(p, pw - 300, by, 280, 54, "Menu principale", func():
		overlay = ""
		schermo = "menu"
		S = {}
		ospite = false
		tutorial = -1
		sporco = true, ROSSO, 20)

func _ov_menu(w: float, h: float) -> void:
	var pw := minf(560.0, w - 20)
	var ph := 540.0
	var p := _finestra(w, h, pw, ph, "Menu")
	var y := 80.0
	_btn(p, 30, y, pw - 60, 56, "Torna al tavolo", func():
		overlay = ""
		sporco = true, VERDE, 22)
	y += 66
	_btn(p, 30, y, pw - 60, 56, "Tempo per rispondere: " + ("%d secondi" % tempo_risposta if tempo_risposta > 0 else "nessun limite"), func():
		tempo_risposta = TEMPI[(TEMPI.find(tempo_risposta) + 1) % TEMPI.size()]
		if not ospite and not S.is_empty() and S["fase"] != "risposta":
			S["opz"]["tempo"] = tempo_risposta
		_salva_impostazioni()
		sporco = true, PANNELLO2, 20, ospite == false)
	y += 66
	_btn(p, 30, y, pw - 60, 56, "Vista dall'inizio (centra il tavolo)", func():
		t3d.adatta()
		t2d.adatta()
		overlay = ""
		sporco = true, PANNELLO2, 20)
	y += 66
	if rete.web and rete.codice != "" and not ospite:
		_btn(p, 30, y, pw - 60, 56, "Mostra di nuovo i QR code / il link", func():
			overlay = ""
			_banner("Stanza %s - link: %s" % [rete.codice, rete.url_casa if modo == "online" else rete.url_tel], 8.0), PANNELLO2, 20)
		y += 66
	_btn(p, 30, y, pw - 60, 56, "Esci al menu (la partita resta salvata)", func():
		overlay = ""
		schermo = "menu"
		tutorial = -1
		S = {}
		ospite = false
		sporco = true, ROSSO, 20)

## scelta di un mafioso dalla Lista nera (Latitanza, Protezione, Sostituzione, Intrigo)
func _ov_scegli(w: float, h: float) -> void:
	var pw := minf(1300.0, w - 20)
	var ph := minf(640.0, h - 20)
	var c: String = scelta["c"]
	var k: String = scelta["k"]
	var titolo := Dati.nome_carta(c)
	var p := _finestra(w, h, pw, ph, titolo)
	var spieg := ""
	var ids: Array = []
	var famiglie := []
	match k:
		"x":
			spieg = "Tocca il mafioso da togliere dalla Lista nera." if c != "SOS" else "Tocca il mafioso che vuoi far uscire dalla Lista nera."
			ids = scelta["validi"]
		"y":
			spieg = "%s esce. Chi prende il suo posto? Un altro della Lista (si scambiano) oppure un mafioso libero di una famiglia." % Dati.MAFIOSI[int(scelta["x"])]
			for o in scelta["op"]:
				if int(o["x"]) == int(scelta["x"]):
					if o.has("y"):
						ids.append(int(o["y"]))
					elif o.has("p"):
						famiglie.append(int(o["p"]))
		"ordine":
			spieg = "Tocca i mafiosi nel nuovo ordine: il primo che tocchi va contro il Muro."
			ids = S["lista"]
	_rtl(p, 25, 62, pw - 50, 56, spieg, 19)
	var n := ids.size()
	var area := pw - 50
	var cw := clampf(area / maxf(n, 1) - 10, 60.0, 130.0)
	var per := maxi(1, int(area / (cw + 10)))
	var y0 := 122.0
	var righe := int(ceil(float(n) / per))
	var max_h := ph - y0 - 90 - (70 if not famiglie.is_empty() else 0)
	if righe * (cw * 1.41 + 30) > max_h:
		cw = (max_h / righe - 30) / 1.41
		per = maxi(1, int(area / (cw + 10)))
	for i in n:
		var id: int = ids[i]
		var x := 25 + (i % per) * (cw + 10)
		var y := y0 + (i / per) * (cw * 1.41 + 30)
		var fatto: Array = scelta.get("fatto", [])
		var gia := fatto.find(id)
		_carta(p, t2d.tex_mafioso(id), x, y, cw, func(): _scegli_mafioso(id), gia < 0, gia >= 0)
		var pos: int = S["lista"].find(id)
		var et := "n. %d" % (pos + 1) if pos >= 0 else ""
		if gia >= 0:
			et = "nuovo n. %d" % (gia + 1)
		_lab(p, x, y + cw * 1.41 + 2, cw, et, 16, ORO2 if gia >= 0 else GRIGIO, font_m, HORIZONTAL_ALIGNMENT_CENTER)
	if not famiglie.is_empty():
		var fy := ph - 160
		var fw := minf(220.0, (pw - 50) / famiglie.size() - 10)
		for i in famiglie.size():
			var g: int = famiglie[i]
			var f := int(S["gioc"][g]["fam"])
			_btn(p, 25 + i * (fw + 10), fy, fw, 52, "Libero di %s" % S["gioc"][g]["nome"], func():
				_manda({"t": "gioca", "g": vista, "c": c, "x": int(scelta["x"]), "p": g}), PANNELLO2, 18, true, Dati.FAMIGLIE[f]["colore"])
	if k == "ordine" and not scelta["fatto"].is_empty():
		_btn(p, pw - 400, ph - 72, 190, 54, "Ricomincia", func():
			scelta["fatto"] = []
			sporco = true, PANNELLO2, 20)
	_btn(p, pw - 190, ph - 72, 170, 54, "Annulla", func():
		scelta = {}
		overlay = ""
		sporco = true, ROSSO, 20)

## ordine delle famiglie per Doppio Gioco e Vendetta
func _ov_ordine(w: float, h: float) -> void:
	var pw := minf(1000.0, w - 20)
	var ph := minf(560.0, h - 20)
	var c: String = scelta["c"]
	var p := _finestra(w, h, pw, ph, Dati.nome_carta(c))
	var volte := 2 if c == "VEN" else 1
	var fatto: Array = scelta["fatto"]
	var avv := []
	for b in Regole.avversari(S, vista):
		if not Regole.liberi(S, b).is_empty():
			avv.append(b)
	var serve := 0
	for b in avv:
		serve += mini(volte, Regole.liberi(S, b).size())
	_rtl(p, 25, 62, pw - 50, 80, "Tocca le famiglie nell'ordine in cui i loro mafiosi vanno sulla Lista nera%s. Ordine: %s" % [" (ognuna due volte)" if volte == 2 else "", ", ".join(fatto.map(func(g): return S["gioc"][g]["nome"])) if not fatto.is_empty() else "-"], 19)
	var bw := minf(280.0, (pw - 50) / maxf(avv.size(), 1) - 10)
	for i in avv.size():
		var b: int = avv[i]
		var f := int(S["gioc"][b]["fam"])
		var usate := fatto.count(b)
		var ok := usate < mini(volte, Regole.liberi(S, b).size())
		_btn(p, 25 + i * (bw + 10), 170, bw, 70, "%s\n%s" % [S["gioc"][b]["nome"], Dati.FAMIGLIE[f]["breve"]], func():
			fatto.append(b)
			if fatto.size() >= serve:
				_manda({"t": "gioca", "g": vista, "c": c, "ordine": fatto.duplicate()})
				return
			sporco = true, PANNELLO2, 19, ok, Dati.FAMIGLIE[f]["colore"])
	_btn(p, pw - 400, ph - 72, 190, 54, "Ricomincia", func():
		scelta["fatto"] = []
		sporco = true, PANNELLO2, 20, not fatto.is_empty())
	_btn(p, pw - 190, ph - 72, 170, 54, "Annulla", func():
		scelta = {}
		overlay = ""
		sporco = true, ROSSO, 20)

# ============================================================================ prove automatiche (screenshot)

func _prova(cosa: String) -> void:
	match cosa:
		"menu":
			pass
		"nuova":
			schermo = "nuova"
		"partita", "partita2d", "verticale", "fine", "regole", "scegli", "risposta", "sei":
			var n := 6 if cosa == "sei" else 4
			posti_cfg = []
			for i in n:
				posti_cfg.append({"nome": (["Stefano"] + NOMI_IA)[i], "tipo": "umano" if (i == 0 and not par.has("tv")) else "ia", "livello": 1, "fam": i})
			rng.seed = int(par.get("seme", "5"))
			_nuova_partita()
			vista3d = cosa != "partita2d"
			# qualche mossa automatica per riempire la Lista
			var r := RandomNumberGenerator.new()
			r.seed = 3
			var k := 0
			while k < int(par.get("mosse", "14")) and S["fase"] != "fine":
				var a := Regole.attore(S)
				var m := IA.scegli(S, 1, r)
				Regole.applica(S, m)
				k += 1
			if cosa == "risposta":
				# avanti finché qualcuno gioca una carta che Stefano può fermare
				var giri := 0
				while giri < 600 and S["fase"] != "fine" and not (S["fase"] == "risposta" and Regole.puo_rispondere(S, 0)):
					var m2 := IA.scegli(S, 1, r) if S["fase"] != "risposta" else {"t": "scade", "g": -1}
					Regole.applica(S, m2)
					giri += 1
				_apri_finestra(int(S["pend"].get("id", 0)) if S["fase"] == "risposta" else 0)
				fin["ai"] = {}
				fin["t"] = float(par.get("t", "3"))
				fin["durata"] = 9999.0 if par.has("ferma") else fin["durata"]
				if par.has("ferma"):
					S["opz"]["tempo"] = 9999
			storia.append({"maf": S["maf"].duplicate(), "lista": S["lista"].duplicate(), "guerra": S["guerra"], "r": ""})
			t3d.imposta(S, true)
			t2d.imposta(S)
			_aggiorna_vista()
			if cosa == "regole":
				overlay = "regole"
				pagina_regole = int(par.get("pagina", "0"))
			if cosa == "scegli" and not S["lista"].is_empty():
				scelta = {"c": "INT", "k": "ordine", "fatto": []}
				overlay = "scegli"
			if par.has("cam"):
				var cc = str(par["cam"]).split(",")
				t3d.yaw = deg_to_rad(float(cc[0])); t3d.pitch = deg_to_rad(float(cc[1])); t3d.dist = float(cc[2])
				if cc.size() > 4:
					t3d.bersaglio = Vector3(float(cc[3]), 0, float(cc[4]))
				t3d._camera()
				da_adattare = false
			if par.has("selfie"):
				for g in int(par["selfie"]):
					var im: Image = t2d.tex_mafioso(int(S["gioc"][g]["fam"]) * 9 + 8).get_image()
					t3d.imposta_foto(g, _tex_tonda(im))
			if par.has("avanti"):
				nreg_visti = int(S.get("nreg", 0)) - 2
				_aggiorna_ultimo()
				attendi = true
			if par.has("carta"):
				mostra_carta = {"c": str(par["carta"]), "testo": "Lucky gioca contro Stefano", "t": 999.0}
			if cosa == "fine":
				overlay = "fine"
				S["vinc"] = 0
	sporco = true
	if par.has("spara"):
		for i in 30:
			await get_tree().process_frame
		for i in 600:
			if not t3d.occupato():
				break
			await get_tree().process_frame
		if par.has("debug"):
			for k in t3d.mini:
				if t3d.mini[k].position.z < -2.0:
					print("DBG lista vis ", k, " maf ", S["maf"][k], " pos ", t3d.mini[k].position, " in lista ", S["lista"].find(k))
			print("DBG lista ", S["lista"])
		var id := -1
		if par.has("pistola"):
			for k in 54:
				if int(S["maf"][k]) == 0 and Regole.padrone(S, k) != 0:
					id = k
					break
		elif true:
			if S["lista"].size() < 4:
				var messi := 0
				for k in 54:
					if int(S["maf"][k]) == 0 and Regole.padrone(S, k) > 0 and messi < 4:
						Regole._metti(S, k)
						messi += 1
				t3d.imposta(S)
				await get_tree().create_timer(1.0).timeout
			id = S["lista"][0]
			S["lista"].remove_at(0)
		if id >= 0:
			S["maf"][id] = 2
			t3d.imposta(S)
		await get_tree().create_timer(float(par["spara"])).timeout
	if par.has("vola"):
		# prova della carta in volo: vola=secondi[,r] (r = arriva una risposta a metà)
		for i in 30:
			await get_tree().process_frame
		var vv := str(par["vola"]).split(",")
		t3d.lancia_carta(1, "CON", 0, tex_carta("CON"))
		if vv.size() > 1:
			await get_tree().create_timer(2.2).timeout
			t3d.rispondi_carta(0, "POT", tex_carta("POT"))
		await get_tree().create_timer(float(vv[0])).timeout
	if par.has("foto"):
		for i in (2 if (par.has("spara") or par.has("vola")) else 40):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(str(par["foto"]))
		get_tree().quit()
