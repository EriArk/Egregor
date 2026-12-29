# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## One moving surface per joint. The die for a single case is also used by
## the rack MultiMesh. Empty shipping frames are not counted as stock.
const Bench = preload("../slipway_art/bench.gd")
const Lane = preload("lane.gd")
const ROWS := 3
const ACROSS_RACK := 4
var bench: Bench
var dye: Color
var lamp: Color

func setup(tools: Bench, i: int) -> void:
	bench = tools
	k = tools
	dye = Lane.ENAMEL[i]
	lamp = Lane.LIGHT[i]

func _contact(body: AnimatableBody3D, pos: Vector3, size: Vector3) -> void:
	var bounds := BoxShape3D.new()
	bounds.size = size
	var contact := CollisionShape3D.new()
	contact.shape = bounds
	contact.position = pos
	body.add_child(contact)

func shutter(i: int) -> AnimatableBody3D:
	var door := AnimatableBody3D.new()
	door.name = "Shutter0%d" % (i+1)
	door.sync_to_physics = false
	door.collision_layer = k.body.collision_layer
	door.collision_mask = 0
	door.position = Vector3(Lane.GATES[i],0,Lane.DOOR)
	k.root.add_child(door)
	bench.begin_part()
	# Two longer side leaves reach the visitor floor. The short centre
	# bridges the live electric rail; no invisible rectangle in the aisle.
	k.box(Y*3.02,Vector3(6.98,4.07,.206),TEAL,K.ENAMEL)
	_contact(door,Y*3.02,Vector3(6.98,4.07,.22))
	for s: float in K.SIDES:
		var foot := Vector3(2.508*s,.509,0)
		k.box(foot,Vector3(1.968,.99,.206),JADE,K.METAL)
		k.box(foot-Y*.406-Z*.103,Vector3(1.96,.152,.076),dye,K.ENAMEL)
		_contact(door,foot,Vector3(1.968,.996,.22))
	for j in 6:
		var p := Vector3(0,1.352+.637*j,-.118)
		k.box(p,Vector3(6.84,.548,.092),IVORY if j not in [1,2] else dye,K.ENAMEL)
		k.box(p-Y*.291,Vector3(6.89,.061,.083),NICKEL,K.METAL)
		if j==2:
			for n in 5:
				k.box(p+Vector3(1.24*(n-2),0,-.086),Vector3(1.09,.37,.126),LENS,K.GLASS)
	k.box(Vector3(0,1.04,-.12),Vector3(3.13,.112,.095),lamp,K.LIT)
	bench.part(door,"Slats",Vector3.ZERO,0.,186.)
	return door

func receiver_door(i: int) -> MeshInstance3D:
	bench.begin_part()
	k.box(Vector3(0,1.83,0),Vector3(3.04,1.58,.134),GASKET,K.METAL)
	for j in 4:
		k.box(Vector3(0,1.257+.381*j,-.088),Vector3(3.01,.34,.082),dye if j==1 else TEAL,K.ENAMEL)
	k.box(Vector3(0,1.114,-.128),Vector3(2.74,.085,.03),lamp,K.LIT)
	return bench.part(k.root,"Intake0%d"%(i+1),Lane.receive(i)+Z*2.158-Y*Lane.DECK,0.,128.)

func truck(i: int) -> MeshInstance3D:
	bench.begin_part()
	# Two induction runners, a level fork bed and the copper pickup coils.
	var at := Vector3(Lane.GATES[i],0,Lane.BAY)
	form(Vector3.ZERO,DECK,[
		[.883,.927,.253,.659,MINT,K.LIT],[1.01,1.03,.282,.728,GASKET,K.METAL],
		[1.16,1.17,.329,.78,dye,K.ENAMEL],[1.16,1.17,.329,.938,JADE,K.ENAMEL],
		[1.09,1.09,.251,.991,JADE,K.ENAMEL]],1)
	for s: float in K.SIDES:
		k.box(Vector3(.49*s,1.073,0),Vector3(.254,.172,2.12),BRONZE,K.METAL)
		k.box(Vector3(.82*s,.708,0),Vector3(.269,.129,1.86),TEAL,K.ENAMEL)
		k.box(Vector3(.82*s,.635,0),Vector3(.168,.026,1.779),MINT,K.LIT)
		k.box(Vector3(1.163*s,.867,0),Vector3(.046,.077,1.32),lamp,K.LIT)
		k.box(Vector3(.716*s,.847,-1.17),Vector3(.44,.092,.049),SOFT,K.LIT)
	return bench.part(k.root,"Induction0%d"%(i+1),at,0.,132.)

func pallet(i: int) -> MeshInstance3D:
	bench.begin_part()
	for s: float in K.SIDES:
		k.box(Vector3(.789*s,.052,0),Vector3(.238,.105,1.444),WALNUT)
	k.box(Y*.053,Vector3(.195,.105,1.444),WALNUT)
	for j in 5:
		k.box(Vector3(0,.134,.288*(j-2)),Vector3(2.038,.071,.263),K.HONEY)
	for s: float in K.SIDES:
		k.box(Vector3(1.018*s,.633,0),Vector3(.076,1.157,.155),BRONZE,K.METAL)
		k.box(Vector3(s*.893,.107,0),Vector3(.244,.118,1.49),dye,K.ENAMEL)
	k.box(Y*1.163,Vector3(2.104,.106,.16),BRONZE,K.METAL)
	k.pad(Y*1.227,Vector3(.676,.097,.495),.108,GASKET,K.METAL)
	return bench.part(k.root,"Sling0%d"%(i+1),Vector3.ZERO,0.,396.)

func case_mesh(i: int) -> ArrayMesh:
	bench.begin_part()
	k.pad(Y*.453,Vector3(.901,.858,1.165),.087,PEARL if i!=2 else NICKEL,K.ENAMEL)
	for s: float in K.SIDES:
		k.box(Vector3(.278*s,.464,0),Vector3(.076,.915,1.206),JADE,K.METAL)
		k.box(Vector3(0,.506,.588*s),Vector3(.33,.173,.023),dye,K.ENAMEL)
	k.box(Y*.066,Vector3(.923,.132,1.216),dye,K.ENAMEL)
	k.box(Y*.867,Vector3(.928,.127,1.213),dye,K.ENAMEL)
	k.box(Vector3(0,.531,-.615),Vector3(.211,.052,.044),SOFT,K.ENAMEL)
	if i==0:
		for j in 3:
			k.box(Vector3(0,.689+.065*j,-.586),Vector3(.36,.035,.025),BRONZE,K.METAL)
	elif i==1:
		k.rod(Vector3(0,.281,-.587),Vector3(0,.281,-.627),.104,TEAL,K.GLASS,-1.,8)
	else:
		k.box(Vector3(0,.301,-.609),Vector3(.19,.206,.04),JADE,K.METAL,Basis(Z,PI*.25))
	var die := k.sheet.mesh()
	die.surface_set_material(0,K.Finish.shared())
	k.use(K.FRAME)
	return die

func rack(i: int, die: ArrayMesh) -> MultiMeshInstance3D:
	var row := MultiMesh.new()
	row.transform_format = MultiMesh.TRANSFORM_3D
	row.mesh = die
	row.instance_count = ACROSS_RACK*ROWS
	row.visible_instance_count = 0
	for j in ROWS:
		for n in ACROSS_RACK:
			var p := Vector3(Lane.GATES[i]+(n-1.5)*1.56,.24+1.37*j,Lane.DOOR+9.149)
			row.set_instance_transform(j*ACROSS_RACK+n,Transform3D(Basis.IDENTITY,p))
	var rack_node := MultiMeshInstance3D.new()
	rack_node.name = "Stock0%d"%(i+1)
	rack_node.multimesh = row
	rack_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	rack_node.visibility_range_end = 64.
	rack_node.visibility_range_end_margin = 3.
	k.root.add_child(rack_node)
	return rack_node

func tug(i: int) -> MeshInstance3D:
	bench.begin_part()
	# Lower pole shoe mates to the sling's steel strike plate at 1.2755.
	# The open toroids are field coils, not unpowered aircraft propellers.
	k.drum(Y*1.35,.282,.149,GASKET,K.METAL,.358,10)
	k.drum(Y*1.433,.366,.067,MINT,K.LIT,.392,10)
	form(Vector3.ZERO,DECK,[
		[.427,.754,.309,1.455,TEAL,K.ENAMEL],[.587,1.035,.358,1.573,dye,K.ENAMEL],
		[.587,1.035,.358,1.917,PEARL,K.ENAMEL],[.475,.873,.331,2.065,LENS,K.GLASS],
		[.348,.539,.231,2.234,JADE,K.ENAMEL]],2)
	for s: float in K.SIDES:
		for t: float in K.SIDES:
			var axle := Vector3(1.098*s,1.793,.715*t)
			k.beam(Vector3(.311*s,1.729,.428*t),axle-X*s*.32,.204,.293,BRONZE,K.METAL)
			k.hoop(axle,Y,.491,.139,.278,IVORY if t<0 else dye,K.ENAMEL,10)
			k.hoop(axle-Y*.086,Y,.39,.091,.144,MINT,K.LIT,10)
		k.box(Vector3(0,1.719,s*1.036),Vector3(.576,.151,.062),SOFT if s<0 else lamp,K.LIT)
		k.box(Vector3(s*.584,1.74,0),Vector3(.074,.159,.526),GASKET,K.METAL)
		k.box(Vector3(s*.602,1.766,0),Vector3(.075,.077,.413),lamp,K.LIT)
	k.box(Y*2.232,Vector3(.209,.062,.774),dye,K.ENAMEL)
	return bench.part(k.root,"Carrier0%d"%(i+1),Lane.pad(i)+Y*1.31,0.,396.)

func indicator(i: int) -> MeshInstance3D:
	bench.begin_part()
	for s: float in K.SIDES:
		k.box(Vector3(s*4.175,4.52,-2.175),Vector3(.396,1.121,.114),MINT,K.LIT)
		k.beam(Vector3(s*4.02,4.91,-2.242),Vector3(s*4.175,5.051,-2.242),
			.11,.046,GASKET,K.ENAMEL)
		k.beam(Vector3(s*4.329,4.91,-2.242),Vector3(s*4.175,5.051,-2.242),
			.11,.046,GASKET,K.ENAMEL)
	return bench.part(k.root,"Clear0%d"%(i+1),Vector3(Lane.GATES[i],0,Lane.DOOR),0.,98.)

func marker(i: int) -> MeshInstance3D:
	bench.begin_part()
	k.rod(Z*.022,-Z*.036,.106,BRONZE,K.METAL,-1.,8)
	k.rod(-Z*.028,-Z*.068,.078,lamp,K.LIT,-1.,8)
	return bench.part(k.root,"Pin0%d"%(i+1),Vector3.ZERO,0.,54.)
