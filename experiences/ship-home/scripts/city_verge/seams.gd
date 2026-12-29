# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The meadow frontage is outside the deeds. No new door, navigation
## destination, lawn job, clock or resource on a resident actor.
const Plan = preload("../nearshore/plan.gd")
const District = Plan.District
const K = preload("../nearshore_arch/joinery.gd")
const Ribbon = preload("ribbon.gd")
const Survey = preload("survey.gd")
const N := Vector2.UP
const E := Vector2.RIGHT
const S := Vector2.DOWN
const W := Vector2.LEFT
const OUT := 1
const LINK := 2
# Glaze, inner coping, paving, flush night marks, weathering; low growth,
# sunlit leaves, flowers and the local cross-street paving.
const PAINT := {
	"college":["10858b","f1dbb4","b9aaa1","8feee1",.21,"316e61","83b75e","ee8f91","d7c3a3"],
	"residence":["9e5c38","ebc782","b4957e","ffcb72",.39,"4d773c","a6bd4f","f58859","e0b97b"],
	"forge":["bb5b36","e7aa50","485761","ffd290",.58,"476956","919c5c","d9924d","ab7751"],
	"depot":["247785","f3b44d","647073","96ece1",.34,"3c675b","76a473","ffbd55","c7925f"],
	"utility":["197b76","bce3d5","c1af94","84e9ea",.28,"256e60","81bc79","c3e17b","dac99c"]
}
# Optional exclusion feed for the existing CityCover survey. Keep the
# unpaved lobes open to the wild seed rather than clearing a whole lot.
var reserved: Array[Rect2] = []

func mount(origin: Node3D, layer: int, plan: Plan) -> Dictionary:
	if not is_instance_valid(origin) or layer <= 0 or layer > 0xffffffff or not plan:
		push_error("City verge needs an island, walking layer and Plan")
		return {}
	reserved.clear()
	var root := Node3D.new()
	root.name = "MeadowFronts"
	origin.add_child(root)
	var hulls: Array[AABB] = []
	var survey := Survey.new(plan)
	for id: String in PAINT:
		var palette: Array = PAINT[id]
		var kit := K.new("verge_"+id,Transform3D.IDENTITY,layer,palette)
		var rim := Ribbon.new(kit,survey,palette)
		match id:
			"college": _college(rim)
			"residence": _homes(rim)
			"forge": _foundry(rim)
			"depot": _freight(rim)
			"utility": _energy(rim)
		rim.install(root)
		hulls.append_array(kit.hulls)
		reserved.append_array(rim.reserved)
	return {"root":root,"hulls":hulls}

# Each chain runs clockwise along the finished floor. Keys give the
# along-street coordinate, reach into the meadow, and optional opening.
# OUT continues the footway down to grade. LINK lands on a second slab.
# Neighbouring sides share a quarter ellipse, including the drain.
static func _college(rim: Ribbon) -> void:
	var r: Rect2 = District.LOTS.college[0]
	# Broad north crescent behind the lecture tiers, smaller fan beneath
	# the reading deck. The meridian's two piers frame the eastern walk.
	rim.chain("college",[
		[N,[[r.position.x,1.9],[46.,6.2],[55.,7.8,OUT],[63.,5.6],
			[72.,9.8,OUT],[77.,9.8,OUT],[91.,5.3],[105.,7.7],[r.end.x,9.2]]],
		[E,[[r.position.y,9.2],[-65.,6.3],[-56.,4.5],[-48.,8.7],
			[-42.,10.6,OUT],[-38.,10.6,OUT],[-28.,5.6],[-17.,7.7],[r.end.y,6.5]]],
		[S,[[r.end.x,6.5],[113.,4.6],[105.,6.4,OUT],[99.,1.65]]]])
	# The south wing backs onto a steep cut to the park. Dress only its
	# free east side, leaving the court, south portico and tram approach.
	var wing: Rect2 = District.LOTS.campus[0]
	rim.chain("campus",[[E,[[wing.position.y,1.55],[.3,4.7],[7.,3.85,OUT],[13.,1.45]]]])

static func _homes(rim: Ribbon) -> void:
	var r: Rect2 = District.LOTS.residence[0]
	var west: Rect2 = District.LOTS.utility[0]
	var east: Rect2 = District.LOTS.college[0]
	var energy := r.position.x - west.end.x
	var school := east.position.x - r.end.x
	# Continue the two cross streets of the winter gardens. These are
	# public crossings between edges, clear of the private through halls.
	rim.chain("residence",[
		[W,[[-31.,1.7],[-35.,3.4],[-38.,energy,LINK],[-42.,energy,LINK],
			[-47.,3.45],[-54.,4.4,OUT],[-64.,7.8],[-75.,5.4],[-83.,8.5,OUT],
			[-92.,5.6],[r.position.y,7.1]]],
		[N,[[r.position.x,7.1],[-49.,5.9],[-44.5,7.9,OUT],[-33.,4.6],
			[-22.,7.6],[-12.,9.2],[-3.,6.4],[8.,4.4],[17.5,8.4,OUT],[r.end.x,7.3]]],
		[E,[[r.position.y,7.3],[-91.,5.1],[-86.,4.4,OUT],[-82.,1.7]]]])
	rim.chain("residence",[[E,[[-72.,1.25],[-64.,1.95],[-59.,school,LINK],
			[-55.,school,LINK],[-50.,1.95],[-47.,1.25]]]])

static func _foundry(rim: Ribbon) -> void:
	var r: Rect2 = District.LOTS.forge[0]
	# The north edge is the power feed. Leave the tram and the full
	# eastern entry bare. On the apron side even the widest nose ends
	# west of X -55. Broad rust-coloured skirts follow the crane feet.
	rim.chain("forge",[
		[E,[[47.,1.6],[55.,3.45],[62.,5.15,OUT],[69.,4.35],[r.end.y,5.75]]],
		[S,[[r.end.x,5.75],[-75.,4.4],[-87.,7.45,OUT],[-94.,5.2],
			[-109.,8.2],[-126.,5.4],[-138.,7.4,OUT],[r.position.x,8.6]]],
		[W,[[r.end.y,8.6],[65.,5.3],[54.,4.8],[42.,8.9,OUT],
			[38.,8.9,OUT],[23.,5.8],[11.5,1.65]]]])

static func _freight(rim: Ribbon) -> void:
	var r: Rect2 = District.LOTS.depot[0]
	# South outlets on the two open service alleys. The west bevel is
	# deliberately under one metre wide along the launch exclusion.
	rim.chain("depot",[
		[E,[[r.position.y,1.85],[80.,5.8,OUT],[93.,4.65],[107.,7.2],[r.end.y,6.8]]],
		[S,[[r.end.x,6.8],[80.,4.4],[68.,6.1],[62.,8.5,OUT],[58.,8.5,OUT],
			[47.,5.2],[36.,8.5,OUT],[32.,8.5,OUT],[22.,4.2],[13.,4.7],[r.position.x,2.4]]],
		[W,[[r.end.y,.81],[100.,.84],[85.6,.79]]]])
	# Keep the depot ramp, sorting junction and passenger lift untouched.
	rim.chain("depot",[[N,[[10.,1.15],[23.,2.18],[34.,2.45,OUT],[48.,1.8],
			[60.,2.45,OUT],[74.,2.28],[81.,1.2]]]])

static func _energy(rim: Ribbon) -> void:
	var r: Rect2 = District.LOTS.utility[0]
	rim.chain("utility",[
		[W,[[-4.,1.6],[-16.,6.7,OUT],[-26.,5.15],[-33.,7.15,OUT],
			[-43.,4.4],[r.position.y,6.1]]],
		[N,[[r.position.x,6.1],[-124.,6.3,OUT],[-112.,4.7],[-102.,7.2,OUT],
			[-90.,5.3],[-79.,7.7],[-67.,1.75]]]])
