# SPDX-License-Identifier: GPL-3.0-or-later
extends "stock.gd"
## Two sight lines into the same pressure gallery. The upper glass is inside
## the clear two-metre square. The lower one forms the east wall of the hall.
var rotor: MeshInstance3D
var reader: MeshInstance3D
var _spindle := Transform3D.IDENTITY

func intake(kit: K, channel: ShaderMaterial) -> void:
	k = kit
	k.place(Seq.SCANNER,PI*.25)
	var bay := k.frame
	k.drum(Y*.004,.951,.008,NIGHT,K.TILE,-1.,28)
	k.hoop(Y*.009,Y,.917,.059,.008,BRASS,K.METAL,28)
	k.hoop(Y*.01,Y,.799,.034,.01,GLAZE,K.ENAMEL,28)
	k.hoop(Y*.01,Y,.52,.019,.008,FOAM,K.LIT,24)
	for s: float in K.SIDES:
		k.pad(Vector3(s*.123,.013,.011),Vector3(.135,.009,.308),.049,GLAZE,K.CLOTH)
		k.box(Vector3(s*.123,.018,.051),Vector3(.137,.006,.032),SHELL,K.CLOTH)
		var foot := Vector3(s*.782,0,-.085)
		k.pad(foot+Y*.117,Vector3(.268,.234,.399),.052,PINE,K.ENAMEL)
		k.box(foot+Y*1.181,Vector3(.161,2.09,.207),SNOW,K.ENAMEL)
		k.rod(foot+Vector3(0,.203,.131),foot+Vector3(0,2.242,.131),.034,BRASS)
		k.beam(foot+Y*1.91,Vector3(s*.584,2.302,-.084),.17,.201,GLAZE,K.ENAMEL)
		k.solid(foot+Y*1.118,Vector3(.231,2.236,.318))
		for i in 5:
			var lamp := foot+Vector3(-.034*s,.44+.321*i,.119)
			k.box(lamp,Vector3(.038,.178,.028),FOAM if i != 2 else BRASS,K.LIT)
		pipe(PackedVector3Array([foot+Y*.15,Vector3(s*.697,.17,-.404),
			Vector3(s*.41,.28,-.646),Vector3(s*.36,.71,-.646)]),.06,COPPER)
	k.pad(Vector3(0,2.32,-.071),Vector3(1.51,.162,.716),.154,PINE,K.ENAMEL)
	k.drum(Y*2.208,.413,.091,BRASS,K.METAL,.468,16)
	k.drum(Y*2.158,.301,.026,FOAM,K.LIT,-1.,16)
	k.solid(Vector3(0,2.26,-.067),Vector3(1.55,.286,.705))
	k.box(Vector3(0,1.11,-.704),Vector3(.619,2.211,.161),PLATE,K.ENAMEL)
	k.solid(Vector3(0,1.087,-.675),Vector3(1.09,2.174,.205))
	k.rod(Vector3(0,1.31,-.763),Vector3(0,1.31,-.584),.606,NIGHT,K.METAL,.637,28)
	k.hoop(Vector3(0,1.31,-.58),Z,.628,.083,.086,COPPER,K.METAL,28)
	k.hoop(Vector3(0,1.31,-.527),Z,.608,.02,.035,FOAM,K.LIT,28)
	medallion(Vector3(0,2.323,.297),.148)
	k.seal()
	_scope(bay*Transform3D(Basis.IDENTITY,Vector3(0,1.31,-.526)),.557,channel,"Exam")
	cut()
	# The front is open, even with the measuring bow at eye level.
	k.frame = Transform3D(Basis(X,PI*.5).scaled_local(Vector3(1,.608,1)),Vector3.ZERO)
	ribbon(.726,.044,.051,.027,2.77,TAU+.372,22,BRASS)
	ribbon(.678,.022,.023,.016,2.77,TAU+.372,22,LIGHT,K.LIT)
	k.place()
	for s: float in K.SIDES:
		k.pad(Vector3(s*.749,0,.026),Vector3(.227,.134,.239),.045,GLAZE,K.ENAMEL)
		pin(Vector3(s*.75,0,.138),.044,BRASS)
	reader = part("ReadingBow",bay,36.)
	read(Seq.REST_HEIGHT)

func read(height: float) -> void:
	reader.position = Seq.SCANNER+Y*height

func lower(kit: K, channel: ShaderMaterial) -> void:
	k = kit
	k.place(Seq.AXLE,-PI*.5)
	var pivot := k.frame
	k.rod(-Z*1.03,-Z*.255,1.923,PINE,K.ENAMEL,1.94,32)
	k.rod(-Z*.31,-Z*.215,1.781,NIGHT,K.METAL,1.724,32)
	sweep([Vector2(1.514,-.153),Vector2(1.639,.032),Vector2(1.672,.052),
		Vector2(1.899,.052),Vector2(1.996,-.044),Vector2(1.996,-.351),Vector2(1.514,-.351)],
		[NIGHT,FOAM,SNOW,BRASS,COPPER,PINE,PINE],
		[K.ENAMEL,K.LIT,K.ENAMEL,K.METAL,K.METAL,K.ENAMEL,K.ENAMEL],0.,TAU,40,false)
	k.hoop(-Z*.449,Z,1.987,.122,.137,BRASS,K.METAL,32)
	for i in 12:
		var a := TAU*i/12.
		ribbon(1.864,.153,.025,.067,a+.045,a+.436,4,GLAZE if i%3 else COPPER,K.ENAMEL)
		var b := Basis(Z,a)
		pin(b.x*1.792+Z*.057,.047,BRASS)
		if i%3 == 0:
			k.box(b.x*1.867+Z*.095,Vector3(.331,.191,.204),PINE,K.ENAMEL,b)
			pin(b.x*1.867+Z*.191,.071,BRASS)
	for s: float in K.SIDES:
		var toe := Vector3(s*1.52,-1.965,-.381)
		k.pad(toe,Vector3(.671,.25,1.38),.102,COPPER,K.METAL)
		k.beam(toe,Vector3(s*1.263,-1.19,-.36),.396,.694,SNOW,K.ENAMEL)
		k.solid(toe+Y*.244,Vector3(.612,.731,1.178))
	k.solid(Vector3(0,-.02,-.389),Vector3(3.95,4.092,1.362))
	k.seal()
	_scope(pivot*Transform3D(Basis.IDENTITY,-Z*.169),1.548,channel,"Deep")
	_conduit()

func _scope(pivot: Transform3D, radius: float, channel: ShaderMaterial, label: String) -> void:
	# One circular stop at each end, with physical parallax between the
	# glass, the free rotor and the toothed rim. No second rendering camera.
	cut()
	for i in 40:
		var a := X.rotated(Z,TAU*i/40.)
		var b := X.rotated(Z,TAU*(i+1)/40.)
		k.face(Vector3.ZERO,a,b,b,FOAM,K.GLASS)
	var scale := pivot.basis.scaled_local(Vector3.ONE*radius)
	part(label+"Glass",Transform3D(scale,pivot.origin),63.,channel)
	cut()
	k.hoop(Vector3.ZERO,Z,radius*.989,radius*.029,.046,BRASS,K.METAL,32)
	for i in 3:
		var a := i*TAU/3.
		var rot := Basis(Z,a)
		ribbon(radius*.969,radius*.046,.048,.014,a+.08,a+.957,6,GLAZE,K.ENAMEL)
		ribbon(radius*.921,radius*.013,.024,.016,a+.089,a+.673,5,LIGHT,K.LIT)
		k.box(rot.x*radius*.897,Vector3(.218*radius,.123*radius,.066),COPPER,K.METAL,rot)
		pin(rot.x*radius*.847+Z*.032,.046*radius,FOAM)
	_spindle = pivot*Transform3D(Basis.IDENTITY,Z*.081)
	rotor = part(label+"Shuttle",_spindle,58.)

func spin(angle: float) -> void:
	rotor.basis = _spindle.basis*Basis(Z,angle)

func _conduit() -> void:
	# The exposed bank link stays east of the ramp. From the hillside on,
	# the pressure tube runs UNDER the paving and ends below the old shoe.
	k.place()
	var low := Seq.Site.at("capsules")
	var points := Seq.points()
	var intake_floor: Vector3 = points.stabilize-low
	var core: Vector3 = points.core-low
	var bend := Vector3(intake_floor.x,core.y,core.z)
	var path := PackedVector3Array([Vector3(4.71,3.136,.148),Vector3(4.71,4.224,-1.514),
		Vector3(4.71,4.29,-4.32),Vector3(6.21,4.41,-5.94),Vector3(9.46,4.02,-9.19),bend])
	pipe(path,.466,PINE,K.ENAMEL,10)
	for sign_z: float in K.SIDES:
		var line_path := PackedVector3Array()
		for p in path:
			line_path.append(p+Y*(sign_z*.353)+Vector3(.239,0,.198))
		pipe(line_path,.121,COPPER)
	# A luminous horizon visible below the ridge even from the two ramps.
	var vein := PackedVector3Array()
	for p in path:
		vein.append(p+Vector3(.36,0,.35))
	pipe(vein,.047,FOAM,K.LIT)
	for j in range(1,path.size()):
		var a := path[j-1]
		var b := path[j]
		var dir := a.direction_to(b)
		collar(a.lerp(b,.51),dir,.499)
		k.solid((a+b)*.5,Vector3(a.distance_to(b)+.082,1.094,1.094),K.span(a,b))
	k.seal()
	# Only a simple closed run is needed inside the island. Nothing sticks
	# through the reception floor, the mat or a neighbouring household.
	k.rod(bend,core,.461,COPPER,K.METAL,-1.,8)
	k.rod(bend,intake_floor-Y*.06,.415,PLATE,K.ENAMEL,-1.,8)
	k.drum(bend,.75,1.33,NIGHT,K.METAL)
	k.seal()
	k.drum(core,.967,1.49,PLATE,K.ENAMEL,.72,12)
	k.drum(core+Y*1.37,.473,1.96,COPPER,K.METAL,.282,10)
	k.hoop(core,Y,1.255,.433,.386,BRASS,K.METAL,16)
	k.seal()
