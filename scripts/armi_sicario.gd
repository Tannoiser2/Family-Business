extends SkeletonModifier3D
## Mette le armi in mano al sicario dopo ogni fotogramma dell'animazione.
## riposo: il mitra va dalla mano destra verso la sinistra (Rifle Idle);
## mitra (mira a due mani) e pistola: la canna prosegue l'avambraccio destro.
var mitra: Node3D
var pistola: Node3D
var modo := "riposo"
var scala_mitra := 1.0
var scala_pistola := 1.0
const PRESA_MITRA := Vector3(0.13, -0.05, 0)
const PRESA_PISTOLA := Vector3(0.065, -0.035, 0)

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null:
		return
	var g := func(n: String) -> Vector3:
		return sk.global_transform * sk.get_bone_global_pose(sk.find_bone(n)).origin
	var mano: Vector3 = g.call("mixamorig_RightHand")
	var gomito: Vector3 = g.call("mixamorig_RightForeArm")
	var sinistra: Vector3 = g.call("mixamorig_LeftHand")
	var spalla: Vector3 = g.call("mixamorig_RightArm")
	var avambraccio := (mano - gomito).normalized()
	# la linea di mira: dalla spalla alla mano (con il braccio teso è quella giusta)
	var mira := (mano - spalla).normalized()
	# la presa è nel palmo, un po' oltre il polso
	var palmo := mano + avambraccio * (mano - gomito).length() * 0.28
	if mitra and mitra.visible:
		var dir := (sinistra - palmo).normalized() if modo == "riposo" else mira
		if modo == "riposo" and (sinistra - palmo).length() < 0.02 * sk.global_basis.get_scale().x:
			dir = avambraccio
		_metti(mitra, palmo, dir, scala_mitra, PRESA_MITRA)
	if pistola and pistola.visible:
		_metti(pistola, palmo, mira.lerp(avambraccio, 0.3).normalized(), scala_pistola, PRESA_PISTOLA)

func _metti(arma: Node3D, presa: Vector3, dir: Vector3, s: float, imp: Vector3) -> void:
	var x := -dir.normalized()          # nel modello la canna va verso -X
	var su := Vector3.UP - x * Vector3.UP.dot(x)
	if su.length() < 0.01:
		su = Vector3.FORWARD
	su = su.normalized()
	var B := Basis(x, su, x.cross(su)).scaled(Vector3.ONE * s)
	arma.global_transform = Transform3D(B, presa - B * imp)
