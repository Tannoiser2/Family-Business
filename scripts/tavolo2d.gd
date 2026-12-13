class_name Tavolo2D
extends Control
## Il tavolo visto dall'alto: il Muro di mattoni a sinistra, la Lista nera (le carte dei mafiosi in fila,
## il primo contro il Muro), la fossa con i morti, mazzo e scarti. Le carte si toccano per sceglierle.
## Un dito o il mouse spostano, due dita o la rotella ingrandiscono (la rotazione qui non serve: le carte
## restano dritte per essere lette).

signal mafioso_toccato(id: int)

var S: Dictionary = {}
var tex_maf := {}
var tex_az := {}
var mattoni: Texture2D
var fossa: Texture2D
var dorso: Texture2D
var font: Font
var font_t: Font
var scelti := {}         # id -> true (mafiosi selezionabili)
var ordine_scelto := []  # per l'Intrigo: id già toccati, in ordine
var lampo := {}          # id -> istante (appena arrivato)
var zoom := 1.0
var spost := Vector2.ZERO
var tocco := ToccoMappa.new()
var _premuto := Vector2.ZERO
var _trascina := false
var _mosso := false
var _rects := {}         # id -> Rect2 (in coordinate del controllo)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	mattoni = load("res://assets/img/tavolo/mattoni.webp")
	fossa = load("res://assets/img/tavolo/fossa.webp")
	dorso = load("res://assets/img/azioni/dorso.webp")
	font = load("res://assets/font/BarlowSemiCondensed-Bold.ttf")
	font_t = load("res://assets/font/Limelight-Regular.ttf")

func tex_mafioso(id: int) -> Texture2D:
	if not tex_maf.has(id):
		tex_maf[id] = load("res://assets/img/mafiosi/m%02d.webp" % id)
	return tex_maf[id]

func tex_carta(c: String) -> Texture2D:
	if not tex_az.has(c):
		tex_az[c] = load("res://assets/img/azioni/%s.webp" % c)
	return tex_az[c]

func imposta(stato: Dictionary) -> void:
	var prima: Array = S.get("lista", []) if not S.is_empty() else []
	S = stato
	var t := Time.get_ticks_msec() / 1000.0
	for id in S["lista"]:
		if not prima.has(id):
			lampo[id] = t
	queue_redraw()

func _process(_d: float) -> void:
	if not lampo.is_empty():
		queue_redraw()
		var t := Time.get_ticks_msec() / 1000.0
		for k in lampo.keys():
			if t - lampo[k] > 1.2:
				lampo.erase(k)

func _draw() -> void:
	_rects = {}
	if S.is_empty():
		return
	var W := size.x
	var H := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("1e3b2b"))
	# trama del panno
	for i in range(0, int(W), 6):
		draw_line(Vector2(i, 0), Vector2(i, H), Color(0, 0, 0, 0.04), 1.0)
	var xf := Transform2D(0.0, Vector2(zoom, zoom), 0.0, spost + size * (1.0 - zoom) / 2.0)
	draw_set_transform_matrix(xf)
	# il Muro
	var mw := W * 0.075
	draw_texture_rect(mattoni, Rect2(0, 0, mw, H), true, Color(1, 1, 1))
	draw_rect(Rect2(mw - 4, 0, 4, H), Color(0, 0, 0, 0.5))
	draw_string(font_t, Vector2(mw + 14, 44), "LISTA NERA", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color("f0d38a"))
	var guerra := int(S["guerra"])
	if guerra > 0:
		var t := "GUERRA DI MAFIA" + (" - RITMO DOPPIO" if guerra == 2 else "")
		draw_string(font_t, Vector2(mw + 230, 44), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.35, 0.3))
	# la lista: carte in righe da sinistra a destra, il primo contro il Muro
	var lista: Array = S["lista"]
	var area_w := W * 0.74 - mw - 20
	var n := lista.size()
	var cw := 128.0
	var per := maxi(1, int(area_w / (cw + 10)))
	var righe := maxi(1, int(ceil(float(n) / per)))
	var ch_max := (H - 80 - 10 * righe) / righe
	if ch_max < cw * 1.41:
		cw = ch_max / 1.41
		per = maxi(1, int(area_w / (cw + 10)))
	var ch := cw * 1.41
	var tnow := Time.get_ticks_msec() / 1000.0
	for i in n:
		var id: int = lista[i]
		var x := mw + 16 + (i % per) * (cw + 10)
		var y := 66 + (i / per) * (ch + 22)
		var r := Rect2(x, y, cw, ch)
		_rects[id] = r
		var col: Color = Dati.FAMIGLIE[id / 9]["colore"]
		if lampo.has(id):
			var k: float = 1.0 - (tnow - lampo[id]) / 1.2
			draw_rect(r.grow(8), Color(1, 0.85, 0.4, 0.6 * k))
		draw_rect(r.grow(3), col)
		draw_texture_rect(tex_mafioso(id), r, false)
		if i < maxi(guerra, 1) and guerra > 0:
			draw_rect(r.grow(5), Color(1, 0.2, 0.15), false, 4.0)
		if scelti.has(id):
			draw_rect(r.grow(7), Color("f0d38a"), false, 4.0)
		var oi := ordine_scelto.find(id)
		if oi >= 0:
			draw_circle(r.position + Vector2(cw - 16, 16), 16, Color("a8262c"))
			draw_string(font, r.position + Vector2(cw - 26, 24), str(oi + 1), HORIZONTAL_ALIGNMENT_CENTER, 20, 20, Color.WHITE)
		draw_string(font, Vector2(x, y + ch + 18), str(i + 1), HORIZONTAL_ALIGNMENT_CENTER, cw, 18, Color(1, 0.4, 0.35) if (guerra > 0 and i < guerra) else Color(0.9, 0.85, 0.7))
	if n == 0:
		draw_string(font, Vector2(mw + 16, 110), "Nessuno contro il Muro... per ora.", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.85, 0.82, 0.72, 0.8))
	# a destra: mazzo, ultima carta, fossa
	var dx := W * 0.76
	var dw := W - dx - 16
	var cw2 := minf(dw * 0.42, 130.0)
	draw_texture_rect(dorso, Rect2(dx, 66, cw2, cw2 * 1.41), false)
	draw_string(font, Vector2(dx, 66 + cw2 * 1.41 + 22), "Mazzo: %d" % int(S.get("nmazzo", S.get("mazzo", []).size() if S.has("mazzo") else 0)), HORIZONTAL_ALIGNMENT_LEFT, cw2, 18, Color(0.9, 0.86, 0.75))
	if not S["scarti"].is_empty():
		var ult: String = S["scarti"][-1]
		draw_texture_rect(tex_carta(ult), Rect2(dx + cw2 + 12, 66, cw2, cw2 * 1.41), false)
		draw_string(font, Vector2(dx + cw2 + 12, 66 + cw2 * 1.41 + 22), "Scarti", HORIZONTAL_ALIGNMENT_LEFT, cw2, 18, Color(0.9, 0.86, 0.75))
	var fy := 66 + cw2 * 1.41 + 44
	var fh := H - fy - 16
	if fh > 80:
		var fw := minf(dw, fh * 0.75)
		draw_texture_rect(fossa, Rect2(dx, fy, fw, fh), false, Color(0.85, 0.85, 0.85))
		var morti := 0
		for s in S["maf"]:
			if int(s) == 2:
				morti += 1
		draw_string(font_t, Vector2(dx, fy + fh / 2 - 10), "R.I.P.", HORIZONTAL_ALIGNMENT_CENTER, fw, 34, Color("f0d38a"))
		draw_string(font, Vector2(dx, fy + fh / 2 + 26), "%d %s" % [morti, "morto" if morti == 1 else "morti"], HORIZONTAL_ALIGNMENT_CENTER, fw, 24, Color.WHITE)
	draw_set_transform_matrix(Transform2D())

func _id_in(p: Vector2) -> int:
	var xf := Transform2D(0.0, Vector2(zoom, zoom), 0.0, spost + size * (1.0 - zoom) / 2.0)
	var q := xf.affine_inverse() * p
	for id in _rects:
		if _rects[id].has_point(q):
			return id
	return -1

func adatta() -> void:
	zoom = 1.0
	spost = Vector2.ZERO
	queue_redraw()

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["zoom"] != 1.0:
			zoom = clampf(zoom * g["zoom"], 0.6, 2.5)
		if g["sposta"] != Vector2.ZERO and zoom > 1.01:
			spost += g["sposta"]
		if g["clic"]:
			var id := _id_in(g["centro"])
			if id >= 0:
				mafioso_toccato.emit(id)
		queue_redraw()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e) or tocco.attivo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			zoom = clampf(zoom * 1.1, 0.6, 2.5)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			zoom = clampf(zoom / 1.1, 0.6, 2.5)
			if zoom <= 1.0:
				spost = Vector2.ZERO
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_trascina = true
				_premuto = e.position
				_mosso = false
			else:
				_trascina = false
				if not _mosso:
					var id := _id_in(e.position)
					if id >= 0:
						mafioso_toccato.emit(id)
		queue_redraw()
		accept_event()
	elif e is InputEventMouseMotion and _trascina:
		if e.position.distance_to(_premuto) > 8.0:
			_mosso = true
		if _mosso and zoom > 1.01:
			spost += e.relative
			queue_redraw()
