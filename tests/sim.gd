extends SceneTree
## Partite automatiche IA contro IA: godot --headless --path . --script res://tests/sim.gd -- <partite> <livello o -1 misti> [giocatori]
func _init():
	var a = OS.get_cmdline_user_args()
	var np = int(a[0]) if a.size() > 0 else 20
	var liv = int(a[1]) if a.size() > 1 else 1
	var ng = int(a[2]) if a.size() > 2 else 0
	var rng = RandomNumberGenerator.new()
	rng.seed = 42
	var vinte = {}
	var t0 = Time.get_ticks_msec()
	var tmax = 0
	for p in np:
		var n = ng if ng > 0 else 2 + p % 5
		var g = []
		for i in n: g.append({"nome": "IA%d" % i, "tipo": "ia", "livello": (liv if liv >= 0 else (i + p) % 3)})
		var S = Regole.nuova(g, 1000 + p, {"soglia": 5} if n == 2 else {})
		var mosse = 0
		while S["fase"] != "fine" and mosse < 3000:
			var t1 = Time.get_ticks_msec()
			var m = IA.scegli(S, int(S["gioc"][Regole.attore(S)]["livello"]), rng)
			tmax = max(tmax, Time.get_ticks_msec() - t1)
			if m.is_empty() or not Regole.applica(S, m):
				print("ERRORE mossa ", m, " fase ", S["fase"], " att ", Regole.attore(S))
				break
			mosse += 1
			# controlli di coerenza
			var nl = 0
			for s in S["maf"]:
				if s == 1: nl += 1
			if nl != S["lista"].size():
				print("INCOERENZA lista ", nl, " ", S["lista"].size()); break
			var carte = S["mazzo"].size() + S["scarti"].size()
			for gg in S["gioc"]: carte += gg["mano"].size()
			if carte != 56:
				print("INCOERENZA carte ", carte, " ", m); break
		var v = int(S["vinc"])
		var lv = S["gioc"][v]["livello"] if v >= 0 else -1
		vinte[lv] = vinte.get(lv, 0) + 1
		if p < 6 or S["fase"] != "fine":
			print("partita ", p, " n=", n, " giri=", S["giro"], " mosse=", mosse, " vince ", v, " (liv ", lv, ") fase ", S["fase"])
	print("vittorie per livello ", vinte, " ms totali ", Time.get_ticks_msec() - t0, " max ms/mossa ", tmax)
	quit()
