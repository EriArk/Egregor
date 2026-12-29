# SPDX-License-Identifier: GPL-3.0-or-later
extends "kit.gd"
## Glass-fronted battery cradles, their dispatch desk and the south handoff.
## The three flanges terminate exactly on Z=-2. The street owns the span.
const Readout = preload("readout.gd")
const OUTLET := Vector3(-129,6,-2)
const SOCKET := Vector3(-129,6.90,-2)
const OFFSETS := [-.58,0.,.58]
const PANEL := Vector3(-92,6,-18.25)
const PANEL_FACE := Vector3(-92,7.12,-19.50)
const TILT := Basis(X,-.34)
const BANKS := [Vector3(-94.94,6,-26.68),Vector3(-85.27,6,-26.68)]
const FASCIA := Vector3(0,3.134,2.912)
var _readout := Readout.new()

func mount(parent: Node3D, layer: int) -> void:
	begin(parent,layer,"storage")
	var dials: Array[Vector3] = []
	for i in BANKS.size():
		var p: Vector3 = BANKS[i]
		_bank(p,i)
		dials.append(p+FASCIA)
		k.seal()
	k.place()
	breaker_box(Vector3(-98.296,6,-21.621),1.917,COPPER)
	breaker_box(Vector3(-82.47,6,-21.621),1.917,SEA)
	_console()
	k.seal()
	_terminal()
	k.seal()
	_readout.mount(root,k,dials,Transform3D(TILT,PANEL_FACE),SOCKET)
	finish()

func readings(wind: float, sun: float, storage: float, reserve: bool, active: bool, flow: int) -> void:
	_readout.show_state(wind,sun,storage,reserve,active,flow)

func _bank(p: Vector3, index: int) -> void:
	k.place(p)
	var paint := SEA if index==0 else BALTIC
	var base := Vector3(8.72,.73,5.837)
	k.pad(Y*.358,base,1.033,JADE,K.ENAMEL)
	k.pad(Y*.846,Vector3(8.41,.341,5.729),.968,IVORY,K.ENAMEL)
	k.solid(Y*.501,Vector3(8.587,1.002,5.643))
	# Each cell sits between a service rail and a rear water jacket.
	var rise := 7.121 if index==0 else 5.87
	for j in 3:
		var foot := Vector3((j-1)*2.681,.966,-.311)
		var h := rise+(.866 if j==1 else -.46*j)
		_cell(foot,h,paint)
		var neck := foot+Y*h
		var elbow := neck+Vector3(0,.644,-1.952)
		pipe(PackedVector3Array([neck-Y*.357,neck+Y*.286,
				neck+Vector3(0,.644,-.473),elbow+Z*.381,
				elbow-Y*.369,Vector3(elbow.x,1.72,elbow.z)]),.154,BRONZE,K.METAL,8)
		k.use(K.CARVING)
		collar(elbow-Y*.669,Y,.224,NICKEL)
		collar(neck+Vector3(0,.644,-.967),Z,.221,NICKEL)
		k.use(K.FRAME)
	var rear := Vector3(0,1.673,-2.263)
	k.rod(rear-X*3.811,rear+X*3.811,.292,TEAL,K.ENAMEL,-1.,10)
	k.solid(rear,Vector3(7.618,.584,.606))
	for side: float in K.SIDES:
		var heel := Vector3(side*3.743,0.,1.923)
		var head := heel+Vector3(-side*.383,rise-.872,-.308)
		k.beam(heel+Y*.784,head,.806,.852,paint,K.ENAMEL)
		k.beam(head,head-Z*1.989,.567,.806,IVORY,K.ENAMEL)
		k.solid(heel+Y*rise*.43,Vector3(.913,rise*.86,.842))
		var start := rear+X*side*3.753
		var end := heel+Y*1.727
		pipe(PackedVector3Array([start,start+Z*.434,end-Z*.456,end,end+Y*1.215]),
				.173,COPPER if side<0. else COLD,K.ENAMEL)
		collar(end+Y*.612,Y,.248)
		k.use(K.CARVING)
		k.rod(head+Y*.147,head-Y*2.233,.267,BRONZE,K.METAL,.173)
		k.box(heel+Y*2.893+Z*.436,Vector3(.248,2.782,.128),SOFT,K.LIT)
		k.use(K.FRAME)
	_board()

func _cell(foot: Vector3, h: float, paint: Color) -> void:
	turn(foot,DECK,[
		[1.195,.012,TEAL,K.ENAMEL],[1.319,.412,IVORY,K.ENAMEL],
		[1.314,.83,paint,K.ENAMEL],[1.127,1.138,BALTIC,K.GLASS],
		[1.127,h-1.401,NICKEL,K.METAL],[1.283,h-1.146,paint,K.ENAMEL],
		[1.272,h-.654,IVORY,K.ENAMEL],[1.107,h-.433,IVORY,K.ENAMEL],
		[.713,h-.279,GASKET,K.METAL],[.36,h,BRONZE,K.METAL]],2)
	k.solid(foot+Y*h*.5,Vector3(2.208,h,2.216))
	k.use(K.CARVING)
	for j in 4:
		var axes := Basis(Y,(j+.5)*PI*.5)
		var guide := foot+axes.z*1.135
		k.box(guide+Y*(h*.5-.121),Vector3(.179,h-1.488,.139),IVORY,K.ENAMEL,axes)
	for j in 3:
		var band := foot+Y*lerpf(1.393,h-1.637,j*.5)
		k.drum(band,1.147,.092,NICKEL if j==1 else paint,K.METAL,-1.,12)
	k.use(K.FRAME)

func _board() -> void:
	var p := FASCIA
	plate(p-Z*.447,Vector3(7.68,2.862,.681),.644,IVORY)
	plate(p-Z*.134,Vector3(6.673,2.403,.253),.34,GASKET)
	k.solid(p-Z*.671,Vector3(7.456,2.786,1.303))
	k.box(p-Y*.691,Vector3(5.018,.269,.027),BALTIC,K.GLASS)
	k.box(p+Y*1.139-Z*.091,Vector3(6.592,.127,.489),TEAL,K.ENAMEL)
	k.use(K.CARVING)
	for i in 11:
		var line := p+Vector3((i-5)*.492,-.933,.014)
		mark(line,X*.021,Y*(.085 if i%5==0 else .052),NICKEL,K.METAL)
	for side: float in K.SIDES:
		var pole := p+Vector3(side*2.703,.246,.013)
		mark(pole,X*.162,Y*.032,AMBER if side>0. else MINT)
		if side>0.:
			mark(pole+Z*.002,X*.032,Y*.15,AMBER)
	k.use(K.FRAME)

func _console() -> void:
	var at := PANEL_FACE
	var base := at-Y*1.12-Z*.454
	k.pad(base+Y*.094,Vector3(3.779,.188,1.45),.447,JADE,K.ENAMEL)
	k.box(base+Y*.614,Vector3(2.748,.896,.828),TEAL,K.ENAMEL)
	k.solid(base+Y*.764,Vector3(3.526,1.528,1.335))
	plate(at-TILT.z*.266,Vector3(3.714,1.297,.482),.218,IVORY,K.ENAMEL,TILT)
	k.box(at-TILT.z*.041,Vector3(3.083,.946,.082),GASKET,K.GLASS,TILT)
	for side: float in K.SIDES:
		var rim := at+TILT.x*side*1.681
		k.box(rim,Vector3(.106,.622,.121),BRONZE,K.METAL,TILT)
		k.box(rim+TILT.z*.063,Vector3(.053,.241,.012),SOFT,K.LIT,TILT)
	for j in 3:
		var gauge := at+TILT*Vector3(-.287,.272-.272*j,.006)
		mark(gauge,TILT.x*.743,TILT.y*.071,BALTIC,K.ENAMEL)
		var icon := gauge-TILT.x*1.003
		if j==0:
			for i in 3:
				var fan := TILT*Basis(Z,TAU*i/3.)
				mark(icon+fan.x*.063,fan.x*.061,fan.y*.024,COLD)
		elif j==1:
			k.hoop(icon,TILT.z,.098,.036,.013,AMBER,K.LIT,8)
		else:
			mark(icon,TILT.x*.099,TILT.y*.058,MINT)
			mark(icon+TILT.x*.113,TILT.x*.015,TILT.y*.029,MINT)
	# Reserve and yard share neither a glyph nor a circuit.
	for side: float in K.SIDES:
		var slot := at+TILT*Vector3(.962,.174 if side>0. else -.169,.008)
		mark(slot,TILT.x*.24,TILT.y*.083,STEEL,K.METAL)
		var pin := slot+TILT.x*.388
		if side>0.:
			var bolt := TILT*Basis(Z,-.616)
			mark(pin,bolt.x*.021,bolt.y*.123,AMBER)
			mark(pin+bolt.z*.002,bolt.x*.073,bolt.y*.021,AMBER)
		else:
			mark(pin-TILT.y*.043,TILT.x*.114,TILT.y*.037,MINT)
			mark(pin+TILT.y*.035,TILT.x*.055,TILT.y*.043,MINT)
	k.use(K.CARVING)
	for j in 3:
		for i in 6:
			var tick := at+TILT*Vector3(-1.027+i*.296,.37-.272*j,.01)
			mark(tick,TILT.x*.008,TILT.y*.019,NICKEL,K.METAL)
	k.use(K.FRAME)

func _terminal() -> void:
	# Bulkhead directly below the transfer cabinet, open to +Z. Leave the
	# three round landing faces at full gauge for the descending lines.
	k.place(OUTLET)
	var foot := Vector3(0,0,-1.169)
	k.pad(foot+Y*.141,Vector3(3.467,.282,2.312),.354,TEAL,K.ENAMEL)
	plate(foot+Y*.997,Vector3(3.074,1.682,1.683),.39,IVORY)
	k.solid(foot+Y*.908,Vector3(3.104,1.816,2.127))
	var face := SOCKET-OUTLET
	k.box(face-Z*.332,Vector3(2.437,1.079,.22),BALTIC,K.METAL)
	k.box(face+Y*.628-Z*.231,Vector3(1.599,.216,.128),GASKET,K.GLASS)
	for j in 3:
		var p := face+X*float(OFFSETS[j])
		var tone: Color = [COPPER,SUN,SEA][j]
		k.rod(p-Z*.283,p-Z*.119,.283,tone,K.ENAMEL,.278,12)
		k.rod(p-Z*.127,p-Z*.044,.251,BRONZE,K.METAL,-1.,12)
		k.rod(p-Z*.054,p,.214,GASKET,K.METAL,-1.,12)
		var q := p-Z*1.784
		var end := q-Z*2.67
		pipe(PackedVector3Array([q,end+Z*.291,end-Y*.324,end-Y*.918]),.199,tone,K.ENAMEL,8)
		collar(q-Z*.617,Z,.226)
		collar(end+Z*.618,Z,.226,NICKEL)
	k.solid(Vector3(0,.594,-3.256),Vector3(1.589,1.188,2.475))
	k.place()
