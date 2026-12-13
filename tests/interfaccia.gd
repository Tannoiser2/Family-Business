extends SceneTree
## Partite complete dall'interfaccia: un umano gioca con i consigli toccando carte e famiglie come una persona.
## godot --headless --path . --script res://tests/interfaccia.gd
var main
var passi := 0
var conf := 0
const CONF := [
	[{"nome": "Prova", "tipo": "umano", "livello": 1, "fam": -1}, {"nome": "A", "tipo": "ia", "livello": 1, "fam": -1}, {"nome": "B", "tipo": "ia", "livello": 2, "fam": -1}],
	[{"nome": "Prova", "tipo": "umano", "livello": 1, "fam": 3}, {"nome": "A", "tipo": "ia", "livello": 2, "fam": -1}],
	[{"nome": "Uno", "tipo": "umano", "livello": 1, "fam": -1}, {"nome": "Due", "tipo": "umano", "livello": 1, "fam": -1}, {"nome": "A", "tipo": "ia", "livello": 0, "fam": -1}, {"nome": "B", "tipo": "ia", "livello": 1, "fam": -1}],
	[{"nome": "P", "tipo": "umano", "livello": 1, "fam": -1}, {"nome": "A", "tipo": "ia", "livello": 0, "fam": -1}, {"nome": "B", "tipo": "ia", "livello": 1, "fam": -1}, {"nome": "C", "tipo": "ia", "livello": 2, "fam": -1}, {"nome": "D", "tipo": "ia", "livello": 1, "fam": -1}, {"nome": "E", "tipo": "ia", "livello": 2, "fam": -1}],
]

func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d):
	passi += 1
	if passi == 5:
		main.posti_cfg = CONF[conf].duplicate(true)
		main.par["veloce"] = "1"
		main._nuova_partita()
	if passi < 6 or main.S.is_empty():
		return false
	if main.passa_a >= 0:
		main.visto_da = main.passa_a
		main.passa_a = -1
	var S = main.S
	if S["fase"] == "fine":
		print("FINE conf ", conf, " vince ", S["vinc"], " giri ", S["giro"], " mosse ", S["mosse"], " passi ", passi)
		for ov in ["fine", "diario", "regole", "menu"]:
			main.overlay = ov
			main._ridisegna()
		for pg in Guida.regole().size():
			main.pagina_regole = pg
			main.overlay = "regole"
			main._ridisegna()
		main._avvia_replay()
		for i in 2000:
			if main.replay.is_empty():
				break
			main._passo_replay(0.6)
		print("OK interfaccia ", conf, " replay di ", main.storia.size(), " passi")
		conf += 1
		if conf >= CONF.size():
			return true
		passi = 0
		main.S = {}
		main.overlay = ""
		return false
	main.t3d.coda = []
	main.t3d.anim_cur = {}
	main.t3d.attesa_sparo = 0.0
	if main.t3d.riordina_dopo:
		main.t3d._riposiziona()
	if main._io_decido():
		main._consiglio()
		var m = main.consiglio_m
		match m.get("t", ""):
			"passo":
				main._manda(m)
			"risposta":
				main._tocca_carta(m["c"])
			"scarta":
				main.sel_carta = ""
				main._tocca_carta(m["c"])
				main._manda({"t": "scarta", "g": main.vista, "c": m["c"]})
			"gioca":
				main.sel_carta = ""
				main._tocca_carta(m["c"])
				main._gioca_selezionata(m["c"] in ["DGI", "VEN"] and passi % 2 == 0)
				if not main.scelta.is_empty():
					match main.scelta["k"]:
						"b":
							main._famiglia_toccata(int(m["b"]))
						"x":
							main._scegli_mafioso(int(m["x"]))
							if main.scelta.get("k", "") == "y":
								if m.has("y"):
									main._scegli_mafioso(int(m["y"]))
								else:
									main._manda({"t": "gioca", "g": main.vista, "c": "SOS", "x": int(m["x"]), "p": int(m["p"])})
						"ordine":
							for id in m["ordine"]:
								main._scegli_mafioso(int(id))
						"famiglie":
							var avv = Regole.avversari(S, main.vista)
							var giri = 2 if m["c"] == "VEN" else 1
							var fatto = []
							for k in giri:
								for b in avv:
									if fatto.count(b) < mini(giri, Regole.liberi(S, b).size()):
										fatto.append(b)
							main._manda({"t": "gioca", "g": main.vista, "c": m["c"], "ordine": fatto})
				main._ridisegna()
	if passi > 60000:
		print("TROPPO LUNGA conf ", conf, " fase ", S["fase"], " att ", Regole.attore(S))
		return true
	return false
