# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## North terraces. The street graph owns the one public stop. Local rounds
## can outlive the resident meshes and never add a destination for visitors.
const District = preload("../nearshore/district.gd")
const K = preload("../nearshore_arch/joinery.gd")
const Tower = preload("tower.gd")
const Court = preload("court.gd")
const Garden = preload("garden.gd")
const Belvedere = preload("belvedere.gd")
const ENTRY: Vector3 = District.ENTRIES["residence"]
const LOT: Rect2 = District.LOTS["residence"][0]
# Centre, bearing of the through hall, shoulder half-beam, half-run, decks,
# and the five colours/age parameters used by the Nearshore cutting bench.
const HOMES := {
	"shell": [Vector2(-42,-40), PI*.5, 6.35, 6.4, 3,
		["ba4b37","ffc478","ffebc9","ffbd79",.62]],
	"kite": [Vector2(-4,-40), -PI*.5, 6.28, 6.65, 4,
		["277e7c","aeebe3","fff3d5","ffe3b4",.23]],
	"reef": [Vector2(-42,-72), 0., 8.15, 6.5, 7,
		["176477","f5b667","ffe7bc","ffbf73",.37]],
	"lantern": [Vector2(-6,-69), 0., 7.34, 6.1, 9,
		["a64731","ffc252","ffedca","ffda91",.17]],
	"rain": [Vector2(14,-73), 0., 7.48, 6.28, 5,
		["376889","7de0cd","f9edd8","ffd393",.41]]
}
const GLADES := {
	"orchard": [Vector2(-31.5,-54), PI*.5, 5.55, 7.35,
		["32826c","ff9676","ffedc7","ffd898",.51]],
	"nursery": [Vector2(14,-44), 0., 6.26, 8.25,
		["176276","60d7bb","f7efcd","ffcf89",.18]]
}
const STONE := ["166d72","efa956","ecddbf","ffda89",.41]

static func _street(points: Array) -> PackedVector3Array:
	var line := PackedVector3Array([ENTRY])
	for at: Vector2 in points:
		line.append(Vector3(at.x,ENTRY.y,at.y))
	line.append(ENTRY)
	return line

static func routes() -> Dictionary:
	var orchard := _street([
		Vector2(-21,-39),Vector2(-22,-40),Vector2(-52,-40),Vector2(-53,-41),
		Vector2(-53,-53),Vector2(-52,-54),Vector2(-42,-54),Vector2(-22,-54),
		Vector2(-21,-53)])
	var lantern := _street([
		Vector2(-21,-29.75),Vector2(-20,-30.75),Vector2(13,-30.75),
		Vector2(14,-31.75),Vector2(14,-56),Vector2(13,-57),Vector2(-5,-57),
		Vector2(-6,-58),Vector2(-6,-82),Vector2(-7,-83),Vector2(-20,-83),
		Vector2(-21,-82)])
	var veranda := _street([
		Vector2(-21,-53),Vector2(-22,-54),Vector2(-41,-54),Vector2(-42,-55),
		Vector2(-42,-83),Vector2(-44.5,-85.5),Vector2(-44.5,-91),
		Vector2(-43.5,-92),Vector2(-41,-92),Vector2(-21,-92),Vector2(-6,-92),
		Vector2(14,-92),Vector2(16.5,-92),Vector2(17.5,-91),Vector2(17.5,-85.5),
		Vector2(14,-83),Vector2(14,-58),Vector2(13,-57),Vector2(7,-57),
		Vector2(6,-56),Vector2(6,-41),Vector2(5,-40),Vector2(-20,-40),
		Vector2(-21,-39)])
	for i in veranda.size():
		var p := veranda[i]
		if p.z == Belvedere.AXIS:
			p.y += Belvedere.rise(p.x)
			veranda[i] = p
	return {"orchard":orchard, "lantern":lantern, "veranda":veranda}

static func _section(key: String, p: Vector2, yaw: float, layer: int, tones: Array) -> K:
	var at := Vector3(p.x, ENTRY.y, p.y)
	return K.new(key, Transform3D(Basis(Vector3.UP,yaw),at), layer, tones)

func mount(parent: Node3D, layer: int) -> Dictionary:
	var report := {}
	var hulls: Array[AABB] = []
	for step: Callable in assembly(parent,layer,hulls,report):
		step.call()
	return report

# The region queue can spread construction over frames. Only the empty
# island-owned root exists up front; no detached bodies on cancellation.
static func assembly(parent: Node3D, layer: int, hulls: Array[AABB], report: Dictionary = {}) -> Array[Callable]:
	var work: Array[Callable] = []
	if not is_instance_valid(parent) or layer<=0 or layer>0xffffffff:
		push_error("North terraces need an island and its walking layer")
		return work
	var root := Node3D.new()
	root.name = "NorthTerraces"
	parent.add_child(root)
	report["root"] = root
	report["hulls"] = hulls
	var install := func(id: String) -> void:
		if not is_instance_valid(root):
			return
		var kit := _build(id,layer)
		hulls.append_array(kit.install(root).hulls)
		# On the shortest scenery setting the range is halved. Even the
		# end benches must still be visible to a player standing beside one.
		if id.ends_with("_grove"):
			var trim := kit.root.get_node("Fretwork") as MeshInstance3D
			trim.visibility_range_end = 88.
	for key: String in ["courts","west_grove","east_grove"]+HOMES.keys()+GLADES.keys()+["belvedere"]:
		work.append(install.bind(key))
	return work

static func _build(id: String, layer: int) -> K:
	if HOMES.has(id):
		var row: Array = HOMES[id]
		var kit := _section(id,row[0],row[1],layer,row[5])
		Tower.new().build(kit,row[2],row[3],row[4])
		return kit
	if GLADES.has(id):
		var row: Array = GLADES[id]
		var kit := _section(id,row[0],row[1],layer,row[4])
		Garden.new().build(kit,row[2],row[3])
		return kit
	var p := Vector2(0,Belvedere.AXIS) if id=="belvedere" else Vector2.ZERO
	var ground := _section(id,p,0.,layer,STONE)
	match id:
		"courts": Court.new().build(ground,LOT)
		"belvedere": Belvedere.new().build(ground)
		_: Court.new().grove(ground,id=="west_grove")
	return ground
