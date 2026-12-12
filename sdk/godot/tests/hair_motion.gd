# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree

const Presenter = preload("../avatar_presenter.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		printerr("FAIL: ", label)

func sample(motion: Node, rate: int) -> Vector2:
	var frame := Transform3D.IDENTITY
	motion.sample(frame, 0.0)
	var dt := 1.0 / rate
	for i in range(floori(rate / 3.0)):
		frame.basis = Basis(Vector3.UP, (i + 1) * dt * 2.5)
		frame.origin = Vector3(0, 0, dt * (i + 1) * 2.0)
		motion.sample(frame, dt)
	var result: Vector2 = motion.applied
	check(result.length() > .22 and result.length() <= 1.05, "motion bounded at %d Hz" % rate)
	for i in rate * 2: motion.sample(frame, dt)
	check(motion.applied == Vector2.ZERO, "restored at %d Hz" % rate)
	return result

func run() -> void:
	if OS.get_cmdline_user_args().is_empty():
		printerr("Expected at least one resolved avatar descriptor")
		quit(1)
		return
	for path in OS.get_cmdline_user_args():
		var descriptor: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		var avatar = Presenter.from_descriptor(descriptor)
		root.add_child(avatar)
		var hair := avatar.get_node_or_null("HairMotion") as Node
		var helmet: bool = str(descriptor.appearance.headwear).ends_with("racing-helmet")
		check((hair == null) == helmet, "selected fit for " + path)
		if hair:
			hair.set_process(false)
			var slow := sample(hair, 30)
			var fast := sample(hair, 60)
			check(slow.distance_to(fast) < .09, "30/60 Hz consistency")
			hair.sample(Transform3D.IDENTITY, 0.0)
			hair.sample(Transform3D(Basis(Vector3.UP, .45), Vector3.ZERO), .08)
			check(hair.applied.x > 0, "yaw inertia")
			hair.sample(Transform3D(Basis.IDENTITY, Vector3(5, 0, 0)), .016)
			check(hair.applied == Vector2.ZERO and hair.speed == Vector2.ZERO, "teleport resets")
			hair.set_process(true)
			# process_frame precedes the node update, including on the first frame.
			for i in 3: await process_frame
			avatar.rotation.y = -.43
			for i in 5: await process_frame
			check(hair.applied.x < 0, "presenter samples root rotation")
			if hair.proxy:
				check(hair.proxy.values[hair.side] < 0, "Compatibility channel")
			else:
				check(hair.mesh.get_blend_shape_value(hair.side) < 0, "signed GPU channel")
		avatar.clear_identity()
		check(not avatar.has_node("HairMotion"), "identity cleared")
		avatar.free()
		print("HAIR ", path.get_file())
	print("HAIR MOTION: ", "FAILED" if failed else "PASS")
	quit(1 if failed else 0)
