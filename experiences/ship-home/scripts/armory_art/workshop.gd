# SPDX-License-Identifier: GPL-3.0-or-later
extends "foundry.gd"
## A reusable pattern contains meshes and local transforms only. No nodes,
## per-player data, text, timers or references back to the scene.
const BLADES := ["sword","sabre","rapier","katana","greatsword","twins","daggers"]
const SHAFTS := ["hammer","axe","spear","halberd","glaive","staff","scythe"]
const SOFT := ["gauntlets","bracers","shield","chakram","whip","chain"]
const FIREARMS := ["pistol","revolver","smg","carbine","rifle","shotgun","lmg","marksman","sniper"]
const BOWS := ["bow","crossbow"]
const OPTICS := ["pulse","prism","needle","ion","gravity","beam","plasma","rail","experimental"]
const PAIRS := ["twins","daggers","gauntlets","bracers"]
const SHORT := ["pistol","revolver","pulse","needle","ion","gravity"]
const MARKERS := ["Grip","Support","Tip","Edge","Mount","Mount2"]
var sku: String
var grip: String
var sheath: String
var mods: Array
var mounted: bool
var closed: bool
var case_only: bool
var left: bool
var marks := {}
var pieces := {}
var rig := {}
var tag := {}
var _part := "Body"
var _face := Vector3.RIGHT
var _reach := .065
var _radius := .025


func begin(key: String, style: Dictionary) -> void:
	sku = key
	grip = style.grip
	sheath = style.sheath
	mods = style.mods
	closed = style.closed
	left = style.left
	case_only = style.pose == "case"
	mounted = style.pose != "hand" or closed
	palette(style.color, style.finish)
	for label in MARKERS:
		marks[label] = Vector3.ZERO
	rig["sku"] = key
	rig["back"] = style.pose == "back"
	rig["closed"] = closed
	rig["case"] = case_only
	rig["left"] = left


func part(label: String, at := Vector3.ZERO) -> void:
	var mesh := bake()
	if mesh != null:
		mesh.resource_name = sku + " " + _part
		pieces[_part] = [mesh, pivot]
	_part = label
	pivot = at
	frame = Transform3D.IDENTITY


func finish_pattern() -> Dictionary:
	part("")
	rig["front"] = _face
	return {"members":pieces, "sockets":marks, "rig":rig, "tag":tag}


# The blank maker's strip stays in the shared metalwork. The optional lettering
# is fitted separately to this exact surface, never stored with the pattern.
func cartouche(c: Vector3, length := .064, vertical := false) -> void:
	var along := Vector3.UP if vertical else Vector3.FORWARD
	var upright := Vector3.BACK if vertical else Vector3.UP
	var h := minf(.015, length * .25)
	var half := length * .5
	var origin := c + Vector3.RIGHT * .0014
	block(c, Vector3(.003, length if vertical else h, h if vertical else length), BRASS, .0012)
	var rivet := origin + along * (half - .0035)
	rod(rivet, rivet + Vector3.RIGHT * .0007, .00145, INK, 6)
	var mark := origin - along * (half - .006) + Vector3.RIGHT*.00025
	var u := along*minf(.004,h*.36)
	var v := upright*minf(.004,h*.36)
	rod(mark-Vector3.RIGHT*.0003,mark,.0048,INK,10)
	if sku in BOWS or sku in ["experimental","staff","whip","chain","chakram","scythe"]:
		# Woven shuttle.
		sweep(PackedVector3Array([mark-u,mark+v*.69,mark+u,mark-v*.69]),.00065,PAINT,4,-1.,true)
	elif sku in OPTICS and sku!="rail":
		# Optical axis.
		hoop(mark,Vector3.RIGHT,.003,.00062,PAINT,1.,10,4)
		rod(mark,mark+Vector3.RIGHT*.0004,.0011,BONE,6)
	elif sku in FIREARMS or sku in ["rail","shield","bracers","gauntlets"]:
		# Two cheeks of a dry dock.
		sweep(PackedVector3Array([mark-u+v*.45,mark-v*.72,mark+u+v*.45]),.0008,PAINT,5)
		rod(mark+v*.8,mark-v*.39,.00065,BONE,5)
	else:
		# Split flame of the forge.
		sweep(PackedVector3Array([mark-u*.6,mark-v*.74,mark+u*.54+v*.7]),.0008,PAINT,5)
		rod(mark-v*.65,mark+v,.0007,BONE,5)
	tag = {"at":Transform3D(Basis(along, upright, Vector3.RIGHT), origin+along*.003+Vector3.RIGHT*.0004),
		"width":length - .019, "height":h * .78}


func handle(a: Vector3, b: Vector3, radius := .018, body := LEATHER) -> void:
	var vec := b - a
	var basis := axis(vec)
	var wrap := grip == "wrap"
	var panel := grip == "inlay"
	rod(a, b, radius, BONE if panel else body, 12, radius * .96, .002)
	var path := PackedVector3Array()
	var turns := maxi(4, roundi(vec.length() / (.015 if wrap else .026)))
	var count := turns * 9
	for i in count + 1:
		var t := float(i) / count
		var angle := t * turns * TAU
		var off := basis.x * cos(angle) + basis.y * sin(angle)
		path.append(a + vec * lerpf(.05,.95,t) + off * radius * (.995 - .04*t))
	if not panel:
		sweep(path, .0027 if wrap else .00115, CORD if wrap else INK, 4)
	else:
		for s: float in [-1.,1.]:
			var offset := basis.x * s * radius * .96
			for i in 4:
				var mid := a + vec * (.2 + i*.195) + offset
				var w := basis.y * .005
				var u := vec * .072
				sweep(PackedVector3Array([mid-u,mid+w,mid+u,mid-w]), .0018, JADE, 4,-1.,true)
	rod(b-basis.z*.017, b-basis.z*.006, radius+.002, PAINT, 12)
	for tip: Vector3 in [a,b]:
		rod(tip-basis.z*.004, tip+basis.z*.004, radius+.0025, BRASS, 12, -1., .0015)


func suspension(a: Vector3, b: Vector3, radius := .025, depth := .065,
		facing := Vector3.RIGHT) -> void:
	_face = facing
	_reach = depth
	_radius = radius
	marks.Mount = a - facing * depth
	marks.Mount2 = b - facing * depth


# Wall shoes have two real, coplanar contact pads. The sling sags away from
# the straight chord so the handle and fore-end silhouettes remain legible.
func hanger() -> void:
	if not mounted:
		return
	var a: Vector3 = marks.Mount
	var b: Vector3 = marks.Mount2
	var vec := (b - a).normalized()
	var across := _face.cross(vec).normalized()
	var sling: bool = sheath in ["strap","sling"] or rig.back
	for spot: Vector3 in [a,b]:
		var inner := spot + _face * (_reach - _radius * .42)
		rod(spot, spot+_face*.009, .022, LEATHER if sling else GUN, 10, .020,.002)
		rod(spot+_face*.006, inner, .009, BRASS, 8)
		if sling:
			hoop(spot + _face * .019, across, .014, .0033, BRASS, 1., 12)
		if not sling or sheath=="clip":
			rod(inner - across*.021, inner + across*.021, .007, GUN, 8)
			for side: float in [-1.,1.]:
				var end := inner + across * (side*.021)
				rod(end, end+_face*_radius*.9, .005, COPPER, 7)
	if sling:
		var run := a.distance_to(b)
		var pull := across * clampf(run*.32,.048,.18)
		var along := (b-a)*.24
		var loop := PackedVector3Array([a,a+along+pull*.8,(a+b)*.5+pull,b-along+pull*.8,b])
		for i in loop.size():
			loop[i] += _face * .019
		for i in range(1,loop.size()):
			var from := loop[i-1]
			var to := loop[i]
			var span := (to-from).normalized()
			var width := _face.cross(span).normalized()
			frame = Transform3D(Basis(width,_face,span), (to+from)*.5)
			block(Vector3.ZERO,Vector3(.022,.005,from.distance_to(to)+.005),LEATHER,.0015)
			for side: float in [-1.,1.]:
				rod(Vector3(side*.008,.0025,-from.distance_to(to)*.5),
					Vector3(side*.008,.0025,from.distance_to(to)*.5),.0009,CORD,4)
			frame = Transform3D.IDENTITY
