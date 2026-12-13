extends SceneTree
## Il tutorial si può completare facendo quello che chiede: godot --headless --path . --script res://tests/lezioni.gd
var main
var passi := 0
var avviato := false

func _initialize():
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)

func _process(_d):
	passi += 1
	if passi == 5:
		Guida.avvia_tutorial(main)
		avviato = true
		main.par["veloce"] = "1"
	if not avviato or passi < 6:
		return false
	var L = Guida.lezioni()
	if main.tutorial < 0 or main.tutorial >= L.size():
		print("TUTORIAL COMPLETATO in ", passi, " passi")
		return true
	var att: String = L[main.tutorial]["attende"]
	var S = main.S
	if att == "avanti":
		main.tutorial += 1
		print("lezione ", main.tutorial, " (avanti)")
		return false
	if main._io_decido():
		var a = Regole.attore(S)
		if att.begins_with("gioca:") and S["fase"] == "turno":
			var c = att.substr(6)
			if not S["gioc"][a]["mano"].has(c):
				print("ERRORE: in mano manca ", c, " ", S["gioc"][a]["mano"]); return true
			main.sel_carta = c
			if c == "LAT":
				var mio = Regole.in_lista(S, 0)
				if mio.is_empty():
					print("ERRORE: nessun mio mafioso in lista ", S["lista"]); return true
				main._manda({"t": "gioca", "g": 0, "c": "LAT", "x": mio[0]})
			else:
				main._gioca_selezionata(false)
				if not main.scelta.is_empty():
					main._famiglia_toccata(main.scelta["validi"][0] if c == "CON" else main.scelta["validi"].back())
			print("lezione ", main.tutorial, " fatto: ", c, " -> ", S["reg"][-1])
		elif att.begins_with("risposta:") and S["fase"] == "risposta":
			main._tocca_carta(att.substr(9))
			print("lezione ", main.tutorial, " risposta -> ", S["reg"][-1])
		elif S["fase"] == "risposta":
			main._manda({"t": "passo", "g": 0})
		else:
			print("ERRORE: attende ", att, " ma fase ", S["fase"], " mano ", S["gioc"][0]["mano"], " lista ", S["lista"])
			return true
	if passi > 6000:
		print("TROPPO LUNGO lezione ", main.tutorial)
		return true
	return false
