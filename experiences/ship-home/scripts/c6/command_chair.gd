# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/pilot_chair.gd"
## Dimensions in the pilot's rail frame. Keep the actual lever pivots, wrist
## markers, heel boards, handhold and spring stops used by pilot_pose.gd.
const F := preload("frames.gd")
const Finish := ShipInterior.Finish
const STEEL := Color("9cacaf")
const INK := Color("172733")
const SHELL := Color("ccd2c9")
const BOOT := Color("34444e")
const OCHRE := Color("df8137")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const BACK := Vector3(0., .47, .50)
const HANDLE := Vector3(0., .71, .226)
const PEDAL := Vector3(.13, .18, -.045)
const LEVER := Vector3(.265, .715, .18)


# The C6 aisle is short. Keep the back still until the walker has stepped
# left, then start turning after the carriage has cleared the stick. The
# parent uses these same curves in both the sweep test and the live pose.
func slide(t: float) -> Vector3:
	return Z * TRAVEL * smoothstep(.31, .52, t) * (1. - smoothstep(.81, .96, t))


func swing(side: int, t: float) -> Transform3D:
	return super.swing(side, remap(t, .32, .52, .28, .52) if t < .52 else t)


func lift(t: float) -> float:
	return super.lift(remap(t, .375, .50, .26, .44) if t < .50 else t)


# Collect the studio's radiused stampings, turned stock, upholstery cuts
# and continuous hoses by material. Flush at joints, never across them.
class Press extends Node3D:
	var art: ShipInterior
	var frame := Transform3D.IDENTITY
	var batches := {}

	func _init(builder: ShipInterior) -> void:
		art = builder

	func _add(part: MeshInstance3D, kind: int, cut: int, axes := Vector2i(0, 1)) -> void:
		art.finishes.apply(part, kind, cut, axes)
		if not batches.has(kind):
			var batch := SurfaceTool.new()
			batch.begin(Mesh.PRIMITIVE_TRIANGLES)
			batches[kind] = batch
		batches[kind].append_from(part.mesh, 0, frame * part.transform)
		part.free()

	func plate(at: Vector3, size: Vector3, tone: Color, tilt := Basis.IDENTITY) -> void:
		var part := art.box(self, at, size, tone)
		part.basis = tilt
		_add(part, Finish.Surface.ALLOY, Finish.Cut.LACQUER)

	func pad(at: Vector3, size: Vector3, tone: Color, flat := false,
			tilt := Basis.IDENTITY, woven := false) -> void:
		var part := art.box(self, at, size, tone)
		part.basis = tilt
		_add(part, Finish.Surface.FABRIC if woven else Finish.Surface.HIDE,
			Finish.Cut.RIBBED if woven else Finish.Cut.PAD, Vector2i(0, 2 if flat else 1))

	func pin(at: Vector3, axis: Vector3, radius: float, tone: Color, sides := 12) -> void:
		var part := MeshInstance3D.new()
		part.mesh = art.section(radius, radius, axis.length(), sides)
		part.material_override = art.material(tone)
		part.transform = Transform3D(Basis(Quaternion(Y, axis.normalized())), at)
		_add(part, Finish.Surface.ALLOY, Finish.Cut.TURNED, Vector2i(0, 2))

	func hose(path: Array[Vector3], r: float, tone: Color) -> void:
		_add(art.tube(self, path, r, tone), Finish.Surface.ALLOY, Finish.Cut.PLAIN)

	func flush(parent: Node3D, title: String) -> void:
		var mesh := ArrayMesh.new()
		for kind: int in batches:
			batches[kind].commit(mesh)
			mesh.surface_set_material(mesh.get_surface_count() - 1, art.finishes.stocks[kind])
		show_mesh(parent, title, mesh)
		batches.clear()
		frame = Transform3D.IDENTITY

	func show_mesh(parent: Node3D, title: String, mesh: Mesh) -> MeshInstance3D:
		var skin := MeshInstance3D.new()
		skin.name = title
		skin.mesh = mesh
		skin.layers = F.CABIN_LAYER
		skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(skin)
		return skin

	# One shape per moving body is the contract of pilot_chair.cache_bounds.
	func solid(parent: Node3D, at: Vector3, size: Vector3, tilt := Basis.IDENTITY) -> void:
		var body := StaticBody3D.new()
		body.transform = frame * Transform3D(tilt, at)
		body.collision_layer = F.WALK_LAYER
		body.collision_mask = 0
		var collider := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = size
		collider.shape = box
		body.add_child(collider)
		parent.add_child(body)


func build(p: Press) -> void:
	var art := p.art
	var root := art.helm_root
	mount(root)
	# The three stock LOD meshes already have the correct local pivots.
	# Read their vertex dyes without the saucer's panorama or hull switch.
	var hardware := StandardMaterial3D.new()
	hardware.vertex_color_use_as_albedo = true
	hardware.vertex_color_is_srgb = true
	hardware.metallic = .39
	hardware.roughness = .43
	var carriage := p.show_mesh(rail, "Suspension", preload("res://assets/wayfarer/_carriage.res"))
	carriage.material_override = hardware
	carriage.lod_bias = .39
	# Receiver from the upper tread to the sliding jaws. The end just
	# short of the aisle is a stop, not a second deck under the walker.
	p.plate(Vector3(0., -.051, .29), Vector3(.796, .098, 1.082), INK)
	p.plate(Vector3(0., .003, .351), Vector3(.724, .044, .943), F.JADE)
	p.solid(root, Vector3(0., .087, .292), Vector3(.778, .368, 1.070))
	for s: int in [-1, 1]:
		_column(p, s)
		var lever := Node3D.new()
		lever.name = "Stick" if s > 0 else "Throttle"
		lever.position = LEVER * Vector3(s, 1., 1.)
		root.add_child(lever)
		var grip := Marker3D.new()
		grip.name = "Palm"
		lever.add_child(grip)
		if s > 0:
			art.stick = lever
			art.right_grip = grip
			grip.position = art.POST_CENTER + Vector3(.040, -.001, -.019)
			p.show_mesh(lever, "Post", preload("res://assets/wayfarer/_stick.res")).material_override = hardware
		else:
			art.throttle = lever
			art.left_grip = grip
			grip.position = art.BAR_CENTER + Vector3(.004, .042, -.019)
			p.show_mesh(lever, "Bar", preload("res://assets/wayfarer/_throttle.res")).material_override = hardware
	p.flush(root, "Footwell")
	_seat(p)
	for s: int in [-1, 1]:
		_elbow(p, s)


func _column(p: Press, s: int) -> void:
	var root := p.art.helm_root
	var x := X * (.268 * s)
	p.plate(x + Vector3(0., .053, .448), Vector3(.118, .068, .795), BOOT)
	p.plate(x + Vector3(0., .084, .448), Vector3(.049, .015, .776), STEEL)
	p.plate(x + Vector3(0., .094, .823), Vector3(.121, .036, .05), OCHRE)
	var foot := PEDAL * Vector3(s, 1., 1.)
	p.frame = Transform3D(Basis(X, .27), foot)
	p.plate(Vector3.ZERO, Vector3(.13, .045, .19), STEEL)
	for i in range(-2, 3):
		p.plate(Y * .024 + Z * (.037 * i), Vector3(.107, .009, .014), INK)
	p.frame = Transform3D.IDENTITY
	p.pin(foot - Y * .033, X * .135, .015, BOOT)
	for u: float in [-.044, .044]:
		var a := foot + X * u - Y * .033
		var b := a - Y * .120 + Z * .064
		p.pin((a + b) * .5, a - b, .014, STEEL, 8)
		p.pin(b, X * .031, .022, F.OXIDE)
	p.plate(foot - Y * .144 + Z * .054, Vector3(.132, .033, .132), BOOT)
	var post := x + Vector3(0., .34, -.055)
	p.plate(post, Vector3(.141, .656, .222), BOOT)
	p.plate(post + Z * .11, Vector3(.121, .52, .026), SHELL)
	p.solid(root, post, Vector3(.154, .664, .25))
	p.plate(x + Vector3(0., .674, .034), Vector3(.139, .064, .36), F.JADE)
	p.solid(root, x + Vector3(0., .755, .035), Vector3(.139, .22, .362))
	var socket := LEVER * Vector3(s, 1., 1.)
	p.pin(socket - Y * .009, Y * .014, .048, STEEL, 20)
	for i in 3:
		p.pin(socket + Y * (.002 + .008 * i), Y * .009, .042 - i * .008, INK, 16)
	p.hose([x + Z * .017 + Y * .654, x - Z * .034 + Y * .559,
		x - Z * .194 + Y * .447, x - Z * .318 + Y * .441,
		x - Z * .449 + Y * .526], .013, F.OXIDE)
	p.pin(x - Z * .433 + Y * .517, Z * .037, .023, STEEL)


func _seat(p: Press) -> void:
	p.plate(Vector3(0., .399, .414), Vector3(.658, .086, .552), INK)
	p.plate(Vector3(0., .427, .415), Vector3(.635, .067, .539), F.JADE)
	p.pad(Vector3(0., .49, .371), Vector3(.49, .106, .449), Color("57747a"), true, Basis.IDENTITY, true)
	p.solid(shell, Vector3(0., .484, .413), Vector3(.67, .262, .556))
	for s: int in [-1, 1]:
		# Raised edge under the outside hand as weight leaves the deck.
		p.pad(Vector3(s * .274, .531, .374), Vector3(.112, .17, .454), BOOT, true)
		p.pin(Vector3(s * .319, .42, .57), X * .089, .066, STEEL)
	p.frame = Transform3D(Basis(X, .16), BACK)
	p.plate(Vector3(0., .364, .091), Vector3(.628, .686, .178), F.JADE)
	p.plate(Vector3(0., .356, .173), Vector3(.56, .57, .05), SHELL)
	p.solid(shell, Vector3(0., .354, .066), Vector3(.64, .698, .268))
	for i in 3:
		p.pad(Vector3(0., .135 + i * .173, -.019), Vector3(.384 + i * .025, .173, .118),
			Color("57747a"), false, Basis.IDENTITY, true)
	# A central fluted heat sink under the split safety stripe. The two
	# leads terminate at the lower bulkhead connector and the upper clamps.
	p.plate(Vector3(0., .32, .197), Vector3(.276, .274, .027), INK)
	for i in 6:
		p.plate(Vector3(0., .218 + .039 * i, .212), Vector3(.216, .014, .018), STEEL)
	p.plate(Vector3(0., .536, .20), Vector3(.51, .071, .012), F.OXIDE)
	for i in range(-1, 2):
		p.plate(Vector3(i * .051, .536, .207), Vector3(.021, .073, .005), F.MILK, Basis(Z, -.29))
	for s: int in [-1, 1]:
		var x := X * s
		p.pad(x * .253 + Vector3(0., .368, -.016), Vector3(.11, .496, .157), BOOT,
			false, Basis(Z, -.098 * s))
		p.pin(x * .127 + Vector3(0., .708, .101), Y * .22, .016, STEEL)
		p.plate(x * .127 + Vector3(0., .66, .104), Vector3(.063, .105, .098), INK)
		# The short approach uses pilot_pose.support's side grip.
		p.hose([x * .29 + Vector3(0., .46, .128), x * .30 + Vector3(0., .493, .210),
			x * .30 + Vector3(0., .634, .210), x * .29 + Vector3(0., .659, .128)], .014, OCHRE)
		p.hose([x * .16 + Vector3(0., .078, .155), x * .16 + Vector3(0., .138, .223),
			x * .187 + Vector3(0., .22, .228), x * .187 + Vector3(0., .45, .228),
			x * .165 + Vector3(0., .507, .194)], .009, F.RUBBER)
		for y: float in [.181, .418]:
			p.plate(x * .182 + Vector3(0., y, .217), Vector3(.065, .025, .052), STEEL)
		for y: float in [.112, .58]:
			p.pin(x * .241 + Vector3(0., y, .198), Z * .013, .012, INK, 6)
	p.pad(Vector3(0., .829, .077), Vector3(.473, .211, .179), BOOT, false, Basis(X, -.12))
	p.solid(shell, Vector3(0., .825, .077), Vector3(.483, .228, .207))
	shell.add_child(handle)
	handle.transform = p.frame.translated_local(HANDLE)
	p.hose([Vector3(-.178, .644, .135), Vector3(-.168, .701, .21), HANDLE - X * .14,
		HANDLE + X * .14, Vector3(.168, .701, .21), Vector3(.178, .644, .135)], .017, OCHRE)
	p.pin(HANDLE, X * .232, .021, INK, 16)
	p.solid(shell, HANDLE, Vector3(.352, .049, .049))
	p.flush(shell, "CommandSeat")


func _elbow(p: Press, s: int) -> void:
	var rest := arm(s)
	var x := X * s
	var hub := x * .363 + Y * .42 + Z * .57
	p.pin(hub, X * .075, .084, F.JADE, 20)
	p.pin(hub + x * .04, X * .012, .062, STEEL, 20)
	p.pin(hub + x * .048, X * .018, .036, F.OXIDE, 8)
	var cap := x * .365 + Y * .681 + Z * .375
	p.plate(cap, Vector3(.12, .063, .28), INK)
	p.pad(cap + Y * .052, Vector3(.122, .064, .286), BOOT, true)
	p.solid(rest, cap + Y * .026, Vector3(.122, .118, .286))
	var a := hub - Z * .029
	var b := cap + Z * .068
	p.pin((a + b) * .5, b - a, .039, STEEL)
	p.pin((a + b) * .5 + x * .037, b - a, .014, OCHRE)
	p.solid(rest, hub + Y * .103 - Z * .046, Vector3(.103, .35, .23))
	p.flush(rest, "Armrest")
