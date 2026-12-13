extends SceneTree
## Sicario animato: il personaggio Meshy (rig Mixamo) con le animazioni di Ambush ritargettate
## (rotazioni globali rispetto alla posa di riposo) + armi alleggerite.
func _init():
	DirAccess.make_dir_recursive_absolute("res://out")
	var kr: Node3D = load("res://m/killer.fbx").instantiate()
	var ksk: Skeleton3D = _trova(kr, "Skeleton3D")
	var kap: AnimationPlayer = _trova(kr, "AnimationPlayer")
	var lib: AnimationLibrary = kap.get_animation_library("")
	var path_sk := str(kap.get_node(kap.root_node).get_path_to(ksk))
	print("path skeleton ", path_sk)
	for coppia in [["a_firing", "raffica"], ["a_fire", "sparo"], ["a_aim", "mira"], ["a_firing_s", "raffica_lunga"]]:
		var A := _ritarget(coppia[0], ksk, path_sk)
		lib.add_animation(coppia[1], A)
		print("aggiunta ", coppia[1], " ", A.length, "s tracce ", A.get_track_count())
	# la caduta originale si chiama "caduta"
	var orig = lib.get_animation("Shot_and_Fall_Forward")
	lib.rename_animation("Shot_and_Fall_Forward", "caduta")
	# texture più leggera
	var mi: MeshInstance3D = _trova(kr, "MeshInstance3D")
	var mat: StandardMaterial3D = mi.mesh.surface_get_material(0).duplicate()
	var img: Image = mat.albedo_texture.get_image()
	if img.is_compressed(): img.decompress()
	img.convert(Image.FORMAT_RGB8)
	img.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
	mat.albedo_texture = ImageTexture.create_from_image(img)
	mat.normal_enabled = false
	mat.roughness = 0.8
	mat.metallic = 0.0
	mi.mesh.surface_set_material(0, mat)
	mi.set_surface_override_material(0, null)
	_salva(kr, "res://out/sicario.glb")
	_arma("ppsh", 0.84, 3000)
	_arma("m1911", 0.22, 1500)
	quit()

func _salva(n: Node, p: String) -> void:
	_owner(n, n)
	var doc := GLTFDocument.new(); doc.image_format = "JPEG"; doc.lossy_quality = 0.82
	var st := GLTFState.new()
	var e = doc.append_from_scene(n, st)
	var e2 = doc.write_to_filesystem(st, ProjectSettings.globalize_path(p))
	print("salvato ", p, " ", e, " ", e2, " ", FileAccess.get_file_as_bytes(p).size())

func _owner(n, r):
	for c in n.get_children():
		c.owner = r
		_owner(c, r)

func _ritarget(src: String, ksk: Skeleton3D, path_sk: String) -> Animation:
	var sr: Node3D = load("res://m/%s.fbx" % src).instantiate()
	var ssk: Skeleton3D = _trova(sr, "Skeleton3D")
	var sap: AnimationPlayer = _trova(sr, "AnimationPlayer")
	var SA: Animation = sap.get_animation(sap.get_animation_list()[0])
	# tracce di rotazione della sorgente per nome d'osso
	var tr := {}
	for t in SA.get_track_count():
		if SA.track_get_type(t) == Animation.TYPE_ROTATION_3D:
			tr[str(SA.track_get_path(t)).get_slice(":", 1)] = t
	var srest := _glob_rest(ssk)
	var krest := _glob_rest(ksk)
	# «correttore di posa»: il rig Meshy è in posa ad A, quello di Mixamo a T. Ogni osso del bersaglio viene
	# ruotato (nella posa di riposo) per avere la stessa direzione dell'osso della sorgente verso il figlio.
	for j in ksk.get_bone_count():
		var i := ssk.find_bone(ksk.get_bone_name(j))
		if i < 0:
			continue
		var figlio := -1
		for c in ksk.get_bone_children(j):
			if ssk.find_bone(ksk.get_bone_name(c)) >= 0:
				figlio = c
				break
		if figlio < 0:
			continue
		var fs := ssk.find_bone(ksk.get_bone_name(figlio))
		var dt := ksk.get_bone_global_rest(figlio).origin - ksk.get_bone_global_rest(j).origin
		var ds := ssk.get_bone_global_rest(fs).origin - ssk.get_bone_global_rest(i).origin
		if dt.length() < 1e-6 or ds.length() < 1e-9:
			continue
		krest[j] = (Quaternion(dt.normalized(), ds.normalized()) * krest[j]).normalized()
	var A := Animation.new()
	A.length = SA.length
	A.loop_mode = Animation.LOOP_LINEAR
	var tracce := {}
	for j in ksk.get_bone_count():
		var t := A.add_track(Animation.TYPE_ROTATION_3D)
		A.track_set_path(t, "%s:%s" % [path_sk, ksk.get_bone_name(j)])
		tracce[j] = t
	var passo := 1.0 / 30.0
	var tt := 0.0
	while tt <= SA.length + 0.0001:
		# globali della sorgente
		var gs := {}
		for i in ssk.get_bone_count():
			var nm := ssk.get_bone_name(i)
			var q: Quaternion = SA.rotation_track_interpolate(tr[nm], tt) if tr.has(nm) else ssk.get_bone_rest(i).basis.get_rotation_quaternion()
			var p := ssk.get_bone_parent(i)
			gs[i] = (gs[p] * q) if p >= 0 else q
		var gt := {}
		for j in ksk.get_bone_count():
			var nm := ksk.get_bone_name(j)
			var i := ssk.find_bone(nm)
			var p := ksk.get_bone_parent(j)
			var g: Quaternion
			if i >= 0:
				var d: Quaternion = gs[i] * srest[i].inverse()
				g = d * krest[j]
			else:
				g = ((gt[p] if p >= 0 else Quaternion()) * ksk.get_bone_rest(j).basis.get_rotation_quaternion())
			gt[j] = g
			var loc: Quaternion = ((gt[p].inverse() * g) if p >= 0 else g).normalized()
			A.rotation_track_insert_key(tracce[j], tt, loc)
		tt += passo
	return A

func _glob_rest(sk: Skeleton3D) -> Dictionary:
	var r := {}
	for i in sk.get_bone_count():
		var q := sk.get_bone_rest(i).basis.get_rotation_quaternion()
		var p := sk.get_bone_parent(i)
		r[i] = (r[p] * q) if p >= 0 else q
	return r

func _arma(n: String, lung: float, target: int) -> void:
	var r: Node3D = load("res://m/%s.fbx" % n).instantiate()
	var mi: MeshInstance3D = _trova(r, "MeshInstance3D")
	var xf := Transform3D()
	var x: Node = mi
	while x is Node3D:
		xf = x.transform * xf
		x = x.get_parent()
	var a = mi.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uu: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for k in v.size():
		v[k] = xf * v[k]
		nn[k] = (xf.basis * nn[k]).normalized()
	var lo := Vector3(1e9, 1e9, 1e9); var hi := -lo
	for p in v: lo = lo.min(p); hi = hi.max(p)
	var c := (lo + hi) / 2.0
	var s := lung / (hi - lo).x
	for k in v.size(): v[k] = (v[k] - c) * s
	var im := ImporterMesh.new()
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nn; arr[Mesh.ARRAY_TEX_UV] = uu; arr[Mesh.ARRAY_INDEX] = idx
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(25.0, 60.0, [])
	var best := idx; var bt := idx.size() / 3
	for l in im.get_surface_lod_count(0):
		var li := im.get_surface_lod_indices(0, l)
		if li.size() / 3 >= target * 0.6 and li.size() / 3 < bt:
			best = li; bt = li.size() / 3
	var mp := {}
	var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var u2 := PackedVector2Array(); var i2 := PackedInt32Array()
	for k in best:
		if not mp.has(k):
			mp[k] = v2.size(); v2.append(v[k]); n2.append(nn[k]); u2.append(uu[k])
		i2.append(mp[k])
	var arr2 := []; arr2.resize(Mesh.ARRAY_MAX)
	arr2[Mesh.ARRAY_VERTEX] = v2; arr2[Mesh.ARRAY_NORMAL] = n2; arr2[Mesh.ARRAY_TEX_UV] = u2; arr2[Mesh.ARRAY_INDEX] = i2
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
	var img := Image.load_from_file(ProjectSettings.globalize_path("res://m/%s.png" % n))
	img.convert(Image.FORMAT_RGB8)
	img.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	var mat := StandardMaterial3D.new(); mat.albedo_texture = ImageTexture.create_from_image(img); mat.roughness = 0.5; mat.metallic = 0.4
	am.surface_set_material(0, mat)
	var out := MeshInstance3D.new(); out.mesh = am; out.name = n
	var nod := Node3D.new(); nod.add_child(out)
	print(n, " tri ", idx.size() / 3, " -> ", bt, " dim ", (hi - lo) * s)
	_salva(nod, "res://out/%s.glb" % n)

func _trova(n, t):
	if n.is_class(t): return n
	for c in n.get_children():
		var x = _trova(c, t)
		if x: return x
	return null
