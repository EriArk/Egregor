# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany.gd"
## Orchard rows sit on the same land as the smaller banks. Everything below
## head height on a tree fits a single contact around the trunk and stake.
const Survey = preload("survey.gd")
const FRUIT := [Color("ff653e"),Color("ffc24d"),Color("cf4663")]
const GREEN := [Color("4c934c"),Color("6caa46"),Color("34815d")]

func _init(bench: K) -> void:
	super(bench)

func _cluster(spur: Vector3, direction: Vector3, turn: float, fruit: Color, scale: float) -> void:
	var across := UP.cross(direction)
	var knot := spur + (direction*.081-UP*.173)*scale
	k.rod(spur,knot,.021*scale,K.BEAM,K.WOOD,.014*scale,4)
	for i in 3:
		var stem := knot + (across*(i-1)*.123+direction*(.06 if i==1 else -.034))*scale
		var p := stem - UP*scale*(.13 if i!=1 else .295)
		k.rod(knot,p,.011*scale,K.OAK,K.WOOD,.008*scale,3)
		lobe(p,Vector3(.112,.125,.112)*scale,fruit.lightened(.058*i),turn+i,6)
	leaf(knot,(direction*.22+across*.13+UP*.046)*scale,.071*scale,SAGE)
	leaf(knot,(direction*.15-across*.19-UP*.077)*scale,.064*scale,FERN)

func tree(p: Vector2, radius: float, variety: int, bearing: float) -> bool:
	var lot := Survey.footprint(p,Vector2.ONE*radius*2.)
	if not k.begin(lot,true):
		return false
	var grade := k.survey.levels(lot)
	var y := k.survey.floor_at(p)
	if not grade.is_finite() or grade.x < -.56 or grade.y-grade.x > 1.32:
		return false
	var s := radius*.50
	var sun := ray(bearing)
	var foot := Survey.point(p,y)
	var elbow := UP*(.87+.15*s)-sun*.089
	var fork := UP*(1.96+.13*s)+sun*.124
	var zenith := fork+UP*(1.37+.17*variety)*s-sun*.31*s
	k.place(foot)
	k.rod(-UP*.22,elbow,.237*s,K.BEAM,K.WOOD,.156*s,8)
	k.rod(elbow,fork,.159*s,K.OAK.darkened(.24),K.WOOD,.133*s,7)
	k.rod(fork,zenith,.143*s,K.BEAM,K.WOOD,.062*s,6)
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
		k.rod(UP*.27,toe-UP*.073,.099*s,K.BEAM,K.WOOD,.028,5)
		grass(toe-UP*.026,.28+.075*sin(i*3.3),bearing+i)
	for h: float in [.57,1.63]:
		var knot := stake+UP*h
		var trunk := elbow.lerp(fork,(h-elbow.y)/(fork.y-elbow.y)) if h>elbow.y else elbow*h/elbow.y
		for side: float in K.SIDES:
			k.beam(trunk+UP.cross(sun)*side*.123*s,knot+UP*.048*side,.049,.046,K.HONEY)
		k.drum(knot,.058,.123,K.CU,K.METAL,-1.,6)
	# A shaded volume ties the separate sunlit clusters together. Unequal
	# uphill/downhill fans create gaps through which the roof is still seen.
	var green: Color = GREEN[variety]
	k.use(K.FRAME)
	lobe(zenith,Vector3(.96,.77,.88)*s,green.lightened(.066),bearing,9)
	lobe(fork+UP*.65*s,Vector3(.97,.70,.91)*s,green.darkened(.24),bearing+.7,8)
	for i in 5:
		var turn := bearing+i*TAU/5.+.13*sin(i*2.71)
		var side := ray(turn)
		var reach := .92+.142*cos(turn*1.71)
		var stem := fork + (side*reach+UP*(.36+.37*(i%2)))*s
		stem.y += grade.y-y
		var top := stem + UP*s*(.35+.18*sin(turn))
		k.use(K.FRAME)
		k.rod(fork,stem,.092*s,K.BEAM,K.WOOD,.048*s,5)
		k.rod(stem,top,.048*s,K.BEAM,K.WOOD,.028*s,4)
		var tint := green.lerp(SAGE,.065*(i%3))
		lobe(top,Vector3(.76,.55+.08*(i%2),.73)*s,tint,turn)
		k.use(K.CARVING)
		var tuft := top + (UP*.37+side*.27)*s
		lobe(tuft,Vector3(.47,.35,.42)*s,tint.lightened(.10),turn+.77,6)
		var spur := stem+(side*.38+UP*.055)*s
		k.rod(stem,spur,.041*s,K.OAK,K.WOOD,.020*s,4)
		if i%2==0:
			_cluster(spur,side,turn,FRUIT[variety],s)
		k.use(K.INSIDE)
		for j in 4:
			var spray := ray(turn+.62*(j-1.5))
			var place := top+(spray*.46+UP*(.23-.124*j))*s
			leaf(place,(spray*.28+UP*(.175-.09*j))*s,.109*s,tint.lerp(SAGE,.48))
			leaf(place,(spray*.21+UP.cross(spray)*.18-UP*.16)*s,.082*s,green)
		fan(tuft+UP*.22*s,.227*s,tint,turn,4)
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
