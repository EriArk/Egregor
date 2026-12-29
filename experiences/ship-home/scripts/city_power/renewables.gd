# SPDX-License-Identifier: GPL-3.0-or-later
extends "kit.gd"
## North ridge. Both rotors share one twisted three-blade casting, and all
## five pointing heads share one panel. Only seven local transforms move.
const WIND_YAW := .85
const HUB := 3.208
const RADIUS := 14.02
const MASTS := [
	[Vector3(-123,6,-43.3),41.56,1.,.29],
	[Vector3(-101.6,6,-46.8),30.28,.734,1.32]]
const MIRRORS := [
	Vector3(-90,14.82,-49.22),Vector3(-82,14.82,-49.22),Vector3(-74,14.82,-49.22),
	Vector3(-90,12.58,-39.7),Vector3(-82,12.58,-39.7)]
const COLLECTOR := Vector3(-73.3,6,-39.07)
const FOCUS := COLLECTOR+Vector3(-1.14,15.53,-.73)
const SKY_RAY := Vector3(.84,.42,.326)
const STOW := -PI*.5
const BEARING := Basis(Y,WIND_YAW)
var rotors: Array[MeshInstance3D] = []
var panels: Array[MeshInstance3D] = []
var azimuths: Array[Basis] = []
var tilts := PackedFloat32Array()
var angles := PackedFloat64Array()
var opening := -1.

func mount(parent: Node3D, layer: int) -> void:
	begin(parent,layer,"wind")
	var blades := _rotor()
	for i in MASTS.size():
		var row: Array = MASTS[i]
		_tower(row[0],row[1],row[2])
		var centre: Vector3 = row[0]+Y*float(row[1])+BEARING.z*HUB*float(row[2])
		rotors.append(moving("WindRunner"+str(i),blades,centre))
		angles.append(row[3])
		_spin(i)
		# Conservative sweep of both blade edges, root sleeves and nose.
		# This is fixed even when the assembly is between two photographs.
		var guard := AABB(Vector3(-RADIUS,-RADIUS,-.81),Vector3(2.*RADIUS,2.*RADIUS,2.94))
		var scale_m := float(row[2])
		hulls.append(Transform3D(BEARING.scaled(Vector3.ONE*scale_m),centre)*guard)
	finish()
	begin(parent,layer,"heliostats")
	var panel := _reflector()
	for p: Vector3 in MIRRORS:
		_heliostat(p,panel)
	_receiver()
	finish()

func step(dt: float, wind: float, sun: float, reduced: bool) -> void:
	if not reduced and wind>0. and dt>0.:
		for i in rotors.size():
			# Equal tip speeds, shorter blades turn faster.
			angles[i] = fposmod(angles[i]+dt*wind*1.46/float(MASTS[i][2]),TAU)
			_spin(i)
	# The grid supplies irradiance, not an azimuth. Raise the mirrors from
	# their horizontal storm seats to a common design ray at working power.
	var desired := smoothstep(.025,.52,sun)
	var next := desired if reduced or opening<0. else move_toward(opening,desired,dt*.39)
	if absf(next-opening)>.00015 or (next==desired and next!=opening):
		_track(next)

func _spin(i: int) -> void:
	var scale_m := float(MASTS[i][2])
	rotors[i].basis = (BEARING*Basis(Z,angles[i])).scaled(Vector3.ONE*scale_m)

func _track(amount: float) -> void:
	opening = amount
	for i in panels.size():
		panels[i].basis = azimuths[i]*Basis(X,lerpf(STOW,tilts[i],amount))

# One closed foil per blade. Each station narrows the trailing edge, turns
# the chord progressively flatter and moves its centre aft towards the tip.
func _foil(axes: Basis) -> void:
	# Radius, half chord, half thickness, pitch, sweep, camber, colour.
	var stations := [
		[1.18,.366,.325,.71,0.,0.,BRONZE],
		[1.86,.492,.278,.67,-.045,0.,TEAL],
		[2.97,.947,.194,.49,-.267,.045,IVORY],
		[4.88,.876,.136,.315,-.514,.073,IVORY],
		[8.33,.648,.101,.177,-.83,.14,PEARL],
		[11.78,.438,.072,.088,-1.04,.238,SEA],
		[12.58,.388,.063,.071,-1.18,.287,SUN],
		[13.182,.321,.054,.061,-1.375,.327,IVORY],
		[13.64,.102,.036,.047,-1.657,.394,CORAL]]
	var courses: Array[Course] = []
	var dyes := []
	for j in stations.size():
		var row: Array = stations[j]
		var section := axes*DECK*Basis(Z,float(row[3]))
		var centre := axes*Vector3(row[4],row[0],row[5])
		var ring := Course.new()
		var w := float(row[1])
		var h := float(row[2])
		for i in 8:
			var t := Vector2.from_angle(TAU*i/8.)
			var fat := 1.+t.x*.423
			var v := centre+section.x*w*t.x+section.y*h*t.y*fat
			var tangent := -section.x*w*t.y+section.y*h*(t.x*fat-.423*t.y*t.y)
			ring.points.append(v)
			ring.tangent.append(tangent)
		if j==0 or j==stations.size()-1:
			_cap(ring,centre,axes.y,row[6],K.ENAMEL,j>0)
		courses.append(ring)
		dyes.append([row[6],K.ENAMEL])
	_skin(courses,dyes,true,true,0)

func _rotor() -> ArrayMesh:
	k.sheet = K.Sheet.new()
	turn(Vector3.ZERO,Basis.IDENTITY,[
		[1.192,-.47,JADE,K.ENAMEL],[1.367,-.192,TEAL,K.ENAMEL],
		[1.391,.535,IVORY,K.ENAMEL],[1.222,.809,IVORY,K.ENAMEL],
		[.773,1.47,BRONZE,K.METAL],[.643,1.615,SEA,K.ENAMEL],
		[.328,1.943,PEARL,K.ENAMEL],[.141,1.982,AMBER,K.LIT]],3)
	for j in 3:
		var axes := Basis(Z,TAU*j/3.)
		k.rod(axes.y*1.062,axes.y*1.767,.53,TEAL,K.ENAMEL,.461)
		_foil(axes)
	var result := k.sheet.mesh()
	k.use(K.FRAME)
	return result

func _tower(base: Vector3, high: float, s: float) -> void:
	k.place(base,WIND_YAW)
	var cap := Y*high
	# Broad alternator plinth, tapered ceramic spine and rear inspection rib.
	form(Vector3.ZERO,DECK,[
		[3.131,3.371,-1.,0.,JADE,K.ENAMEL],
		[3.461,3.49,-1.,.43,TEAL,K.ENAMEL],
		[3.338,3.424,-1.,1.026,BRONZE,K.METAL],
		[2.992,3.106,-1.,1.346,IVORY,K.ENAMEL],
		[2.704,2.807,-1.,3.453,TEAL,K.ENAMEL],
		[1.877,2.115,-1.,4.63,GASKET,K.METAL],
		[1.74,1.977,-1.,5.013,SEA,K.ENAMEL],
		[1.737,1.963,-1.,6.44,IVORY,K.ENAMEL],
		[1.126,1.849,-1.,high*.475,IVORY,K.ENAMEL,Vector2(0,1.119)],
		[.826,1.053,-1.,high-3.031,BRONZE,K.METAL],
		[.929,1.116,-1.,high-2.713,TEAL,K.ENAMEL],
		[.971,1.128,-1.,high-.319,TEAL,K.ENAMEL]],3)
	k.solid(Y*1.81,Vector3(5.63,3.62,5.63))
	k.solid(Y*1.81,Vector3(5.68,3.62,5.68),Basis(Y,PI*.25))
	k.solid(Y*((high+3.5)*.5),Vector3(2.856,high-3.5,3.663))
	for side: float in K.SIDES:
		var heel := Vector3(side*1.435,2.466,-1.722)
		pipe(PackedVector3Array([heel,heel+Vector3(-side*.317,2.89,.208),
				Vector3(side*.821,high*.475,-2.407),
				cap+Vector3(side*.587,-2.41,-.884),cap-Z*1.317]),.213,TEAL,K.ENAMEL)
	k.use(K.CARVING)
	for i in 12:
		var axes := Basis(Y,i*TAU/12.)
		var foot := axes.z*3.211
		k.beam(foot+Y*.719,axes.z*2.513+Y*3.98,.291,.37,NICKEL,K.METAL,axes.x)
		var sign_at := axes.z*3.043+Y*1.936
		k.box(sign_at,Vector3(1.057,.341,.278),GASKET,K.METAL,axes)
		mark(sign_at+axes.z*.146,axes.x*.451,Y*.085,MINT if i%3 else AMBER)
	plate(Vector3(0,1.788,3.034),Vector3(1.77,2.94,.747),.411,TEAL)
	k.box(Vector3(0,1.724,3.431),Vector3(1.116,1.937,.163),PEARL,K.ENAMEL)
	k.use(K.FRAME)
	k.seal()
	# Split chine and open exhaust of the generator nacelle.
	form(cap,Basis.IDENTITY,[
		[.818*s,.763*s,-1.,-4.773*s,JADE,K.METAL],
		[1.136*s,1.063*s,-1.,-4.972*s,TEAL,K.ENAMEL],
		[1.505*s,1.623*s,1.056*s,-3.741*s,PEARL,K.ENAMEL],
		[1.849*s,1.772*s,1.216*s,-1.741*s,IVORY,K.ENAMEL],
		[1.806*s,1.742*s,1.227*s,1.352*s,SEA,K.ENAMEL],
		[1.582*s,1.537*s,-1.,2.149*s,BRONZE,K.METAL],
		[1.199*s,1.201*s,-1.,2.318*s,GASKET,K.METAL],
		[1.191*s,1.201*s,-1.,2.973*s,BALTIC,K.ENAMEL]],3)
	k.solid(cap-Z*s,Vector3(3.28,3.228,6.375)*s)
	for side: float in K.SIDES:
		var rail := cap+Vector3(side*1.778,.153,-.602)*s
		k.box(rail,Vector3(.231,.384,3.918)*s,BALTIC,K.GLASS)
		k.box(rail+X*side*.126*s,Vector3(.037,.077,2.781)*s,SOFT,K.LIT)
	beacon(cap+Vector3(0,1.706,-1.715)*s,CORAL)
	k.seal()
	k.place()

# The reflecting leaves sit either side of an exposed torque tube. The
# radial collection grooves still read as a grid when standing underneath.
func _reflector() -> ArrayMesh:
	k.sheet = K.Sheet.new()
	for side: float in K.SIDES:
		var p := X*side*1.473
		k.box(p,Vector3(2.837,4.048,.171),PEARL,K.ENAMEL)
		k.box(p-Z*.114,Vector3(2.593,3.782,.151),TEAL,K.ENAMEL)
		k.box(p-Z*.193,Vector3(.213,3.623,.176),BRONZE,K.METAL)
		for i in 4:
			for j in 5:
				var tile := p+Vector3((i-1.5)*.674,(j-2)*.763,.092)
				var glass := Color("3967ab").lerp(Color("173e72"),.209*j+.051*(i%3))
				mark(tile,X*.329,Y*.369,glass,K.GLASS)
			mark(p+X*(i-1.5)*.674+Z*.099,X*.011,Y*1.891,SKY,K.METAL)
		mark(p+Z*.126+Y*1.973,X*.714,Y*.036,AMBER)
	k.rod(-X*3.191-Z*.018,X*3.191-Z*.018,.184,JADE,K.ENAMEL)
	var result := k.sheet.mesh()
	k.use(K.FRAME)
	return result

func _heliostat(p: Vector3, panel: ArrayMesh) -> void:
	var aim := (SKY_RAY.normalized()+p.direction_to(FOCUS)).normalized()
	var yaw := atan2(aim.x,aim.z)
	var axes := Basis(Y,yaw)
	azimuths.append(axes)
	tilts.append(-asin(aim.y))
	var mirror := moving("SolarWing"+str(panels.size()),panel,p)
	mirror.basis = axes*Basis(X,STOW)
	panels.append(mirror)
	var base := Vector3(p.x,LEVEL,p.z)
	var h := p.y-LEVEL
	k.place(base,yaw)
	k.drum(Y*.242,1.294,.484,TEAL,K.ENAMEL,1.198,10)
	k.rod(Y*.466,Y*(h-2.471),.71,IVORY,K.ENAMEL,.411)
	collar(Y*.674,Y,.863)
	k.solid(Y*(h-2.312)*.5,Vector3(1.516,h-2.312,1.516))
	k.solid(Y*.243,Vector3(2.191,.486,2.191))
	var seat := Y*(h-2.523)
	k.box(seat,Vector3(6.131,.39,.516),TEAL,K.ENAMEL)
	k.solid(seat,Vector3(6.14,.397,.52))
	for side: float in K.SIDES:
		var pin := X*side*3.118+Y*h
		k.beam(seat+X*side*2.873,pin,.267,.413,IVORY,K.ENAMEL)
		collar(pin,X,.431,TEAL)
		k.solid(pin-Y*1.242,Vector3(.276,2.639,.421))
		k.use(K.CARVING)
		k.rod(pin+X*side*.177,pin+X*side*.279,.319,BRONZE,K.METAL,.274)
		k.beam(seat-Y*.69,seat+X*side*2.114,.196,.372,JADE,K.ENAMEL)
		k.use(K.FRAME)
	# All inclinations, including the parked position, fit between the
	# trunnions. Nothing on a changing panel enters the pedestrian layer.
	hulls.append(Transform3D(axes,p)*AABB(Vector3(-3.21,-2.076,-2.076),Vector3(6.42,4.152,4.152)))
	k.seal()
	k.place()

func _receiver() -> void:
	k.place(COLLECTOR)
	# Heat passes from the recessed ceramic target through the split riser
	# into the copper run. The return runs behind the insulation.
	form(Vector3.ZERO,DECK,[
		[3.188,3.157,2.316,0.,JADE,K.ENAMEL],
		[3.336,3.347,2.735,.481,TEAL,K.ENAMEL],
		[2.459,2.578,1.788,1.331,IVORY,K.ENAMEL],
		[1.973,2.178,1.613,3.481,BRONZE,K.METAL],
		[1.827,2.018,1.541,4.026,BALTIC,K.GLASS],
		[1.657,1.904,1.507,7.471,SEA,K.ENAMEL],
		[1.686,1.917,1.597,7.736,IVORY,K.ENAMEL],
		[1.091,1.161,-1.,12.971,TEAL,K.ENAMEL],
		[1.371,1.467,-1.,14.11,GASKET,K.METAL]],3)
	k.solid(Y*1.851,Vector3(4.991,3.702,5.008))
	k.solid(Y*8.624,Vector3(2.988,10.63,3.027))
	var head := FOCUS-COLLECTOR
	var axes := Basis(Y,-2.244)*Basis(X,.713)
	turn(head,axes,[
		[.968,-2.271,JADE,K.ENAMEL],[1.691,-1.897,TEAL,K.ENAMEL],
		[2.229,-1.223,IVORY,K.ENAMEL],[2.817,-.218,IVORY,K.ENAMEL],
		[2.911,.155,BRONZE,K.METAL],[2.665,.209,COPPER,K.ENAMEL],
		[2.464,.061,BALTIC,K.METAL],[1.619,-.777,SUN,K.ENAMEL],
		[1.09,-.941,AMBER,K.LIT]],4)
	k.solid(head-axes.z*.774,Vector3(4.791,4.799,1.911),axes)
	beacon(head+axes.y*2.676-axes.z*.126,AMBER)
	for side: float in K.SIDES:
		var shoe := Vector3(side*1.781,.891,2.022)
		var elbow := Vector3(side*1.413,8.682,1.097)
		pipe(PackedVector3Array([shoe-Y*.828,shoe,shoe+Vector3(0,2.64,-.581),
				elbow,elbow+Vector3(-side*.467,3.68,-.367),head+axes.x*side*1.453-axes.z*1.318]),
				.226,COPPER if side<0. else NICKEL,K.METAL,8)
	k.use(K.CARVING)
	for i in 12:
		var rib := Basis(Y,TAU*i/12.).z
		k.beam(rib*2.746+Y*1.174,rib*1.948+Y*7.533,.247,.191,IVORY,K.ENAMEL,rib)
		var radial := axes*Basis(Z,TAU*i/12.)
		k.beam(head+radial.x*2.694,head+radial.x*1.476-axes.z*1.874,
				.173,.151,SEA,K.ENAMEL,radial.y)
	k.use(K.FRAME)
	k.seal()
	k.place()
