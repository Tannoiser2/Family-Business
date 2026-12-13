extends SceneTree
## Alleggerisce i modelli già convertiti (.modello = GLB): riduce i triangoli tenendo forma e texture.
## Funziona anche sul sicario animato (porta con sé ossa e pesi).
## godot --headless --path . --script res://tools/riduci_modelli.gd -- nome:triangoli[:texture] ...
func _init():
	for arg in OS.get_cmdline_user_args():
		var p := arg.split(":")
		_riduci(p[0], int(p[1]), int(p[2]) if p.size() > 2 else 0)
	quit()

func _riduci(nome: String, target: int, tex: int) -> void:
	var file := "res://assets/modelli/%s.modello" % nome
	var doc := GLTFDocument.new(); var st := GLTFState.new()
	doc.append_from_buffer(FileAccess.get_file_as_bytes(file), "", st)
	var r: Node = doc.generate_scene(st)
	var prima := 0; var dopo := 0
	for mi in r.find_children("*", "MeshInstance3D", true, false):
		var m: ArrayMesh = mi.mesh
		var nuova := ArrayMesh.new()
		for s in m.get_surface_count():
			var a: Array = m.surface_get_arrays(s)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			prima += idx.size() / 3
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(25.0, 60.0, [])
			var best := idx
			for l in im.get_surface_lod_count(0):
				var li := im.get_surface_lod_indices(0, l)
				if li.size() / 3 >= target * 0.7 and li.size() < best.size():
					best = li
			# tiene solo i vertici usati, con tutte le loro proprietà (normali, uv, ossa, pesi)
			var mappa := {}
			var usati := PackedInt32Array()
			var i2 := PackedInt32Array()
			for k in best:
				if not mappa.has(k):
					mappa[k] = usati.size()
					usati.append(k)
				i2.append(mappa[k])
			var a2 := []; a2.resize(Mesh.ARRAY_MAX)
			var nv := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for t in Mesh.ARRAY_MAX:
				if t == Mesh.ARRAY_INDEX or a[t] == null:
					continue
				var src = a[t]
				var per: int = src.size() / nv
				var dst = src.duplicate()
				dst.resize(usati.size() * per)
				for j in usati.size():
					for q in per:
						dst[j * per + q] = src[usati[j] * per + q]
				a2[t] = dst
			a2[Mesh.ARRAY_INDEX] = i2
			dopo += i2.size() / 3
			var flags := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if a[Mesh.ARRAY_BONES] != null and (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() == nv * 8 else 0
			nuova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a2, [], {}, flags)
			var mat := m.surface_get_material(s)
			if mat is StandardMaterial3D and tex > 0 and mat.albedo_texture:
				var img: Image = mat.albedo_texture.get_image()
				if img.is_compressed(): img.decompress()
				if img.get_width() > tex:
					img.resize(tex, tex, Image.INTERPOLATE_LANCZOS)
					mat.albedo_texture = ImageTexture.create_from_image(img)
			nuova.surface_set_material(s, mat)
		mi.mesh = nuova
	var doc2 := GLTFDocument.new(); doc2.image_format = "JPEG"; doc2.lossy_quality = 0.85
	var st2 := GLTFState.new()
	_owner(r, r)
	doc2.append_from_scene(r, st2)
	var buf := doc2.generate_buffer(st2)
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_buffer(buf)
	f.close()
	print(nome, ": triangoli ", prima, " -> ", dopo, ", file ", buf.size())

func _owner(n, r):
	for c in n.get_children():
		c.owner = r
		_owner(c, r)
