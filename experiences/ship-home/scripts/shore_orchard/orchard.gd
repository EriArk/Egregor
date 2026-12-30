# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany.gd"
## Orchard rows sit on the same land as the smaller banks. Everything below
## head height on a tree fits a single contact around the trunk and stake.
const Survey = preload("survey.gd")
const Pome = preload("pome_spray.gd")
const Arbor = preload("../city_gardens/arbor.gd")
const FRUIT := [Color("e84232"), Color("e2bd4d"), Color("854c9c")]
const GREEN := [Color("639941"), Color("93af45"), Color("337859")]
const BARK := [Color("825039"), Color("766049"), Color("73433d")]
var _pomes: Pome
var _wood: Arbor

func _init(bench: K) -> void:
	super(bench)
	_pomes = Pome.new(bench)
	_wood = Arbor.new(bench)


# A terminal bud and its short fruit spur. The shoots have a light and
# a heavy side, with the larger fruit carried lower and farther out.
func _cluster(spur: Vector3, direction: Vector3, turn: float, variety: int,
		scale: float, pair: bool) -> void:
	var across := UP.cross(direction)
	var wave := sin(turn * 2.71)
	var knot := spur + (direction * .083 + across * .053 * wave - UP * .077) * scale
	_pomes.twig(spur, knot, scale, turn)
	var unit: float = [.117, .097, .084][variety] * scale
	for i in (2 if pair else 1):
		var phase := turn + i * Pome.GOLDEN
		var low := i == 0
		var join := knot if low else spur.lerp(knot,.48)
		var spread := (.98 if low else -1.08) if pair else .32 * wave
		var reach := .72 + .21 * wave if low else -.32
		var drop := 1.37 + .32 * sin(phase) if low else 1.07
		var socket := join + (across * spread + direction * reach - UP * drop) * unit
		var radius := unit * ((1.02 if low else .84) + .062 * cos(phase*2.))
		var colour: Color = FRUIT[variety]
		_pomes.hang(join,socket,direction,phase,radius,colour,variety)
	var light: Color = GREEN[variety]
	var v := light.lerp(Color("c8df73"), .38)
	for i: float in K.SIDES:
		var at := spur.lerp(knot, .54 + .32 * i)
		var delta := direction * (.11 + .07 * wave) + across * .193 * i + UP * (.03 + .076 * i)
		_wood.leaflet(at,delta*scale,.072*scale,.036*scale,light.darkened(.29),v,
				UP + direction*.72 + across*.34*i,turn+i)


# Each short fan grows out of the opaque heart. At grazing angles the
# adjoining leaf sets overlap, but their lobes face different directions.
func _flush(p: Vector3, tips: PackedVector3Array, size: float, deep: Color, sun: Color,
		phase: float, stride := 1) -> void:
	for j in range(0, tips.size(), stride * 2):
		var tip := tips[j]
		var ray := (tip - p).slide(UP).normalized()
		var tangent := UP.cross(ray)
		var angle := phase + j * Arbor.GOLDEN
		var curl := sin(1.32 * angle)
		var side := cos(angle)
		var ink := deep.lerp(sun, .33 + .19 * curl)
		var root := p.lerp(tip,.27)
		var reach := (tip-p).slide(UP)*.57/size + ray * (.199 + .064 * side) + tangent * (.117 * curl)
		var fall := -.124 + .162 * side
		var face := UP + ray * .64 + tangent * (.54 * curl)
		_wood.leaflet(root, (reach + UP * fall) * size, .092 * size, .041 * size,
				deep, ink.lerp(sun,.41), face, angle)
		if side > .21:
			var left := (reach*.73 - tangent*.191 + UP*(.082+.133*curl))*size
			_wood.leaflet(root, left, .087 * size, .047 * size, ink, sun, UP + ray * .32, angle-.87)


# Streets and service buildings may occupy a former row. Keep every
# viable tree in place before looking for a gap in the same neighbourhood.
# Search near to far, alternating the bearings to avoid lines of identical
# offsets. tree() repeats the complete survey against the finished canopy.
func gap(preferred: Vector2, radius: float, variety: int, bearing: float) -> bool:
	var scale_radius := radius*.84
	var checks := 0
	var survey := k.survey
	var datum := survey.floor_at(preferred)
	for ring in range(1,7):
		var count := 6 + ring*3
		var angle := bearing + (ring%2)*PI/count
		for spoke in count:
			var center := preferred + Vector2.from_angle(angle+spoke*TAU/count)*(1.20*ring)
			var patch := Survey.footprint(center,Vector2.ONE*scale_radius*2.)
			if not survey.permits(patch,true) or absf(survey.floor_at(center)-datum)>.92:
				continue
			var slope := survey.levels(patch)
			if not _rootable(slope):
				continue
			if tree(center,scale_radius,variety,bearing):
				return true
			checks += 1
			if checks>=3:
				return false
	return false


static func _rootable(grade: Vector2) -> bool:
	return grade.is_finite() and grade.x>=-.56 and grade.y-grade.x<=1.32


func tree(p: Vector2, radius: float, variety: int, bearing: float) -> bool:
	var lot := Survey.footprint(p,Vector2.ONE*radius*2.)
	if not k.begin(lot,true):
		return false
	var grade := k.survey.levels(lot)
	var y := k.survey.floor_at(p)
	if not _rootable(grade):
		return false
	var s := radius*.50
	var sun := ray(bearing)
	var foot := Survey.point(p,y)
	var elbow := UP*(.87+.15*s)-sun*.089
	var fork := UP*(1.96+.13*s)+sun*.124
	var height: float = [1.45,1.91,1.38][variety]
	var zenith := fork + (UP * height - sun * (.165 + .157 * cos(bearing))) * s
	var bark: Color = BARK[variety]
	k.place(foot)
	var bow := sun.cross(UP)
	var trunk_path := PackedVector3Array([-UP*.25,UP*.15,elbow,
		elbow.lerp(fork,.51)+bow*.044,fork,fork.lerp(zenith,.48)-bow*.075,zenith])
	_wood.stem(trunk_path,PackedFloat32Array([.28*s,.194*s,.157*s,.148*s,.136*s,.091*s,.038*s]),
		bark,9,bearing)
	# A slightly bowed standard. The stake and both bindings stay within
	# the trunk contact. Only flexible roots and grass extend below it.
	var stake := sun*.194
	var ground := k.survey.floor_at(p+Survey.xz(stake))
	k.rod(stake+UP*(ground-y-.16),stake+UP*2.16,.047,K.HONEY,K.WOOD,.041,6)
	k.solid(UP*.98,Vector3(.52,2.44,.52))
	k.use(K.CARVING)
	for i in 5:
		var toe := ray(i*TAU/5.+bearing)*s*(.42+.16*cos(i*2.7))
		toe.y = k.survey.floor_at(p+Survey.xz(toe))-y
		_wood.stem(PackedVector3Array([UP*.29,toe*.48+UP*.039,toe-UP*.094]),
			PackedFloat32Array([.121*s,.085*s,.016]),K.BEAM,5,i+bearing)
		grass(toe-UP*.026,.28+.075*sin(i*3.3),bearing+i)
	for h: float in [.57,1.63]:
		var knot := stake+UP*h
		var trunk := elbow.lerp(fork,(h-elbow.y)/(fork.y-elbow.y)) if h>elbow.y else elbow*h/elbow.y
		for side: float in K.SIDES:
			k.beam(trunk+UP.cross(sun)*side*.123*s,knot+UP*.048*side,.049,.046,K.HONEY)
		k.drum(knot,.058,.123,K.CU,K.METAL,-1.,6)
	# Leave sky between the tiers. The pear keeps a high leader, the apple
	# opens to the sun and the older plum carries pendulous outer boughs.
	var green: Color = GREEN[variety]
	var dark := green.lerp(PINE,.61).darkened(.26)
	var pale := green.lerp(Color("c4db66"),.48)
	var pine := green.lerp(dark,.48)
	var crown_width: float = [.71,.52,.65][variety]
	k.use(K.FRAME)
	var ridge := _wood.cluster(zenith,sun,Vector3(crown_width,.53,.62)*s,green,pale,bearing,8,-.17)
	var leader := trunk_path[-2]
	_wood.cluster(leader,-sun,Vector3(.58,.49,.58)*s,dark,green,bearing+.67,7,.18)
	k.use(K.CARVING)
	var high := zenith + (sun*.21 + bow*.25 + UP*.18)*s
	_wood.stem(PackedVector3Array([zenith,high]),PackedFloat32Array([.031*s,.011*s]),bark,4,bearing)
	var upper := _wood.cluster(high, bow, Vector3(.42,.44,.37)*s,green,pale,bearing+2.1,6,.15)
	k.use(K.INSIDE)
	_flush(zenith,ridge,s,pine,pale,bearing)
	_flush(high,upper,.87*s,green,pale,bearing+1.8,2)
	for i in 5:
		var turn := bearing + i * Arbor.GOLDEN + .134 * sin(i * 3.17 + bearing)
		var side := ray(turn)
		var across := UP.cross(side)
		var phase := turn + variety * 1.49
		var wave := sin(phase * 1.69)
		var lift := .27 + .073 * i + .103 * cos(phase)
		var band := float(i) / 4.
		var root := trunk_path[3].lerp(fork,.88) if i == 0 else fork.lerp(leader,.172*i-.096)
		var reach := .998 - .13 * band + .115 * wave
		if variety == 1:
			reach -= .31 * band
			lift += .107
		elif variety == 2:
			lift -= .164 * band
			reach += .073
		var grade_lift := clampf(grade.y-y,.0,.34)
		var outer := root + (side*reach + UP*lift)*s + UP*grade_lift
		var sweep := across * (.18 * cos(phase*1.32)) * s
		var elbow2 := root.lerp(outer,.48) + sweep - UP * .074 * s
		var top := outer + (UP * (.365 + .094 * wave) + side * (.06 + .078 * wave))*s
		var top_turn := top.lerp(outer,.48) + (.08*side - .041*across)*s
		var start := root.lerp(elbow2,.48) - (UP*.044 + across*.032)*s
		var shoulder := elbow2.lerp(outer,.61) + (UP*.021 + across*.051)*s
		var wood := bark.lerp(K.BEAM,.23 + .14*wave)
		var tint := green.lerp(pale,.19 + .13*cos(turn))
		k.use(K.FRAME)
		_wood.stem(PackedVector3Array([root,start,elbow2,shoulder,outer,top_turn,top]),
				PackedFloat32Array([.099*s,.084*s,.069*s,.054*s,.041*s,.028*s,.014*s]),wood,6,turn)
		var form := Vector3(.513-.049*band,.432+.055*cos(phase),.531+.051*wave)*s
		var tips := _wood.cluster(top,side,form,dark,tint,turn,7,-.23)
		# The lateral is rooted on a real ring of the parent sweep, and
		# travels with the small shade leaves and fruit at the 72 m cut.
		k.use(K.CARVING)
		var hand := -1. if i % 2 else 1.
		var sister := elbow2 + (side*.156 + across*hand*.455 + UP*(.34+.101*wave))*s
		var crook := elbow2.lerp(sister,.45) + (side*.084 - UP*.063)*s
		_wood.stem(PackedVector3Array([elbow2,crook,sister]),
				PackedFloat32Array([.042*s,.031*s,.012*s]),wood,5,phase)
		var hem := _wood.cluster(sister,across*hand,Vector3(.408,.331,.428)*s,dark,green,phase+.68,6,-.17)
		var tuft := top + (across*.264 + UP*(.291+.047*wave) - side*.115)*s
		_wood.stem(PackedVector3Array([top,tuft]),PackedFloat32Array([.018*s,.009*s]),wood,4,phase)
		_wood.cluster(tuft,side,Vector3(.379,.353,.411)*s,pine,tint.lerp(pale,.61),phase+2.1,6,.17)
		var spur := outer + (side*(.378+.041*wave) - across*hand*.115 + UP*.052)*s
		var branch := outer.lerp(spur,.58) + (UP*.061-across*.042)*s
		_wood.stem(PackedVector3Array([outer,branch,spur]),
				PackedFloat32Array([.034*s,.024*s,.015*s]),wood,4,phase+.26)
		if i < 4:
			_cluster(spur,side,phase,variety,s,i==0 or i==2)
		else:
			_wood.leaflet(spur,(side*.266-UP*.18)*s,.081*s,.056*s,dark,tint,UP+side,phase)
		k.use(K.INSIDE)
		_flush(top,tips,s,pine,tint.lerp(pale,.29),phase)
		_flush(sister,hem,s*.79,dark,tint,phase+.62,2)
		_wood.leaflet(branch,(side*.207+across*.124-UP*.133)*s,.091*s,.061*s,pine,green,
				UP+side*.71,phase+.51)
	return k.finish_plot("tree","orchard",.62)


func shrub(p: Vector2, radius: float, role: String, bearing: float) -> bool:
	var lot := Survey.footprint(p,Vector2.ONE*2.*radius)
	if not k.begin(lot,false):
		return false
	var grade := k.survey.levels(lot)
	if not grade.is_finite() or grade.x < -.56 or grade.y-grade.x > .57:
		return false
	var dye: Array = SPECIES[role]
	k.use(K.CARVING)
	for i in 3:
		var turn := bearing+i*2.33
		var q := p+Survey.xz(ray(turn))*(.30*radius)
		var base := Survey.point(q,k.survey.floor_at(q))
		var size := radius*(.58-.075*i)
		var green: Color = dye[3]
		var bud := base+UP*size*.64
		lobe(bud,Vector3(1.,.86,1.)*size,green.lerp(FERN,.36*i),turn)
		fan(bud+UP*size*.48,.61*size,green,turn,6)
		k.use(K.INSIDE)
		for j in 3:
			var where := bud+(ray(turn+.67*(j-1))*.83+UP*.35)*size
			k.rod(bud,where,.012,STEM,K.LEAF,.008,3)
			lobe(where,Vector3.ONE*.064,dye[i%2],turn+j,4)
		k.use(K.CARVING)
	return k.finish_plot("shrub",role,.50)
