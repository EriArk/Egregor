# SPDX-License-Identifier: GPL-3.0-or-later
extends "craft.gd"
## A timber service derrick and pendulum on one side, a pressure vessel
## and the watchkeeper's mended sunshade on the other. Nothing out in front.
const AXLE := Vector3(-3.006,3.472,-2.776)
# The outer copper shoe sits entirely on the 9.2 m platform.
const DESK := Vector3(3.332,0,-1.732)
const STACK := Vector3(3.55,0,-3.458)
const SEAT := Vector3(-3.562,0,-2.295)
const SLATE_STONE := Color("807277")
const FOAM_CLOTH := Color("f2ce94")
const DESK_YAW := -.274
const CUP := Vector3(-.634,.758,.123)
const Sequence = preload("watch_sequence.gd")
const DURATION := Sequence.DURATION
var _sequence: Sequence

# Gate builds the permanent post. A separate Watch can borrow that post
# for the introduction without involving Gate's arrival clock.
func begin(h, isle) -> bool:
	finish()
	var sequence := Sequence.new()
	if not sequence.begin(h,isle,Transform3D(Basis(Vector3.UP,DESK_YAW),DESK),CUP):
		return false
	_sequence = sequence
	return true

func step(elapsed: float, reduced: bool) -> void:
	if _sequence:
		_sequence.step(elapsed,reduced)

func finish() -> void:
	if _sequence:
		_sequence.finish()
		_sequence = null

func build(kit: K) -> MeshInstance3D:
	k = kit
	k.place()
	_derrick()
	_stores()
	k.place()
	k.seal()
	_receiver()
	k.seal()
	k.place(DESK,DESK_YAW)
	_sunshade()
	_shift()
	k.place()
	k.seal()
	return _plumb()

func _derrick() -> void:
	k.use(K.FRAME)
	k.age = .64
	var foot := Vector3(-3.807,0,-3.236)
	k.pad(foot+Vector3.UP*.119,Vector3(1.329,.238,1.263),.159,SLATE_STONE,K.STONE)
	k.pad(foot+Vector3.UP*.293,Vector3(1.222,.118,1.134),.091,K.BEAM)
	k.solid(foot+Vector3.UP*.176,Vector3(1.28,.352,1.21))
	var shoulder := foot+Vector3(.136,3.847,.162)
	for s: float in K.SIDES:
		var toe := foot+Vector3(.439*s,.319,.106)
		var neck := shoulder+Vector3(.081*s,0,0)
		k.beam(toe,neck,.185,.263,K.OAK)
		for t: float in [.086,.543,.896]:
			k.beam(toe.lerp(neck,t-.019),toe.lerp(neck,t+.019),.245,.314,
				BRASS if t > .1 else INK,K.METAL)
		k.beam(toe+Vector3.FORWARD*.469,neck-Vector3.UP*.948,.148,.147,K.BEAM)
	k.solid(foot+Vector3(.046,1.235,.023),Vector3(.956,1.958,.678))
	k.solid(foot+Vector3(.125,2.947,.113),Vector3(.576,1.75,.452))
	var elbow := Vector3(-4.656,3.961,-3.085)
	var head := AXLE+Vector3(.162,.119,0)
	k.beam(elbow,head,.22,.233,K.BEAM)
	k.beam(elbow+Vector3.UP*.102,head+Vector3.UP*.106,.054,.287,EMBER,K.ENAMEL)
	k.beam(foot+Vector3(.139,2.591,.134),head-Vector3.RIGHT*.171,.109,.141,K.HONEY)
	k.rod(AXLE-Vector3.BACK*.327,AXLE+Vector3.BACK*.132,.163,BRASS,K.METAL,-1.,12)
	pin(AXLE+Vector3.BACK*.132,.087,INK)
	k.solid((head+elbow)*.5,Vector3(1.887,.24,.314),K.span(elbow,head))
	var tip := shoulder+Vector3.UP*.507
	k.rod(shoulder,tip,.078,COPPER,K.METAL,.045)
	k.drum(tip,.136,.174,K.GLINT,K.LIT,.094)
	k.drum(tip+Vector3.UP*.119,.178,.092,SEA,K.ENAMEL,.057)
	var stay := spindle()*Vector3(-1.439,1.778,.038)
	line_drop(tip,stay,.473,.025,BRASS)
	line_drop(tip-Vector3.UP*.211,stay-Vector3.UP*.117,.616,.021,INK)
	k.beam(foot+Vector3(.24,1.325,0),Vector3(-2.279,2.013,-3.149),.211,.252,COPPER,K.METAL)
	k.solid(Vector3(-2.915,1.696,-3.179),Vector3(1.498,.218,.241),Basis(Vector3.BACK,.492))
	var duct := PackedVector3Array([foot+Vector3(.12,.278,.441),Vector3(-3.38,.56,-2.791),
		Vector3(-2.952,.68,-2.716),Vector3(-2.347,.59,-2.714),Vector3(-1.809,.861,-2.978)])
	pipe(duct,.094,VERDIGRIS,K.METAL,8)
	for i in range(1,4):
		var dir := (duct[i+1]-duct[i-1]).normalized()*.052
		k.rod(duct[i]-dir,duct[i]+dir,.119,BRASS)
	k.solid(Vector3(-2.61,.606,-2.792),Vector3(1.327,.252,.258))
	# Three uneven blades of painted timber, like old outboard paddles.
	for j in 3:
		var heel := foot+Vector3(-.131,1.36+.267*j,-.093)
		var end := heel+Vector3(-.84+.153*j,.294+.36*j,-.066)
		k.beam(heel,end,.175,.095,SEA if j != 1 else EMBER,K.ENAMEL)
		k.beam(heel.lerp(end,.797),heel.lerp(end,.876),.187,.111,SHELL,K.ENAMEL)
	k.solid(foot+Vector3(-.523,2.083,-.156),Vector3(.921,1.176,.223))
	_banner(elbow)

func _banner(elbow: Vector3) -> void:
	k.use(K.CARVING)
	# Cord, five hanging folds, torn selvage, a new patch on the outside.
	var start := elbow+Vector3(.088,-.139,.114)
	var finish := start+Vector3(.689,-.151,.124)
	k.rod(start,finish,.032,BRASS)
	for i in 5:
		var a := start.lerp(finish,i/5.)
		var b := start.lerp(finish,(i+1)/5.)
		var c := b+Vector3(-.064,-.971+.123*cos(i+1.),.255+.06*sin(i+1.))
		var d := a+Vector3(-.064,-.971+.123*cos(i),.255+.06*sin(i))
		var middle_a := a.lerp(d,.68)
		var middle_b := b.lerp(c,.68)
		k.face(a,b,middle_b,middle_a,EMBER if i%2 else Color("bd4430"),K.CLOTH)
		k.face(middle_a,middle_b,b.lerp(c,.753),a.lerp(d,.753),FOAM_CLOTH,K.CLOTH)
		k.face(a.lerp(d,.753),b.lerp(c,.753),c,d,PLUM if i != 1 else JADE,K.CLOTH)
		k.hoop(a,Vector3.RIGHT,.055,.016,.046,BRASS,K.METAL,8)

func _stores() -> void:
	# Keep both sides of the 1.95 m lane to reception at (-4,0,-1).
	k.place(SEAT,.027)
	k.use(K.FRAME)
	bench(Vector3.ZERO,1.902,VERDIGRIS)
	k.use(K.INSIDE)
	# A rolled replacement pad with two buckles, on the bench.
	var roll := Vector3(-.344,.611,.042)
	k.rod(roll-Vector3.RIGHT*.42,roll+Vector3.RIGHT*.42,.158,EMBER,K.CLOTH,-1.,12)
	for s: float in K.SIDES:
		var x := Vector3.RIGHT*.272*s
		k.rod(roll+x-Vector3.RIGHT*.031,roll+x+Vector3.RIGHT*.031,.169,K.BEAM,K.WOOD,-1.,12)
		k.box(roll+x+Vector3(0,.038,.161),Vector3(.086,.065,.024),BRASS,K.METAL)
		k.hoop(roll+Vector3.RIGHT*.423*s,Vector3.RIGHT,.109,.029,.009,FOAM_CLOTH,K.CLOTH,12)
	k.solid(roll,Vector3(.852,.324,.335))
	# Weathered satchel, hanging clasp and a folded towel.
	var bag := Vector3(.455,.621,.036)
	k.pad(bag,Vector3(.517,.333,.32),.048,K.OAK,K.CLOTH)
	k.pad(bag+Vector3.UP*.156,Vector3(.539,.058,.332),.055,K.BEAM)
	k.box(bag+Vector3(0,.086,.17),Vector3(.068,.169,.029),K.BEAM)
	k.box(bag+Vector3(0,.04,.191),Vector3(.098,.057,.031),BRASS,K.METAL)
	k.hoop(bag+Vector3.UP*.179,Vector3.BACK,.107,.027,.052,BRASS,K.METAL,10)
	k.solid(bag,Vector3(.54,.362,.34))
	k.pad(Vector3(.137,.49,.075),Vector3(.096,.074,.3),.029,SHELL,K.CLOTH)

func _plumb() -> MeshInstance3D:
	k.place()
	k.sheet = K.Sheet.new()
	k.age = .29
	# The weight and the attached slip lag the pressure change together.
	k.rod(Vector3.ZERO,Vector3.DOWN*.71,.021,COPPER)
	k.drum(Vector3.DOWN*.633,.062,.241,BRASS,K.METAL,.044)
	k.drum(Vector3.DOWN*.821,.196,.18,SEA,K.ENAMEL,.066,12)
	k.drum(Vector3.DOWN*.931,.224,.046,BRASS,K.METAL,-1.,12)
	k.drum(Vector3.DOWN*.991,.117,.091,K.GLINT,K.LIT,.15,12)
	k.rod(Vector3.DOWN*1.024,Vector3.DOWN*1.152,.018,COPPER)
	k.hoop(Vector3.DOWN*1.183,Vector3.BACK,.054,.012,.025,BRASS,K.METAL,9)
	k.box(Vector3(0,-1.329,0),Vector3(.13,.221,.028),EMBER,K.CLOTH)
	k.box(Vector3(0,-1.394,0),Vector3(.136,.035,.033),SHELL,K.CLOTH)
	var weight := MeshInstance3D.new()
	weight.name = "SoundingBell"
	weight.mesh = k.sheet.mesh()
	weight.material_override = K.Finish.shared()
	weight.position = AXLE
	weight.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	weight.visibility_range_end = 45.
	weight.visibility_range_end_margin = 2.
	k.root.add_child(weight)
	k.use(K.FRAME)
	k.solid(AXLE+Vector3.DOWN*.97,Vector3(.468,.748,.428))
	return weight

func _receiver() -> void:
	k.place(STACK)
	k.use(K.FRAME)
	k.age = .56
	k.pad(Vector3.UP*.144,Vector3(1.327,.288,1.269),.214,SLATE_STONE,K.STONE)
	k.drum(Vector3.UP*.388,.591,.207,INK,K.ENAMEL,.517,12)
	k.drum(Vector3.UP*1.496,.514,2.082,COPPER,K.METAL,.461,14)
	k.drum(Vector3.UP*2.647,.466,.233,COPPER,K.METAL,.305,14)
	for i in 4:
		k.drum(Vector3.UP*(.53+i*.634),.55-i*.016,.108,SEA,K.ENAMEL,-1.,14)
	k.drum(Vector3.UP*2.825,.311,.128,BRASS,K.METAL,.215)
	k.drum(Vector3.UP*3.027,.173,.317,INK,K.ENAMEL)
	k.drum(Vector3.UP*3.187,.218,.09,BRASS,K.METAL)
	k.drum(Vector3.UP*3.367,.14,.272,LIGHT,K.LIT,.092)
	k.drum(Vector3.UP*3.548,.242,.111,SEA,K.ENAMEL,.088)
	k.solid(Vector3.UP*1.384,Vector3(1.05,2.768,1.05))
	k.solid(Vector3.UP*3.141,Vector3(.452,.935,.452))
	# The newer delivery line climbs beside the tank then dives through
	# the high stay. A thin return pipe still goes to the old plinth.
	var pipe_out := PackedVector3Array([Vector3(.362,1.077,.112),Vector3(.697,1.077,.154),
		Vector3(.839,1.236,.155),Vector3(.839,2.56,.155),Vector3(.628,2.863,.101),
		Vector3(.268,2.988,.097),Vector3(-.48,2.988,.097),Vector3(-1.,2.742,.146)])
	pipe(pipe_out,.084,BRASS,K.METAL,8)
	k.solid(Vector3(.677,1.968,.143),Vector3(.452,1.806,.235))
	k.solid(Vector3(-.382,2.884,.146),Vector3(1.347,.252,.252))
	pipe(PackedVector3Array([Vector3(-.432,1.61,.027),Vector3(-.777,1.408,.025),
		Vector3(-1.005,.528,.061),Vector3(-1.362,.259,.134),Vector3(-1.704,.259,.228)]),.069,SEA)
	k.solid(Vector3(-.863,.921,.067),Vector3(.189,1.351,.167),Basis(Vector3.BACK,-.335))
	k.use(K.CARVING)
	for i in 4:
		k.drum(Vector3(.839,1.389+i*.335,.155),.117,.067,INK,K.ENAMEL)
	var dial := Vector3(-.02,2.539,.47)
	k.rod(dial-Vector3.BACK*.113,dial+Vector3.BACK*.061,.242,INK,K.METAL,-1.,16)
	k.rod(dial+Vector3.BACK*.059,dial+Vector3.BACK*.079,.199,SHELL,K.ENAMEL,-1.,16)
	for j in 9:
		var frame := Basis(Vector3.BACK,-.37+j*.484)
		k.box(dial+frame.x*.158+Vector3.BACK*.081,Vector3(.035,.016,.009),
			EMBER if j < 2 else SEA,K.ENAMEL,frame)
	k.beam(dial+Vector3.BACK*.091,dial+Vector3(.097,.092,.091),.016,.013,PLUM,K.ENAMEL)
	pin(dial+Vector3.BACK*.094,.034,BRASS)
	k.place()

func _sunshade() -> void:
	k.use(K.FRAME)
	k.age = .19
	for s: float in K.SIDES:
		var base := Vector3(s*.957,0,-.486)
		k.drum(base+Vector3.UP*.108,.147,.216,VERDIGRIS,K.METAL,.112)
		k.rod(base+Vector3.UP*.195,base+Vector3.UP*2.174,.072,K.OAK,K.WOOD,.058)
		k.beam(base+Vector3.UP*1.371,Vector3(base.x,1.996,.571),.063,.057,BRASS,K.METAL)
		k.beam(base+Vector3.UP*2.144,Vector3(base.x,1.984,.736),.093,.08,K.BEAM)
		k.solid(base+Vector3.UP*1.07,Vector3(.172,2.14,.163))
		k.solid(Vector3(base.x,1.68,.05),Vector3(1.222,.073,.078),K.span(
			base+Vector3.UP*1.371,Vector3(base.x,1.996,.571),Vector3.RIGHT))
	k.rod(Vector3(-1.188,1.99,.697),Vector3(1.188,1.99,.697),.036,COPPER)
	k.rod(Vector3(-1.171,2.19,-.618),Vector3(1.171,2.19,-.618),.043,K.HONEY,K.WOOD)
	k.solid(Vector3(0,2.104,.028),Vector3(2.341,.086,1.373),Basis(Vector3.RIGHT,.15))
	# Repaired sailcloth. Cut a shallow awning with a scalloped hem rather
	# than putting another roof in the sightline towards the Academy.
	for i in 7:
		var x := (i-3)*.332
		var shade := Color("b4362b") if i%2 == 0 else EMBER
		if i == 1:
			shade = FOAM_CLOTH
		var previous := Vector3(x,2.218,-.644)
		for j in 5:
			var t := (j+1)/5.
			var curve := Vector3(x,2.218-.178*t+.128*sin(t*PI),-.644+1.378*t)
			var width := Vector3.RIGHT*.166
			k.face(previous-width,curve-width,curve+width,previous+width,shade,K.CLOTH)
			previous = curve
		var h := Vector3.DOWN*(.145+.026*cos(i*2.))
		var a := previous-Vector3.RIGHT*.166
		var b := previous+Vector3.RIGHT*.166
		var skirt := previous+h+Vector3.DOWN*.062
		k.face(a,b,b+h,a+h,shade,K.CLOTH)
		k.face(a+h,b+h,skirt,skirt,FOAM_CLOTH,K.CLOTH)
		k.beam(a+h,b+h,.023,.014,FOAM_CLOTH,K.CLOTH)
	k.use(K.INSIDE)
	# The ties carry the weight at the rear rail.
	for i in 9:
		k.hoop(Vector3((i-4)*.266,2.19,-.618),Vector3.RIGHT,.07,.014,.029,BRASS,K.METAL,8)
	pendant(Vector3(-.644,2.278,-.016),.337,JADE)

func _shift() -> void:
	k.use(K.FRAME)
	table(Vector3.ZERO,2.078,.864,.758)
	k.box(Vector3(0,.483,.367),Vector3(1.817,.344,.071),SEA,K.ENAMEL)
	k.box(Vector3(0,.329,.411),Vector3(1.827,.042,.038),BRASS,K.METAL)
	k.use(K.CARVING)
	k.frame = k.frame*Transform3D(Basis.IDENTITY,Vector3(0,.475,.409))
	tern(Vector3.ZERO,.281,FOAM_CLOTH,K.ENAMEL)
	k.place(DESK,DESK_YAW)
	# A relief roster, not live player data. Two tabs parked on hooks, the
	# third down at desk level, under a portrait with long ears.
	var centre := Vector3(.111,1.34,-.486)
	board(centre,1.727,.697,BRINE,K.OAK)
	k.solid(centre,Vector3(1.764,.695,.153))
	k.use(K.INSIDE)
	for j in 3:
		var p := centre+Vector3((j-1)*.49,.052,.079)
		var coat: Color = [EMBER,JADE,BRASS][j]
		k.rod(p,p+Vector3.BACK*.039,.186,INK,K.ENAMEL,-1.,16)
		k.hoop(p+Vector3.BACK*.039,Vector3.BACK,.181,.012,.021,BRASS,K.METAL)
		var face := p+Vector3.BACK*.042
		k.rod(face-Vector3.UP*.085,face+Vector3(0,-.085,.015),.077,coat,K.CLOTH,.089,9)
		for s: float in K.SIDES:
			var ear := face+Vector3(.067*s,.056,.007)
			if j == 0:
				k.rod(ear,ear+Vector3(.02*s,.112,0),.038,FOAM_CLOTH,K.ENAMEL,.009,6)
			elif j == 1:
				pin(ear,.044,FOAM_CLOTH)
			else:
				k.face(ear-Vector3.UP*.047,ear+Vector3(s*.078,.071,0),ear-Vector3.RIGHT*s*.079,
					ear-Vector3.RIGHT*s*.079,FOAM_CLOTH,K.ENAMEL)
		k.rod(face,face+Vector3.BACK*.037,.098,SHELL,K.TILE,.093,10)
		for s: float in K.SIDES:
			pin(face+Vector3(.038*s,.008,.037),.013,INK)
		var hook := p+Vector3.DOWN*.223
		pin(hook,.024,BRASS)
		if j > 0:
			k.box(hook+Vector3(0,-.044,.013),Vector3(.136,.055,.018),coat,K.ENAMEL)
		else:
			k.box(Vector3(-.417,.769,.217),Vector3(.136,.019,.055),coat,K.ENAMEL,Basis(Vector3.UP,.29))
	# The kettle, half-drunk mug, ledger, packets and two rolled straps.
	folio(Vector3(.11,.758,.103),PLUM,-.134)
	folio(Vector3(.157,.847,.084),VERDIGRIS,.086)
	var first := k.sheet.indices.size()
	tea(CUP,FOAM_CLOTH)
	k.root.set_meta(&"watch_saucer",Vector2i(first,k.sheet.indices.size()))
	var pot := Vector3(-.831,.758,-.149)
	k.drum(pot+Vector3.UP*.141,.114,.282,JADE,K.ENAMEL,.093,10)
	k.drum(pot+Vector3.UP*.293,.102,.045,BRASS,K.METAL,.065,10)
	k.drum(pot+Vector3.UP*.336,.047,.052,K.BEAM,K.WOOD)
	k.hoop(pot+Vector3(-.111,.139,0),Vector3.BACK,.081,.025,.031,COPPER,K.METAL,10)
	k.rod(pot+Vector3(.075,.134,0),pot+Vector3(.199,.239,0),.057,JADE,K.ENAMEL,.032)
	k.solid(Vector3(-.802,.917,-.142),Vector3(.368,.322,.224))
	for i in 3:
		var q := Vector3(.649,.812+.112*i,-.051)
		k.pad(q,Vector3(.558,.106,.329),.05,SHELL if i%2 else FOAM_CLOTH,K.CLOTH)
		k.box(q+Vector3.BACK*.163,Vector3(.406,.029,.013),EMBER if i == 0 else SEA,K.CLOTH)
	k.solid(Vector3(.649,.924,-.051),Vector3(.558,.332,.329))
	for j in 2:
		k.hoop(Vector3(.558+.179*j,.781,.253),Vector3.UP,.071,.025,.046,
			BRASS if j == 0 else EMBER,K.CLOTH,12)
	k.solid(Vector3(-.093,.843,.133),Vector3(1.403,.165,.397))
	k.place()
