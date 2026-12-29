# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Threshold's discontinuous outcrop belt. Only the strike corridors are
## authored here. Survey follows the ground and Strata carves the joints.
const Survey = preload("survey.gd")
const Strata = preload("strata.gd")
const Faces = preload("faces.gd")
const Scree = preload("scree.gd")
const Site = Survey.Site

# Endpoints in island XZ, half-width, exposed relief, high divide, seed.
# Leave the pass behind the north terraces open, turn two spurs towards
# the college green and keep the southern approach clear to the horizon.
const STRIKES := {
	"Pass": [
		[Vector2(-154,-85),Vector2(-98,-122),9.1,16.,false,3],
		[Vector2(-92,-143),Vector2(-16,-164),13.4,25.,true,7]],
	"Divide": [
		[Vector2(8,-190),Vector2(82,-168),14.8,28.,true,12],
		[Vector2(76,-151),Vector2(117,-111),10.2,15.,false,14]],
	"Orchard": [
		[Vector2(177,-23),Vector2(166,55),11.2,23.5,true,17],
		[Vector2(216,32),Vector2(182,88),12.1,17.,false,20]],
	"Sound": [
		[Vector2(161,104),Vector2(120,164),12.3,18.,true,22],
		[Vector2(114,178),Vector2(49,161),9.3,12.5,false,25]],
	"Head": [
		[Vector2(-85,121),Vector2(-155,126),10.7,14.6,false,31],
		[Vector2(-188,128),Vector2(-225,72),13.7,23.,true,36]],
	"Bluff": [
		[Vector2(-218,67),Vector2(-191,3),11.2,19.2,true,38],
		[Vector2(-188,-13),Vector2(-161,-76),9.5,12.8,false,41]]
}
# Only these three faults continue into the surf. Spokes run in reverse
# along the coast so the undercut faces the sea, away from the dry ridge.
const SHORE := {
	"Divide": [Vector2(89.6,86.6),103,10.9,14.1],
	"Orchard": [Vector2(5.4,2.3),111,11.8,10.8],
	"Head": [Vector2(49.3,46.1),122,12.2,12.6]
}
var reserved: Array[Rect2] = []

func mount(origin: Node3D, layer: int, trail, layout: Dictionary) -> Dictionary:
	reserved = []
	var root := Node3D.new()
	root.name = "ThresholdCrags"
	var rock := StaticBody3D.new()
	rock.name = "Ledges"
	rock.collision_layer = layer
	rock.collision_mask = 0
	root.add_child(rock)
	var survey := Survey.new(trail,layout)
	var paint := Faces.mineral()
	var hulls: Array[AABB] = []
	for label: String in STRIKES:
		var sector := Faces.new()
		for corridor: Array in STRIKES[label]:
			var high: bool = corridor[4]
			var bed := Survey.Bed.new(corridor[0],corridor[1],corridor[2],corridor[3],
					Survey.DIVIDE if high else Survey.BENCH,corridor[5],22 if high else 19,3)
			var rows := survey.trace(bed)
			if not _expose(survey,sector,bed,rows,hulls):
				continue
			var spur := Survey.branch(bed,rows,false)
			_expose(survey,sector,spur,survey.trace(spur),hulls)
			if high:
				var fin := Survey.branch(bed,rows,true)
				_expose(survey,sector,fin,survey.trace(fin),hulls)
		if SHORE.has(label):
			var arc: Array = SHORE[label]
			var shelf := survey.littoral(arc[0],arc[1],arc[2],arc[3])
			_expose(survey,sector,shelf,survey.trace(shelf),hulls)
		sector.install(rock,label,paint)
	origin.add_child(root)
	return {"root":root,"hulls":hulls}

func _expose(survey: Survey, sector: Faces, bed: Survey.Bed, rows: Array[Survey.Station],
		hulls: Array[AABB]) -> bool:
	if rows.is_empty():
		return false
	var cuts := Strata.carve(survey,bed,rows)
	var blocks: Array[AABB] = []
	var plots: Array[Rect2] = []
	# Never reserve one box from the foot to the far summit. Each block
	# owns whole triangles and shares its boundary ring with the next.
	var first := 0
	for i in bed.pieces:
		var last := roundi(float((i+1)*bed.bays)/bed.pieces)
		var box := AABB(cuts[first].points[0],Vector3.ZERO)
		for j in range(first,last+1):
			for v: Vector3 in cuts[j].points:
				box = box.expand(v)
		var plot := Rect2(box.position.x,box.position.z,box.size.x,box.size.z).grow(.72)
		# The flight service adds its own 3.1 m clearance in solid().
		if not survey.clear(plot.grow(3.1)):
			return false
		plots.append(plot)
		blocks.append(box)
		first = last
	Scree.scatter(survey,bed,rows,cuts,sector,blocks,plots)
	sector.join(cuts)
	reserved.append_array(plots)
	hulls.append_array(blocks)
	return true
