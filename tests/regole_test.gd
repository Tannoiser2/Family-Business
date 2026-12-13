extends SceneTree
## Controlli puntuali sulle regole: godot --headless --path . --script res://tests/regole_test.gd
var errori := 0
func ok(c: bool, t: String):
	if not c:
		errori += 1
		print("FALLITO: ", t)
	else:
		print("ok: ", t)

func base(n := 3) -> Dictionary:
	var g = []
	for i in n: g.append({"nome": "G%d" % i, "tipo": "ia", "fam": i})
	var S = Regole.nuova(g, 5, {"primo": 0})
	for x in S["gioc"]:
		for c in x["mano"]: S["scarti"].append(c)
		x["mano"] = []
	S["gioc"][0]["mano"] = ["CON", "CON", "CON", "CON", "CON", "CON"]
	return S

func _init():
	# Potere Mafioso ribalta il contratto
	var S = base()
	S["gioc"][1]["mano"] = ["POT"]
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "CON", "b": 1})
	ok(S["fase"] == "risposta" and Regole.attore(S) == 1, "il bersaglio può rispondere")
	Regole.applica(S, {"t": "risposta", "g": 1, "c": "POT"})
	ok(S["lista"].size() == 1 and Regole.padrone(S, S["lista"][0]) == 0, "Potere Mafioso: va in lista chi ha giocato")
	ok(S["turno"] == 1, "chi risponde gioca il turno dopo")
	ok(S["gioc"][1]["mano"].size() == 6, "chi risponde ripesca (5) e poi pesca a inizio turno (6)")
	# Doppio contratto con Influenza: uno solo in lista
	S = base()
	S["gioc"][0]["mano"][0] = "DOP"
	S["gioc"][2]["mano"] = ["INF"]
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "DOP", "b": 1})
	ok(Regole.attore(S) == 2, "anche chi non è bersaglio può rispondere")
	Regole.applica(S, {"t": "risposta", "g": 2, "c": "INF"})
	ok(S["lista"].size() == 1 and Regole.padrone(S, S["lista"][0]) == 1, "Influenza sul Doppio: salva solo il primo")
	ok(S["turno"] == 2, "turno a chi ha risposto (saltando G1)")
	# Contratto senza risposta
	S = base()
	S["gioc"][0]["mano"][0] = "CON_NN"
	S["gioc"][1]["mano"] = ["INF", "POT"]
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "CON_NN", "b": 1})
	ok(S["fase"] == "turno" and S["lista"].size() == 1, "Contratto senza risposta non si ferma")
	# guerra a 6: muore il primo all'inizio del turno successivo
	S = base()
	for i in 6: Regole._metti(S, 9 + i)
	Regole._controlla_guerra(S)
	ok(S["guerra"] == 1, "6 in lista: guerra")
	var primo = S["lista"][0]
	Regole.applica(S, {"t": "scarta", "g": 0, "c": "CON"})
	ok(S["maf"][primo] == 2 and S["lista"].size() == 5, "a inizio turno muore chi è contro il Muro")
	# Tregua con 6 in lista: riparte subito
	S = base()
	for i in 7: Regole._metti(S, 9 + i)
	Regole._controlla_guerra(S)
	S["guerra"] = 2
	S["gioc"][0]["mano"][0] = "TRE"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "TRE"})
	ok(S["guerra"] == 1, "Tregua con 6+ in lista: riparte a ritmo normale")
	# Tregua con 3 in lista: pace
	S = base()
	for i in 3: Regole._metti(S, 9 + i)
	S["guerra"] = 1
	S["gioc"][0]["mano"][0] = "TRE"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "TRE"})
	ok(S["guerra"] == 0 and S["lista"].size() == 3, "Tregua: guerra ferma, nessuno muore")
	# Vendetta con Covo Sicuro
	S = base(4)
	S["gioc"][0]["mano"][0] = "VEN"
	S["gioc"][2]["mano"] = ["COV"]
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "VEN"})
	Regole.applica(S, {"t": "risposta", "g": 2, "c": "COV"})
	ok(Regole.vivi_di(S, 2) == 9 and Regole.in_lista(S, 2).size() == 0 and S["lista"].size() == 2 and Regole.vivi_di(S, 1) + Regole.vivi_di(S, 3) == 16 and S["guerra"] == 2, "Covo Sicuro: protegge solo chi lo gioca, la guerra parte")
	# Latitanza fermata dalla Soffiata
	S = base()
	Regole._metti(S, 0)
	S["gioc"][0]["mano"][0] = "LAT"
	S["gioc"][1]["mano"] = ["SOF"]
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "LAT", "x": 0})
	Regole.applica(S, {"t": "risposta", "g": 1, "c": "SOF"})
	ok(S["maf"][0] == 1, "Soffiata: il latitante resta in lista")
	# Esecuzione
	S = base()
	S["gioc"][0]["mano"][0] = "ESE"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "ESE", "b": 2})
	ok(Regole.vivi_di(S, 2) == 8 and Regole.in_lista(S, 0).size() == 1, "Esecuzione: uno muore, uno dei miei in lista")
	# Massacro con eliminazione
	S = base(2)
	for k in 9:
		if k < 8: S["maf"][9 + k] = 2
	Regole._metti(S, 17)
	S["gioc"][0]["mano"][0] = "MAS"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "MAS"})
	ok(S["fase"] == "fine" and S["vinc"] == 0, "Massacro elimina l'ultima famiglia: vittoria")
	# Intrigo
	S = base()
	Regole._metti(S, 0); Regole._metti(S, 9); Regole._metti(S, 18)
	S["gioc"][0]["mano"][0] = "INT"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "INT", "ordine": [9, 18, 0]})
	ok(S["lista"] == [9, 18, 0], "Intrigo riordina")
	# Sostituzione con un libero
	S = base()
	Regole._metti(S, 0)
	S["gioc"][0]["mano"][0] = "SOS"
	Regole.applica(S, {"t": "gioca", "g": 0, "c": "SOS", "x": 0, "p": 2})
	ok(S["maf"][0] == 0 and Regole.padrone(S, S["lista"][0]) == 2, "Sostituzione: il mio esce, entra uno di G2")
	# 6 o meno vivi: guerra
	S = base(2)
	for k in 7: S["maf"][k] = 2
	for k in 5: S["maf"][9 + k] = 2
	Regole._metti(S, 8)
	Regole._controlla_guerra(S)
	ok(S["guerra"] == 1, "6 o meno mafiosi in gioco: guerra")
	print("ERRORI: ", errori)
	quit()
