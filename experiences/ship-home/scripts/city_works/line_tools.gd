# SPDX-License-Identifier: GPL-3.0-or-later
extends "structure.gd"
## The hydraulic stands, receiver and crane runway are permanent tooling.
## All the motion is on the inaccessible side of the existing safety rail.

func fixed(bench: K) -> void:
	k = bench
	# A pair of offset planishing heads leave the gallery side open. The
	# jaws face the jig and finish outside the 6.551 m rolled edge.
	for side: float in K.SIDES:
		var axis := Basis(Y,-PI*.5-side*.442)
		k.frame = Transform3D(axis,-axis.z*8.2)
		_press()
	k.place()
	_guides()
	_bed()
	k = null

func _press() -> void:
	k.pad(Y*1.61,Vector3(2.53,3.22,1.51),.28,JADE,K.ENAMEL)
	k.pad(Y*3.04,Vector3(2.69,.49,1.748),.29,PAINT,K.ENAMEL)
	k.box(Y*3.414,Vector3(2.365,.296,1.371),NICKEL,K.METAL)
	for side: float in K.SIDES:
		var p := Vector3(.923*side,3.51,-.052)
		k.box(p+Y*1.927,Vector3(.472,4.,.995),STEEL,K.METAL)
		k.box(p+Vector3(0,2.119,.431),Vector3(.3,3.656,.29),IVORY,K.ENAMEL)
		k.beam(p-Y*2.4+Z*.9,p+Y*.03+Z*.374,.552,.378,TEAL,K.ENAMEL,X)
		k.use(K.CARVING)
		var elbow := p+Y*3.782
		pipe(PackedVector3Array([p-Y*.412+Z*.629,p+Y*1.718+Z*.623,
			elbow-Y*.614+Z*.53,elbow-Y*.32+Z*.202,elbow-Y*.25]),.131,BRONZE)
		k.box(p+Vector3(0,1.096,.592),Vector3(.416,.365,.354),SHADOW,K.METAL)
		k.box(p+Vector3(0,1.107,.784),Vector3(.254,.139,.051),SOFT,K.LIT)
	k.use(K.FRAME)
	var crown := Y*7.696
	plate(crown,Vector3(2.71,1.229,1.61),.294,PAINT)
	k.box(crown+Z*.85,Vector3(1.97,.691,.147),GASKET,K.METAL)
	k.box(crown+Z*.934,Vector3(1.41,.217,.055),GLOW,K.LIT)
	k.drum(Y*6.78,.55,1.749,TEAL,K.ENAMEL,.656,10)
	k.drum(Y*6.06,.38,1.181,NICKEL,K.METAL,.381,10)
	var carriage := Y*5.482
	turn(carriage,Basis.IDENTITY,[[.67,-.87,JADE,K.ENAMEL],[.791,-.732,PAINT,K.ENAMEL],
		[.791,.615,TEAL,K.ENAMEL],[.66,.842,NICKEL,K.METAL],
		[.494,.868,SHADOW,K.METAL],[.412,.88,NICKEL,K.METAL],[.408,1.265,GASKET,K.METAL]],2)
	k.box(carriage+Z*1.298,Vector3(1.376,.728,.241),BRONZE,K.METAL)
	k.box(carriage+Z*1.426,Vector3(1.235,.447,.081),GASKET,K.METAL)

func _guides() -> void:
	for side: float in K.SIDES:
		_drive_end(side)
		# Continuous ways across the gap between the roller pit and ring.
		var track := Vector3(side*5.18,1.664,-18.96)
		k.box(track,Vector3(.657,.171,22.412),BRONZE,K.METAL)
		k.box(track+Y*.128,Vector3(.323,.14,22.412),NICKEL,K.METAL)
		var edge := Vector3(side*6.14,.787,-18.96)
		k.box(edge,Vector3(.334,1.57,22.442),TEAL,K.ENAMEL)
		k.box(edge+Y*.837,Vector3(.361,.156,22.458),SAFETY,K.ENAMEL)
		k.use(K.CARVING)
		for i in 6:
			var p := edge+Z*(9.812-3.922*i)
			k.box(p,Vector3(.717,1.755,.542),SHADOW,K.METAL)
			k.box(p+Y*.889,Vector3(.51,.103,.365),GLOW,K.LIT)
		k.use(K.FRAME)
		# Cantilever ties under the long crane rails, above the public walk.
		for i in 4:
			var p := Vector3(side*12.25,13.25,5.61-i*10.23)
			k.box(p+X*side*1.274,Vector3(3.36,.519,1.086),TEAL,K.ENAMEL)
			k.beam(p-Y*.14,p+Vector3(side*2.49,-1.82,0),.412,.627,SAND,K.ENAMEL)
			k.box(p+Y*.415-X*side*.478,Vector3(.19,.612,.726),SAFETY,K.ENAMEL)

# The front of the crane runway sits well above the balcony. Tie its
# braking drums to the first portal instead of leaving two rails in air.
func _drive_end(side: float) -> void:
	var centre := Vector3(side*12.24,13.89,14.126)
	var back := centre-Z*1.938
	k.box(back,Vector3(1.562,1.626,1.573),TEAL,K.ENAMEL)
	k.beam(centre-X*side*.271,centre+Vector3(side*2.57,-2.973,1.694),
		.831,1.022,PAINT,K.ENAMEL,Z)
	k.box(centre+Vector3(side*2.021,.018,.413),Vector3(1.853,.939,1.694),STEEL,K.METAL)
	turn(centre,Basis.IDENTITY,[[1.145,-1.397,TEAL,K.ENAMEL],[1.422,-1.012,PAINT,K.ENAMEL],
		[1.422,.726,IVORY,K.ENAMEL],[1.311,.924,IVORY,K.ENAMEL],
		[1.003,.924,GASKET,K.METAL],[.913,.762,BRONZE,K.METAL],
		[.675,.79,STEEL,K.METAL],[.6,1.12,JADE,K.ENAMEL],[.468,1.191,JADE,K.ENAMEL]],4)
	k.use(K.CARVING)
	for i in 4:
		var axes := Basis(Z,PI*(.25+.5*i))
		k.box(centre+axes.y*1.345+Z*.083,Vector3(.527,.352,1.5),TEAL,K.ENAMEL,axes)
		k.box(centre+axes.y*1.165+Z*.928,Vector3(.245,.147,.062),BRONZE,K.METAL,axes)
	pipe(PackedVector3Array([centre-Y*.76,centre-Y*1.439,centre+Vector3(-side*.33,-1.882,0),
		centre+Vector3(-side*1.046,-1.882,0),centre+Vector3(-side*1.66,-1.37,0),
		centre+Vector3(-side*1.66,1.126,0),centre+Vector3(-side*1.087,1.82,.237),
		centre+Vector3(-side*.17,2.831,2.11),centre+Vector3(-side*.94,4.591,3.479)]),.214,BRONZE)
	k.use(K.FRAME)
	k.box(centre+Y*1.406,Vector3(1.587,.561,.833),TEAL,K.ENAMEL)
	k.box(centre+Vector3(0,1.429,.439),Vector3(1.115,.202,.127),GLOW,K.LIT)

func _bed() -> void:
	# Machined shoes, return lines and radial lead screws. The inner dies
	# remain below the rising belly, with a clear centre for the insert.
	# Four inner anvils meet the centre flange. Leave the two pockets
	# flanking the aft pressure door open for its low sill.
	k.use(K.CARVING)
	for i in 4:
		var p := Basis(Y,i*PI*.5).z*2.074
		k.drum(p+Y*3.203,.267,.288,NICKEL,K.METAL,.235)
		k.drum(p+Y*3.37,.225,.136,GASKET,K.METAL,.218)
	k.use(K.FRAME)
	for i in 8:
		if i in [3,4]:
			continue
		var axes := Basis(Y,(i+.5)*TAU/8.)
		var out := axes.z
		var base := Y*3.18+out*5.213
		k.beam(base-out*.55-Y*.284,base+out*.476+Y*1.337,.4,.753,TEAL,K.ENAMEL,axes.x)
		k.beam(base+out*.648-Y*.114,base+out*.476+Y*1.32,.331,.577,NICKEL,K.METAL,axes.x)
		k.box(base+out*.432+Y*1.351,Vector3(1.375,.316,.739),SAFETY,K.ENAMEL,axes)
		k.box(base+out*.432+Y*1.511,Vector3(1.153,.164,.542),GASKET,K.METAL,axes)
		k.use(K.CARVING)
		for s: float in K.SIDES:
			var foot := base+axes.x*.392*s
			pipe(PackedVector3Array([foot-out*.854-Y*.133,foot-out*.527+Y*.251,
				foot+out*.062+Y*1.133,foot+out*.389+Y*1.37]),.081,BRONZE)
		k.use(K.FRAME)

# Empty steel shuttle with hydraulic lift pins, returned after the pick.
func trolley(bench: K) -> void:
	k = bench
	k.pad(Y*.34,Vector3(10.996,.388,8.918),.87,TEAL,K.ENAMEL)
	k.pad(Y*.639,Vector3(9.418,.318,8.571),.724,STEEL,K.METAL)
	k.hoop(Y*.822,Y,3.78,.788,.108,BRONZE,K.METAL,24)
	k.drum(Y*1.032,2.252,.469,JADE,K.ENAMEL,2.19,20)
	k.drum(Y*1.465,1.984,.452,NICKEL,K.METAL,1.914,16)
	for s: float in K.SIDES:
		var beam := X*s*5.181
		k.box(beam+Y*.481,Vector3(.615,.398,7.56),PAINT,K.ENAMEL)
		for t: float in K.SIDES:
			var axle := beam+Z*t*2.964+Y*.444
			k.rod(axle-X*.347,axle+X*.347,.402,SHADOW,K.METAL,.402,10)
			k.rod(axle+X*s*.312,axle+X*s*.447,.221,NICKEL,K.METAL,.201,8)
			var saddle := Vector3(s*2.342,1.298,t*2.342)
			k.drum(saddle,.375,1.124,TEAL,K.ENAMEL,.372)
			k.drum(saddle+Y*.532,.29,.21,SAFETY,K.ENAMEL)
		k.box(Z*4.482*s+Y*.34,Vector3(7.41,.253,.096),SAFETY,K.ENAMEL)
	k = null
