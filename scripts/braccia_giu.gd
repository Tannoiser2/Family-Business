extends SkeletonModifier3D
## Sicario a riposo: dopo l'animazione porta le braccia lungo il corpo (il mitra pende dalla destra).
var attivo := false
var avanti := Vector3(0, 0, 1)   # direzioni nel mondo, aggiornate dal tavolo
var destra := Vector3(1, 0, 0)

func _process_modification() -> void:
	if not attivo:
		return
	var sk := get_skeleton()
	if sk == null:
		return
	for lato in [["Right", destra], ["Left", -destra]]:
		var fuori: Vector3 = lato[1]
		_punta(sk, "mixamorig_%sArm" % lato[0], "mixamorig_%sForeArm" % lato[0], Vector3.DOWN + fuori * 0.16 - avanti * 0.03)
		_punta(sk, "mixamorig_%sForeArm" % lato[0], "mixamorig_%sHand" % lato[0], Vector3.DOWN + fuori * 0.06 + avanti * 0.22)

func _punta(sk: Skeleton3D, osso: String, figlio: String, dir_mondo: Vector3) -> void:
	var i := sk.find_bone(osso)
	var j := sk.find_bone(figlio)
	if i < 0 or j < 0:
		return
	var gp := sk.get_bone_global_pose(i)
	var gc := sk.get_bone_global_pose(j)
	var ora := (gc.origin - gp.origin).normalized()
	var voglio := (sk.global_basis.inverse() * dir_mondo).normalized()
	if ora.length() < 0.5:
		return
	var q := Quaternion(ora, voglio)
	var nuova := Basis(q) * gp.basis.orthonormalized()
	var p := sk.get_bone_parent(i)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis()
	sk.set_bone_pose_rotation(i, (pb.inverse() * nuova).get_rotation_quaternion())
