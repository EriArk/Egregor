# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## A sheltered street rather than a closed lift box. The oak linings have
## separate mail slots, seats and a book table, all outside the walking axis.
const BASE := 7.69
const GAP := 3.04
const KEYS := {"shell":1,"kite":2,"reef":3,"lantern":4,"rain":5}

func build(kit: K, w: float, d: float) -> void:
	start(kit)
	for side: float in K.SIDES:
		_cheek(w,d,side)
		_niche(side)
		k.seal()
	for end: float in K.SIDES:
		k.place(Z*end*(d-.11),0. if end>0. else PI)
		_gate(w)
		k.seal()
	k.place()
	k.use(K.FRAME)
	casting(Vector3.ZERO,[
		[w-.57,d-.38,1.2,7.26,WALNUT,K.WOOD],
		[w-.08,d+.17,1.66,7.49,k.paint,K.ENAMEL],
		[w+.09,d+.16,2.,BASE+.12,IVORY,K.ENAMEL]],2)
	k.use(K.CARVING)
	for sign_x: float in K.SIDES:
		k.box(Vector3(sign_x*2.42,7.21,0),Vector3(.16,.13,2.*d-.6),GLOW,K.LIT)
	k.use(K.FRAME)
	k.seal()

func _cheek(w: float, d: float, side: float) -> void:
	var half := (w-GAP)*.5
	var centre := X*(GAP+half)*side
	var b := d-.26
	casting(centre,[
		[half,b,.95,.0,JADE,K.ENAMEL],
		[half,b,.95,.39,IVORY,K.ENAMEL],
		[half-.14,b-.14,.81,.62,LENS,K.GLASS],
		[half-.14,b-.14,.81,2.67,BRONZE,K.METAL],
		[half-.05,b-.04,.9,2.82,k.paint,K.ENAMEL],
		[half-.05,b-.04,.9,5.98,k.paint,K.ENAMEL],
		[half+.21,b+.05,1.14,7.47,LINEN,K.TILE]],2)
	# The street elevation has low, individually lit portholes. Turn the
	# frame outwards, keeping the through hall on the other side of the pod.
	k.place(X*(w-.13)*side,side*PI*.5)
	for i in 3:
		var at := Vector3((i-1)*2.78,1.64,0)
		k.box(at,Vector3(2.46,1.51,.046),TEAL,K.ENAMEL)
		k.use(K.CARVING)
		plate(at+Z*.057,Vector3(2.29,1.34,.115),.233,BRONZE,K.METAL,Basis.IDENTITY,1)
		plate(at+Z*.129,Vector3(2.16,1.21,.08),.207,
				k.light if (i+int(side)+KEYS[k.kind])%3 else LAKE,K.LIT,Basis.IDENTITY,1)
		k.box(at+Vector3(.53,0,.181),Vector3(.067,1.23,.046),WALNUT)
		k.box(at+Vector3(-.82,.02,.175),Vector3(.42,1.12,.041),k.plaster,K.CLOTH)
		k.box(at+Vector3(0,-.72,.14),Vector3(2.51,.11,.31),K.OAK)
		k.use(K.FRAME)
	k.place()

func _niche(side: float) -> void:
	k.place(X*side*(GAP+.14),-side*PI*.5)
	# Shallow walnut lining projects from the cabin. Downlights stay over
	# the seat, leaving the full arch height for foot traffic.
	k.box(Vector3(0,1.76,.131),Vector3(7.6,3.52,.32),WALNUT)
	k.solid(Vector3(0,1.76,.131),Vector3(7.6,3.52,.32))
	k.use(K.CARVING)
	k.box(Vector3(0,3.45,.45),Vector3(7.76,.21,.94),k.plaster,K.ENAMEL)
	k.box(Vector3(0,3.338,.67),Vector3(7.43,.046,.089),GLOW,K.LIT)
	k.box(Vector3(1.84,1.58,.308),Vector3(2.76,1.55,.059),k.paint,K.CLOTH)
	home.bench(Vector3(1.84,0,.598),2.75,PLUM if side>0. else TEAL)
	k.use(K.INSIDE)
	for j in 3:
		# Correspondence from different ships, with a personal seal and a
		# small bright folded corner on the envelopes that have arrived.
		var slot := Vector3(1.+j*.83,1.51,.355)
		k.box(slot,Vector3(.69,.36,.087),IVORY,K.ENAMEL)
		k.box(slot+Vector3(0,.041,.054),Vector3(.535,.056,.036),GASKET,K.METAL)
		if (j+KEYS[k.kind]+int(side))%3:
			k.box(slot+Vector3(.065,.105,.105),Vector3(.353,.162,.022),LINEN,K.CLOTH,
					Basis(X,.45))
			k.box(slot+Vector3(.06,.11,.143),Vector3(.072,.052,.018),CORAL,K.ENAMEL)
	var at := Vector3(-1.74,0,.693)
	home.table(at,2.32,.78,.74,K.HONEY)
	home.folio(at+Vector3(-.41,.74,.1),k.paint,.18)
	if side>0.:
		home.tea(at+Vector3(.53,.74,.08),IVORY)
		home.phial(at+Vector3(.83,.74,-.19),.37,LAKE)
	else:
		for i in 5:
			k.box(at+Vector3(.118*i+.22,.942,.04),Vector3(.098,.397+.041*(i%3),.27),
					k.accent if i%2 else PLUM,K.CLOTH)
	home.pendant(Vector3(-1.74,3.36,.708),.96,k.paint)
	k.use(K.FRAME)
	k.place()

func _gate(w: float) -> void:
	# Section runs round the head and the two jambs only. The bottom is
	# physically open, including the paved threshold.
	form(Vector3.ZERO,Basis.IDENTITY,[
		[3.59,7.57,1.36,-.62,JADE,K.ENAMEL],
		[3.59,7.57,1.36,.12,IVORY,K.ENAMEL],
		[3.37,7.46,1.16,.32,BRONZE,K.METAL],
		[3.06,7.15,.91,.32,WALNUT,K.WOOD],
		[2.96,7.07,.81,.12,WALNUT,K.WOOD],
		[2.96,7.07,.81,-.62,TEAL,K.ENAMEL]],3,HATCH)
	k.solid(Vector3(0,7.34,0),Vector3(6.,.54,.61))
	for side: float in K.SIDES:
		k.solid(Vector3(3.275*side,3.65,-.15),Vector3(.63,7.3,.93))
		k.use(K.CARVING)
		k.box(Vector3(3.268*side,1.75,.335),Vector3(.094,2.55,.058),GLOW,K.LIT)
		k.box(Vector3(3.26*side,.27,.359),Vector3(.29,.49,.09),JADE,K.METAL)
		k.use(K.FRAME)
	# Address by the number of illuminated seeds. Both ends carry the same
	# pattern, repeated on the roof. There is no competing quest marker.
	var x := (w+GAP)*.5
	var mark := Vector3(x,1.54,-.235)
	k.use(K.CARVING)
	plate(mark,Vector3(1.64,1.33,.29),.34,IVORY)
	plate(mark+Z*.16,Vector3(1.46,1.14,.131),.274,k.paint)
	var count: int = KEYS[k.kind]
	for i in count:
		var centre := mark+Vector3(.241*(i-(count-1)*.5),.105*cos(PI*i),.238)
		k.box(centre,Vector3(.138,.36,.032),GLOW,K.LIT,Basis(Z,-.31))
	k.use(K.FRAME)
