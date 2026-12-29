# SPDX-License-Identifier: GPL-3.0-or-later
extends "kit.gd"
## Heat recovery on the west edge, the membrane train under its sloping
## canopy and a low open fresh-water race beside the public boardwalk.
const STILL := Vector3(-132,6,-25.82)
const RACK := Vector3(-112.986,6,-25.467)
const RACE := Vector3(-113.42,6,-7.783)
const HEADER := Vector3(-129,6,-8.24)
var wheel: MeshInstance3D
var phase := 0.

func mount(parent: Node3D, layer: int) -> void:
	begin(parent,layer,"osmosis")
	_exchanger()
	k.seal()
	_membranes()
	k.seal()
	_manifold()
	k.seal()
	finish()
	begin(parent,layer,"cascade")
	_basin()
	k.seal()
	_runner()
	finish()

func step(dt: float, water_kw: float, reduced: bool) -> void:
	if reduced or water_kw<=0. or dt<=0.:
		return
	# The dispatch value controls the drive. No pump cycle or water ledger
	# is advanced here. Slow down as the real load is curtailed at night.
	phase = fposmod(phase+dt*1.92*water_kw/(water_kw+78.),TAU)
	wheel.basis = Basis(Y,phase)

func _exchanger() -> void:
	k.place(STILL)
	turn(Vector3.ZERO,DECK,[
		[3.693,0.,JADE,K.ENAMEL],[3.862,.448,TEAL,K.ENAMEL],
		[3.838,.971,IVORY,K.ENAMEL],[3.316,1.433,BRONZE,K.METAL],
		[2.793,1.669,BALTIC,K.GLASS],[2.791,2.101,SEA,K.ENAMEL],
		[2.123,2.584,TILE,K.GLASS],[1.892,10.127,TEAL,K.ENAMEL],
		[2.267,10.658,IVORY,K.ENAMEL],[3.076,11.016,IVORY,K.ENAMEL],
		[3.482,11.778,TEAL,K.ENAMEL],[3.511,12.202,BRONZE,K.METAL],
		[3.118,12.28,JADE,K.ENAMEL],[2.527,11.679,STEEL,K.METAL]],4)
	k.solid(Y*.878,Vector3(6.913,1.756,6.913))
	k.solid(Y*.616,Vector3(6.618,1.232,6.618),Basis(Y,PI*.25))
	k.solid(Y*6.431,Vector3(4.995,9.836,4.995))
	k.solid(Y*11.621,Vector3(6.377,1.378,6.377))
	# The copper feed climbs around the cold body and returns behind the
	# shell. Opposite-end risers run to the recessed mains in the deck.
	var coil := PackedVector3Array([Vector3(3.28,.879,0),Vector3(3.28,2.371,0)])
	for j in range(43):
		var t := j/42.
		var radial := X.rotated(Y,t*3.*TAU)
		coil.append(radial*(2.583-.273*t)+Y*(2.837+7.056*t))
	coil.append(Vector3(2.194,10.404,-.681))
	coil.append(Vector3(1.495,10.677,-1.41))
	pipe(coil,.326,COPPER,K.METAL,7)
	for side: float in K.SIDES:
		var base := Vector3(-1.814,0,side*2.53)
		var seat := base+Y*2.094
		var outlet := Vector3(-1.624,10.671,side*1.697)
		pipe(PackedVector3Array([base+Y*.815,seat,seat-X*.81+Y*.72,
				outlet-X*1.036+Y*.135,outlet]),.302,IVORY,K.ENAMEL,8)
		k.solid(base+Vector3(-.487,6.086,-side*.362),Vector3(1.381,9.181,1.377))
		k.use(K.CARVING)
		for j in 4:
			var ring := (seat-X*.81+Y*.72).lerp(outlet-X*1.036+Y*.135,.095+.252*j)
			collar(ring,Y,.366)
		k.use(K.FRAME)
	# The outlets are tied to the actual inside of the sloping lip.
	k.use(K.CARVING)
	for i in 16:
		var axes := Basis(Y,TAU*i/16.)
		var heel := axes.z*2.681
		k.beam(heel+Y*11.747,axes.z*3.317+Y*12.387,.488,.157,NICKEL,K.METAL,axes.x)
		k.beam(heel+Y*.817,axes.z*2.927+Y*2.213,.167,.183,BALTIC,K.ENAMEL,axes.x)
		mark(axes.z*2.812+Y*1.879,axes.x*.306,Y*.077,COLD)
	k.use(K.FRAME)
	for side: float in K.SIDES:
		var seat := Vector3(3.544,1.112,side*.914)
		var foot := seat+X*.947-Y*1.106
		pipe(PackedVector3Array([seat-X*.723,seat,seat+X*.548,foot+Y*.691,foot]),
				.228,SEA if side>0. else BRONZE,K.ENAMEL,8)
		collar(seat+X*.413,X,.283)
		k.solid(seat+X*.487-Y*.431,Vector3(1.208,1.36,.537))
		k.use(K.CARVING)
		shutoff(seat+X*1.116,X,.417,CORAL)
		k.use(K.FRAME)
	k.place()

func _membranes() -> void:
	k.place(RACK)
	k.pad(Y*.258,Vector3(15.248,.516,7.726),1.406,TEAL,K.ENAMEL)
	k.pad(Y*.512,Vector3(14.837,.254,7.318),1.211,BRONZE,K.METAL)
	k.solid(Y*.318,Vector3(14.914,.636,7.456))
	for side: float in K.SIDES:
		_column(side)
	# Two saddles pick up all three pressure bands. Outboard cheeks rise
	# to the underside of the shade, behind the exposed return elbows.
	for side: float in K.SIDES:
		var shoe := Vector3(side*3.433,.586,1.843)
		var post := shoe-Z*.778
		var shoulder := post+Y*(7.282-side*.362)
		k.pad(shoe+Y*.269,Vector3(1.236,.541,2.385),.264,JADE,K.ENAMEL)
		k.beam(post,shoulder,.421,.494,TEAL,K.ENAMEL)
		k.solid((post+shoulder)*.5,Vector3(.443,shoulder.y-post.y,.487))
		for j in 3:
			var seat := shoe+Y*(.535+j*1.474)
			k.box(seat-Z*.232,Vector3(.427,.192,1.446),TEAL,K.ENAMEL)
			k.use(K.CARVING)
			k.box(seat+Z*.484,Vector3(.318,.191,.142),BRONZE,K.METAL)
			k.use(K.FRAME)
	# Three high-pressure vessels in section. U-bends alternate ends.
	var start := Vector3(0,1.798,1.843)
	for j in 3:
		var centre := start+Y*j*1.474
		var tint := SEA if j==0 else (TEAL if j==1 else BALTIC)
		k.rod(centre-X*4.917,centre+X*4.917,.623,IVORY,K.ENAMEL,-1.,12)
		k.solid(centre,Vector3(10.071,1.298,1.229))
		for side: float in K.SIDES:
			var end := centre+X*side*4.884
			k.rod(end-X*side*.477,end+X*side*.161,.691,tint,K.ENAMEL,.532,10)
			k.use(K.CARVING)
			for offset: float in [1.583,3.433]:
				var lug := centre+X*side*offset
				k.rod(lug-X*.068,lug+X*.068,.687,NICKEL,K.METAL,-1.,12)
			k.use(K.FRAME)
		var lead := 1. if j%2==0 else -1.
		var turn_at := centre+X*lead*4.961
		if j<2:
			var v := X*lead
			pipe(PackedVector3Array([turn_at,turn_at+v*.429,turn_at+v*.794+Y*.364,
					turn_at+v*.794+Y*1.105,turn_at+v*.429+Y*1.474,turn_at+Y*1.474]),
					.24,COPPER,K.METAL,8)
		k.use(K.CARVING)
		var window := centre+Z*.632
		mark(window,X*1.197,Y*.146,tint,K.ENAMEL)
		for n in 8:
			mark(window+X*(n-3.5)*.235+Z*.008,X*.061,Y*.071,COLD if n<=j*2 else SOFT)
		k.use(K.FRAME)
	for i in 2:
		var pin := start+Y*i*2.948+X*(4.932 if i else -4.932)
		var edge := X*(1. if i else -1.)
		var joint := pin+edge*.689
		pipe(PackedVector3Array([pin,joint,joint+edge*.422-Z*.462,joint+edge*.422-Z*2.387]),
				.261,SEA if i else COPPER,K.ENAMEL,8)
		k.use(K.CARVING)
		shutoff(joint+Z*.513,Z,.354,CORAL)
		k.use(K.FRAME)
	k.seal()
	# Permanent split shade over the wet plant. A long copper seam carries
	# the slope of the roof down to the intake on its eastern edge.
	var axis := Basis(Z,-.107)
	var wing := Y*8.211
	form(wing,axis*DECK,[
		[7.324,3.661,2.463,-.651,WALNUT,K.WOOD],
		[8.152,4.116,2.837,-.313,TEAL,K.ENAMEL],
		[8.37,4.264,2.913,.264,BRONZE,K.METAL],
		[8.381,4.278,2.811,.492,IVORY,K.ENAMEL],
		[7.974,4.026,2.433,.901,PEARL,K.ENAMEL],
		[6.337,3.699,2.091,1.348,SEA,K.ENAMEL,Vector2(-.739,.142)],
		[4.813,2.682,1.793,1.861,TEAL,K.ENAMEL,Vector2(-2.113,.249)]],4)
	k.solid(wing+Y*.491,Vector3(15.983,2.227,7.887),axis)
	k.use(K.CARVING)
	for j in range(-3,4):
		var beam := wing+axis*Vector3(1.598*j,-.684,0.)
		k.box(beam,Vector3(.234,.158,6.731),WALNUT,K.WOOD,axis)
		k.box(beam-axis.y*.084,Vector3(.098,.051,4.157),SOFT,K.LIT,axis)
	k.use(K.FRAME)
	k.place()

func _column(side: float) -> void:
	var foot := X*side*6.152-Z*.841
	var h := 8.393-.669*side
	form(foot,DECK,[
		[1.211,2.134,1.048,.592,JADE,K.ENAMEL],
		[1.191,2.122,1.053,1.051,IVORY,K.ENAMEL],
		[.982,1.727,.921,1.631,TILE,K.GLASS],
		[.926,1.693,.842,h-1.98,BRONZE,K.METAL],
		[1.128,1.976,1.041,h-1.59,IVORY,K.ENAMEL],
		[1.479,2.587,1.316,h,TEAL,K.ENAMEL]],2)
	k.solid(foot+Y*h*.5,Vector3(2.044,h,3.742))
	k.solid(foot+Vector3(0,2.927,2.451),Vector3(1.371,4.636,1.471))
	for j in 3:
		var pivot := foot+Y*(2.223+j*1.382)
		k.drum(pivot,1.108,.136,TEAL,K.ENAMEL,-1.,10)
		k.use(K.CARVING)
		k.box(pivot+X*side*1.002,Vector3(.116,.746,1.163),GASKET,K.METAL)
		mark(pivot+X*side*1.065,Z*.398,Y*.067,COLD)
		k.use(K.FRAME)
	# Return run joins both towers along the back edge.
	var tail := foot-Z*1.529
	k.rod(tail+Y*2.24,Y*2.24-Z*2.37,.295,TEAL,K.ENAMEL)
	k.solid(tail-X*side*3.055+Y*2.223,Vector3(6.13,.657,.626))

func _manifold() -> void:
	k.place(HEADER)
	k.pad(Y*.244,Vector3(6.263,.488,3.929),.871,TEAL,K.ENAMEL)
	k.solid(Y*1.463,Vector3(5.953,2.926,3.822))
	plate(Y*1.594,Vector3(5.789,2.43,3.561),.809,IVORY)
	plate(Y*2.772,Vector3(5.823,3.464,.492),.694,TEAL,K.ENAMEL,DECK)
	for j in 3:
		var p := Vector3((j-1)*1.37,2.871,0)
		k.drum(p,.523,.647,GASKET,K.METAL,.419)
		k.drum(p+Y*.447,.52,.284,[COPPER,SUN,SEA][j],K.ENAMEL,.37)
		k.use(K.CARVING)
		for i in 3:
			k.drum(p+Y*(i*.207-.166),.569,.091,BRONZE,K.METAL,-1.,10)
		k.use(K.FRAME)
	for side: float in K.SIDES:
		var p := Vector3(side*2.844,1.422,0)
		k.box(p,Vector3(.232,1.733,2.268),BALTIC,K.METAL)
		k.use(K.CARVING)
		for j in range(-2,3):
			k.box(p+X*side*.134+Y*j*.246,Vector3(.177,.109,1.772),NICKEL,K.METAL,Basis(Z,.297))
		k.use(K.FRAME)
	k.place()

func _basin() -> void:
	k.place(RACE)
	# Low ceramic raceway with clear space to walk on both sides. Three
	# different levels separate the outer coping, spillway and moving hub.
	form(Vector3.ZERO,DECK,[
		[7.111,3.118,2.577,0.,JADE,K.ENAMEL],
		[7.354,3.325,2.871,.277,TEAL,K.ENAMEL],
		[7.262,3.261,2.776,.611,IVORY,K.ENAMEL],
		[7.021,3.133,2.643,.854,BRONZE,K.METAL],
		[6.749,2.862,2.618,.847,TILE,K.GLASS],
		[6.539,2.632,2.417,.547,SKY,K.GLASS]],4)
	k.solid(Y*.416,Vector3(10.74,.832,6.476))
	for side: float in K.SIDES:
		var col := LENS if side<0. else SEA
		var end := X*side*4.827
		k.solid(end+Y*.416,Vector3(4.811,.831,4.68))
		k.drum(end+Y*.623,1.281,.182,col,K.GLASS,-1.,18)
		k.hoop(end+Y*.742,Y,1.184,.199,.151,PEARL,K.ENAMEL,18)
		k.drum(end+Y*.787,.821,.433,TEAL,K.ENAMEL,.596,12)
		k.drum(end+Y*1.068,.64,.241,BRONZE,K.METAL,.464,12)
		k.use(K.CARVING)
		for j in 8:
			var ray := Basis(Y,j*PI*.25)
			var lip := end+ray.z*.514+Y*1.032
			var seat := end+ray.z*.85+Y*.72
			k.beam(lip,seat,.086,.155,COLD,K.GLASS,ray.x)
		for i in 3:
			k.hoop(end+Y*.565,Y,1.412+.422*i,.052,.012,
					PEARL if i==0 else COLD,K.GLASS,20)
		k.use(K.FRAME)
		# Pipe bends double as the safety rail over the spinning gutter.
		var heel := X*side*2.932
		for sign_z: float in K.SIDES:
			var p := heel+Z*sign_z*.491
			pipe(PackedVector3Array([p+Y*.47,p+Y*1.048,p+Y*1.311-X*side*.293,
					X*side*2.463+Z*sign_z*.47+Y*1.347]),.101,NICKEL)
	k.hoop(Y*.699,Y,2.446,.138,.291,TEAL,K.ENAMEL,28)
	k.hoop(Y*1.32,Y,2.477,.09,.079,BRONZE,K.METAL,24)
	for i in 8:
		var p := Basis(Y,TAU*i/8.).z*2.409
		k.rod(p+Y*.688,p+Y*1.332,.063,NICKEL,K.METAL,-1.,5)
	k.solid(Y*1.053,Vector3(4.572,.639,4.572))
	k.drum(Y*.756,.552,.523,JADE,K.ENAMEL,.427,12)
	k.place()

func _runner() -> void:
	k.sheet = K.Sheet.new()
	k.drum(Vector3.ZERO,.49,.371,IVORY,K.ENAMEL,.363,12)
	k.drum(Y*.217,.294,.099,SEA,K.ENAMEL,.232,12)
	k.hoop(-Y*.124,Y,2.145,.086,.211,NICKEL,K.METAL,24)
	for i in 9:
		var axes := Basis(Y,TAU*i/9.)
		var a := axes.z*.343
		var b := axes.z*1.124+axes.x*.155
		var c := axes.z*1.938+axes.x*.833
		var tint := COPPER if i%3==0 else SEA
		k.beam(a,b,.233,.129,tint,K.ENAMEL,(b-a).normalized().cross(Y))
		k.beam(b,c,.259,.12,tint,K.ENAMEL,(c-b).normalized().cross(Y))
		mark(c+Y*.131,-axes.x*.052,axes.z*.094,COLD)
	var surface := k.sheet.mesh()
	k.use(K.FRAME)
	var centre := RACE+Y*.895
	wheel = moving("RecoveryWheel",surface,centre)
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wheel.visibility_range_end = MID
	wheel.visibility_range_end_margin = 3.
	wheel.add_to_group(&"scenery_lod")
	hulls.append(AABB(centre-Vector3(2.262,.251,2.262),Vector3(4.524,.542,4.524)))
