# SPDX-License-Identifier: GPL-3.0-or-later
extends "craft.gd"
## A continuous old lip survives inside the copper splices. The forks, the
## eccentric stays and the yard's moving index are later additions.

func build(kit: K) -> MeshInstance3D:
	k = kit
	k.frame = spindle()
	k.use(K.FRAME)
	k.age = .79
	# A deep throat and two different shoulders. Only one hot seam.
	sweep([Vector2(1.814,.041),Vector2(1.842,.106),Vector2(1.91,.133),
			Vector2(1.96,.139),Vector2(2.022,.115),Vector2(2.246,.093),
			Vector2(2.308,.048),Vector2(2.308,-.137),Vector2(2.214,-.191),
			Vector2(1.927,-.163),Vector2(1.814,-.082)],
		[SEA,LIGHT,BRASS,VERDIGRIS,INK,COPPER,INK,VERDIGRIS,K.PLATE,COPPER,SEA],
		[K.ENAMEL,K.LIT,K.METAL,K.STONE,K.STONE,K.METAL,K.ENAMEL,K.METAL,
		 K.STONE,K.METAL,K.ENAMEL],0.,TAU,64,false)
	# Split the outer course; joints reveal the old stone underneath.
	for j in 16:
		var a := TAU*j/16.
		var inset := .012 if j in [1,5,6,13] else .006
		var colour: Color = [SEA,VERDIGRIS,BRINE,SEA][j%4]
		if j in [1,6,13]:
			colour = EMBER if j == 6 else SHELL
		k.age = .16 if j in [1,6,13] else .58
		sweep([Vector2(1.996,.116),Vector2(2.048,.193),Vector2(2.235,.193),
				Vector2(2.286,.126),Vector2(2.286,.068),Vector2(2.015,.069)],
			[BRASS,colour,COPPER,INK,INK,INK],
			[K.METAL,K.ENAMEL,K.METAL,K.METAL,K.STONE,K.STONE],a+inset,a+PI/8.-inset,4)
	k.age = .43
	_crown()
	_repaired()
	_stays()
	# The eye itself is solid to pedestrians. The exit pose and the full
	# camera boom both start in front of the tilted drum.
	var plug := CylinderShape3D.new()
	plug.radius = 2.324
	plug.height = .398
	var contact := CollisionShape3D.new()
	contact.name = "Throat"
	contact.shape = plug
	contact.transform = k.frame*Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3.ZERO)
	k.body.add_child(contact)
	k.place()
	_cradle()
	k.seal()
	return _index()

func _crown() -> void:
	# A high open swallowtail saddle, aligned with the mark on the linen.
	for s: float in K.SIDES:
		var heel := Vector3(.57*s,2.094,.185)
		var tip := Vector3(.783*s,2.664,.053)
		var elbow := Vector3(.352*s,2.308,.139)
		k.beam(heel,elbow,.15,.33,BRASS,K.METAL)
		k.beam(elbow,tip,.104,.164,COPPER,K.METAL)
		k.beam(elbow,Vector3(0,2.594,.11),.104,.171,BRASS,K.METAL)
		k.beam(Vector3(.423*s,2.4,.115),Vector3(.63*s,2.566,.088),.052,.11,SHELL,K.ENAMEL)
		k.rod(heel,heel+Vector3.BACK*.212,.077,INK,K.METAL,.06)
		pin(heel+Vector3.BACK*.212,.049,BRASS)
	var heart := Vector3(0,2.357,.151)
	k.hoop(heart,Vector3.BACK,.231,.057,.221,BRASS,K.METAL,16)
	k.rod(heart-Vector3.BACK*.126,heart+Vector3.BACK*.136,.176,BRINE,K.GLASS,.167,12)
	tern(heart+Vector3.BACK*.14,.146,K.GLINT,K.LIT)

func _repaired() -> void:
	k.use(K.CARVING)
	# The pin count and the short ranges of lashed wire follow the repairs,
	# not the compass. Leave breathing room between the big enamel panels.
	for j in 16:
		var angle := j*PI/8.
		var frame := Basis(Vector3.BACK,angle)
		var p := frame.x*2.134
		k.box(p+Vector3.BACK*.192,Vector3(.244,.068,.043),COPPER,K.METAL,frame)
		pin(p+Vector3.BACK*.211,.051,BRASS if j%3 else K.BONE)
		if j in [1,5,6,13]:
			for i in 4:
				var turn := Basis(Vector3.BACK,angle+.054+i*.043)
				k.box(turn.x*2.142+Vector3.BACK*.196,Vector3(.263,.02,.02),BRASS,K.METAL,turn)
		else:
			var c := angle+.211
			ribbon(2.156,.029,.016,.201,c-.079,c+.079,3,BRASS)
			pin(Vector3.RIGHT.rotated(Vector3.BACK,c)*2.141+Vector3.BACK*.202,.037,INK)
	# A rear copper conduit, with its own joints for the walk from the dorm.
	k.hoop(Vector3.FORWARD*.185,Vector3.BACK,2.107,.079,.09,COPPER,K.METAL,48)
	for j in 8:
		var rot := Basis(Vector3.BACK,TAU*(j+.5)/8.)
		k.box(rot.x*2.058+Vector3.FORWARD*.201,Vector3(.205,.086,.117),BRASS,K.METAL,rot)
	k.use(K.FRAME)

func _stays() -> void:
	var cut := k.frame
	for s: float in K.SIDES:
		# Slightly skewed copper braces, independent of the inner axle.
		var frame := Transform3D(Basis(Vector3.UP,.168*s),Vector3(s*.122,.098,-.018))
		k.frame = cut*frame
		var start := -.592 if s > 0. else 1.956
		var finish := .919 if s > 0. else 3.614
		ribbon(2.58,.089,.146,.071,start,finish,21,COPPER)
		ribbon(2.61,.031,.044,.036,start+.05,finish-.05,21,BRASS)
		for j in 3:
			var ray := Vector3.RIGHT.rotated(Vector3.BACK,lerpf(start,finish,j*.5))
			var outer := frame*(ray*2.542)
			var inner := ray*2.234
			k.frame = cut
			k.beam(inner,outer,.124,.212,BRASS,K.METAL)
			k.rod(outer-Vector3.BACK*.144,outer+Vector3.BACK*.134,.112,INK,K.ENAMEL,.124)
			pin(outer+Vector3.BACK*.134,.077,BRASS)
			k.frame = cut*frame
		# Stop a walker coming up between the side bow and the old lip.
		k.solid(Vector3(s*2.391,.02,0),Vector3(.424,1.296,.267))
	k.frame = cut

func _cradle() -> void:
	k.use(K.FRAME)
	for s: float in K.SIDES:
		var base := Vector3(1.569*s,0,-3.346)
		var pivot := spindle()*Vector3(1.796*s,-1.291,.012)
		k.pad(base+Vector3.UP*.122,Vector3(1.228,.244,1.152),.142,K.ROCK,K.STONE)
		k.pad(base+Vector3.UP*.263,Vector3(1.082,.082,1.023),.152,INK,K.ENAMEL)
		k.beam(base+Vector3(-s*.107,.283,.04),pivot,.449,.517,SEA,K.ENAMEL)
		for z: float in K.SIDES:
			k.beam(base+Vector3(s*.328,.267,.35*z),pivot+Vector3.BACK*.282*z,
				.167,.123,COPPER,K.METAL)
		k.rod(pivot-Vector3.BACK*.39,pivot+Vector3.BACK*.402,.246,INK,K.METAL,-1.,12)
		k.rod(pivot+Vector3.BACK*.402,pivot+Vector3.BACK*.447,.197,BRASS,K.METAL,.145,12)
		pin(pivot+Vector3.BACK*.447,.091,EMBER)
		k.solid(base+Vector3.UP*.151,Vector3(1.161,.302,1.073))
		k.solid(base+Vector3(.146*s,.757,.007),Vector3(.663,1.113,.859))
	# The last course is buried in a groove, not floating above the boards.
	var shoe := Vector3(0,0,-3.494)
	k.pad(shoe+Vector3.UP*.078,Vector3(2.189,.156,.773),.148,INK,K.STONE)
	k.pad(shoe+Vector3.UP*.184,Vector3(1.461,.092,.637),.136,COPPER,K.METAL)
	k.solid(shoe+Vector3.UP*.111,Vector3(1.97,.222,.723))

func _index() -> MeshInstance3D:
	# One physically separate ring, carried by the stationary race. Bronze
	# shoes cross the seam in a different rhythm from the flow behind it.
	k.sheet = K.Sheet.new()
	k.place()
	k.hoop(Vector3.ZERO,Vector3.BACK,1.838,.032,.045,BRASS,K.METAL,56)
	for j in 3:
		var frame := Basis(Vector3.BACK,j*TAU/3.+.36)
		var p := frame.x*1.81
		k.box(p,Vector3(.146,.123,.094),COPPER,K.METAL,frame)
		pin(p+Vector3.BACK*.045,.046,K.GLINT)
		var angle := j*TAU/3.+.49
		ribbon(1.781,.032,.033,.012,angle,angle+.326,5,JADE,K.GLASS)
		k.box(Vector3.RIGHT.rotated(Vector3.BACK,angle)*1.793,Vector3(.068,.057,.053),
			BRASS,K.METAL,Basis(Vector3.BACK,angle))
	var wheel := MeshInstance3D.new()
	wheel.name = "TideIndex"
	wheel.mesh = k.sheet.mesh()
	wheel.material_override = K.Finish.shared()
	wheel.transform = spindle()*Transform3D(Basis.IDENTITY,Vector3.BACK*.163)
	wheel.visibility_range_end = 66.
	wheel.visibility_range_end_margin = 3.
	wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	k.root.add_child(wheel)
	k.use(K.FRAME)
	return wheel
