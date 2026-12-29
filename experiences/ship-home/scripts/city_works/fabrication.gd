# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## The foundry is supplied from the north. The curved roof of casting bay
## two is a heat shield beneath its two occupied control floors.
func mount(parent: Node3D, layer: int) -> void:
	hulls.clear()
	begin("forming_bay",Vector3(-89,0,16.55),layer,ACROSS)
	_factory()
	end(parent)
	begin("mill_control",Vector3(-111,0,16.68),layer,ACROSS)
	_control()
	end(parent)
	begin("rail_dock",Vector3(-93,0,66.05),layer,ACROSS)
	_handoff()
	_portal()
	end(parent)

func _factory() -> void:
	var p := -Z*30.34+Y*8.23
	form(p,Basis.IDENTITY,[
		[6.9,8.3,2.55,-32.01,SHADOW,K.METAL],
		[7.05,8.61,2.71,-31.25,TEAL,K.ENAMEL],
		[7.05,8.61,2.71,28.44,SAND,K.ENAMEL],
		[6.81,8.48,2.71,29.74,TEAL,K.ENAMEL],
		[6.37,8.12,2.53,30.34,JADE,K.ENAMEL]],4)
	k.solid(p+Y*8.,Vector3(14.17,16.,61.28))
	k.seal()
	door(Z*.73,6.73,12.28,2.966,2.654,.92,IVORY)
	glazing(Vector3(0,13.936,.084),9.73,1.853,5)
	for i in 7:
		k.box(Vector3(0,.785+i*1.553,.529),Vector3(11.58,1.419,.466),STEEL,K.ENAMEL)
		k.box(Vector3(0,.854+i*1.553,.796),Vector3(9.39,.114,.086),KERB,K.METAL)
	k.box(Vector3(0,1.266,1.109),Vector3(11.85,2.53,.846),JADE,K.ENAMEL)
	k.solid(Vector3(0,6.32,.717),Vector3(13.21,12.64,1.79))
	number(Vector3(-1.19,6.206,.935),0,3.05,SAND)
	number(Vector3(1.19,6.206,.935),2,3.05,SAND)
	k.seal()
	for i in 6:
		var z := -6.-9.26*i
		var q := Vector3(0,0,z)
		k.box(q+Y*15.95,Vector3(14.562,2.32,1.26),NICKEL,K.METAL)
		for s: float in K.SIDES:
			k.box(q+Vector3(s*6.946,7.666,0),Vector3(.937,15.333,1.18),IVORY,K.ENAMEL)
		glazing(q+Vector3(7.137,11.1,-4.62),7.68,3.45,3,ACROSS,false)
		k.box(q+Vector3(7.286,4.42,-4.55),Vector3(.764,8.84,7.933),STEEL,K.ENAMEL)
		k.box(q+Vector3(7.61,5.12,-4.55),Vector3(.267,6.51,7.5),SAND,K.ENAMEL)
		k.box(q+Vector3(7.76,2.295,-4.55),Vector3(.09,.396,7.44),PAINT,K.ENAMEL)
	k.seal()
	# Acoustic baffles angle away from the public avenue.
	for i in 4:
		var shaft := Vector3(0.,16.6,-38.14-i*5.93)
		var size := 5.24-i*.68
		k.box(shaft+Y*size*.5,Vector3(10.64,size,4.99),TEAL,K.ENAMEL)
		k.box(shaft+Y*size,Vector3(10.922,.36,5.08),SAND,K.ENAMEL)
		k.solid(shaft+Y*size*.5,Vector3(10.7,size,5.))
		for sx: float in K.SIDES:
			cap(shaft+Vector3(2.551*sx,size+.135,0),1.947)
	k.seal()

func _control() -> void:
	# A stepped cantilever. The windows facing the island look across the
	# public entrance. The long industrial slit sits below the outer rim.
	for i in 2:
		var c := Vector3(.461-i*.62,19.112+4.245*i,i*2.531)
		var dim := Vector3(16.186+i*1.512,21.74+i*6.847,4.375)
		plate(c,dim,2.45,IVORY if i else JADE,K.ENAMEL,DECK,3)
		for sx: float in K.SIDES:
			var across := Basis(Y,sx*PI*.5)
			var q := c+X*sx*dim.x*.5
			glazing(q,dim.y-4.67,1.87+i*.469,7,across,i>0)
			k.box(q+Y*1.43,Vector3(.686,.461,dim.y-4.26),TEAL if i else BRONZE,K.ENAMEL)
		var nose := c+Z*dim.y*.5
		glazing(nose,dim.x-4.648,1.896+i*.488,6)
		k.solid(c,Vector3(dim.x,dim.z,dim.y))
		k.seal()
	var hub := Vector3(1.47,28.751,-6.569)
	plate(hub,Vector3(11.34,9.719,7.859),2.19,TEAL,K.ENAMEL,DECK)
	plate(hub+Y*3.137,Vector3(11.76,10.39,1.418),2.41,IVORY,K.ENAMEL,DECK)
	glazing(hub+Z*3.961,6.519,1.72,4)
	for s: float in K.SIDES:
		glazing(hub+X*s*5.737,4.472,1.763,3,Basis(Y,s*PI*.5))
	k.solid(hub,Vector3(11.464,7.96,9.87))
	k.seal()
	fin(hub+Vector3(3.365,3.82,-1.36),8.04)
	fin(hub+Vector3(-3.31,3.82,-.41),5.42)
	cap(hub+Y*3.876,2.413)
	# Load paths remain visible under the bridge, down to the factory.
	for s: float in K.SIDES:
		k.beam(Vector3(s*5.262,16.14,6.769),Vector3(s*7.01,21.812,14.217),.889,.919,PAINT,K.ENAMEL,X)
		k.beam(Vector3(s*6.91,16.142,1.976),Vector3(s*7.238,21.83,5.68),.672,.77,PAINT,K.ENAMEL,X)
	k.seal()

func _handoff() -> void:
	# Automated test benches are south of the passenger route. Pick-up is
	# at (-78,0,68), leaving a clear nine-metre drone stand to the east.
	var center := -Z*26.76
	k.box(center+Y*.59,Vector3(13.67,1.18,57.526),SHADOW,K.METAL)
	k.solid(center+Y*.714,Vector3(13.94,1.428,57.55))
	for s: float in K.SIDES:
		k.box(center+X*s*6.63+Y*1.129,Vector3(.631,.599,57.655),PAINT,K.ENAMEL)
		k.box(center+X*s*4.06+Y*1.254,Vector3(.71,.457,57.463),NICKEL,K.METAL)
		k.box(center+X*s*7.17+Y*.557,Vector3(.57,.824,57.458),TEAL,K.ENAMEL)
	k.seal()
	# Partially finished nacelle rings with a through-bore, resting on
	# chocks fitted to the same rail. Keep the end profile at long range.
	for i in 3:
		var c := Vector3(0,5.41,-6.45-16.34*i)
		for s: float in K.SIDES:
			var chock := c+Z*4.232*s-Y*2.29
			k.pad(chock,Vector3(10.635,3.384,1.425),.26,JADE,K.ENAMEL)
			k.box(chock+Y*1.394,Vector3(10.805,.442,1.6),SAFETY,K.ENAMEL)
		var r := 3.414+.236*i
		turn(c,Basis.IDENTITY,[[r,-5.772,SHADOW,K.METAL],[r, -5.384,PAINT,K.ENAMEL],
			[r-.34,-5.188,SAND,K.ENAMEL],[r-.34,4.524,JADE,K.ENAMEL],
			[r,4.956,TEAL,K.ENAMEL],[r,5.745,NICKEL,K.METAL],[r-.28,6.215,SAND,K.ENAMEL],
			[r-.889,6.215,BRONZE,K.METAL],[r-1.078,5.744,SHADOW,K.METAL],
			[r-1.078,-5.771,STEEL,K.METAL]],5,RIM)
		k.solid(c-Y*.719,Vector3(8.,7.85,12.022))
		for j in 3:
			k.hoop(c+Z*(j*3.071-3.54),Z,r-.24,.287,.337,TEAL,K.ENAMEL,20)
		k.seal()

func _portal() -> void:
	# A cantilever shipyard crane, separate from the traverser inside.
	for j in 2:
		var p := Vector3(0,0,-17.5-27.5*j)
		for side: float in K.SIDES:
			pier(p+X*side*8.42,1.39,17.058,2.489,PAINT)
			k.beam(p+X*side*7.945+Y*9.153,p+X*side*5.236+Y*16.88,.932,1.282,PAINT,K.ENAMEL)
		k.box(p+Y*16.354,Vector3(19.5,1.481,2.32),PAINT,K.ENAMEL)
		k.solid(p+Y*16.348,Vector3(19.53,1.508,2.319))
		k.seal()
	for side: float in K.SIDES:
		var p := X*side*2.135-Z*24.5
		k.box(p+Y*16.89,Vector3(.643,.651,47.84),SHADOW,K.METAL)
		k.box(p+Y*19.567,Vector3(.715,.714,47.76),SAFETY,K.ENAMEL)
		for j in 10:
			var a := p+Y*17.193+Z*(23.608-j*4.725)
			var b := a+Y*2.15-Z*2.362
			k.beam(a,b,.353,.413,PAINT,K.ENAMEL,X)
			k.beam(a-Z*4.725,b,.353,.413,PAINT,K.ENAMEL,X)
	k.box(Vector3(0,17.246,-6.197),Vector3(5.376,1.81,4.673),JADE,K.ENAMEL)
	k.box(Vector3(0,15.483,-6.197),Vector3(3.63,2.211,2.996),IVORY,K.ENAMEL)
	glazing(Vector3(0,15.69,-4.679),3.13,1.147,2)
	for side: float in K.SIDES:
		k.rod(Vector3(side*.914,14.673,-6.228),Vector3(side*.914,10.55,-6.228),.066,NICKEL,K.METAL,-1.,5)
	k.box(Vector3(0,10.56,-6.228),Vector3(3.245,.794,.836),SAFETY,K.ENAMEL)
	k.seal()
	fin(Vector3(2.12,19.7,-.8),2.473)
	fin(Vector3(-2.11,19.7,-47.7),2.395)
