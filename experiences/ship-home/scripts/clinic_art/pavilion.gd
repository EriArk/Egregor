# SPDX-License-Identifier: GPL-3.0-or-later
extends "stock.gd"
## The sides are working bays. Two clear porches and a high central nave
## keep the quay, the ramp and the wayfinding mark in sight of one another.
const ROOF := [Vector2(-5.28,3.52),Vector2(-4.38,3.91),Vector2(-2.83,4.44),
	Vector2(-.94,4.78),Vector2(.94,4.78),Vector2(2.81,4.61),Vector2(4.48,4.32),
	Vector2(5.31,3.79)]
const EAVE := 4.974

func build(kit: K) -> void:
	k = kit
	_roof()
	_posts()
	_screen()
	_recovery()
	_linen()
	_trims()

func _roof() -> void:
	k.place()
	k.use(K.FRAME)
	for i in range(1,ROOF.size()):
		var start: Vector2 = ROOF[i-1]
		var end: Vector2 = ROOF[i]
		var a := Vector3(start.x,start.y,0)
		var b := Vector3(end.x,end.y,0)
		var span := K.span(a,b)
		var dye := GLAZE if i in [2,4,6] else PINE
		k.beam(a,b,.176,2.*EAVE,dye,K.ENAMEL)
		k.beam(a-Y*.104,b-Y*.104,.069,2.*EAVE-.09,SHELL,K.WOOD)
		k.solid((a+b)*.5,Vector3(a.distance_to(b)+.02,.305,2.*EAVE),span)
		k.rod(a-Z*EAVE,a+Z*EAVE,.105,COPPER)
		for s: float in K.SIDES:
			var z := s*EAVE*Z
			k.beam(a+z,b+z,.293,.16,NIGHT,K.ENAMEL)
			k.beam(a+z*1.018,b+z*1.018,.065,.044,BRASS,K.METAL)
			k.beam(a+z*.862-Y*.216,b+z*.862-Y*.216,.167,.184,K.BEAM)
		k.use(K.CARVING)
		for j in 9:
			var seam := span.y*.091+Z*(j-4)*1.057
			k.beam(a+seam,b+seam,.047,.039,dye.lightened(.17),K.ENAMEL)
		k.use(K.FRAME)
	# A long low roof light like a ventilator on the ferry.
	k.rod(Vector3(5.31,3.79,-EAVE),Vector3(5.31,3.79,EAVE),.083,COPPER)
	k.seal()
	k.pad(Y*4.908,Vector3(1.78,.216,7.84),.305,NIGHT,K.ENAMEL)
	k.pad(Y*5.136,Vector3(1.493,.32,7.592),.261,FOAM,K.LIT)
	for i in 9:
		k.box(Vector3(0,5.11,(i-4)*.835),Vector3(1.606,.386,.118),BRASS,K.METAL)
	k.pad(Y*5.33,Vector3(1.81,.142,7.85),.316,PINE,K.ENAMEL)
	k.pad(Y*5.389,Vector3(1.66,.094,7.73),.289,GLAZE,K.ENAMEL)
	k.solid(Y*5.136,Vector3(1.75,.558,7.77))
	k.seal()

func _posts() -> void:
	for s: float in K.SIDES:
		k.place(Z*(4.362*s),PI if s < 0. else 0.)
		for flank: float in K.SIDES:
			var base := X*(flank*2.225)
			var crown := base+Y*4.308
			k.pad(base+Y*.174,Vector3(.56,.348,.55),.079,K.ROCK,K.STONE)
			k.box(base+Y*2.264,Vector3(.294,4.039,.308),PINE,K.ENAMEL)
			k.box(base+Y*2.19+Z*.151,Vector3(.093,3.37,.031),FOAM,K.LIT)
			for h: float in [.438,3.346,4.105]:
				k.pad(base+Y*h,Vector3(.397,.114,.415),.061,BRASS,K.METAL)
			k.beam(base+Y*3.22,crown-X*flank*.993,.255,.235,K.OAK)
			k.beam(base+Y*2.739,crown+X*flank*1.664-Y*.313,.207,.216,K.HONEY)
			k.solid(base+Y*2.136,Vector3(.427,4.272,.43))
			k.use(K.CARVING)
			pendant(crown+Vector3(flank*.49,-.417,.031),1.236,ROSE)
			k.use(K.FRAME)
		k.beam(Vector3(-2.37,4.024,0),Vector3(2.37,4.024,0),.374,.344,SNOW,K.ENAMEL)
		k.box(Vector3(0,3.854,.02),Vector3(4.29,.124,.383),PINE,K.ENAMEL)
		k.solid(Y*4.129,Vector3(4.51,.517,.361))
		var p := Vector3(0,4.23,.723)
		k.rod(p-Z*.637,p,.46,NIGHT,K.ENAMEL,.589,20)
		k.hoop(p,Z,.602,.082,.152,BRASS,K.METAL,24)
		k.hoop(p+Z*.052,Z,.512,.053,.094,FOAM,K.LIT,24)
		medallion(p+Z*.049,.365)
		for d: float in K.SIDES:
			var wing := p+Vector3(d*1.694,.152,-.107)
			k.beam(p+Vector3(d*.413,-.217,0),wing,.166,.165,GLAZE,K.ENAMEL)
			k.beam(p+Vector3(d*.612,-.4,-.04),wing,.064,.139,BRASS,K.METAL)
		k.seal()

func _screen() -> void:
	k.place(Vector3(-5.072,0,0),PI*.5)
	k.use(K.FRAME)
	k.box(Y*.389,Vector3(8.896,.778,.278),PINE,K.ENAMEL)
	k.box(Y*.781,Vector3(8.926,.117,.41),K.HONEY)
	k.box(Y*3.362,Vector3(8.912,.231,.314),K.BEAM)
	k.solid(Y*1.75,Vector3(8.917,3.5,.289))
	# Warm rice-coloured louvers behind the blue glass. Leave the edges
	# open to the orchard and the sky, with a gauze apron above the chair.
	for i in 8:
		var x := (i-3.5)*1.085
		k.box(Vector3(x,1.782,0),Vector3(1.079,1.903,.081),CALICO if i%3 else SHELL,K.CLOTH)
		k.box(Vector3(x,2.997,0),Vector3(1.081,.53,.056),GLAZE,K.GLASS)
		k.box(Vector3(x,2.706,0),Vector3(1.101,.11,.157),K.OAK)
		if i%2 == 0:
			k.box(Vector3(x,1.093,.049),Vector3(1.076,.52,.028),PLATE,K.ENAMEL)
		k.box(Vector3(x,1.847,.056),Vector3(.034,1.804,.042),K.HONEY)
	for j in 9:
		var p := X*((j-4)*1.085)
		k.box(p+Y*2.016,Vector3(.099,2.961,.191),K.BEAM)
		k.box(p+Y*2.814,Vector3(.139,.121,.221),BRASS,K.METAL)
	k.use(K.CARVING)
	# A line of copper reeds like the crossing notes on the doctor's board.
	for i in 13:
		var h := .223+.441*absf(sin(i*.82))
		var p := Vector3((i-6)*.239,2.284,.121)
		k.box(p,Vector3(.072,h,.039),PINE if i%2 else COPPER,K.ENAMEL)
		k.box(p+Y*(h*.5),Vector3(.078,.063,.051),FOAM,K.LIT)
	k.seal()
	k.place()
	k.use(K.FRAME)

func _recovery() -> void:
	k.place(Vector3(3.737,0,-2.437),-PI*.5)
	k.use(K.FRAME)
	bench(Vector3.ZERO,2.142,GLAZE)
	k.box(Vector3(0,.685,-.256),Vector3(2.258,.427,.15),K.OAK)
	k.box(Vector3(.673,.625,-.032),Vector3(.463,.36,.16),CALICO,K.CLOTH,Basis(Z,-.245))
	k.use(K.INSIDE)
	k.pad(Vector3(-.62,.466,.027),Vector3(.405,.087,.512),.034,ROSE,K.CLOTH)
	for shift: float in [.071,.127]:
		k.box(Vector3(-.62+shift,.513,.027),Vector3(.021,.008,.504),SHELL,K.CLOTH)
	k.seal()
	k.use(K.FRAME)
	k.pad(Vector3(-1.47,.294,0),Vector3(.65,.588,.631),.077,PINE,K.ENAMEL)
	k.pad(Vector3(-1.47,.597,0),Vector3(.688,.067,.676),.08,K.HONEY)
	k.solid(Vector3(-1.47,.314,0),Vector3(.678,.628,.657))
	k.use(K.INSIDE)
	tea(Vector3(-1.455,.631,.144),SNOW)
	folio(Vector3(-1.524,.631,-.116),GLAZE,.089)
	k.seal()
	k.place()
	k.use(K.CARVING)
	planter(Vector3(3.201,0,3.919),1.32)
	k.seal()

func _linen() -> void:
	k.place(Vector3(-3.738,0,-3.883))
	k.use(K.FRAME)
	chest(Vector3.ZERO,1.821,.779,.859,SNOW,2)
	k.box(Vector3(0,1.56,-.318),Vector3(1.82,1.691,.142),PINE,K.ENAMEL)
	k.box(Vector3(0,2.343,0),Vector3(1.896,.111,.778),K.HONEY)
	k.box(Vector3(0,1.556,0),Vector3(1.82,.085,.619),BRASS,K.METAL)
	k.solid(Vector3(0,1.617,-.145),Vector3(1.812,1.542,.458))
	k.use(K.INSIDE)
	for s: float in K.SIDES:
		k.box(Vector3(.848*s,1.571,0),Vector3(.083,1.483,.558),K.OAK)
	for i in 3:
		for j in 2:
			var p := Vector3(-.408+.787*j,.927+i*.146,0)
			k.pad(p,Vector3(.654,.146,.46),.064,SHELL if (i+j)%2 else FOAM,K.CLOTH)
			k.box(p+Vector3(.149,0,.232),Vector3(.046,.129,.009),GLAZE,K.CLOTH)
		phial(Vector3(.134+.218*i,1.604,0),.368+i*.069,ROSE if i == 0 else GLAZE)
	medallion(Vector3(-.388,1.948,-.242),.245)
	k.seal()
	k.place()
	k.use(K.CARVING)
	planter(Vector3(-4.44,0,3.586),1.58)
	k.seal()
	k.use(K.FRAME)
	k.place(Vector3(-3.261,0,3.971),PI)
	bench(Vector3.ZERO,1.477,PINE)
	k.use(K.INSIDE)
	folio(Vector3(.389,.454,.021),ROSE,.174)
	k.seal()
	k.place()

func _trims() -> void:
	k.use(K.CARVING)
	for s: float in K.SIDES:
		# Off the 1.85 m strip and clear of the staff's standing mark.
		for d: float in [.0,.075]:
			k.box(Vector3(s*(1.78+d),.006,0),Vector3(.037,.009,8.317),
				BRASS if d > 0. else PINE,K.TILE)
		for i in 6:
			var p := Vector3(s*1.494,.009,(i-2.5)*1.395)
			k.hoop(p,Y,.131,.049,.01,GLAZE,K.TILE,8)
		k.seal()
	# Pair of diffusers above the centre. The bridge carries the pressure
	# feed across the aisle with over 3.5 metres of headroom.
	k.use(K.FRAME)
	var rail := Vector3(-3.18,3.81,-1.71)
	k.rod(rail,Vector3(4.67,3.81,-1.71),.157,PINE)
	k.rod(rail+Y*.167,Vector3(4.67,3.977,-1.71),.043,FOAM,K.LIT)
	for i in 5:
		collar(rail+X*(i*1.818),X,.163)
	k.rod(rail,rail+Y*.497,.161,BRASS)
	pipe(PackedVector3Array([rail,rail-Y*.37,Vector3(-4.727,3.44,-1.71),
		Vector3(-4.727,.235,-1.71),Vector3(-3.58,.235,-1.71),Vector3(-3.58,.235,-1.222)]),
		.117,COPPER)
	k.solid(Vector3(.74,3.842,-1.71),Vector3(7.988,.339,.327))
	k.solid(Vector3(-4.727,1.76,-1.71),Vector3(.238,3.44,.238))
	k.solid(Vector3(-4.151,.191,-1.71),Vector3(1.361,.382,.258))
	k.use(K.CARVING)
	for x: float in [-1.196,1.196]:
		pendant(Vector3(x,3.767,-1.71),.531,PINE)
	k.seal()
