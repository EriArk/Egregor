# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Open cradle and bridge crane. The old emitter on the bench, the curved
## stock in the rack and the part in the slings are deliberately different.
const K = preload("bench.gd")
const Tally = preload("tally.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const JOINT := Vector3(-49.35,1.39,40.72)
const LIFT := Vector3(-44.04,0,46.46)
const BED := Vector3(-45.53,.826,41.99)
const HOOK := 6.87
const PRESS := Vector3(-52.929,0,41.873)
var k: K
var load_beam: MeshInstance3D
var falls: MeshInstance3D
var capstan: MeshInstance3D
var kit: MeshInstance3D
var patch: MeshInstance3D
var ram: MeshInstance3D
var heating: MeshInstance3D
var reserve: MeshInstance3D
var pressing := false

func build(bench: K) -> void:
	k = bench
	_shed()
	k.seal()
	_reception()
	k.seal()
	_first_casting()
	_storage()
	_press()
	k.seal()
	_gantry()
	k.seal()
	_sling()
	pose(0.)
	k = null

func _shed() -> void:
	k.place()
	preload("pressure_dock.gd").new().hangar(k)
	# Preserve the crane loads and the clear eastern bay all the way down
	# to the floor. Lower panels unbolt separately from the clerestory.
	for x: float in [-53.99,-46.95]:
		for z: float in [37.94,42.36]:
			k.solid(Vector3(x,2.274,z),Vector3(.437,4.548,.464))
	for wall in 2:
		var back := wall == 0
		var width := 7.28 if back else 8.83
		k.place(Vector3(-50.47,0,46.81) if back else Vector3(-54.22,0,42.32), PI if back else PI*.5)
		k.box(Y*.303,Vector3(width,.606,.36),K.ROCK,K.STONE)
		k.box(Y*1.26,Vector3(width,1.34,.17),K.TAR,K.ENAMEL)
		k.box(Y*3.176,Vector3(width,2.47,.079),Color("33616b"),K.GLASS)
		k.solid(Y*2.23,Vector3(width,4.46,.24))
		for h: float in [.596,1.92,3.82,4.38]:
			k.box(Y*h,Vector3(width,.143,.259),K.TAR,K.METAL)
		for i in 9:
			var bay := width/9.
			var p := X*(bay*(i+.5)-width*.5)
			k.box(p+Y*3.1-X*bay*.5,Vector3(.084,2.36,.166),K.STEEL,K.METAL)
			k.box(p+Y*4.074,Vector3(bay-.068,.384,.106),K.GLINT if (i+wall)%3 else K.CU,K.LIT if (i+wall)%3 else K.METAL)
			k.use(K.CARVING)
			k.box(p+Vector3(0,1.261,.104),Vector3(bay-.027,1.098,.055),K.MILK if i%4 else K.JADE,K.ENAMEL)
			if (i+wall)%3 == 1:
				k.beam(p+Vector3(-.26,.76,.14),p+Vector3(.26,1.36,.14),.155,.04,K.PATINA,K.METAL)
			k.use(K.FRAME)
	k.place()

func _reception() -> void:
	k.place()
	# No upright on the road side. Stays take the free corners back to the
	# old posts, leaving the diagonal to the pad open below the awning.
	k.awning(Vector3(-44.21,3.618,37.43),5.77,5.01,.644,K.OXIDE,9)
	for z: float in [37.45,42.4]:
		var end := Vector3(-41.31,3.55 if z < 40. else 4.188,z)
		k.beam(end,Vector3(-47.12,end.y,z),.159,.16,K.BEAM)
		k.beam(Vector3(-46.95,end.y,z),Vector3(-46.95,end.y-.37,37.94 if z < 40. else 42.36),.137,.14,K.CU,K.METAL,X)
		k.rod(Vector3(-49.22,5.55,z+.033),end,.044,K.CU)
		k.rod(Vector3(-49.22,4.45,z+.033),Vector3(-49.22,5.55,z+.033),.127,K.JADE)
		k.rod(end,end-Y*.38,.03,K.CU)
		k.lantern(end-Y*.518,.152)
	# A narrow ordering counter behind Brin. Only the in-tray changes
	# with actual material allocation. The folio and tools are shop stock.
	var base := Vector3(-44.986,0,42.02)
	k.pad(base+Y*.737,Vector3(3.622,.178,.991),.134,K.HONEY)
	k.box(base+Y*.349,Vector3(3.433,.698,.784),K.TAR,K.ENAMEL)
	k.solid(base+Y*.416,Vector3(3.622,.832,.991))
	k.solid(Tally.FRAME+Z*.084,Vector3(1.768,.69,.191))
	for i in 6:
		var p := base+Vector3((i-2.5)*.559,.396,-.411)
		k.box(p,Vector3(.52,.422,.072),K.JADE if i%3 else K.OAK,K.ENAMEL)
		k.box(p-Z*.069,Vector3(.213,.037,.071),K.GOLD,K.METAL)
	k.pad(BED+Y*.034,Vector3(.77,.068,.598),.062,K.INK,K.METAL)
	k.pad(BED+Y*.071,Vector3(.698,.025,.52),.042,K.OXIDE,K.CLOTH)
	k.use(K.INSIDE)
	for i in 3:
		var p := Vector3(-46.281,.87+i*.079,41.89)
		var twist := Basis(Y,.18-i*.154)
		k.box(p,Vector3(.373,.072,.44),K.CU if i == 0 else K.JADE,K.CLOTH,twist)
		k.box(p-Z*.007,Vector3(.356,.047,.446),K.BONE,K.CLOTH,twist)
	k.drum(Vector3(-46.538,.939,42.24),.103,.223,K.CU,K.METAL,.118)
	for i in 4:
		var foot := Vector3(-46.54,.969,42.24)
		k.rod(foot,foot+Vector3((i-1.5)*.104,.25+.06*sin(i*2.),-.086),.018,K.HONEY,K.WOOD)
	k.begin_part()
	k.drum(Y*.169,.207,.111,K.PLATE,K.METAL,.177,12)
	k.hoop(Y*.235,Y,.192,.051,.039,K.GOLD)
	k.drum(Y*.272,.085,.101,K.CYAN,K.GLASS)
	kit = k.part(k.root,"AllocatedCoupling",BED,0.,31.)
	k.begin_part()
	for i in 3:
		k.box(Y*(.128+.051*i),Vector3(.388,.044,.263),K.CU if i%2 else K.PATINA,K.METAL,Basis(Y,.13*i))
	patch = k.part(k.root,"ReclaimedStock",BED,0.,31.)

func material(row: Variant) -> void:
	kit.visible = row is Dictionary and row.get("kind") in ["founding","delivery","market","production"]
	patch.visible = row is Dictionary and row.get("refit") == true and not kit.visible

func _first_casting() -> void:
	# A split gravity collar on two chocks, in the dimensions of an old
	# lift emitter. New pins on the port half, oxidised originals opposite.
	k.place(JOINT)
	k.pad(-Y*.632,Vector3(3.049,.144,1.1),.132,K.OAK)
	k.box(-Y*1.046,Vector3(2.81,.688,.931),K.BEAM)
	k.solid(-Y*.975,Vector3(3.041,.83,1.08))
	k.solid(Y*.026,Vector3(1.234,1.17,.524))
	for s: float in K.SIDES:
		k.box(Vector3(s*.374,-.451,0),Vector3(.153,.26,.55),K.INK,K.METAL)
		k.beam(Vector3(s*.449,-.537,.114),Vector3(s*.043,.04,.114),.079,.079,K.CU,K.METAL)
	k.hoop(Vector3.ZERO,Z,.559,.129,.288,K.PATINA,K.METAL,22)
	k.hoop(-Z*.144,Z,.543,.031,.037,K.CU,K.METAL,22)
	k.hoop(-Z*.164,Z,.411,.027,.059,K.GOLD,K.METAL,20)
	k.rod(Z*.217,-Z*.213,.226,K.TAR,K.ENAMEL,.148,12)
	k.rod(-Z*.213,-Z*.269,.113,K.CYAN,K.GLASS,.071,10)
	for i in 6:
		var d := Basis(Z,PI*i/3.)*X
		k.beam(d*.17,d*.463,.061,.076,K.CU if i < 3 else K.INK,K.METAL)
	k.use(K.INSIDE)
	for i in 16:
		var axes := Basis(Z,PI*i/8.)
		var p := axes.x*.484-Z*.162
		if i in [2,3,4]:
			k.box(p,Vector3(.144,.147,.044),K.CU,K.METAL,axes)
		k.stud(p-Z*.016,-Z,.033,K.GOLD if i < 6 else K.INK)
	# Unpainted drift punch, hammer and nested mandrels.
	k.rod(Vector3(-1.26,-.539,-.19),Vector3(-.87,-.539,.135),.031,K.HONEY,K.WOOD)
	k.rod(Vector3(-.775,-.496,.018),Vector3(-.964,-.496,.259),.068,K.STEEL)
	for i in 3:
		var p := Vector3(.856+.189*i,-.462,.032)
		k.drum(p,.085,.214,K.TAR,K.METAL,.085-.017*i)
		k.drum(p+Y*.119,.096,.037,K.CU)
	k.use(K.FRAME)
	k.place()

func _storage() -> void:
	# Bent, unjoined frames. Their exposed cut ends show each rib has a
	# shallow web inside two angle sections, not a second flying hull.
	k.place(Vector3(-50.85,0,44.802))
	for z: float in [-1.05,1.05]:
		k.box(Vector3(0,.192,z),Vector3(4.51,.384,.291),K.OAK)
		for side: float in K.SIDES:
			k.box(Vector3(side*1.84,.605,z),Vector3(.221,1.21,.253),K.JADE,K.ENAMEL)
	k.solid(Y*.818,Vector3(4.52,1.636,2.55))
	for i in 4:
		var p := Vector3(0,.423+i*.275,0)
		for j in range(-3,3):
			var a := p+Vector3(.627*j,.064*j*j,0)
			var b := p+Vector3(.627*(j+1),.064*(j+1)*(j+1),0)
			k.beam(a,b,.139,1.856,K.PLATE if i%2 else K.STEEL,K.METAL)
			for s: float in K.SIDES:
				var offset := Z*.921*s
				k.beam(a+offset,b+offset,.216,.094,K.CU if i == 3 else K.TAR,K.METAL)
	for x: float in [-1.152,1.152]:
		k.box(Vector3(x,1.026,0),Vector3(.078,1.576,2.089),K.OXIDE,K.CLOTH)
	# Winding drum, with wrap left on the two flanges.
	k.place(Vector3(-52.785,.64,39.49))
	for s: float in K.SIDES:
		var p := X*s*.441
		k.rod(p-X*.064,p+X*.064,.638,K.BEAM,K.WOOD,-1.,14)
		k.rod(p,p+X*.117*s,.223,K.GOLD)
	for i in 7:
		k.hoop(X*(i-3)*.104,X,.487,.128,.102,K.CU if i%2 else K.OXIDE,K.METAL,12)
	k.solid(Vector3.ZERO,Vector3(1.091,1.28,1.23))
	k.place()

func _press() -> void:
	# The die press faces the first casting across the workshop. The small
	# steel-bound socket at its side is the yard reserve, separate from the
	# master's personal order on the counter.
	k.place(PRESS, PI*.5)
	k.pad(Y*.387,Vector3(2.329,.774,1.431),.121,K.TAR,K.METAL)
	k.pad(Y*.803,Vector3(2.38,.129,1.468),.099,K.CU,K.METAL)
	k.solid(Y*.565,Vector3(2.38,1.13,1.474))
	for x: float in [-.996,.184]:
		k.box(Vector3(x,1.69,-.138),Vector3(.195,1.671,.479),K.OXIDE,K.ENAMEL)
		k.rod(Vector3(x,.841,.196),Vector3(x,2.47,.196),.076,K.STEEL)
	k.pad(Vector3(-.406,2.482,0),Vector3(1.52,.397,1.111),.099,K.JADE,K.ENAMEL)
	k.solid(Vector3(-.406,1.74,0),Vector3(1.52,1.857,1.111))
	k.drum(Vector3(-.406,2.776,0),.369,.485,K.TAR,K.METAL,.242)
	k.drum(Vector3(-.406,.971,0),.406,.237,K.PLATE,K.METAL,.349,12)
	k.hoop(Vector3(-.406,1.133,0),Y,.26,.076,.108,K.CU)
	k.pad(Vector3(.741,.938,.024),Vector3(.701,.139,.789),.075,K.INK,K.METAL)
	k.hoop(Vector3(.743,1.041,.024),Y,.297,.049,.086,K.GOLD)
	k.begin_part()
	k.drum(Y*.604,.164,1.109,K.STEEL)
	k.drum(Y*.096,.379,.192,K.TAR,K.METAL,.297,12)
	k.hoop(Y*.124,Y,.36,.055,.054,K.LEMON,K.ENAMEL)
	ram = k.part(k.root,"ForgingHead",PRESS+Z*.406,0.,64.)
	k.begin_part()
	k.hoop(Y*1.065,Y,.39,.084,.061,K.GLINT,K.LIT)
	k.box(Vector3(.529,2.482,0),Vector3(.079,.113,.863),K.CYAN,K.LIT)
	heating = k.part(k.root,"PressReady",PRESS+Z*.406,0.,49.)
	k.begin_part()
	k.drum(Y*1.179,.241,.338,K.OXIDE,K.ENAMEL,.211,10)
	k.drum(Y*1.39,.25,.116,K.CU,K.METAL,.229)
	k.drum(Y*1.476,.138,.112,K.BONE,K.ENAMEL)
	for side: float in K.SIDES:
		k.box(Vector3(0,1.257,side*.208),Vector3(.149,.434,.069),K.JADE,K.ENAMEL)
	reserve = k.part(k.root,"ProtectedKit",PRESS+Vector3(.024,0,-.743),0.,49.)

func production(running: bool, ready: bool, stocked: bool) -> void:
	pressing = running
	heating.visible = ready or running
	reserve.visible = stocked

func _gantry() -> void:
	# Battered davit over the western trestle. Only the toolheads, which
	# are synchronously removed on release, ever extend east of the bay.
	var z := LIFT.z
	for s: float in K.SIDES:
		var p := Vector3(-47.47,7.06,z+s*.399)
		k.box(p,Vector3(14.044,.293,.178),K.TAR,K.ENAMEL)
		k.box(p+Y*.962,Vector3(14.044,.177,.17),K.LEMON,K.ENAMEL)
		for i in 12:
			var a := p+X*(i*1.151-6.909)
			var b := a+X*1.151
			k.beam(a+Y*(i%2)*.95,b+Y*(1-i%2)*.95,.124,.129,K.OXIDE,K.ENAMEL)
			k.use(K.CARVING)
			k.stud(a+Y*(i%2)*.95+Z*s*.102,Z*s,.059)
			k.use(K.FRAME)
	k.solid(Vector3(-47.47,7.54,z),Vector3(14.044,1.269,1.01))
	for x: float in [-53.84,-47.077]:
		k.column(Vector3(x,0,z),7.17,.384,K.TAR)
		k.beam(Vector3(x,5.91,z),Vector3(x+1.293,7.08,z),.284,.283,K.OXIDE,K.ENAMEL)
	var tip := Vector3(-47.077,10.691,z)
	for x: float in [-48.076,-46.234]:
		k.beam(Vector3(x,7.61,z),tip,.236,.419,K.JADE,K.ENAMEL)
	for s: float in K.SIDES:
		var d := Z*s*.262
		k.rod(tip+d,Vector3(-47.439+s*6.58,8.081,z)+d,.062,K.CU)
		k.rod(tip,tip+Z*.394*s,.244,K.GOLD)
	k.lantern(tip+Y*.431,.231,K.CYAN)
	k.solid(tip-Y*1.119,Vector3(.522,3.44,.607))
	k.box(LIFT+Y*7.21,Vector3(1.588,.626,1.079),K.OXIDE,K.ENAMEL)
	for s: float in K.SIDES:
		var bracket := LIFT+Vector3(s*.63,HOOK+.181,0)
		k.box(bracket,Vector3(.105,.554,.971),K.PLATE,K.METAL)
		var shoe := LIFT+X*s*1.12
		k.pad(shoe+Y*.21,Vector3(.613,.42,1.448),.078,K.TAR,K.METAL)
		k.pad(shoe+Y*.556,Vector3(.492,.362,1.104),.09,K.OAK)
	k.solid(LIFT+Y*.38,Vector3(3.186,.76,1.543))
	# The safe side of the work stand, including the hoist sweep.
	k.box(LIFT+Vector3(0,.628,-.765),Vector3(3.128,.158,.122),K.LEMON,K.ENAMEL)
	k.solid(LIFT+Y*1.622,Vector3(3.112,3.244,1.57))

func _sling() -> void:
	k.begin_part()
	for s: float in K.SIDES:
		k.rod(Vector3(s*.444,0,0),Vector3(s*.444,1,0),.034,K.INK,K.METAL,-1.,6)
	falls = k.part(k.root,"HoistFalls",LIFT,0.,85.)
	k.begin_part()
	k.wheel(Vector3.ZERO,Z,.437,K.LEMON)
	k.rod(-Z*.121,Z*.436,.098,K.CU)
	capstan = k.part(k.root,"Winch",LIFT+Vector3(0,7.332,-.646),0.,73.)
	k.begin_part()
	k.box(Y*1.292,Vector3(1.283,.175,.238),K.JADE,K.ENAMEL)
	for s: float in K.SIDES:
		k.hoop(Vector3(s*.444,1.35,0),Z,.127,.046,.097,K.CU)
		var end := X*s*1.29
		for t: float in K.SIDES:
			k.rod(Vector3(s*.536,1.294,0),end+Vector3(0,.389,t*.48),.033,K.INK)
		k.box(end+Y*.344,Vector3(.183,.396,1.),K.LEMON,K.ENAMEL)
	for i in range(-3,3):
		var a := Vector3(.505*i,.032*i*i,0)
		var b := Vector3(.505*(i+1),.032*(i+1)*(i+1),0)
		k.beam(a,b,.182,.889,K.BONE if i != -2 else K.JADE,K.ENAMEL)
		k.beam(a-Z*.443,b-Z*.443,.205,.058,K.CU,K.METAL)
		k.stud(a-Z*.482,-Z,.037,K.TAR)
	load_beam = k.part(k.root,"LooseStrake",LIFT,0.,85.)

func pose(seconds: float) -> void:
	var stroke := fposmod(seconds,3.7)
	var travel := smoothstep(.26,1.48,stroke)*(1.-smoothstep(1.87,2.83,stroke))
	ram.position.y = lerpf(1.79,1.186,travel) if pressing else 1.79
	var t := fposmod(seconds,11.)/11.
	var raised := smoothstep(.06,.42,t)*(1.-smoothstep(.61,.96,t))
	var height := lerpf(.694,2.864,raised)
	load_beam.position.y = height
	falls.position.y = height+1.417
	falls.scale.y = HOOK+.073-falls.position.y
	capstan.rotation.z = raised*5.46
