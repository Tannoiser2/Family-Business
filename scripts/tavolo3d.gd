class_name Tavolo3D
extends SubViewportContainer
## Il tavolo in 3D: il Muro di mattoni, la Lista nera schierata contro il Muro, le famiglie con le loro
## miniature (fisse, con il loro orientamento: niente cartonati girati verso la camera); al posto di ogni morto
## una lapide nella zona della sua famiglia.
## Quando un mafioso muore arriva il sicario (personaggio animato con rig Mixamo): contro il Muro falcia
## con il mitra (PPSh, animazione «Firing Rifle»), per l'Esecuzione spara un colpo di pistola (M1911);
## la vittima viene colpita e cade in avanti; poi sparisce e al suo posto nella famiglia sorge una lapide.
## Mouse: trascina = sposta, tasto destro = ruota e inclina, rotella = zoom.
## iPad: un dito sposta, due dita zoom, rotazione nel verso delle dita e inclinazione.

signal mafioso_toccato(id: int)
signal famiglia_toccata(g: int)
signal suono(n: String)

const SCALA := 1.4          # altezza di una miniatura
const PASSO_LISTA := 0.68
const PER_RIGA := 7

var S: Dictionary = {}
var vp: SubViewport
var mondo: Node3D
var cam: Camera3D
var mini := {}               # id -> Node3D
var pos_casa := {}           # id -> Vector3 (posto nella famiglia)
var basi := {}               # g -> Node3D
var stato_vis := {}          # id -> stato mostrato (0 libero, 1 lista, 2 morto)
var morti_n := 0
var riordina_dopo := false     # la fila avanza solo a sparatoria finita
var tombe := {}               # id -> lapide al posto del mafioso morto
var modello_tomba: Node3D
const ALTEZZA_TOMBA := 0.78
var coda: Array = []         # animazioni in attesa
var anim_t := 0.0
var anim_cur := {}
var sicario: Node3D
var sic_anim: AnimationPlayer
var sic_mitra: Node3D
var sic_pistola: Node3D
var sic_bocca_mitra: Marker3D
var sic_bocca_pistola: Marker3D
const ARMA_X := 1.25              # armi ingrandite: a misura vera sarebbero invisibili sul tavolo
const SIC_ALTEZZA := 1.9          # altezza del modello del sicario
const SIC_YAW := deg_to_rad(13.0) # di quanto il mitra punta a destra rispetto al davanti del sicario
var vampa: OmniLight3D
var vampa_mesh: MeshInstance3D
var segni_lista: Node3D
var luce_guerra: SpotLight3D
var modelli := {}            # nome -> PackedScene/Node3D modello
var evidenziati := {}        # g -> true (famiglie da scegliere)
var anelli := {}
var etichette: Array = []
var _chiave := ""
var veloce := false          # replay: animazioni più rapide

var bersaglio := Vector3(0, 0, 0.9)
var yaw := 0.0
var pitch := deg_to_rad(50.0)
var dist := 11.0
var tocco := ToccoMappa.new()
var _trascina := false
var _ruota := false
var _premuto := Vector2.ZERO
var _mosso := false

const MURO_Z := -3.45
const RAGGIO := 6.6
const FOSSA := Vector3(0, 0, 1.25)

func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.msaa_3d = Viewport.MSAA_4X
	vp.handle_input_locally = false
	add_child(vp)
	mondo = Node3D.new()
	vp.add_child(mondo)
	var amb := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0d0809")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.74, 0.66)
	env.ambient_light_energy = 0.78
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 1.6
	amb.environment = env
	mondo.add_child(amb)
	var sole := DirectionalLight3D.new()
	sole.light_energy = 0.55
	sole.light_color = Color(1.0, 0.93, 0.82)
	sole.rotation_degrees = Vector3(-62, -28, 0)
	sole.shadow_enabled = true
	sole.shadow_opacity = 0.5
	mondo.add_child(sole)
	# lampada sopra il tavolo, calda e morbida
	var lampada := OmniLight3D.new()
	lampada.position = Vector3(0, 6.0, 0)
	lampada.omni_range = 15.0
	lampada.light_energy = 0.75
	lampada.light_color = Color(1.0, 0.85, 0.62)
	mondo.add_child(lampada)
	cam = Camera3D.new()
	cam.fov = 40
	mondo.add_child(cam)
	_costruisci_tavolo()
	_carica_modelli()
	_camera()

func _mat(col: Color, rough := 0.85) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

func _costruisci_tavolo() -> void:
	# tavolo rotondo: panno verde con il bordo di legno
	var piano := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = RAGGIO
	cm.bottom_radius = RAGGIO
	cm.height = 0.12
	cm.radial_segments = 96
	piano.mesh = cm
	piano.material_override = _mat(Color("1e3b2b"), 0.95)
	piano.position.y = -0.06
	mondo.add_child(piano)
	var bordo := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = RAGGIO - 0.08
	tm.outer_radius = RAGGIO + 0.38
	tm.rings = 96
	bordo.mesh = tm
	bordo.material_override = _mat(Color("3b2416"), 0.55)
	bordo.position.y = -0.02
	mondo.add_child(bordo)
	var gamba := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = RAGGIO + 0.15
	gm.bottom_radius = RAGGIO - 0.4
	gm.height = 0.5
	gm.radial_segments = 96
	gamba.mesh = gm
	gamba.material_override = _mat(Color("2e1c12"), 0.6)
	gamba.position.y = -0.37
	mondo.add_child(gamba)
	var pav := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	pav.mesh = pm
	pav.material_override = _mat(Color("140d0c"), 1.0)
	pav.position.y = -1.2
	mondo.add_child(pav)
	# il Muro
	var muro := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(5.4, 2.3, 0.3)
	muro.mesh = mm
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = load("res://assets/img/tavolo/mattoni.webp")
	mt.uv1_triplanar = true
	mt.uv1_scale = Vector3(0.9, 0.9, 0.9)
	mt.roughness = 0.9
	muro.material_override = mt
	muro.position = Vector3(-0.3, 1.15, MURO_Z - 0.22)
	mondo.add_child(muro)
	# insegna Family Business sul muro
	var ins := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(2.2, 1.05)
	ins.mesh = qm
	var mi := StandardMaterial3D.new()
	mi.albedo_texture = load("res://assets/img/tavolo/insegna.webp")
	mi.roughness = 0.8
	ins.material_override = mi
	ins.position = Vector3(-0.3, 1.65, MURO_Z - 0.065)
	mondo.add_child(ins)
	var tit := Label3D.new()
	tit.text = "LISTA NERA"
	tit.font = load("res://assets/font/Limelight-Regular.ttf")
	tit.font_size = 64
	tit.pixel_size = 0.0055
	tit.modulate = Color("f0d38a")
	tit.outline_size = 10
	tit.outline_modulate = Color(0, 0, 0, 0.9)
	tit.rotation_degrees = Vector3(-90, 0, 0)
	tit.position = Vector3(-0.3, 0.01, MURO_Z + 2.85)
	mondo.add_child(tit)
	segni_lista = Node3D.new()
	mondo.add_child(segni_lista)
	# luce rossa sulla Lista durante la guerra
	luce_guerra = SpotLight3D.new()
	luce_guerra.position = Vector3(-0.3, 4.5, MURO_Z + 2.0)
	luce_guerra.rotation_degrees = Vector3(-75, 0, 0)
	luce_guerra.spot_range = 8.0
	luce_guerra.spot_angle = 32.0
	luce_guerra.light_color = Color(1.0, 0.25, 0.18)
	luce_guerra.light_energy = 0.0
	mondo.add_child(luce_guerra)
	# vampa del mitra
	vampa = OmniLight3D.new()
	vampa.light_color = Color(1.0, 0.75, 0.35)
	vampa.omni_range = 2.6
	vampa.light_energy = 0.0
	mondo.add_child(vampa)
	vampa_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.1
	sm.height = 0.2
	vampa_mesh.mesh = sm
	var mv := StandardMaterial3D.new()
	mv.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mv.albedo_color = Color(1.0, 0.85, 0.4)
	vampa_mesh.material_override = mv
	vampa_mesh.visible = false
	mondo.add_child(vampa_mesh)

func _carica_modelli() -> void:
	for n in ["newyork", "murder", "capone", "rapinatori", "purple", "moran", "sicario"]:
		var p := "res://assets/modelli/%s.modello" % n
		if not FileAccess.file_exists(p):
			continue
		var doc := GLTFDocument.new()
		var st := GLTFState.new()
		if doc.append_from_buffer(FileAccess.get_file_as_bytes(p), "", st) == OK:
			var sc = doc.generate_scene(st)
			if sc:
				modelli[n] = sc
	_carica_sicario()
	modello_tomba = _glb("tomba")

func _glb(nome: String) -> Node3D:
	var p := "res://assets/modelli/%s.modello" % nome
	if not FileAccess.file_exists(p):
		return null
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_buffer(FileAccess.get_file_as_bytes(p), "", st) != OK:
		return null
	return doc.generate_scene(st)

func _carica_sicario() -> void:
	sicario = _glb("sicario_anim")
	if sicario == null:
		if modelli.has("sicario"):
			sicario = modelli["sicario"].duplicate()
			sicario.scale = Vector3.ONE * SCALA * 1.25
			sicario.visible = false
			mondo.add_child(sicario)
		return
	sicario.scale = Vector3.ONE * SCALA * 1.15 / SIC_ALTEZZA
	sicario.visible = false
	mondo.add_child(sicario)
	sic_anim = _trova_tipo(sicario, "AnimationPlayer")
	var sk: Skeleton3D = _trova_tipo(sicario, "Skeleton3D")
	if sic_anim:
		for n in ["raffica", "raffica_lunga", "mira"]:
			if sic_anim.has_animation(n):
				sic_anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	if sk:
		var mano := BoneAttachment3D.new()
		mano.bone_name = "mixamorig_RightHand"
		sk.add_child(mano)
		# presa calcolata sulla posa «mira» (tools/converti_sicario.gd): canna verso la mano sinistra
		var B := Basis(Vector3(-0.056839, -0.9952, -0.079665), Vector3(0.998214, -0.058117, 0.013816), Vector3(-0.018379, -0.078738, 0.996726))
		sic_mitra = _glb("ppsh")
		if sic_mitra:
			_schiarisci(sic_mitra)
			sic_mitra.transform = _presa(B, Vector3(0.056065, 0.184355, 0.006689), Vector3(0.13, -0.05, 0), ARMA_X)
			mano.add_child(sic_mitra)
			sic_bocca_mitra = Marker3D.new()
			sic_bocca_mitra.position = Vector3(-0.43, 0.03, 0)
			sic_mitra.add_child(sic_bocca_mitra)
		sic_pistola = _glb("m1911")
		if sic_pistola:
			_schiarisci(sic_pistola)
			sic_pistola.transform = _presa(B, Vector3(0.037397, 0.120539, 0.001304), Vector3(0.065, -0.035, 0), ARMA_X * 1.5)
			mano.add_child(sic_pistola)
			sic_bocca_pistola = Marker3D.new()
			sic_bocca_pistola.position = Vector3(-0.11, 0.035, 0)
			sic_pistola.add_child(sic_bocca_pistola)

## arma ingrandita di k tenendo fermo il punto dell'impugnatura nella mano
func _presa(B: Basis, origine: Vector3, impugnatura: Vector3, k: float) -> Transform3D:
	var punto := origine + B * impugnatura
	var Bk := B.scaled(Vector3.ONE * k)
	return Transform3D(Bk, punto - Bk * impugnatura)

func _schiarisci(n: Node) -> void:
	if n is MeshInstance3D:
		var mt = n.mesh.surface_get_material(0)
		if mt is StandardMaterial3D:
			var c: StandardMaterial3D = mt.duplicate()
			c.metallic = 0.0
			c.roughness = 0.55
			c.albedo_color = Color(1.35, 1.3, 1.25)
			n.material_override = c
	for c2 in n.get_children():
		_schiarisci(c2)

func _trova_tipo(n: Node, t: String) -> Node:
	if n.is_class(t):
		return n
	for c in n.get_children():
		var x := _trova_tipo(c, t)
		if x:
			return x
	return null

func _nuova_mini(f: int) -> Node3D:
	var n := Node3D.new()
	var nome: String = Dati.FAMIGLIE[f]["modello"]
	if modelli.has(nome):
		var m: Node3D = modelli[nome].duplicate()
		m.scale = Vector3.ONE * SCALA
		n.add_child(m)
	else:
		var c := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.2
		cm.height = SCALA
		c.mesh = cm
		c.position.y = SCALA / 2
		c.material_override = _mat(Dati.FAMIGLIE[f]["colore"])
		n.add_child(c)
	# basetta del colore della famiglia
	var b := MeshInstance3D.new()
	var cy := CylinderMesh.new()
	cy.top_radius = 0.24
	cy.bottom_radius = 0.27
	cy.height = 0.05
	b.mesh = cy
	b.material_override = _mat(Dati.FAMIGLIE[f]["colore"], 0.5)
	b.position.y = 0.025
	n.add_child(b)
	return n

# ---------------------------------------------------------------- disposizione
## posti delle famiglie attorno al tavolo (il Muro è a nord)
func _posto_famiglia(g: int, n: int) -> Transform3D:
	var angoli := []
	match n:
		2: angoli = [200.0, 340.0]
		3: angoli = [170.0, 270.0, 10.0]
		4: angoli = [165.0, 230.0, 310.0, 15.0]
		5: angoli = [160.0, 210.0, 270.0, 330.0, 20.0]
		_: angoli = [158.0, 200.0, 245.0, 295.0, 340.0, 22.0]
	var a := deg_to_rad(float(angoli[g % angoli.size()]))
	var p := Vector3(cos(a) * 4.45, 0, -sin(a) * 4.45 + 0.6)
	var t := Transform3D()
	t.origin = p
	# la famiglia guarda verso il centro del tavolo
	var verso := (Vector3(0, 0, 0.2) - p).normalized()
	t.basis = Basis.looking_at(-verso, Vector3.UP)
	return t

func _pos_lista(i: int) -> Vector3:
	var r := i / PER_RIGA
	var c := i % PER_RIGA
	return Vector3(-0.3 - (PER_RIGA - 1) * PASSO_LISTA / 2.0 + c * PASSO_LISTA, 0, MURO_Z + 0.5 + r * 0.82)

func _pos_fossa(k: int) -> Vector3:
	# sdraiati in file di 3 (lunghi 0,42), a strati
	var c := k % 2
	var r := (k / 2) % 4
	var s := k / 8
	return FOSSA + Vector3(-0.72 + c * 1.44, 0.14 + s * 0.18, -0.72 + r * 0.48)

func imposta(stato: Dictionary, forza := false) -> void:
	S = stato
	if mondo == null or S.is_empty():
		return
	var chiave := ""
	for g in S["gioc"]:
		chiave += str(g["fam"]) + ","
	if chiave != _chiave or forza:
		_chiave = chiave
		_ricostruisci()
	else:
		_aggiorna()

func _ricostruisci() -> void:
	for id in mini:
		mini[id].queue_free()
	for g in basi:
		basi[g].queue_free()
	for e in etichette:
		e.queue_free()
	etichette = []
	for id in tombe:
		tombe[id].queue_free()
	tombe = {}
	mini = {}
	pos_casa = {}
	basi = {}
	anelli = {}
	stato_vis = {}
	coda = []
	anim_cur = {}
	morti_n = 0
	var n := int(S["n"])
	for g in n:
		var f := int(S["gioc"][g]["fam"])
		var t := _posto_famiglia(g, n)
		var base := Node3D.new()
		base.transform = t
		mondo.add_child(base)
		basi[g] = base
		var tappeto := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.25, 0.02, 1.95)
		tappeto.mesh = bm
		var col: Color = Dati.FAMIGLIE[f]["colore"]
		tappeto.material_override = _mat(col.darkened(0.55), 0.9)
		tappeto.position = Vector3(0, 0.01, -0.05)
		base.add_child(tappeto)
		var anello := MeshInstance3D.new()
		var am := BoxMesh.new()
		am.size = Vector3(2.4, 0.012, 2.1)
		anello.mesh = am
		var ma := StandardMaterial3D.new()
		ma.albedo_color = Color("f0d38a")
		ma.emission_enabled = true
		ma.emission = Color("f0d38a")
		ma.emission_energy_multiplier = 0.6
		anello.material_override = ma
		anello.position = Vector3(0, 0.004, -0.05)
		anello.visible = false
		base.add_child(anello)
		anelli[g] = anello
		_scritte_famiglia(g, f, t, col)
		for k in 9:
			var id := f * 9 + k
			var loc := Vector3(-0.7 + (k % 3) * 0.7, 0.02, -0.68 + (k / 3) * 0.6)
			pos_casa[id] = t * loc
			var m := _nuova_mini(f)
			m.position = pos_casa[id]
			m.rotation.y = t.basis.get_euler().y
			mondo.add_child(m)
			mini[id] = m
			stato_vis[id] = 0
	_aggiorna(true)

func _aggiorna(subito := false) -> void:
	var lista: Array = S["lista"]
	# morti nuovi (in ordine: prima quelli contro il Muro)
	var nuovi_morti := []
	for id in mini:
		if int(S["maf"][id]) == 2 and int(stato_vis[id]) != 2:
			nuovi_morti.append(id)
	for id in mini:
		var s := int(S["maf"][id])
		if s != 2:
			stato_vis[id] = s
	for id in nuovi_morti:
		var era_libero := int(stato_vis[id]) == 0
		stato_vis[id] = 2
		if subito:
			_metti_in_fossa(id, true)
		else:
			# chi muore fuori dalla Lista (Esecuzione) prende un colpo di pistola; contro il Muro, il mitra
			coda.append({"t": "spara", "id": id, "pistola": era_libero})
	luce_guerra.light_energy = 0.9 * int(S["guerra"])
	# prima si muore (cade e scompare), poi la fila avanza: mentre c'è una sparatoria i vivi restano fermi
	if subito or veloce or (coda.is_empty() and anim_cur.is_empty()):
		_riposiziona(subito)
	else:
		riordina_dopo = true

## mette ogni mafioso vivo al suo posto: nella Lista nera o a casa
func _riposiziona(subito := false) -> void:
	riordina_dopo = false
	var lista: Array = S["lista"]
	for id in mini:
		var s := int(S["maf"][id])
		if s == 2:
			continue
		if s == 1:
			_muovi(id, _pos_lista(lista.find(id)), 0.0, subito)
		else:
			_muovi(id, pos_casa[id], _rot_casa(id), subito)
	_segni(lista.size())

## il nome della gang sul bordo esterno dell'area, lettera per lettera lungo la curva del tavolo;
## il nome del giocatore davanti all'area, parallelo al lato; il selfie (se c'è) in un cerchio davanti.
## Tutto steso sul tavolo e leggibile da chi siede da quella parte (in alto = verso il centro).
func _scritte_famiglia(g: int, f: int, t: Transform3D, col: Color) -> void:
	var font_gang: Font = load("res://assets/font/Limelight-Regular.ttf")
	var testo: String = str(Dati.FAMIGLIE[f]["nome"]).to_upper()
	var p := t.origin
	var raggio := minf(Vector2(p.x, p.z).length() + 1.32, RAGGIO - 0.32)
	var th0 := atan2(-p.z, p.x)
	var passo_l := 0.27
	var dth := passo_l / raggio
	var n := testo.length()
	for k in n:
		var c := testo[k]
		if c == " ":
			continue
		var th := th0 + (float(k) - (n - 1) / 2.0) * dth
		var l := _lettera_piatta(c, font_gang, 0.0052, 64, col.lightened(0.3))
		var dentro := Vector3(-cos(th), 0, sin(th))          # verso il centro del tavolo
		var destra := Vector3(-sin(th), 0, -cos(th))         # verso di lettura per chi siede fuori
		l.transform = Transform3D(Basis(destra, dentro, Vector3.UP), Vector3(cos(th) * raggio, 0.012, -sin(th) * raggio))
		mondo.add_child(l)
		etichette.append(l)
	# nome del giocatore davanti all'area, parallelo al lato del quadrato
	var verso_c := t.basis.z.normalized()                    # la base guarda il centro con +Z
	var dx := verso_c.cross(Vector3.UP)
	var nome := _lettera_piatta(str(S["gioc"][g]["nome"]), load("res://assets/font/BarlowSemiCondensed-Bold.ttf"), 0.0055, 64, AVORIO_3D)
	nome.transform = Transform3D(Basis(dx, verso_c, Vector3.UP), t * Vector3(0, 0.012, 1.18))
	mondo.add_child(nome)
	etichette.append(nome)
	if foto.has(g):
		var disco := _disco_foto(foto[g], col)
		disco.transform = Transform3D(Basis(dx, Vector3.UP, -verso_c), t * Vector3(0, 0.02, 1.95))
		mondo.add_child(disco)
		etichette.append(disco)

const AVORIO_3D := Color(0.95, 0.92, 0.84)

func _lettera_piatta(testo: String, fnt: Font, px: float, dim: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = testo
	l.font = fnt
	l.font_size = dim
	l.pixel_size = px
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0, 0, 0, 0.85)
	return l

var foto := {}   # g -> Texture2D (selfie dal telefono)

## selfie in un cerchio con il bordo del colore della famiglia, steso davanti all'area
func _disco_foto(tex: Texture2D, col: Color) -> Node3D:
	var n := Node3D.new()
	var bordo := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.5
	cm.bottom_radius = 0.5
	cm.height = 0.03
	cm.radial_segments = 48
	bordo.mesh = cm
	bordo.material_override = _mat(col, 0.5)
	bordo.position.z = 0.0
	n.add_child(bordo)
	var viso := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.88, 0.88)
	viso.mesh = q
	var mt := StandardMaterial3D.new()
	mt.albedo_texture = tex
	mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mt.roughness = 0.9
	viso.material_override = mt
	# il quad guarda +Z: lo stendo verso l'alto (la cima della foto verso il centro del tavolo)
	viso.rotation_degrees = Vector3(-90, 0, 0)
	viso.position = Vector3(0, 0.017, 0)
	n.add_child(viso)
	return n

func imposta_foto(g: int, tex: Texture2D) -> void:
	foto[g] = tex
	if not S.is_empty():
		_ricostruisci()

func _rot_casa(id: int) -> float:
	var g := Regole.padrone(S, id)
	if g < 0 or not basi.has(g):
		return 0.0
	return basi[g].transform.basis.get_euler().y

func _muovi(id: int, dove: Vector3, rot_y: float, subito: bool) -> void:
	var m: Node3D = mini[id]
	if subito or veloce:
		m.position = dove
		m.rotation = Vector3(0, rot_y, 0)
		return
	if m.position.distance_to(dove) < 0.01:
		return
	if m.has_meta("tw"):
		var vt: Tween = m.get_meta("tw")
		if vt and vt.is_valid():
			vt.kill()
	var tw := m.create_tween()
	m.set_meta("tw", tw)
	var da := Vector3(m.position.x, dove.y, m.position.z)
	# dentro la Lista (la fila che avanza) scivolano sul tavolo; da casa al Muro e ritorno un saltino basso
	var salto := 0.0 if da.distance_to(dove) < PASSO_LISTA * 2.5 else 0.3
	var dur := 0.45 if salto == 0.0 else 0.7
	tw.tween_method(func(t: float):
		var p := da.lerp(dove, t)
		p.y = dove.y + sin(t * PI) * salto
		m.position = p, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.parallel().tween_property(m, "rotation:y", rot_y, dur)

func _segni(n: int) -> void:
	for c in segni_lista.get_children():
		c.queue_free()
	for i in maxi(n, 1):
		var l := Label3D.new()
		l.text = str(i + 1)
		l.font = load("res://assets/font/Limelight-Regular.ttf")
		l.font_size = 40
		l.pixel_size = 0.0065
		l.modulate = Color(1, 0.3, 0.25) if i < maxi(1, int(S["guerra"])) else Color(0.95, 0.88, 0.7, 0.75)
		l.outline_size = 6
		l.outline_modulate = Color(0, 0, 0, 0.8)
		l.rotation_degrees = Vector3(-90, 0, 0)
		l.position = _pos_lista(i) + Vector3(0, 0.012, 0.38)
		segni_lista.add_child(l)

## il morto sparisce e al suo posto, nella zona della famiglia, sorge una lapide
func _metti_in_fossa(id: int, subito: bool) -> void:
	var m: Node3D = mini[id]
	var t := _tomba(id)
	if subito or veloce:
		m.visible = false
		if t:
			t.position = pos_casa[id]
			t.scale = Vector3.ONE * ALTEZZA_TOMBA
		return
	var tw := m.create_tween()
	tw.tween_property(m, "scale", Vector3(1, 0.05, 1), 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		m.visible = false
		m.scale = Vector3.ONE)
	if t:
		t.position = pos_casa[id] - Vector3(0, ALTEZZA_TOMBA, 0)
		t.scale = Vector3.ONE * ALTEZZA_TOMBA
		var tt := t.create_tween()
		tt.tween_interval(0.35)
		tt.tween_property(t, "position", pos_casa[id], 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func _tomba(id: int) -> Node3D:
	if tombe.has(id):
		return tombe[id]
	var t: Node3D
	if modello_tomba:
		t = modello_tomba.duplicate()
	else:
		t = Node3D.new()
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.7, 1.0, 0.2)
		b.mesh = bm
		b.position.y = 0.5
		b.material_override = _mat(Color(0.5, 0.5, 0.5))
		t.add_child(b)
	t.rotation.y = _rot_casa(id)
	mondo.add_child(t)
	tombe[id] = t
	return t

# ---------------------------------------------------------------- sparatoria
func _process(d: float) -> void:
	if anim_cur.is_empty():
		if coda.is_empty():
			return
		anim_cur = coda.pop_front()
		anim_t = 0.0
		_inizia_sparo(anim_cur)
	anim_t += d * (2.5 if veloce else 1.0)
	if sic_anim and veloce:
		sic_anim.speed_scale = 2.5
	var id := int(anim_cur["id"])
	var m: Node3D = mini[id]
	var pistola: bool = anim_cur.get("pistola", false)
	# fuoco: raffica di vampe (mitra) o un colpo solo (pistola), dalla bocca dell'arma
	var bocca: Marker3D = sic_bocca_pistola if pistola else sic_bocca_mitra
	if bocca and sicario and sicario.visible:
		vampa.global_position = bocca.global_position
		vampa_mesh.global_position = bocca.global_position
	var on := false
	if pistola:
		on = anim_t > 0.42 and anim_t < 0.5
	elif anim_t > 0.32 and anim_t < 0.95:
		on = int(anim_t * 24.0) % 2 == 0
	vampa.light_energy = 1.3 if on else 0.0
	vampa_mesh.visible = on
	if sic_anim and anim_t > 0.32 and not anim_cur.has("fuoco"):
		anim_cur["fuoco"] = true
		sic_anim.play("raffica", 0.12)
		if pistola:
			sic_anim.speed_scale = 0.6
		suono.emit("sparo" if pistola else "raffica")
	if sic_anim and anim_t > (0.62 if pistola else 0.98) and anim_cur.has("fuoco") and not anim_cur.has("fine_fuoco"):
		anim_cur["fine_fuoco"] = true
		sic_anim.speed_scale = 1.0
		sic_anim.play("mira", 0.2)
	# la vittima: colpita sobbalza all'indietro, poi crolla in avanti, sulla faccia
	var colpo := 0.45
	if anim_t > colpo and anim_t <= colpo + 0.15:
		var k := (anim_t - colpo) / 0.15
		m.rotation.x = lerpf(0.0, -0.22, ease(k, 0.5))
	elif anim_t > colpo + 0.15 and anim_t <= colpo + 0.75:
		var k := (anim_t - colpo - 0.15) / 0.6
		m.rotation.x = lerpf(-0.22, PI / 2 * 0.97, ease(k, 2.4))
	elif anim_t > colpo + 0.75 and anim_t <= colpo + 0.9:
		var k := (anim_t - colpo - 0.75) / 0.15
		m.rotation.x = PI / 2 * 0.97 - sin(k * PI) * 0.06
	if anim_t > 1.65:
		anim_cur = {}
		_metti_in_fossa(id, false)
		if coda.is_empty():
			# il morto sparisce in mezzo secondo: solo dopo la fila avanza
			var tw := create_tween()
			tw.tween_interval(0.15)
			tw.tween_callback(func(): if coda.is_empty() and anim_cur.is_empty() and sicario: sicario.visible = false)
			tw.tween_interval(0.4)
			tw.tween_callback(func(): if coda.is_empty() and anim_cur.is_empty() and riordina_dopo: _riposiziona())

func _inizia_sparo(a: Dictionary) -> void:
	var id := int(a["id"])
	var m: Node3D = mini[id]
	var dove := m.position
	var pistola: bool = a.get("pistola", false)
	# il sicario si mette davanti alla vittima, verso il centro del tavolo
	var dir := (Vector3(0, 0, 0.6) - dove)
	dir.y = 0
	if dir.length() < 0.2:
		dir = Vector3(0, 0, 1)
	dir = dir.normalized()
	var p := dove + dir * (3.1 if pistola else 3.3)
	if sicario:
		sicario.visible = true
		sicario.position = p
		# guarda verso la vittima (il modello guarda verso +Z); il mitra punta un po' a destra del davanti
		var verso := dove - p
		sicario.rotation = Vector3(0, atan2(verso.x, verso.z) - SIC_YAW, 0)
		if sic_mitra:
			sic_mitra.visible = not pistola
		if sic_pistola:
			sic_pistola.visible = pistola
		if sic_anim:
			sic_anim.speed_scale = 1.0
			sic_anim.play("mira", 0.0)
	# la vittima guarda il sicario
	m.look_at(Vector3(p.x, m.position.y, p.z), Vector3.UP)
	m.rotate_object_local(Vector3.UP, PI)
	if sicario == null or sic_bocca_mitra == null:
		var b := p + Vector3(0, SCALA * 0.62, 0) - dir * 0.4
		vampa.position = b
		vampa_mesh.position = b
		suono.emit("raffica")

func occupato() -> bool:
	return not coda.is_empty() or not anim_cur.is_empty() or riordina_dopo

func evidenzia_famiglie(gs: Array) -> void:
	for g in anelli:
		anelli[g].visible = gs.has(g)

# ---------------------------------------------------------------- camera e input
func adatta() -> void:
	bersaglio = Vector3(0, 0, 0.9)
	yaw = 0.0
	pitch = deg_to_rad(50.0)
	var asp := size.x / maxf(size.y, 1.0)
	# tutto il tavolo (largo 12,4) dentro l'inquadratura, qualunque sia la forma della vista
	var mezzo_h := atan(tan(deg_to_rad(cam.fov / 2.0)) * asp)
	dist = maxf(4.6 / tan(deg_to_rad(cam.fov / 2.0)), 7.4 / tan(mezzo_h))
	_camera()

func _camera() -> void:
	if cam == null:
		return
	pitch = clampf(pitch, deg_to_rad(15), deg_to_rad(88))
	dist = clampf(dist, 2.5, 22.0)
	var dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	cam.position = bersaglio + dir * dist
	cam.look_at(bersaglio, Vector3.UP)

func _sposta(rel: Vector2) -> void:
	var k := dist * 0.0016
	var dx := Vector3(cos(yaw), 0, -sin(yaw))
	var dz := Vector3(sin(yaw), 0, cos(yaw))
	bersaglio += (-dx * rel.x - dz * rel.y) * k
	bersaglio.x = clampf(bersaglio.x, -7, 7)
	bersaglio.z = clampf(bersaglio.z, -5, 5)

## mafioso (o famiglia) più vicino al punto toccato
func _tocca(p: Vector2) -> void:
	var meglio := -1
	var dm := 38.0 * (vp.size.x / maxf(size.x, 1.0))
	var q := p * (Vector2(vp.size) / size)
	for id in mini:
		var m: Node3D = mini[id]
		if not m.visible or int(S["maf"][id]) == 2:
			continue
		var c := m.position + Vector3(0, SCALA * 0.5, 0)
		if cam.is_position_behind(c):
			continue
		var sp := cam.unproject_position(c)
		var dd := sp.distance_to(q)
		if dd < dm:
			dm = dd
			meglio = id
	if meglio >= 0:
		mafioso_toccato.emit(meglio)
		if int(S["maf"][meglio]) == 0:
			famiglia_toccata.emit(Regole.padrone(S, meglio))
		return
	for g in basi:
		var sp := cam.unproject_position(basi[g].position)
		if sp.distance_to(q) < 90.0:
			famiglia_toccata.emit(g)
			return

func _gui_input(e: InputEvent) -> void:
	var g := tocco.evento(e)
	if not g.is_empty():
		if g["zoom"] != 1.0:
			dist /= g["zoom"]
		if g["ruota"] != 0.0:
			yaw += g["ruota"]
		if g["dita"] >= 2:
			pitch += g["inclina"] * 0.006
		elif g["sposta"] != Vector2.ZERO:
			_sposta(g["sposta"])
		if g["clic"]:
			_tocca(g["centro"])
		_camera()
		accept_event()
		return
	if ToccoMappa.mouse_finto(e) or tocco.attivo():
		return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed:
			dist /= 1.1
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed:
			dist *= 1.1
		elif e.button_index == MOUSE_BUTTON_LEFT:
			if e.pressed:
				_trascina = true
				_premuto = e.position
				_mosso = false
			else:
				_trascina = false
				if not _mosso:
					_tocca(e.position)
		elif e.button_index == MOUSE_BUTTON_RIGHT:
			_ruota = e.pressed
		_camera()
		accept_event()
	elif e is InputEventMouseMotion:
		if _trascina:
			if e.position.distance_to(_premuto) > 8.0:
				_mosso = true
			if _mosso:
				_sposta(e.relative)
		elif _ruota:
			yaw -= e.relative.x * 0.006
			pitch += e.relative.y * 0.005
		_camera()
	elif e is InputEventMagnifyGesture:
		dist /= e.factor
		_camera()
