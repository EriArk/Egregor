# SPDX-License-Identifier: GPL-3.0-or-later
extends "arcade.gd"
## All pavements share the island's Y=6 walking plane. The two broad
## routes and the four ways around the garden have no collision seams.
const FLOOR := 6.
const PAVING := Color("b9aaa1")
const STONE := Color("d7c3a3")
const SLATE := Color("66838a")

func build(lots: Dictionary, gardens: Array, soil: float) -> void:
	var plot: Rect2 = lots.college[0]
	# Leave even the underside of the northbound stop to the boulevard.
	_slab(Rect2(40.,plot.position.y,plot.end.x-40.,plot.size.y))
	_slab(Rect2(plot.position.x,plot.position.y,40.-plot.position.x,-46.-plot.position.y))
	_slab(Rect2(plot.position.x,-14.,40.-plot.position.x,plot.end.y+14.))
	_slab(lots.campus[0])
	k.place(Y*FLOOR)
	# The west street runs into the demonstration basin. The south portico
	# opens onto a compass at its meeting with that street.
	_walk(Vector3(40,0,-18),Vector3(92,0,-18),8.38,0)
	# The court-side street joint at (59,6,17) carries its own paving.
	_walk(Vector3(59,0,14.14),Vector3(59,0,-52.6),5.82,1)
	_walk(Vector3(54,0,-35.5),Vector3(94,0,-35.5),4.84,0)
	_walk(Vector3(74.5,0,-21.9),Vector3(74.5,0,-47.9),4.72,1)
	_walk(Vector3(89.7,0,-21.9),Vector3(89.7,0,-50.8),4.29,1)
	_compass(Vector3(59,0,-18))
	k.seal()
	for i in gardens.size():
		var bed: Rect2 = gardens[i]
		_planting(bed,soil,i)
		k.seal()
	_basin(Vector3(97.74,0,-16.9))
	k.seal()
	_basin(Vector3(43.1,0,-65.6),false)
	k.seal()

func _slab(area: Rect2) -> void:
	k.place()
	var middle := area.get_center()
	var p := Vector3(middle.x,FLOOR,middle.y)
	var size := Vector3(area.size.x,.53,area.size.y)
	k.box(p-Y*.265,size,PAVING,K.TILE)
	k.solid(p-Y*.265,size)
	# Larger paving panels are cut around the copper expansion joints.
	k.use(K.CARVING)
	for i in range(1,ceili(area.size.x/5.8)):
		var x := area.position.x+5.8*i
		inset(Vector3(x,FLOOR+.002,p.z),X*.0225,-Z*area.size.y*.5,SLATE,K.STONE)
	for j in range(1,ceili(area.size.y/5.8)):
		var z := area.position.y+5.8*j
		inset(Vector3(p.x,FLOOR+.003,z),X*area.size.x*.5,-Z*.0185,SLATE,K.STONE)
	k.use(K.FRAME)
	k.seal()

func _walk(a: Vector3, b: Vector3, width: float, course: int) -> void:
	var length := a.distance_to(b)
	var axes := K.span(a,b) if course==0 else Basis(Y,PI*.5)
	var centre := (a+b)*.5+Y*(.003+.007*course)
	k.box(centre,Vector3(length,.007,width),STONE if course==0 else LINEN,K.TILE,axes)
	for side: float in K.SIDES:
		var edge := centre+axes.z*side*(width*.5-.21)
		k.box(edge+Y*.004,Vector3(length,.007,.412),LAGOON,K.ENAMEL,axes)
		k.use(K.CARVING)
		inset(edge+Y*.011,axes.x*length*.5,-axes.z*.054,BRONZE,K.METAL)
		var n := maxi(1,roundi(length/3.64))
		for i in n:
			var p := edge+axes.x*length*((i+.5)/n-.5)
			inset(p+Y*.017,axes.x*.487,-axes.z*.032,MINT if side>0. else GLOW,K.LIT)
			k.use(K.INSIDE)
			inset(p+Y*.01-axes.z*side*.473,axes.x*.0675,-axes.z*.1695,SLATE,K.ENAMEL)
			k.use(K.CARVING)
		k.use(K.FRAME)

func _compass(p: Vector3) -> void:
	k.drum(p+Y*.017,4.263,.029,PORT,K.TILE,-1.,28)
	k.drum(p+Y*.027,3.818,.018,TEAL,K.ENAMEL,-1.,28)
	k.hoop(p+Y*.037,Y,3.744,.127,.009,SUN,K.METAL,32)
	k.use(K.CARVING)
	k.hoop(p+Y*.039,Y,2.149,.055,.011,IVORY,K.TILE,28)
	for j in 16:
		var axes := Basis(Y,TAU*j/16.)
		var mark := p+axes.z*3.324+Y*.038
		inset(mark+Y*.006,axes.x*.048,-axes.z*(.288 if j%4==0 else .124),MINT,K.LIT)
	# The same asymmetric sail as the one above the old teaching room,
	# seen in plan by a traveller coming north from the court.
	var a := p+Vector3(-1.37,.047,1.251)
	var b := p+Vector3(1.597,.047,.954)
	var c := p+Vector3(.665,.047,-.752)
	var d := p+Vector3(-.754,.047,-1.883)
	k.face(a,b,c,d,POOL,K.ENAMEL)
	k.beam(a,d,.094,.024,PEARL,K.TILE,Y)
	k.beam(a,b,.121,.024,SUN,K.METAL,Y)
	k.use(K.FRAME)

func _planting(area: Rect2, level: float, index: int) -> void:
	var at := area.get_center()
	var p := Vector3(at.x,0,at.y)
	var span := Vector3(area.size.x,level-FLOOR,area.size.y)
	var base := Vector3(span.x+.844,.224,span.z+.844)
	k.pad(p+Y*.1,base,.692,TEAL,K.ENAMEL)
	k.pad(p+Y*.218,base+Vector3(.044,-.174,.044),.714,BRONZE,K.METAL)
	# Full soil rectangle, including its corners. Keep its top exactly on
	# the datum the city gardener receives, with a recessed irrigation lip.
	k.box(p+Y*span.y*.5,span,Color("567246"),K.LEAF)
	k.solid(p+Y*span.y*.5,span)
	for edge in 4:
		var axes := Basis(Y,edge*PI*.5)
		var half := (span.z if edge%2==0 else span.x)*.5
		var width := span.x if edge%2==0 else span.z
		var channel := p+axes.z*(half+.207)
		k.box(channel+Y*.278,Vector3(width+.083,.192,.406),LAGOON,K.ENAMEL,axes)
		k.solid(channel+Y*.237,Vector3(width+.083,.474,.406),axes)
		k.use(K.CARVING)
		k.box(channel+Y*.408,Vector3(width-.146,.134,.359),WALNUT,K.WOOD,axes)
		inset(channel+Y*.489,axes.x*(width*.5-.142),-axes.z*.075,SKY,K.GLASS)
		inset(channel+Y*.312+axes.z*.216,axes.x*(width*.5-.149),Y*.034,MINT,K.LIT)
		k.use(K.FRAME)
	if index<4:
		var facing := 1. if index%2==0 else -1.
		settle(p+X*4.341*facing,3.819,facing*PI*.5,LAGOON if index<2 else K.OAK)
	elif index==4:
		settle(p+X*4.879,4.177,PI*.5,PORT)
	else:
		for side: float in K.SIDES:
			settle(p+X*side*3.366+Z*5.392,4.017,0.,TEAL)

# A low, closed water table and a pair of opposed intake lips. Keep the
# reflection opaque on mobile. No plane or actual light spans the court.
func _basin(p: Vector3, hot := true) -> void:
	turn(p,DECK,[
		[3.449,0.,JADE,K.ENAMEL],[3.737,.217,BRONZE,K.METAL],
		[3.759,.382,IVORY,K.ENAMEL],[3.517,.564,IVORY,K.ENAMEL],
		[3.211,.545,TEAL,K.ENAMEL],[3.141,.381,SKY,K.GLASS]],5)
	k.solid(p+Y*.253,Vector3(5.817,.506,5.817))
	k.solid(p+Y*.253,Vector3(5.817,.507,5.817),Basis(Y,PI*.25))
	k.use(K.CARVING)
	for i in 3:
		var centre := p+Y*.392
		var r := 2.581-i*.389
		for j in 24:
			var a := Z.rotated(Y,TAU*j/24.)
			var b := Z.rotated(Y,TAU*(j+1)/24.)
			k.face(centre+a*(r-.031),centre+a*r,centre+b*r,centre+b*(r-.031),POOL,K.GLASS)
	k.use(K.FRAME)
	for side: float in K.SIDES:
		var axis := Basis(Z,-side*.342)
		var heel := p+X*side*.657+Y*.379
		var high := 3.025 if side<0. else 2.229
		form(heel,axis*DECK,[
			[.546,.793,.334,0.,LAGOON,K.ENAMEL],
			[.518,.762,.287,.427,PEARL,K.ENAMEL],
			[.291,.653,.207,high-.477,BRONZE,K.METAL],
			[.263,.587,.179,high-.391,SUN if hot else POOL,K.ENAMEL],
			[.183,.49,.151,high,MINT,K.LIT]],2)
		k.solid(heel+axis.y*(high*.5),Vector3(.687,high,1.342),axis)
		k.use(K.CARVING)
		k.rod(heel+axis.y*1.191-Z*.812,heel+axis.y*1.191+Z*.818,.239,BRONZE)
		k.use(K.FRAME)
