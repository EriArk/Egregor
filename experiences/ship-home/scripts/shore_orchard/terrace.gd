# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/joinery.gd"
## Two levels of planting detail per neighbourhood, a shared silhouette
## across the square and a single feathered contact pass. No per-plant nodes.
const Survey = preload("survey.gd")
const SHADE = preload("res://shaders/overlook/roots.gdshader")
const MAX_TRIANGLES := 44000
const MAX_PATCHES := 84
const MAX_HULLS := 18
const MAX_CONTACTS := 26
const Y := Vector3.UP
var survey: Survey
var plots: Array[Dictionary] = []
var _cells: Dictionary = {}
var _shade := Sheet.new()
var _starts := PackedInt32Array()
var _triangles := 0
var _bodies := 0
var _area: Rect2

func _init(land: Survey, layer: int) -> void:
	super("Orchard",Transform3D.IDENTITY,layer,["1d766e","f5c062","f3deb0","ffda88",.34])
	body.name = "GardenStone"
	survey = land

func has_room(triangles: int) -> bool:
	return plots.size() < MAX_PATCHES and _triangles+triangles <= MAX_TRIANGLES

func begin(area: Rect2, fixed: bool, sill := false) -> bool:
	if not has_room(100) or (fixed and hulls.size() >= MAX_HULLS):
		return false
	if not survey.permits(area,fixed,sill):
		return false
	var c := area.get_center()
	# Four short-range batches per level. Do not cull a tree's outline
	# with the distant leaves on the opposite side of the settlement.
	var cell := int(c.x > -13.) + 2*int(c.y > 11.)
	if not _cells.has(cell):
		_cells[cell] = [Sheet.new(),Sheet.new()]
	sheets[CARVING] = _cells[cell][0]
	sheets[INSIDE] = _cells[cell][1]
	_starts.clear()
	for group in sheets:
		_starts.append(group.indices.size())
	_bodies = body.get_child_count()
	_area = area
	place()
	use(FRAME)
	return true

func _discard() -> void:
	for i in sheets.size():
		var group := sheets[i]
		var first := group.first
		group.vertices.resize(first)
		group.normals.resize(first)
		group.grain.resize(first)
		group.pigments.resize(first)
		group.codes.resize(first)
		group.indices.resize(_starts[i])
	while body.get_child_count() > _bodies:
		body.get_child(-1).free()

# Validate the actual foliage spread, including leaning tips. Reject the whole
# planting before publication if it would encroach or exceed the mesh budget.
func finish_plot(kind_id: String, role: String, contact := .0) -> bool:
	var fixed := body.get_child_count() > _bodies
	var count := 0
	var have := false
	var bounds := AABB()
	for i in sheets.size():
		var group := sheets[i]
		count += group.indices.size() - _starts[i]
		for j in range(group.first,group.vertices.size()):
			var p := group.vertices[j]
			bounds = bounds.expand(p) if have else AABB(p,Vector3.ZERO)
			have = true
	var cost := roundi(count / 3.) + (36 if contact > 0. else 0)
	var area := Rect2(Survey.xz(bounds.position),Survey.xz(bounds.size))
	var sill := kind_id == "sill"
	var crowded := not _area.encloses(area) and not survey.permits(area.merge(_area),fixed,sill)
	if not have or crowded or body.get_child_count() > MAX_CONTACTS or not has_room(cost):
		_discard()
		return false
	for group in sheets:
		group.first = group.vertices.size()
	_triangles += cost
	plots.append({"kind":kind_id,"role":role,"bounds":bounds,"anchor":_area.get_center(),"fixed":fixed})
	if fixed:
		hulls.append(bounds)
	if not sill:
		survey.reserved.append(area.merge(_area))
	if contact > 0.:
		_contact(_area,contact)
	return true

# Preserve the terrain material. Fade the edge in vertex alpha and sample
# both rings from the same triangles as the bed, even on a sloping verge.
func _contact(area: Rect2, weight: float) -> void:
	var base := _shade.vertices.size()
	var center := area.get_center()
	for i in 25:
		var ray := Vector2.ZERO
		if i > 0:
			ray = Vector2.from_angle((i-1)*TAU/12.) * (.48 if i <= 12 else 1.)
		var p := center + ray*area.size*.5
		_shade.vertices.append(Survey.point(p,survey.floor_at(p)+.019))
		_shade.normals.append(Y)
		_shade.grain.append(ray)
		_shade.codes.append(Vector2.ZERO)
		_shade.pigments.append(Color(1.,1.,1.,weight*(1. if i == 0 else (.60 if i <= 12 else .0))))
	for i in 12:
		var a := base+1+i
		var b := base+1+(i+1)%12
		_shade.indices.append_array(PackedInt32Array([base,a,b,a,a+12,b,b,a+12,b+12]))

func _draw(batch: Sheet, label: String, coat: Material, distance: float) -> void:
	if batch.indices.is_empty():
		return
	var draw := MeshInstance3D.new()
	draw.name = label
	draw.mesh = batch.mesh()
	draw.material_override = coat
	draw.visibility_range_end = distance
	draw.visibility_range_end_margin = 3.
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(draw)

func publish(parent: Node3D) -> Dictionary:
	var coat := Finish.shared()
	var leaves := Finish.shared(true)
	_draw(sheets[FRAME],"BoughsAndWalls",coat,185.)
	for cell: int in _cells:
		_draw(_cells[cell][0],"Planting%d" % cell,coat,72.)
		_draw(_cells[cell][1],"Petals%d" % cell,leaves,41.)
	var shadow := ShaderMaterial.new()
	shadow.shader = SHADE
	_draw(_shade,"LeafShade",shadow,97.)
	parent.add_child(root)
	return {"root":root,"hulls":hulls,"reserved":survey.reserved,"plots":plots,"triangles":_triangles}
