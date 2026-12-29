# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## Five recognisable rooflines on approach to berth 33. The outer fairing
## folds over an offset glass blister like the bridge of the Wayfarer.
func build(kit: K, foot: Vector3, span: Vector2, count: int) -> void:
	start(kit)
	k.place(foot)
	var a := span.x
	var b := span.y
	var offset := Vector2(-a*.14,b*.16)
	casting(Vector3.ZERO,[
		[a-.33,b-.32,1.9,-.09,JADE,K.ENAMEL],
		[a+.27,b+.21,2.32,.22,k.paint,K.ENAMEL],
		[a+.21,b+.19,2.35,.41,IVORY,K.ENAMEL],
		[a*.84,b*.83,-1.,.91,IVORY,K.ENAMEL,offset*.56],
		[a*.59,b*.61,-1.,1.33,TEAL,K.ENAMEL,offset],
		[a*.49,b*.5,-1.,1.43,LENS,K.GLASS,offset]],3)
	for i in count:
		var x := (i-.5*(count-1))*.64
		# Seat the address lamps on the straight lip, before the shoulder
		# retreats into the offset ellipse. Its depth varies between houses.
		k.box(Vector3(x,.373,b+.153),Vector3(.38,.14,.273),GLOW,K.LIT,Basis(X,.32))
	k.seal()
	var hub := Vector3(offset.x,1.41,-offset.y)
	match k.kind:
		"shell": _skylight(hub)
		"kite": _vanes(hub)
		"reef": _breathers(hub)
		"lantern": _lamp(hub)
		"rain": _collector(hub)
	k.place()

func _skylight(hub: Vector3) -> void:
	casting(hub,[
		[2.45,1.86,-1.,-.23,BRONZE,K.METAL],
		[2.53,1.92,-1.,.02,LAKE,K.GLASS],
		[2.01,1.32,-1.,.86,LAKE,K.GLASS,Vector2(.43,0)],
		[1.12,.81,-1.,1.18,PEARL,K.ENAMEL,Vector2(.72,0)]],3)
	for side: float in K.SIDES:
		pipe(PackedVector3Array([hub+Vector3(-2.51,-.26,.65*side),hub+Vector3(-2,.47,.65*side),
			hub+Vector3(-1.32,.97,.65*side),hub+Vector3(.69,1.24,.65*side),
			hub+Vector3(2.13,.85,.65*side),hub+Vector3(2.74,-.26,.65*side)]),.089,IVORY,K.ENAMEL,5)

func _vanes(hub: Vector3) -> void:
	# The short fin trails the long one, leaving a slit of sky between.
	for side: float in K.SIDES:
		var p := hub+Vector3(side*1.24,-.31,-.45*side)
		var h := 2.75+side*.77
		var offset := Vector2(side*1.69,1.29)
		casting(p,[
			[1.28,1.88,.72,0.,IVORY,K.ENAMEL],
			[1.47,1.73,.74,.62,k.paint,K.ENAMEL,offset*.21],
			[.82,1.21,.64,h*.8,IVORY,K.ENAMEL,offset*.83],
			[.43,.65,.37,h,k.accent,K.METAL,offset]],2)
		pipe(PackedVector3Array([p+Vector3(0,.14,1.905),
			p+Vector3(side*.36,.63,1.48),p+Vector3(side*1.36,h*.8,.18),
			p+Vector3(side*1.69,h,-.69)]),.097,MINT,K.LIT,5)

func _breathers(hub: Vector3) -> void:
	for side: float in K.SIDES:
		var base := hub+X*side*1.53
		var h := 3.34-side*1.17
		var bend := Vector2(-.83,.56)
		casting(base,[
			[1.18,1.7,.88,-.39,k.paint,K.ENAMEL],
			[.84,1.19,.73,h-.93,IVORY,K.ENAMEL,bend],
			[1.16,1.48,.91,h-.54,IVORY,K.ENAMEL,bend],
			[1.12,1.44,.87,h-.22,JADE,K.METAL,bend],
			[.8,1.15,.62,h,JADE,K.METAL,bend]],2)
		for i in 4:
			k.box(base+Vector3(-.83,h+.07,.3-.52*i),Vector3(1.24,.107,.24),
					BRONZE if i%2 else IVORY,K.METAL,Basis(X,.4))

func _lamp(hub: Vector3) -> void:
	# Hollow crown: the high lantern hangs from two curved ceramic blades.
	# Seal them independently so a narrow pinnacle never raises a whole lot.
	for side: float in K.SIDES:
		var p := hub+X*side*1.27
		var tip := Vector2(.86-side*1.22,1.43)
		casting(p,[
			[1.09,1.87,.86,-.4,IVORY,K.ENAMEL],
			[1.02,1.28,.81,1.43,k.paint,K.ENAMEL,Vector2(side*1.05,.23)],
			[.76,.99,.62,3.63,IVORY,K.ENAMEL,Vector2(.6+side*1.64,.87)],
			[.56,.74,.43,5.68,IVORY,K.ENAMEL,Vector2(1.+side*.83,1.28)],
			[.43,.58,.39,6.43,BRONZE,K.METAL,tip]],2)
		k.seal()
	var axis := Basis(X,-.22)
	var cap := hub+Vector3(.86,6.36,-1.43)
	var foot := cap-axis.y*4.48
	k.rod(cap,foot,.077,BRONZE,K.METAL,-1.,6)
	turn(foot,Basis(X,-.22)*DECK,[
		[.18,0.,BRONZE,K.METAL],[.97,1.57,GLOW,K.LIT],
		[.89,2.35,k.accent,K.LIT],[.26,3.52,BRONZE,K.METAL]],2)
	k.solid(foot+axis.y*1.89,Vector3(1.61,3.54,1.61),axis)

func _collector(hub: Vector3) -> void:
	# A real open catchment with a small reflecting basin in its throat.
	turn(hub,DECK,[
		[1.51,-.51,TEAL,K.ENAMEL],[1.81,.89,IVORY,K.ENAMEL],
		[3.67,1.74,IVORY,K.ENAMEL],[4.21,2.43,BRONZE,K.METAL],
		[4.02,2.55,TEAL,K.ENAMEL],[3.39,1.96,LAKE,K.GLASS],
		[1.64,1.24,LAKE,K.GLASS]],4,RIM)
	k.drum(hub+Y*.64,1.67,1.3,LAKE,K.GLASS,-1.,16)
	k.solid(hub+Y*.59,Vector3(2.96,1.39,2.96))
	for i in 10:
		var rot := Basis(Y,TAU*i/10.)
		var a := hub+rot.z*1.59+Y*1.01
		var b := hub+rot.z*4.02+Y*2.38
		k.solid((a+b)*.5,Vector3(a.distance_to(b),.32,1.91),K.span(a,b,rot.x))
		k.beam(a-Y*.25,b-Y*.12,.129,.127,MINT if i%2 else BRONZE,
				K.LIT if i%2 else K.METAL,rot.x)
