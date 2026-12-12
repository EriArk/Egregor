# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
## Offline snapshots used by tools/avatar/fit_joint_weights.py.
const Presenter = preload("../avatar_presenter.gd")
const Motion = preload("../avatar_locomotion.gd")
const Behavior = preload("../avatar_behavior.gd")
const CLIPS = [
	"Walk", "Sprint", "Crouch_Idle", "Sitting_Idle", "Jump", "Interact",
	"PickUp_Table", "Roll", "mobility/slide", "mobility/bullet_jump",
	"Wave", "Arms_Up", "Flex", "Sit", "Squat", "T_Pose", "Twist", "Step"
]

func _initialize() -> void:
	run.call_deferred()

func fail(message: String) -> void:
	push_error(message)
	quit(1)

func snapshot(rig: Skeleton3D, body: MeshInstance3D) -> Dictionary:
	var frame := {"bones": {}, "morph": {}}
	for j in rig.get_bone_count():
		var x := rig.get_bone_global_pose(j) * rig.get_bone_global_rest(j).affine_inverse()
		frame.bones[rig.get_bone_name(j)] = [
			x.basis.x.x, x.basis.y.x, x.basis.z.x, x.origin.x,
			x.basis.x.y, x.basis.y.y, x.basis.z.y, x.origin.y,
			x.basis.x.z, x.basis.y.z, x.basis.z.z, x.origin.z
		]
	for j in body.get_blend_shape_count():
		frame.morph[body.mesh.get_blend_shape_name(j)] = body.get_blend_shape_value(j)
	return frame

# The original left/right sandal pairs share a weight buffer. A partial
# write can pass normalisation while pulling one shoe towards the other leg.
func sandals_ok(avatar: Node, rig: Skeleton3D) -> bool:
	var shoes := avatar.find_child("shoes", true, false) as MeshInstance3D
	if not shoes or not shoes.skin or shoes.mesh.get_surface_count() != 4:
		return false
	for surface in shoes.mesh.get_surface_count():
		var arrays := shoes.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var ids: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var flexes := false
		if ids.size() != 4 * vertices.size() or weights.size() != ids.size():
			return false
		for i in vertices.size():
			var side := ".L" if vertices[i].x > 0 else ".R"
			var total := 0.0
			for j in 4:
				var w := weights[i * 4 + j]
				if w == 0.0:
					continue
				total += w
				var joint := rig.get_bone_name(shoes.skin.get_bind_bone(ids[i * 4 + j]))
				if joint != "foot" + side and joint != "toes" + side:
					return false
				if joint == "toes" + side:
					flexes = true
			if not is_finite(total) or absf(total - 1.0) > 0.0001:
				return false
		if not flexes:
			return false
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2 or not FileAccess.file_exists(args[0]):
		fail("Expected default avatar descriptor and output path")
		return
	var p = Presenter.from_descriptor(JSON.parse_string(FileAccess.get_file_as_string(args[0])))
	if not p:
		fail("Could not load avatar")
		return
	root.add_child(p)
	var motion := Motion.new()
	root.add_child(motion)
	if not motion.bind(p):
		fail("Could not bind avatar motion")
		return
	motion.balance_joints = true
	motion.compact_stride = true
	var rig: Skeleton3D = motion.target
	if "--check-sandals" in args and not sandals_ok(p, rig):
		fail("Invalid sandal weights or missing toe flexion")
		return
	var behavior := Behavior.new()
	behavior.setup(p, rig)
	# Keep the original offline skin fit reproducible across behavior revisions.
	behavior.shoulder_motion = "--live" in args
	var body: MeshInstance3D
	for mesh in p.find_children("*", "MeshInstance3D", true, false):
		if mesh.get_blend_shape_count() == 46 and mesh.name == "Trainer_Body":
			body = mesh
			break
	if not body:
		fail("Expected v1 body mesh")
		return
	var saved := {}
	for clip in CLIPS:
		var native: bool = p.animation_player.has_animation(clip)
		var player: AnimationPlayer = p.animation_player if native else motion.player
		if not player.has_animation(clip):
			fail("Missing clip " + clip)
			return
		if native:
			rig.reset_bone_poses()
		player.play(clip, 0.0)
		for i in range(1, 10):
			player.seek(player.current_animation_length * i / 10.0, true)
			player.advance(0)
			if not native:
				motion.current = clip
				motion.apply_pose(0)
				behavior.advance(1.0 / 60, motion)
				behavior.correctives.apply()
			saved[clip + str(i)] = snapshot(rig, body)
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if not file:
		fail("Cannot write snapshot")
		return
	file.store_string(JSON.stringify(saved))
	file.close()
	print("Captured ", saved.size(), " skeletal poses and corrective weights")
	quit()
