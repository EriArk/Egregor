# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/c6/hold_parts.gd"
## One set of dies for the whole row. All parts face local +Z. Fixed
## foot guards enclose the full pan sweep, even with the cushion stowed.
const Deck := preload("../mission_deck.gd")
const HINGE := Vector3(0., Deck.SEAT_TOP - .061, .006)
const INSET := .080
const FRONT := Deck.CUSHION_DEPTH * .5 - INSET
const BADGE := Vector3(0., 1.176, -.241)
const CLOTH := Color("347678")
const WEB := Color("e78c35")
const MARK := Color("84d5cb")
var frames: MultiMesh
var pans: MultiMesh
var belts: MultiMesh
var kit: MeshInstance3D
var mounts: Array[Transform3D] = []
var guards: Array[CollisionShape3D] = []
var _retracted: MultiMesh
var _occupied := -1


func _init(builder: ShipInterior) -> void:
	super(builder)


func _mounting() -> void:
	# Both saddles land on the sloping broad web, outside the yoke and
	# the two longitudinal pressings. The end chair hangs over the bevel.
	for level: float in [.604, 1.15]:
		var back := -.50 + .051 * (level - .38)
		bar(Vector3(0., level, back + .076), Vector3(.077, .072, .156), STEEL)
		bar(Vector3(0., level, -.308), Vector3(.462, .086, .112), BLACK)
	# The brim on a native straw hat is 466 mm wide before the SDK
	# scale. Step the headboard back instead of reducing the head.
	p.plate(Vector3(0., .562, -.23), Vector3(.52, .598, .082), SHELL)
	p.plate(Vector3(0., 1.042, -.301), Vector3(.52, .414, .078), SHELL)
	for s: float in [-1., 1.]:
		var edge := X * (.23 * s)
		p.plate(edge + Vector3(0., .594, -.161), Vector3(.046, .746, .10), F.JADE)
		var socket := edge + Vector3(0., .319, -.069)
		bar(socket, Vector3(.045, .092, .221), BLACK)
		p.pin(edge + HINGE, X * .066, .038, STEEL, 10)
		p.pin(X * (.265 * s) + HINGE, X * .008, .024, F.OXIDE, 8)
		# Load strut and an exposed nickel compression sleeve.
		var a := edge + Vector3(0., .257, -.19)
		var b := edge + Vector3(0., .148, .29)
		p.pin((a + b) * .5, b - a, .022, BLACK, 8)
		p.pin(a.lerp(b, .32), (b - a) * .45, .026, STEEL, 8)
	p.pin(Vector3(0., .151, .29), X * .493, .026, BLACK, 10)
	p.plate(Vector3(0., .191, .286), Vector3(.433, .044, .222), STEEL)
	for j in 4:
		bar(Vector3(0., .216, .209 + j * .049), Vector3(.394, .009, .024), BLACK)
	bar(Vector3(0., .191, .398), Vector3(.379, .015, .004), F.HONEY)


func _upholstery() -> void:
	p.pad(Vector3(0., .593, -.137), Vector3(.414, .435, .121), CLOTH, false,
		Basis(X, -.065), true)
	p.pad(Vector3(0., .974, -.253), Vector3(.384, .267, .038), MILK, false,
		Basis.IDENTITY, true)
	for s: float in [-1., 1.]:
		var x := .19 * s
		p.pad(Vector3(x, .655, -.098), Vector3(.051, .312, .117), F.JADE, false,
			Basis(X, -.07), true)
		bar(Vector3(.224 * s, 1.026, -.259), Vector3(.024, .135, .014), F.OXIDE)
		bar(Vector3(.148 * s, .821, -.08), Vector3(.067, .035, .056), BLACK)
		bar(Vector3(.148 * s, .821, -.05), Vector3(.045, .011, .006), STEEL)
	bar(BADGE - Z * .014, Vector3(.441, .082, .016), BLACK)


func _pan() -> void:
	# Draw with the hinge at the origin. Rotate only this instance.
	var centre := FRONT - HINGE.z - .129
	p.plate(Vector3(0., -.026, centre), Vector3(.427, .045, .258), SHELL)
	p.pad(Vector3(0., .027, centre), Vector3(.42, .068, .258), CLOTH, true, Basis.IDENTITY, true)
	bar(Vector3(0., -.051, centre), Vector3(.318, .008, .118), F.JADE)
	for s: float in [-1., 1.]:
		bar(Vector3(.039 * s, -.057, centre), Vector3(.096, .005, .016), MILK, Basis(Y, .53 * s))
	p.pin(Vector3(0., -.027, centre + .133), X * .14, .014, WEB, 10)


# Flat webbing, turned over each shoulder and caught in one cam lock.
# The stowed pair lies against the back, clear of the spring-loaded pan.
func _ribbon(a: Vector3, b: Vector3, across: Vector3) -> void:
	var run := a.direction_to(b)
	var side := across.slide(run).normalized()
	var tilt := Basis(side, run, side.cross(run))
	var at := (a + b) * .5
	var length := a.distance_to(b) + .004
	bar(at, Vector3(.041, length, .008), BLACK, tilt)
	bar(at, Vector3(.029, length, .010), WEB, tilt)


func _belt(fastened: bool) -> void:
	var latch := Vector3(0., .577, .198) if fastened else Vector3(0., .566, -.039)
	for s: float in [-1., 1.]:
		var reel := Vector3(.148 * s, .821, -.046)
		var guide := Vector3(.072 * s, .77, .076) if fastened else Vector3(.132 * s, .762, -.049)
		var front := Vector3(.063 * s, .719, .164) if fastened else Vector3(.113 * s, .716, -.051)
		_ribbon(reel, guide, X)
		_ribbon(guide, front, X)
		_ribbon(front, latch + X * (.014 * s), X)
		var lower := Vector3(.204 * s, .407, -.032)
		var hip := Vector3(.186 * s, .521, .132) if fastened else Vector3(.187 * s, .512, -.028)
		_ribbon(lower, hip, X)
		_ribbon(hip, latch, Y)
	bar(latch, Vector3(.082, .066, .021), STEEL)
	bar(latch + Z * .013, Vector3(.06, .048, .012), BLACK)
	p.pin(latch + Z * .021, Z * .014, .018, F.OXIDE, 10)


# A sealed emergency sling opposite the first bay. It cannot be booked.
func _pack(at: Transform3D) -> void:
	p.frame = at
	p.plate(Vector3(0., .716, -.05), Vector3(.468, .856, .089), F.JADE)
	p.pad(Vector3(0., .706, .014), Vector3(.398, .72, .099), MARK, false, Basis.IDENTITY, true)
	for s: float in [-1., 1.]:
		bar(Vector3(.125 * s, .706, .064), Vector3(.044, .758, .016), BLACK)
		bar(Vector3(.125 * s, .508, .077), Vector3(.063, .053, .015), STEEL)
	for i in 3:
		bar(Vector3(0., .724 + .048 * i, .068), Vector3(.128, .024, .012), MILK)


func _instances(parent: Node3D, title: String) -> MultiMesh:
	# Press.flush assigns the studio's existing materials before instancing.
	p.flush(p, title)
	var pattern := p.get_child(0) as MeshInstance3D
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = pattern.mesh
	pattern.free()
	batch.instance_count = mounts.size()
	var skin := MultiMeshInstance3D.new()
	skin.name = title
	skin.layers = F.CABIN_LAYER
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skin.multimesh = batch
	parent.add_child(skin)
	return batch


func _solid(body: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var contact := CollisionShape3D.new()
	contact.shape = shape
	contact.position = at
	body.add_child(contact)
	return contact


func build(parent: Node3D, chairs: Array[StaticBody3D]) -> void:
	for i in chairs.size():
		var body := chairs[i]
		mounts.append(body.transform)
		_solid(body, Vector3(0., .739, -.215), Vector3(.52, 1.02, .205))
		_solid(body, Vector3(0., .226, .099), Vector3(.503, .198, .602))
		guards.append(_solid(body, Vector3.ZERO, Vector3.ONE))
		# Punched bay indices remain readable with the cushion up or down.
		p.frame = body.transform
		for j in (i + 1 if i < chairs.size() - 1 else 2):
			bar(BADGE + X * (-.158 + .049 * j) - Z * .003, Vector3(.023, .05, .006),
				F.HONEY if i < chairs.size() - 1 else MARK, Basis(Z, -.32))
	p.flush(parent, "BayMarks")
	_mounting()
	_upholstery()
	frames = _instances(parent, "Frames")
	for i in mounts.size():
		frames.set_instance_transform(i, mounts[i])
	_pan()
	pans = _instances(parent, "SpringPans")
	_belt(false)
	_retracted = _instances(parent, "Retracted")
	_belt(true)
	belts = _instances(parent, "Harnesses")
	_pack(mounts[-1])
	p.flush(parent, "EmergencyKit")
	kit = parent.get_node("EmergencyKit")
	finish()
	p = null
	set_occupied(0)


func set_occupied(mask: int) -> void:
	if mask == _occupied:
		return
	_occupied = mask
	var overflow := (mask & (1 << (mounts.size() - 1))) != 0
	kit.visible = not overflow
	pans.visible_instance_count = mounts.size() if overflow else mounts.size() - 1
	var open := 0
	var folded := 0
	for i in mounts.size():
		var taken := (mask & (1 << i)) != 0
		var guard := guards[i]
		var box := guard.shape as BoxShape3D
		if taken:
			box.size = Vector3(.532, .897, .421)
			guard.position = Vector3(0., .771, .076)
			belts.set_instance_transform(open, mounts[i])
			open += 1
		else:
			box.size = Vector3(.464, .804, .187)
			guard.position = Vector3(0., .721, -.019)
			if i < mounts.size() - 1:
				_retracted.set_instance_transform(folded, mounts[i])
				folded += 1
		pans.set_instance_transform(i, mounts[i] * Transform3D(Basis(X, 0. if taken else -PI * .5), HINGE))
	belts.visible_instance_count = open
	_retracted.visible_instance_count = folded
