# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## Across the water this building is a single readable silhouette. On foot
## every long span is open to the gantry, the work deck or the sky.
const MOUTH := Vector3(-93,0,40)
const WIDTH := 15.68
const HEIGHT := 22.3
const LEVEL := 5.04
const GALLERY := -11.85
const DECK_END := -36.75
const ENTRY := 26.0
const LIP := 2.0

func mount(parent: Node3D, mask: int) -> void:
	hulls.clear()
	begin("loft_shed",MOUTH,mask,ACROSS)
	_spans()
	_screen()
	end(parent)
	begin("yard_throat",MOUTH,mask,ACROSS)
	_faceplate()
	_threshold()
	end(parent)
	begin("frames_gallery",MOUTH,mask,ACROSS)
	_balcony()
	end(parent)

func _spans() -> void:
	# Trussed liner and spaced ribs below the rain skin. The daylight
	# slots between roofing cassettes light the crane and the tooling.
	for i in 6:
		var z := -i*10.23-1.16
		var p := Vector3(0,0,z)
		door(p,WIDTH,HEIGHT,5.8,1.59,1.16,IVORY if i%2==0 else PATINA)
		for s: float in K.SIDES:
			pier(Vector3(s*(WIDTH-.385),0,z),1.12,17.,1.95,TEAL if i%2 else NICKEL)
			k.beam(Vector3(14.6*s,14.1,z),Vector3(8.63*s,21.17,z),.55,.614,JADE,K.METAL)
			k.box(Vector3(14.36*s,7.95,z),Vector3(.39,1.16,1.72),GLOW,K.LIT)
		if i==5:
			break
		# Rolled top shell changes curvature between the heavy ribs.
		var skin := p-Z*5.115
		var tone := IVORY if i%2==0 else SAND
		var width := WIDTH-.46
		form(skin,Basis.IDENTITY,[
			[width,HEIGHT-.386,6.2,-4.59,tone,K.ENAMEL],
			[width,HEIGHT-.386,6.2,3.97,TEAL,K.ENAMEL],
			[width,HEIGHT-.72,6.16,4.11,SHADOW,K.METAL],
			[width-.36,HEIGHT-1.,6.,4.11,STEEL,K.METAL],
			[width-.36,HEIGHT-1.,6.,-4.59,TEAL,K.ENAMEL]],5,HATCH)
		_racks(skin.z,i)
		k.solid(skin+Y*21.68,Vector3(21.96,1.095,10.26))
		k.seal()
		for s: float in K.SIDES:
			var wall := skin+X*s*15.07
			k.solid(wall+Y*8.11,Vector3(.454,16.22,10.24))
			var face := Basis(Y,s*PI*.5)
			var trim := wall+X*s*.28
			glazing(trim+Y*10.11,7.92,3.18,3,face,i%3!=1)
			k.box(trim+Y*4.656,Vector3(.618,9.312,8.68),TEAL if i%2==1 else TURQUOISE,K.ENAMEL)
			k.box(trim+Y*4.705+X*s*.328,Vector3(.245,7.12,7.61),tone,K.ENAMEL)
			k.box(wall-X*s*.808+Y*12.25,Vector3(.205,.27,8.824),BRONZE,K.METAL)
			k.box(wall-X*s*.857+Y*12.39,Vector3(.299,.16,7.49),SOFT,K.LIT)
			var c := skin+X*s*6.974+Y*21.93
			plate(c,Vector3(4.748,7.658,.35),.74,LENS,K.GLASS,DECK,1)
			k.box(c-Y*.855,Vector3(4.748,.19,7.658),GASKET,K.METAL)
			k.box(c-Y*.964,Vector3(4.3,.093,7.21),COOL,K.LIT)
			k.seal()
	k.box(Vector3(0,9.67,-52.76),Vector3(28.08,19.34,.754),JADE,K.ENAMEL)
	k.solid(Vector3(0,10.51,-52.78),Vector3(29.9,21.02,.754))
	glazing(Vector3(0,13.11,-52.342),23.766,3.79,9)
	door(Vector3(0,0,-52.14),8.46,9.85,2.87,1.38,1.074,IVORY,true)
	for i in 5:
		k.box(Vector3(0,1.+1.67*i,-51.811),Vector3(14.29,1.614,.18),STEEL,K.METAL)
	k.seal()

# Services sit in the recess under the factory windows. Each assembly bay
# has its own shutter, lamped disconnects and supply-return pair, fed by a
# continuous copper header. The tall spans stay open for the bridge crane.
func _racks(z: float, bay: int) -> void:
	var origin := Vector3(14.27,0,z)
	k.place(origin,-PI*.5)
	var cabinet := Vector3(0,5.14,.105)
	var pigment := PAINT if bay%3==0 else PATINA
	k.pad(cabinet,Vector3(7.48,3.96,.835),.24,STEEL,K.METAL)
	k.solid(cabinet,Vector3(7.49,3.97,.844))
	k.box(cabinet+Z*.493,Vector3(4.38,3.182,.173),JADE,K.ENAMEL)
	k.box(cabinet+Vector3(-.34,1.414,.638),Vector3(5.29,.258,.087),IVORY,K.ENAMEL)
	k.box(cabinet+Vector3(-.34,-1.452,.638),Vector3(5.28,.171,.089),SAFETY,K.ENAMEL)
	for side: float in K.SIDES:
		var cover := cabinet+Vector3(side*2.896,0,.46)
		k.pad(cover,Vector3(1.1,3.61,.644),.162,pigment,K.ENAMEL)
		k.box(cover+Vector3(0,.577,.327),Vector3(.66,1.597,.069),SHADOW,K.METAL)
		k.box(cover+Vector3(0,.92,.37),Vector3(.464,.395,.07),MINT if side>0. else GLOW,K.LIT)
		k.rod(Vector3(-5.118,8.34+side*.31,.17),Vector3(5.118,8.34+side*.31,.17),
			.19,BRONZE if side>0. else TURQUOISE,K.METAL,.19,8)
		k.rod(cover+Y*1.79,Vector3(cover.x,8.34+side*.31,.17),.156,NICKEL,K.METAL,.175)
		k.box(Vector3(side*3.86,8.34,.162),Vector3(.361,1.44,.71),SHADOW,K.METAL)
		k.use(K.CARVING)
		k.hoop(cover+Vector3(0,-.985,.341),Z,.325,.138,.076,IVORY,K.ENAMEL,8)
		k.box(cover+Vector3(0,-.985,.41),Vector3(.117,.521,.124),SHADOW,K.METAL)
		k.use(K.FRAME)
	k.use(K.CARVING)
	for row in 6:
		var p := cabinet+Vector3(0,-1.047+.377*row,.636)
		k.box(p,Vector3(4.15,.145,.147),FROST,K.METAL,Basis(X,.26))
	for i in bay+1:
		k.box(cabinet+Vector3(-2.82+i*.36,1.413,.69),Vector3(.181,.273,.034),JADE,K.ENAMEL)
	k.use(K.FRAME)
	k.seal()
	k.place()

func _screen() -> void:
	# Triangulated section above the hoist. No beams hang in its 16 m path.
	for side: float in K.SIDES:
		for z: float in [-1.22,-21.68,-42.14]:
			k.box(Vector3(4.56*side,19.929,z-5.124),Vector3(.58,.69,10.17),TEAL,K.ENAMEL)
			k.box(Vector3(4.56*side,19.524,z-5.124),Vector3(.174,.118,8.66),GLOW,K.LIT)
	for i in 5:
		k.box(Vector3(0,22.141,-6.26-10.23*i),Vector3(3.278,.65,9.68),TEAL,K.ENAMEL)
	k.seal()
	for i in 3:
		var deck := Vector3(0,22.72,-13.64-8.75*i)
		cap(deck,1.878)
		k.box(deck-Y*.265,Vector3(4.288,.54,4.288),GASKET,K.METAL)
	k.seal()

func _faceplate() -> void:
	# Deep, shaded soffit, ivory pressure gate, inset copper seal.
	door(Vector3.ZERO,16.81,23.4,6.64,2.18,1.97,TEAL,true)
	door(Z*1.18,16.66,23.05,6.43,1.48,1.461,PEARL)
	door(Z*1.984,16.348,22.69,6.25,.417,.487,PAINT)
	for s: float in K.SIDES:
		var p := X*s*15.756
		pier(p+Z*1.019,2.49,15.57,3.05)
		k.box(p+Vector3(0,6.12,2.799),Vector3(1.72,6.44,.747),JADE,K.ENAMEL)
		k.box(p+Vector3(0,6.85,3.181),Vector3(.43,4.47,.058),MINT,K.LIT)
		for j in 3:
			k.box(p+Vector3(0,3.439+j*.348,3.225),Vector3(1.11,.173,.153),IVORY,K.ENAMEL)
		k.beam(p+Vector3(.86*s,2.59,0.),p+Vector3(2.681*s,.084,3.925),.759,.678,STEEL,K.METAL)
		k.box(p+Vector3(2.5*s,.45,3.458),Vector3(1.867,.948,2.38),JADE,K.ENAMEL)
		k.solid(p+Vector3(2.12*s,.98,2.935),Vector3(1.86,1.974,3.473))
		k.seal()
	# An observation bridge between the two jambs echoes
	# Wayfarer's forward windows. The rail is offset above the crane.
	plate(Vector3(0,19.812,1.748),Vector3(24.31,4.61,4.277),1.584,TEAL)
	plate(Vector3(0,19.857,3.25),Vector3(23.164,3.831,2.28),1.137,IVORY)
	glazing(Vector3(-2.16,19.577,4.41),16.28,1.852,8)
	k.solid(Vector3(0,19.691,1.502),Vector3(23.1,4.13,5.97))
	k.box(Vector3(8.48,19.847,4.396),Vector3(3.973,3.391,.361),PAINT,K.ENAMEL)
	number(Vector3(7.66,19.847,4.604),0,2.344,IVORY)
	number(Vector3(9.015,19.847,4.604),1,2.344,IVORY)
	k.seal()
	for side: float in K.SIDES:
		k.box(Vector3(side*6.1,17.196,2.26),Vector3(7.315,.165,1.036),SHADOW,K.METAL)
		k.box(Vector3(side*6.1,17.081,2.26),Vector3(6.61,.096,.502),GLOW,K.LIT)
		fin(Vector3(8.*side,22.707,.624),3.42)

func _threshold() -> void:
	# Tooling envelope below. Visitors can enter the public side of
	# the hall, or take the balcony without crossing a machine track.
	for x: float in [-8.86,8.86]:
		rail(Vector3(x,0,-20.21),62.,signf(x))
	for side: float in K.SIDES:
		var p := Vector3(side*5.92,.0,10.72)
		k.box(p+Y*.31,Vector3(6.096,.62,.468),JADE,K.ENAMEL)
		k.box(p+Y*.699,Vector3(6.102,.169,.335),SAFETY,K.ENAMEL)
		for i in range(-2,3):
			k.box(p+Vector3(i*1.183,.32,.246),Vector3(.337,.247,.071),SAND,K.ENAMEL,Basis(Z,.42))
		k.solid(p+Y*.407,Vector3(6.1,.814,.485))
	k.box(Vector3(0,.39,10.72),Vector3(5.893,.762,.336),LENS,K.GLASS)
	k.box(Vector3(0,.809,10.72),Vector3(6.133,.101,.344),BRONZE,K.METAL)
	k.solid(Vector3(0,.43,10.72),Vector3(5.898,.86,.344))
	k.seal()

func _balcony() -> void:
	# Walk up the cantilever instead of teleporting. All slopes meet the
	# same horizontal surfaces as the inspection route and its handrails.
	var a := Vector3(GALLERY,0,ENTRY)
	var b := Vector3(GALLERY,LEVEL,LIP)
	var direction := (a-b).normalized()
	var pos := (a+b)*.5
	var basis := Basis(X,direction.cross(X),direction)
	var span := a.distance_to(b)
	k.frame = Transform3D(basis,pos)
	_span(span)
	k.place(Vector3(GALLERY,LEVEL,(LIP+DECK_END)*.5))
	_span(LIP-DECK_END)
	k.place()
	# Concrete jambs carry the side with the room. The ground corridor
	# stays clear, with the lowest clearance signalled at its entrance.
	for z: float in [-35.77,-23.75,-11.75,.39,11.]:
		var h := LEVEL-.484-maxf(0.,(z-LIP)/(ENTRY-LIP))*LEVEL
		var p := Vector3(GALLERY-1.279,0,z)
		k.box(p+Y*h*.5,Vector3(.553,h,.691),TEAL,K.ENAMEL)
		k.beam(p+Y*(h-.95),p+X*2.69+Y*h,.309,.39,STEEL,K.METAL)
		k.solid(p+Y*h*.5,Vector3(.565,h,.696))
	k.box(Vector3(GALLERY,LEVEL+.461,DECK_END),Vector3(3.34,.924,.19),TEAL,K.ENAMEL)
	k.solid(Vector3(GALLERY,LEVEL+.467,DECK_END),Vector3(3.34,.934,.19))
	k.seal()

func _span(length: float) -> void:
	k.solid(-Y*.216,Vector3(3.38,.432,length+.013))
	k.box(-Y*.235,Vector3(3.41,.425,length),STEEL,K.METAL)
	footway(Y*.006,3.338,length,EDGING)
	for side: float in K.SIDES:
		var edge := X*side*1.627
		rail(edge,length-.11,side)
		k.box(edge-Y*.271,Vector3(.228,.376,length),TEAL,K.ENAMEL)
		k.box(edge-Y*.156+X*side*.092,Vector3(.113,.092,length),GLOW,K.LIT)
	k.seal()
