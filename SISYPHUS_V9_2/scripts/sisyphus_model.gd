extends RefCounted

# V15.62 — Sisyphe sur un vrai corps animé : le mannequin CC0 de l'Universal
# Animation Library (Quaternius), habillé et animé par scripts/sisyphus_rig.gd.
# Les anciens pivots restent, invisibles, avec les mêmes noms : main.gd,
# push_feedback.gd et forge.gd les animent toujours, et sisyphus_rig.gd les
# recale sur les os à chaque image (gantelets, jambières et écharpe suivent).
# Hiérarchie :
#   sisyphus (SisyphusRig, pieds au sol, regarde vers -Z)
#     ├─ Body (mannequin animé, tourné de 180°)
#     ├─ sisyphus_left_leg / sisyphus_right_leg (pivots de hanche) → Knee
#     └─ sisyphus_body (bassin) → BodyCompensation
#          ├─ sisyphus_sash, sisyphus_sash_tail (pivots vides depuis la V16.04)
#          ├─ sisyphus_left_arm / sisyphus_right_arm (épaules) → Elbow
#          └─ HeadAnchor (pas de tête de push_feedback.gd, reporté sur le cou)

const SisyphusRig = preload("res://scripts/sisyphus_rig.gd")

static func build(host: Node3D) -> void:
	var root: Node3D = SisyphusRig.new()
	host.add_child(root)
	host.sisyphus = root

	for side in [-1.0, 1.0]:
		var hip := MeshInstance3D.new()
		hip.name = "LeftHip" if side < 0.0 else "RightHip"
		hip.position = Vector3(side * 0.09, 0.97, 0.0)
		root.add_child(hip)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -0.42, 0.0)
		hip.add_child(knee)
		if side < 0.0:
			host.sisyphus_left_leg = hip
		else:
			host.sisyphus_right_leg = hip

	var body := MeshInstance3D.new()
	body.name = "Torso"
	body.position = Vector3(0.0, 0.97, 0.0)
	body.scale = Vector3(0.9, 1.0, 0.82)
	root.add_child(body)
	host.sisyphus_body = body
	var comp := Node3D.new()
	comp.name = "BodyCompensation"
	comp.scale = Vector3(1.0 / 0.9, 1.0, 1.0 / 0.82)
	body.add_child(comp)
	# V16.04 : l'écharpe est taillée avec les vêtements (sisyphus_rig.gd) ; ses anciens
	# pivots restent, vides, car main.gd les anime toujours.
	var sash := MeshInstance3D.new()
	sash.name = "SashKnot"
	comp.add_child(sash)
	host.sisyphus_sash = sash
	var tail := MeshInstance3D.new()
	tail.name = "SashTail"
	comp.add_child(tail)
	host.sisyphus_sash_tail = tail

	for side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		shoulder.name = "LeftShoulder" if side < 0.0 else "RightShoulder"
		shoulder.position = Vector3(side * 0.2, 0.5, 0.0)
		comp.add_child(shoulder)
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, 0.0, -0.28)
		shoulder.add_child(elbow)
		if side < 0.0:
			host.sisyphus_left_arm = shoulder
		else:
			host.sisyphus_right_arm = shoulder

	var anchor := Node3D.new()
	anchor.name = "HeadAnchor"
	anchor.position = Vector3(0.0, 0.6, 0.0)
	comp.add_child(anchor)
	root.setup(host)
