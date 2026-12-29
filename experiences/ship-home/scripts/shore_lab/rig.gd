# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/joinery.gd"
## Reusable moving assemblies. All fixed pieces go to Joinery; each group
## with a different pivot or response gets one indexed surface of its own.
const Sight = preload("sight.gd")
const INLAY := Color("95fff1")
const SHADE := Color("152343")
const IVORY := Color("ffe6a6")
var parts: Dictionary[String, MeshInstance3D] = {}
var clock := 0.0
var demonstration := ""
var demo_left := 0.0


func _init(id: String, site: Transform3D, layer: int, swatch: Array) -> void:
	super(id, site, layer, swatch)


## Release CPU construction buffers once the render server has the meshes.
func assemble(parent: Node3D) -> Array[AABB]:
	install(parent)
	var fixed := root.get_node("Outline") as MeshInstance3D
	fixed.visibility_range_end = 42.
	fixed.visibility_range_end_margin = 3.
	sheets.clear()
	sheet = null
	return hulls


func begin_part() -> void:
	sheet = Sheet.new()


func end_part(key: String, at := Vector3.ZERO, shown := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = key.to_pascal_case()
	part.mesh = sheet.mesh()
	part.material_override = Finish.shared()
	part.position = at
	part.visibility_range_end = 24.
	part.visibility_range_end_margin = 2.
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visible = shown
	root.add_child(part)
	parts[key] = part
	use(FRAME)
	return part


func play(id: String) -> void:
	demonstration = id
	demo_left = 0. if id.is_empty() else 3.2


func advance(seconds: float, reduced: bool) -> void:
	demo_left = maxf(0., demo_left - seconds)
	if demo_left <= 0.:
		demonstration = ""
	if not reduced:
		clock = fposmod(clock + seconds, TAU * 60.)


## Twin inset bands around a hollow bearing, with a service screw at each
## end. The same open ring can sit flat in a table or around a vertical lens.
func bearing(centre: Vector3, n: Vector3, radius: float, tone: Color) -> void:
	hoop(centre, n, radius, radius * .17, .052, CU, METAL, 20)
	hoop(centre + n * .025, n, radius * .95, radius * .09, .011, tone, ENAMEL, 20)
	hoop(centre + n * .018, n, radius * .82, .009, .025, GOLD, METAL, 20)
	for sign_x: float in SIDES:
		var bolt := centre + Vector3.RIGHT * sign_x * radius * .916
		rod(bolt + n * .028, bolt + n * .04, radius * .058, GOLD, METAL, -1., 6)


func wire(path: PackedVector3Array, radius: float, tone: Color, finish := METAL) -> void:
	for i in range(1, path.size()):
		rod(path[i-1], path[i], radius, tone, finish, -1., 6)


static func cursor(path: PackedVector3Array, t: float) -> Vector3:
	var length := 0.
	for i in range(1, path.size()):
		length += path[i-1].distance_to(path[i])
	var remain := length * clampf(t, 0., 1.)
	for i in range(1, path.size()):
		var segment := path[i-1].distance_to(path[i])
		if remain <= segment:
			return path[i-1].lerp(path[i], remain / segment)
		remain -= segment
	return path[-1]


## Framing marks have a hollow centre so even a fine target stays visible.
func corners(key: String, at: Vector3, half: Vector2, tone: Color) -> void:
	begin_part()
	for sx: float in SIDES:
		for sy: float in SIDES:
			var corner := Vector3(half.x * sx, half.y * sy, 0)
			beam(corner, corner - Vector3.RIGHT * sx * .045, .011, .012, tone, LIT)
			beam(corner, corner - Vector3.UP * sy * .05, .011, .012, tone, LIT)
	end_part(key, at)


## A lens-shaped, folded leaf. Raised central ridge and two
## differently reflecting halves make the silhouette legible without bloom.
func petal(p: Vector3, tip: Vector3, width: Vector3, crest: Vector3,
		tone: Color, finish := GLASS) -> void:
	var centre := p.lerp(tip, .56)
	var peak := centre + crest
	face(p, centre + width, peak, peak, tone, finish)
	face(peak, centre + width, tip, tip, tone.lightened(.16), finish)
	face(tip, centre - width, peak, peak, tone.darkened(.09), finish)
	face(peak, centre - width, p, p, tone.darkened(.22), finish)
