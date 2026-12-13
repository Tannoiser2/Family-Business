extends SceneTree
## Partita con animazioni vere (carte in volo, finestra a tempo, sparatorie): controlla che non si blocchi.
## godot --headless --fixed-fps 60 --path . --script res://tests/lento.gd
var main
var passi := 0
var ultimo := 0
var fermo := 0
var volo := 0
func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d):
	passi += 1
	if passi == 5:
		main.posti_cfg = [{"nome": "P", "tipo": "umano", "livello": 1, "fam": -1}, {"nome": "A", "tipo": "ia", "livello": 1, "fam": -1}, {"nome": "B", "tipo": "ia", "livello": 2, "fam": -1}, {"nome": "C", "tipo": "ia", "livello": 1, "fam": -1}]
		main.passo_passo = false
		main._nuova_partita()
	if passi < 6 or main.S.is_empty():
		return false
	var S = main.S
	if main.t3d.carta_in_moto(): volo += 1
	if S["fase"] == "fine" or passi > 60 * 60 * 12:
		print("FINE fase ", S["fase"], " mosse ", S["mosse"], " passi ", passi, " max fermo ", fermo, " volo ", volo)
		return true
	if int(S["mosse"]) != ultimo:
		ultimo = int(S["mosse"])
		fermo = 0
	else:
		fermo += 1
		if fermo == 60 * 40:
			print("BLOCCO fase ", S["fase"], " occupato ", main.t3d.occupato(), " carta ", main.t3d.carta_cur.get("fase", "-"), " esito ", main.t3d.carta_cur.get("esito", "-"), " risp ", not main.t3d.carta_risp.is_empty(), " coda ", main.t3d.coda.size(), " riord ", main.t3d.riordina_dopo, " fin ", main.fin, " attendi ", main.attendi)
			return true
	if main._io_decido() and passi % 20 == 0:
		main._consiglio()
		var m = main.consiglio_m
		match m.get("t", ""):
			"passo", "risposta":
				main._manda(m)
			"scarta":
				main._manda({"t": "scarta", "g": main.vista, "c": m["c"]})
			_:
				main._manda(m)
	return false
