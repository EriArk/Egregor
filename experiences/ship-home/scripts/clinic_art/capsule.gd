# SPDX-License-Identifier: GPL-3.0-or-later
extends "stock.gd"
## A standing berth rolls backwards on two runners. Once level, the long
## port hinge closes the canopy and the bow can traverse its full length.
var bed: MeshInstance3D
var carriage: MeshInstance3D
var sash: MeshInstance3D
var canopy: MeshInstance3D
var bow: MeshInstance3D
var needle: MeshInstance3D
var _dial: Transform3D

func build(kit: K, film: ShaderMaterial) -> void:
	k = kit
	_foundation()
	_gauge()
	_trucks()
	_backboard()
	_door(film)
	_arch()
	pose(0.,0.,Seq.PARK)

func pose(tilt: float, closed: float, rail: float) -> void:
	bed.transform = Seq.chair(tilt)
	carriage.position = bed.position
	sash.transform = Seq.lid(closed)
	canopy.transform = sash.transform
	bow.position = Seq.PIVOT+Z*rail

func _foundation() -> void:
	k.use(K.FRAME)
	k.place(Seq.PIVOT)
	# A U-shaped well, with room under the heel as the bed pivots.
	var back := Vector3(0,-.651,-.794)
	k.pad(back,Vector3(1.81,.328,1.31),.109,PLATE,K.ENAMEL)
	k.pad(back+Y*.167,Vector3(1.835,.065,1.342),.096,BRASS,K.METAL)
	k.pad(back+Y*.229,Vector3(1.72,.065,1.24),.094,NIGHT,K.ENAMEL)
	k.box(Vector3(0,-.538,-.118),Vector3(1.187,.326,.076),PINE,K.ENAMEL)
	k.pad(Vector3(0,-.809,-.339),Vector3(1.928,.022,2.298),.15,NIGHT,K.TILE)
	for s: float in K.SIDES:
		# The inboard track stops at the footplate. The longer port rail
		# carries the hinge. A broad diagonal stays clear from the waypoint.
		var half := 1.14 if s > 0. else 1.447
		var end := Vector3(.744*s,-.553,half-1.47)
		k.pad(end,Vector3(.466,.528,half*2.),.079,GLAZE,K.ENAMEL)
		k.pad(end-Y*.175,Vector3(.49,.12,half*2.),.068,SNOW,K.ENAMEL)
		k.pad(end+Y*.26,Vector3(.479,.059,half*2.-.072),.055,COPPER,K.METAL)
		k.rod(end+Vector3(.106*s,.31,.064-half),end+Vector3(.106*s,.31,half-.038),.058,NIGHT)
		k.rod(Vector3(.625*s,-.245,-.24),Vector3(.625*s,-.245,.78),.041,BRASS)
		k.box(end+Vector3(-.219*s,.086,.16),Vector3(.064,.072,1.72),FOAM,K.LIT)
		if s < 0.:
			var stop := end+Z*(half-.148)+Y*.331
			k.pad(stop,Vector3(.34,.2,.216),.036,SNOW,K.ENAMEL)
			pin(stop+Z*.11,.071,ROSE)
		else:
			pin(end+Z*half,.069,BRASS)
		k.use(K.INSIDE)
		for j in 10:
			k.box(end+Vector3(.238*s,.07,(j-4.5)*half*.145),Vector3(.023,.127,.113),
				PINE if j%3 else BRASS,K.METAL,Basis(X,.225))
		k.use(K.FRAME)
	# The hinge remains on the far side from the camera throughout.
	k.rod(Seq.HINGE-Z*1.207,Seq.HINGE+Z*1.207,.056,COPPER,K.METAL,-1.,10)
	for z: float in [-1.048,-.306,.429,1.048]:
		var axle := Seq.HINGE+Z*z
		k.box(axle-Y*.093,Vector3(.156,.181,.117),PINE,K.ENAMEL)
		k.rod(axle-Z*.074,axle+Z*.074,.081,BRASS)
	# Fixed contact envelope. Visitors do not ride the moving shapes,
	# queue on the landing or acquire a new collision layer on skip.
	k.solid(Vector3(0,-.491,-.326),Vector3(1.94,.658,2.268))
	k.solid(Vector3(-.744,-.491,1.114),Vector3(.479,.658,.619))
	k.solid(Vector3(0,.395,.563),Vector3(1.17,1.128,.531))
	k.solid(Vector3(-1.102,.583,0),Vector3(.837,1.5,2.389))
	k.solid(Vector3(0,.255,Seq.PARK),Vector3(1.842,.862,.192))
	k.seal()
	var limits := AABB(Seq.PIVOT+Vector3(-1.58,-.82,-1.495),Vector3(2.64,2.515,2.918))
	k.hulls.append(k.root.transform*limits)
	k.place(Seq.ENTRY)
	k.use(K.CARVING)
	k.pad(Y*.006,Vector3(1.66,.012,.833),.136,PLATE,K.CLOTH)
	for s: float in K.SIDES:
		k.box(Vector3(s*.708,.014,0),Vector3(.039,.006,.764),CALICO,K.CLOTH)
		k.box(Vector3(s*.641,.014,0),Vector3(.012,.006,.754),CALICO,K.CLOTH)
	k.frame *= Transform3D(Basis(X,-PI*.5),Y*.014)
	tern(Vector3.ZERO,.418,FOAM,K.CLOTH)
	k.seal()

func _gauge() -> void:
	# The original mechanical gauge still takes a breath when the berth is
	# empty. Keep the inboard track and the whole throw of the bow clear.
	k.use(K.CARVING)
	k.place(Seq.PIVOT+Vector3(1.168,.189,-1.18),PI*.5)
	var base := Vector3(0,-.48,-.293)
	k.beam(base,Vector3(0,-.082,-.105),.117,.114,COPPER,K.METAL,X)
	k.rod(-Z*.144,Vector3.ZERO,.263,PINE,K.ENAMEL,.294,20)
	k.rod(Vector3.ZERO,Z*.027,.267,SHELL,K.TILE,-1.,20)
	k.hoop(Z*.02,Z,.287,.033,.069,BRASS,K.METAL,20)
	k.hoop(Z*.064,Z,.278,.019,.047,PINE,K.ENAMEL,20)
	for j in 11:
		var b := Basis(Z,lerpf(.383,PI-.383,j/10.))
		k.box(b.x*.211+Z*.035,Vector3(.054 if j%5 == 0 else .029,.018,.014),
			ROSE if j < 2 else NIGHT,K.ENAMEL,b)
	tern(Vector3(0,-.124,.029),.133,GLAZE,K.TILE)
	k.solid(Vector3(0,-.084,-.046),Vector3(.53,.678,.208))
	_dial = k.frame*Transform3D(Basis.IDENTITY,Z*.057)
	k.seal()
	cut()
	k.box(Y*.065,Vector3(.021,.25,.02),ROSE,K.ENAMEL)
	pin(Vector3.ZERO,.045,NIGHT)
	needle = part("Respiration",_dial,34.)

func pressure(clock: float, energy: float) -> void:
	var breath := .232*sin(clock*1.36)+.071*sin(clock*2.72)
	needle.basis = _dial.basis*Basis(Z,.39+breath-1.19*energy)

func _trucks() -> void:
	cut()
	for s: float in K.SIDES:
		var p := X*(s*.619)
		# The lower ends of the plungers travel in slots along the runners.
		k.pad(p-Y*.247,Vector3(.159,.152,.376),.04,PINE,K.ENAMEL)
		for z: float in [-.114,.114]:
			var joint := p+Z*z
			k.rod(joint-Y*.488,joint-Y*.166,.049,BRASS)
			k.beam(joint-Y*.203,p,.106,.123,GLAZE,K.ENAMEL,X)
		k.box(p-Y*.152,Vector3(.157,.051,.245),COPPER,K.METAL)
	carriage = part("SlidingPins",Seq.chair(0.),60.)

func _backboard() -> void:
	cut()
	# In board axes +Y runs headwards and +Z points out of the pad.
	k.frame = Transform3D(Basis(X,PI*.5),Vector3.ZERO)
	k.pad(Vector3(0,-.288,-.123),Vector3(1.036,.118,1.804),.183,PINE,K.ENAMEL)
	k.pad(Vector3(0,-.224,-.123),Vector3(1.058,.049,1.793),.198,BRASS,K.METAL)
	k.pad(Vector3(0,-.189,-.114),Vector3(.998,.03,1.748),.185,SHELL,K.CLOTH)
	# The shoulders sit higher than the occiput. Leave a recess for hair.
	k.pad(Vector3(0,-.139,.083),Vector3(.595,.077,.718),.093,CALICO,K.CLOTH)
	k.pad(Vector3(0,-.136,-.207),Vector3(.723,.104,.189),.088,SNOW,K.CLOTH)
	k.pad(Vector3(0,-.169,-.519),Vector3(.737,.025,.479),.155,FOAM,K.CLOTH)
	for s: float in K.SIDES:
		k.pad(Vector3(s*.421,-.108,-.16),Vector3(.113,.14,1.189),.046,GLAZE,K.CLOTH)
		k.pad(Vector3(s*.117,-.119,.58),Vector3(.175,.118,.255),.061,FOAM,K.CLOTH)
	k.place()
	var shoe := Vector3(0,-Seq.HEEL-.033,.014)
	k.pad(shoe,Vector3(.798,.066,.551),.062,NIGHT,K.ENAMEL)
	k.box(shoe+Z*.274,Vector3(.648,.077,.035),BRASS,K.METAL)
	for s: float in K.SIDES:
		for j in 4:
			k.box(shoe+Vector3(s*.126,.035,j*.062-.071),Vector3(.158,.005,.021),GLAZE,K.CLOTH)
		var p := X*(s*.581)
		k.rod(p-X*.089*s-Y*.021-Z*.204,p-Y*.012,.078,COPPER)
		k.rod(p-X*.127*s,p+X*.084*s,.119,PINE,K.ENAMEL,-1.,12)
		k.rod(p+X*.086*s,p+X*.106*s,.086,BRASS)
		k.rod(p+X*.107*s,p+X*.112*s,.039,FOAM,K.LIT)
		k.box(Vector3(.444*s,.163,-.32),Vector3(.051,1.099,.092),PLATE,K.ENAMEL)
		k.rod(Vector3(.44*s,-.407,-.365),Vector3(.44*s,.722,-.365),.015,BRASS)
	# A stitched headboard and a little bird above the tallest ears.
	medallion(Vector3(0,.892,-.18),.094)
	bed = part("Gimbal",Seq.chair(0.),66.)

func _door(film: ShaderMaterial) -> void:
	cut()
	var r := -Seq.HINGE.x
	k.place(-Y*.16)
	for s: float in K.SIDES:
		var z := s*1.137
		ribbon(r+.021,.081,.081,z+.041,0.,PI,24,GLAZE,K.ENAMEL)
		ribbon(r+.032,.023,.067,z+.033,0.,PI,24,BRASS)
		ribbon(r-.055,.018,.039,z+.017,0.,PI,24,FOAM,K.LIT)
		k.box(Vector3(r*s,0,0),Vector3(.098,.074,2.366),PINE,K.ENAMEL)
		k.box(Vector3(r*s,.043,0),Vector3(.044,.036,2.322),BRASS,K.METAL)
		# Thin rear meridian visible through the glass, off the pilot's face.
		var ray := X.rotated(Z,2.562)
		k.box(ray*(r-.01)+Z*(s*.55),Vector3(.042,.035,1.121),COPPER,K.METAL,Basis(Z,2.562))
		k.pad(Vector3(r,.034,s*.676),Vector3(.154,.112,.196),.037,BRASS,K.METAL)
		k.box(Vector3(r,.093,s*.676),Vector3(.107,.027,.126),GLAZE,K.ENAMEL)
	sash = part("PortHinge",Seq.lid(0.),66.)
	cut()
	k.place(-Y*.16)
	var nose := Z*1.133
	for i in 24:
		var a := X.rotated(Z,i*PI/24.)*(r-.017)
		var b := X.rotated(Z,(i+1)*PI/24.)*(r-.017)
		k.face(a-nose,b-nose,b+nose,a+nose,FOAM,K.GLASS)
		k.face(nose,a+nose,b+nose,b+nose,FOAM,K.GLASS)
		k.face(-nose,b-nose,a-nose,a-nose,FOAM,K.GLASS)
	canopy = part("Canopy",Seq.lid(0.),51.,film)

func _arch() -> void:
	cut()
	k.place(-Y*.16)
	ribbon(.943,.071,.087,.044,0.,PI,24,SNOW,K.ENAMEL)
	ribbon(.952,.021,.094,.047,0.,PI,24,COPPER)
	ribbon(.877,.019,.051,.026,0.,PI,24,FOAM,K.LIT)
	for s: float in K.SIDES:
		var axle := X*s*.885
		k.pad(axle-Y*.025,Vector3(.19,.232,.207),.039,PINE,K.ENAMEL)
		pin(axle+Z*.104,.056,BRASS)
	for i in 9:
		var b := Basis(Z,(i+.5)*PI/9.)
		k.box(b.x*.911+Z*.051,Vector3(.041,.051,.021),GLAZE if i%2 else BRASS,K.METAL,b)
	bow = part("Caliper",Transform3D(Basis.IDENTITY,Seq.PIVOT+Z*Seq.PARK),51.)
