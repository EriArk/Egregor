# SPDX-License-Identifier: GPL-3.0-or-later
extends "../shore_orchard/botany.gd"
## Non-harvestable park trees and civic borders. Follow the orchard's
## palette and finish while keeping independent local growth habits.
const Crowns = preload("botany_crowns.gd")
const Beds = preload("botany_beds.gd")
const Site = preload("../nearshore/site.gd")
const JADE := Color("197273")
const PEARL := Color("f0dfbc")
const BRONZE := Color("c2804c")
var _trees: Crowns
var _beds: Beds
var specimens: Array[Dictionary] = []

func _init(layer: int, label: String) -> void:
	super(K.new(K.Survey.new([Site.RADIUS, Site.ANGLE, "ridge"], [], []), layer))
	k.root.name = label
	k.body.name = "TreeAndBedContacts"
	_trees = Crowns.new(k)
	_beds = Beds.new(k)

func publish(parent: Node3D) -> Dictionary:
	var finish := K.Finish.shared()
	var triangles := 0
	for i in k.sheets.size():
		var data := k.sheets[i]
		if data.indices.is_empty():
			continue
		var draw := MeshInstance3D.new()
		draw.name = ["GardenOutline", "LeafBanks", "BudsAndInlay"][i]
		draw.mesh = data.mesh()
		draw.material_override = finish
		# Near halves the range measured from the batch centre. The
		# closest buds must remain visible at both ends of a long verge.
		var span := draw.mesh.get_aabb().size
		var minimum := Vector2(span.x, span.z).length() + 14.
		draw.visibility_range_end = maxf([440., 101., 56.][i], minimum)
		draw.visibility_range_end_margin = 3.
		draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		draw.add_to_group(&"scenery_lod")
		k.root.add_child(draw)
		triangles += roundi(data.indices.size() / 3.)
	if not k.root.get_parent():
		parent.add_child(k.root)
	return {"root":k.root, "hulls":k.hulls, "trees":specimens, "triangles":triangles}

func tree(at: Vector3, height: float, kind: String, turn: float) -> void:
	k.place(at, turn)
	k.use(K.FRAME)
	var slender := kind == "spire"
	var radius := (.034 if slender else .043) * height
	var fork := UP * height * (.64 if slender else .395)
	var shape := CylinderShape3D.new()
	shape.radius = radius * 1.08
	shape.height = fork.y + .16
	var trunk := CollisionShape3D.new()
	trunk.position = at + fork * .5 - UP * .08
	trunk.shape = shape
	k.body.add_child(trunk)
	_trees.grow(height, kind, radius, fork, turn)
	k.seal()
	specimens.append({"base":at, "kind":kind, "height":height, "bounds":k.hulls.back()})
	k.place()

func drift(at: Vector3, turn: float, colour: Color, scale_m: float) -> void:
	k.place(at, turn)
	_beds.drift(scale_m, turn, colour)
	k.place()

# TidalPark calls these orchard hooks in the local frame of each
# crescent. The borders also use flower(), in the island frame.
func lobe(p: Vector3, r: Vector3, colour: Color, turn: float, _sides := 7) -> void:
	_beds.cushion(p, r, colour, turn)

func fan(p: Vector3, length: float, colour: Color, turn: float, n := 7) -> void:
	_beds.rosette(p, length, colour, turn, n)

func spike(start: Vector3, size: float, turn: float, colour: Color) -> void:
	_beds.spire(start, size, turn, colour)

func flower(p: Vector3, scale: float, role: String, turn: float, secondary := false) -> void:
	_beds.flower(p, scale, turn, SPECIES[role], secondary)
