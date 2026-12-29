# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/nearshore_arch/joinery.gd"
## Use the houses' cutting bench, grain and visibility bands. Build in shore
## space, with a nearby pivot per bay for the weathered foot of each fixture.
const Plan = preload("layout.gd")
const TEAL := Color("07888b")
const FOAM := Color("96f9de")
const CARMINE := Color("c34439")
const FLARE := Color("ffb345")
const INDIGO := Color("254068")
const LINEN := Color("f1dca6")
const DARK := Color("1c2f3f")
const RUBBER := Color("374553")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

var screens: Array[AABB] = []


func _init(id: String, layer: int) -> void:
	super(id,Transform3D(Basis.IDENTITY,Plan.POINTS[id]),layer,
			["10898d","ffd07d","fae2ad","95f8ec",.38])
	place(-root.position)


# Flush paving, thin paint and scuffs on the existing ground have no raised
# camera volume. Seal free-standing objects separately, not an entire yard.
func flush() -> void:
	for page in sheets:
		page.first = page.vertices.size()


func screen(p: Vector3, size: Vector3) -> void:
	solid(p,size)
	screens.append(AABB(p-size*.5,size))


func plate_body(id: String) -> void:
	var shape := CylinderShape3D.new()
	shape.height = Plan.THICKNESS
	shape.radius = Plan.TARGETS[id].radius
	var mount := CollisionShape3D.new()
	mount.name = id
	mount.shape = shape
	var p: Vector3 = Plan.POINTS[id]+X*Plan.THICKNESS*.5
	mount.transform = frame*Transform3D(Basis(Z,-PI*.5),p)
	body.add_child(mount)


# Only moving objects need their own mesh. A separate sheet keeps the same
# indexed vertex layout and single shared finish without making a dummy body.
func begin_part() -> void:
	sheet = Sheet.new()
	place()


func finish_part(id: String, at: Vector3, limit := 56.) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = id
	part.position = at-root.position
	part.mesh = sheet.mesh()
	part.material_override = Finish.shared()
	part.visibility_range_end = limit
	part.visibility_range_end_margin = 2.
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(part)
	place(-root.position)
	use(FRAME)
	return part


# Thin, slashed pairs of boot or trolley marks. Deterministic, no global RNG.
func wear(at: Vector3, count: int, tint: Color) -> void:
	for i in count:
		var p := at+Vector3(sin(2.31*i)*.41,.001*i,cos(4.2*i)*.29)
		box(p,Vector3(.12+.029*(i%4),.003,.023),tint,CLOTH,Basis(Y,.29*(i%3)-.39))


func arrow(at: Vector3, direction: Vector3, across: Vector3, size: float, tint: Color) -> void:
	var normal := direction.cross(across).normalized()
	for side: float in SIDES:
		var edge := across*side*size
		beam(at+direction*size*.24,at-direction*size*.27+edge,.11*size,.008,tint,ENAMEL,normal)
