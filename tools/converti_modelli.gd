extends SceneTree
# converte gli FBX in GLB leggeri: un solo mesh, LOD ridotto, altezza 1, piedi a y=0, texture 1024 JPEG
func _init():
	var args = OS.get_cmdline_user_args()
	var target = int(args[0]) if args.size() > 0 else 12000
	var tex = int(args[1]) if args.size() > 1 else 1024
	DirAccess.make_dir_recursive_absolute("res://out")
	for n in DirAccess.get_directories_at("res://m"):
		var sc = load("res://m/%s/model.fbx" % n)
		if sc == null:
			print("NO ", n); continue
		var root = sc.instantiate()
		var mis = []
		_trova(root, mis)
		var st_arr = []
		var tris = 0
		var verts := PackedVector3Array(); var norms := PackedVector3Array(); var uvs := PackedVector2Array(); var idx := PackedInt32Array()
		for mi in mis:
			var xf = _xf(mi)
			var mesh: Mesh = mi.mesh
			for s in mesh.get_surface_count():
				var a = mesh.surface_get_arrays(s)
				var base = verts.size()
				var v = a[Mesh.ARRAY_VERTEX]; var nn = a[Mesh.ARRAY_NORMAL]; var uu = a[Mesh.ARRAY_TEX_UV]
				for k in v.size():
					verts.append(xf * v[k])
					norms.append((xf.basis * nn[k]).normalized() if nn != null and nn.size() > k else Vector3.UP)
					uvs.append(uu[k] if uu != null and uu.size() > k else Vector2())
				var ii = a[Mesh.ARRAY_INDEX]
				if ii == null:
					ii = PackedInt32Array(range(v.size()))
				for k in ii: idx.append(base + k)
		tris = idx.size() / 3
		# normalizza
		var lo = Vector3(1e9, 1e9, 1e9); var hi = -lo
		for p in verts: lo = lo.min(p); hi = hi.max(p)
		var h = hi.y - lo.y
		var c = Vector3((lo.x + hi.x) / 2, lo.y, (lo.z + hi.z) / 2)
		for k in verts.size(): verts[k] = (verts[k] - c) / h
		var im = ImporterMesh.new()
		var arr = []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_INDEX] = idx
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		im.generate_lods(25.0, 60.0, [])
		var best = idx; var bt = tris
		for l in im.get_surface_lod_count(0):
			var li = im.get_surface_lod_indices(0, l)
			var t = li.size() / 3
			if t >= target * 0.7 and t < bt:
				best = li; bt = t
		# tiene solo i vertici usati dal LOD scelto
		var mappa = {}
		var v2 := PackedVector3Array(); var n2 := PackedVector3Array(); var u2 := PackedVector2Array(); var i2 := PackedInt32Array()
		for k in best:
			if not mappa.has(k):
				mappa[k] = v2.size(); v2.append(verts[k]); n2.append(norms[k]); u2.append(uvs[k])
			i2.append(mappa[k])
		var arr2 = []; arr2.resize(Mesh.ARRAY_MAX)
		arr2[Mesh.ARRAY_VERTEX] = v2; arr2[Mesh.ARRAY_NORMAL] = n2; arr2[Mesh.ARRAY_TEX_UV] = u2; arr2[Mesh.ARRAY_INDEX] = i2
		var am = ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr2)
		var img = Image.load_from_file(ProjectSettings.globalize_path("res://m/%s/albedo_src.png" % n))
		img.convert(Image.FORMAT_RGB8)
		img.resize(tex, tex, Image.INTERPOLATE_LANCZOS)
		var mat = StandardMaterial3D.new()
		mat.albedo_texture = ImageTexture.create_from_image(img)
		mat.roughness = 0.8
		am.surface_set_material(0, mat)
		var out = MeshInstance3D.new(); out.mesh = am; out.name = n
		var nod = Node3D.new(); nod.add_child(out); out.owner = nod
		var doc = GLTFDocument.new(); doc.image_format = "JPEG"; doc.lossy_quality = 0.82
		var stt = GLTFState.new()
		doc.append_from_scene(nod, stt)
		doc.write_to_filesystem(stt, ProjectSettings.globalize_path("res://out/%s.glb" % n))
		print(n, " tris ", tris, " -> ", bt, " h=", h, " lods ", im.get_surface_lod_count(0))
	quit()

func _trova(n, l):
	if n is MeshInstance3D: l.append(n)
	for c in n.get_children(): _trova(c, l)

func _xf(n) -> Transform3D:
	var t = Transform3D()
	var x = n
	while x != null and x is Node3D:
		t = x.transform * t
		x = x.get_parent()
	return t
