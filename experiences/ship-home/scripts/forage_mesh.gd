# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## FieldFauna shares one plant across the patch. Keep the anchor at ground
## level as each instance shrinks from full stock to 43% after feeding.
const Berry := preload("forage_berry.gd")
const Cuticle := Berry.Cuticle
const U := Vector3.UP
# FieldFauna's fox, crow, snake and spider accents. Multiple biomes share
# each accent, so a caller that knows the habitat can name it explicitly.
const ACCENTS := {"ffda75":"orchard","ffe089":"autumn","ddff84":"reed","83fff5":"fen"}
# Berry radius and height, leaf half-width and rise (metres), basal blush,
# shaded leaf and sunlit midrib. The caller always owns the ripe colour.
const FORMS := {
	"orchard":[.052,.106,.048,.098,"ce4928","226143","b1d750"],
	"autumn": [.050,.121,.043,.088,"bc3929","625334","e0b549"],
	"steppe": [.055,.090,.032,.073,"d87522","6a672e","e8cd6a"],
	"reed":   [.040,.135,.024,.159,"649736","2a6c45","b9df6b"],
	"fen":    [.049,.124,.052,.097,"5261bc","205558","82d9a0"],
	"prism":  [.047,.129,.033,.136,"724abd","27416f","63d7db"],
	"ember":  [.048,.132,.036,.113,"b04964","502f48","ee8552"],
	"canopy": [.051,.116,.054,.124,"c15c21","164944","92d96a"],
	"reef":   [.054,.119,.031,.151,"a84286","164a62","73e8ce"]}

# Emergence, opening of the stalks and phase around the collar.
# A branching wetland rosette and a loose tuft in scree should still
# read differently after their colours merge on the distant mesh.
const SHOOTS := {
	"orchard":[Vector3(.096,.134,.153),Vector3(.21,.12,.24),.72],
	"autumn":[Vector3(.138,.097,.148),Vector3(.11,.32,.14),.23],
	"steppe":[Vector3(.099,.154,.106),Vector3(.39,.20,.37),1.18],
	"reed":[Vector3(.148,.136,.118),Vector3(.09,.18,.12),.45],
	"fen":[Vector3(.111,.096,.155),Vector3(.34,.43,.19),.88],
	"prism":[Vector3(.112,.144,.125),Vector3(.18,.09,.16),1.30],
	"ember":[Vector3(.146,.108,.113),Vector3(.10,.39,.37),.39],
	"canopy":[Vector3(.152,.119,.098),Vector3(.29,.42,.23),.94],
	"reef":[Vector3(.092,.123,.154),Vector3(.28,.28,.28),.72]}


static func plant(berry: Color, reef: bool, biome := "") -> ArrayMesh:
	return grow(berry,reef,biome).mesh()


static func grow(berry: Color, reef: bool, biome := "") -> Berry:
	var kind: String = ACCENTS.get(berry.to_html(false),"orchard")
	if reef:
		kind = "reef"
	elif biome in Berry.SKIN:
		kind = biome
	var recipe: Array = FORMS[kind]
	var blush := Color(recipe[4])
	var leaf := Color(recipe[5])
	var tip := Color(recipe[6])
	var bush := Berry.new()
	var stems: Array = SHOOTS[kind]
	for i in 8:
		_leaf(bush,i,recipe[2],recipe[3],leaf,tip,kind)
	for i in 3:
		var phi: float = stems[2]+2.1*i
		var d := Vector3(cos(phi),0.,sin(phi))
		var axis: Vector3 = (U+d*stems[1][i]).normalized()
		var scale := 1.+.058*sin(2.7*i-.8)
		var radius: float = recipe[0]*scale
		var height: float = recipe[1]*scale
		var socket: Vector3 = d*(.054+.005*i)+U*stems[0][i]
		bush.stalk(-U*.010,socket,axis,d,leaf,reef)
		if reef:
			bush.polyp(socket,axis,d,radius,height,berry,blush,i*2.4)
		else:
			bush.fruit(kind,socket,axis,d,radius,height,berry,blush,leaf.lerp(tip,.42),i*2.4)
	return bush


# Folded blades curl out around the fruit. On the reef the blades become
# upright, wavy ribbons with a pale edge and a shared underwater lean.
static func _leaf(bush: Berry, i: int, width: float, rise: float, shade: Color,
		sun: Color, kind: String) -> void:
	var sea := kind=="reef"
	var d := Vector3(cos(2.4*i),0.,sin(2.4*i))
	var side := d.cross(U)
	var length := (.193 if sea else .204)+.022*sin(3.7*i)
	var high := rise*(1.+.25*cos(2.7*i))
	if kind in ["autumn","steppe"]:
		high *= .49+.38*absf(sin(i*2.7))
	elif kind=="fen":
		high *= .64
	elif kind=="reed":
		length *= .82
	elif kind=="prism":
		length *= .89
	var reach := d*length+U*high
	var rows := 6 if sea else 4
	var start := bush.points.size()
	var parallel := kind in ["steppe","reed","prism","reef"]
	var margin := Cuticle.MARGIN*(1. if i%2 == 0 else -1.)
	var age := .085*sin(i*3.7+.35)
	bush.vertex(-U*.005,shade.darkened(.36),Cuticle.midrib(0.,parallel))
	for j in rows:
		var t := (j+1.)/(rows+1.)
		var arch := sin(PI*t)
		var span := width*pow(arch,.74)*(.74+.54*t)
		var spine := reach*t+side*.021*arch*sin(i*3.2+.81)
		spine += U*(.044*arch*t)
		# Hold the blade below the fruit to its shoulder. Beyond that
		# point the vein can sweep up or curl back to the soil. Reuse
		# the outer two rows in the distance cut, including their bend.
		var fold := .29
		var bias := .0
		var stroke := .0
		match kind:
			"reef":
				spine += side*.017*sin(t*TAU+i)*arch+Vector3.RIGHT*.030*t*t
				span *= .81+.21*cos(2.*TAU*t+i)
			"autumn", "canopy":
				span *= [.74,.95,1.19,.71][j] if kind=="autumn" else [.61,.94,1.07,1.2][j]
				fold = .17 if kind=="autumn" else .37
				bias = .18*sin(i*2.6+2.*t)
				spine += side*(.016*t*arch) - U*(.013*arch)
			"steppe":
				span *= 1.18-.55*t
				fold = .46
				bias = -.16*arch
				stroke = .23
			"reed":
				span *= .71+.27*arch
				spine += (d*.03-U*.032)*arch
				fold = .53
				stroke = .17
			"fen":
				span *= [.71,.93,1.21,1.09][j]
				fold = .10
				spine -= U*(.025*arch)
				bias = .19*arch
				stroke = .10
			"prism":
				span *= [.55,.84,1.23,.87][j]
				fold = .58
				spine -= U*.017*arch
				stroke = .31
			"ember":
				span *= [.88,1.15,.81,.64][j]
				fold = .45
				bias = .22*sin(i*1.7+3.*t)
				spine += (side*.027-U*.018)*arch
				stroke = .21
		var roll := .31*sin(i*1.6+3.*t)
		var rim := (side+U*roll)*span
		var tint := shade.lerp(sun,t*.75+age*arch).darkened(.12*arch)
		var rim_light := tint.lightened(.14 if sea else stroke)
		var rim_dark := tint.lightened(.21) if sea else tint.darkened(.13)
		var vein := Cuticle.midrib(t+.32*age*arch,parallel)
		bush.vertex(spine-rim*(1.+bias),rim_light,vein-margin)
		bush.vertex(spine+U*span*fold,tint.lerp(sun,.39),vein)
		bush.vertex(spine+rim*(1.-bias),rim_dark,vein+margin)
	bush.vertex(reach+(Vector3.RIGHT*.030 if sea else Vector3.ZERO),sun,Cuticle.midrib(1.,parallel))
	bush.blade(start,rows)
	bush.blade(start,rows,true)
