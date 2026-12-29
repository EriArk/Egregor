# SPDX-License-Identifier: GPL-3.0-or-later
extends "household.gd"
## Domestic and working bays. No ownership, interaction, apparatus or actors.
## The middle and the +X gallery stay open even at third-person camera height.
const MIRROR := Vector3(3.653,0,-2.824)
const Coast = preload("res://scripts/island_coast.gd")

func build(kit: K) -> void:
	k = kit
	k.use(K.INSIDE)
	match k.kind:
		"reception": _reception()
		"clinic": _clinic()
		"dorm": _dorm()
		"cafe": _cafe()
		"archive": _archive()
		"academy": _academy()
		"lab": _lab()
		"magic": _magic()
		"smith": _smith()
		"council": _council()
	preload("../campus_break/keepsakes.gd").add(k)
	k.place()
	k.use(K.FRAME)

func _reception() -> void:
	# Pigeonholes behind Orri. Packets, blank folded passes and a parcel bell.
	table(Vector3(0,0,-3.492),3.18,.812)
	var shelf := Vector3(0,.76,-3.647)
	rack(shelf,3.,3,.449)
	for i in range(-2,3):
		if i < 2:
			k.box(shelf+Vector3((i+.5)*.566,.77,0),Vector3(.056,1.372,.409),K.BEAM)
		for j in 3:
			if (i+2*j)%3 == 0:
				continue
			var p := shelf+Vector3(i*.566,.132+j*.449,.087)
			var paper := K.BONE if j != 1 else k.accent
			k.box(p+Vector3.UP*.103,Vector3(.379,.206,.225),paper,K.CLOTH)
			k.box(p+Vector3(0,.103,.117),Vector3(.045,.212,.021),K.RED,K.CLOTH)
			pin(p+Vector3(0,.123,.13),.046,K.GOLD)
	pendant(Vector3(-1.146,4.,-2.56),1.281,k.paint)
	pendant(Vector3(1.232,4.,-2.56),1.281,k.paint)
	k.place(Vector3(-3.223,0,.63),PI*.5)
	table(Vector3.ZERO,2.89,1.05)
	k.box(Vector3(0,.408,.382),Vector3(2.548,.536,.052),k.paint,K.ENAMEL)
	k.pad(Vector3(-.512,.804,.14),Vector3(.831,.087,.536),.063,K.BEAM)
	for j in 3:
		k.box(Vector3(-.745+j*.236,.864,.148),Vector3(.206,.038,.29),K.MILK,K.CLOTH)
	k.drum(Vector3(.486,.795,.224),.177,.073,K.INK)
	k.drum(Vector3(.486,.891,.224),.146,.166,K.GOLD,K.METAL,.057)
	k.drum(Vector3(.486,.992,.224),.046,.047,K.CU)
	tea(Vector3(1.01,.76,-.136),k.accent)
	k.place(Vector3(3.554,0,2.861),-PI*.5)
	bench(Vector3.ZERO,1.781,k.paint)
	k.place()
	planter(Vector3(-3.311,0,3.184),1.42)

func _clinic() -> void:
	# Diagnostic canopy and the two halves of an exam couch. The active
	# treatment module at (-2,-2) and the lower capsule hall are separate.
	k.place(Vector3(2.909,0,-3.136))
	k.drum(Vector3.UP*.088,.792,.176,K.PLATE,K.ENAMEL,.746,12)
	k.drum(Vector3.UP*.188,.704,.047,k.light,K.LIT,-1.,12)
	k.box(Vector3(0,1.266,-.507),Vector3(1.016,2.353,.197),k.paint,K.ENAMEL)
	for side: float in K.SIDES:
		k.box(Vector3(side*.636,1.313,-.15),Vector3(.228,2.465,.463),K.MILK,K.ENAMEL)
		k.box(Vector3(side*.64,1.312,.101),Vector3(.081,2.072,.043),k.light,K.LIT)
	for y: float in [.366,1.96,2.456]:
		k.hoop(Vector3.UP*y,Vector3.UP,.758,.083,.115,K.GOLD if y>2. else k.plaster,K.ENAMEL,12)
	k.drum(Vector3.UP*2.594,.788,.19,K.PLATE,K.ENAMEL,.586,12)
	k.solid(Vector3.UP*1.326,Vector3(1.469,2.652,1.22))
	k.place(Vector3(-3.324,0,1.467),PI*.5)
	k.pad(Vector3.UP*.295,Vector3(1.511,.59,.652),.095,k.paint,K.ENAMEL)
	k.pad(Vector3(-.432,.667,0),Vector3(1.272,.172,.823),.119,K.MILK,K.CLOTH)
	k.box(Vector3(.637,.856,0),Vector3(.934,.166,.813),K.BONE,K.CLOTH,Basis(Vector3.BACK,.433))
	k.box(Vector3(.831,1.022,0),Vector3(.336,.107,.677),k.accent,K.CLOTH,Basis(Vector3.BACK,.433))
	k.solid(Vector3.UP*.371,Vector3(2.173,.742,.862))
	k.place()
	var cabinet := Vector3(-.144,0,-3.574)
	chest(cabinet,2.774,.633,.855,k.plaster,3)
	var diagram := Vector3(-.153,1.941,-3.826)
	board(diagram,2.576,1.597,K.PLATE,k.paint)
	var mid := diagram+Vector3.BACK*.094
	k.hoop(mid,Vector3.BACK,.541,.036,.035,k.light,K.LIT,16)
	k.hoop(mid,Vector3.BACK,.298,.023,.032,K.GOLD,K.METAL,12)
	for j in 9:
		var h := .106+.47*absf(sin(j*.943))
		var p := mid+Vector3((j-4)*.219,0,.021)
		line(p-Vector3.UP*h*.5,p+Vector3.UP*h*.5,.049,K.MILK)
	for i in 4:
		phial(cabinet+Vector3(-1.+.192*i,.855,.098),.278+.082*(i%2),k.paint)
	for i in 3:
		k.pad(cabinet+Vector3(.716,.913+.113*i,.043),Vector3(.572,.114,.382),.06,K.MILK if i%2 else k.accent,K.CLOTH)
	k.place(Vector3(3.532,0,2.861),-PI*.5)
	bench(Vector3.ZERO,1.651,k.accent)

func _dorm() -> void:
	var bed := Vector3(-3.238,0,1.39)
	k.pad(bed+Vector3.UP*.204,Vector3(1.211,.408,2.255),.116,K.OAK)
	k.pad(bed+Vector3.UP*.491,Vector3(1.156,.172,2.156),.127,K.MILK,K.CLOTH)
	k.pad(bed+Vector3(0,.613,.333),Vector3(1.202,.131,1.606),.099,k.paint,K.CLOTH)
	k.box(bed+Vector3(0,.463,-1.096),Vector3(1.265,.929,.124),K.BEAM)
	k.pad(bed+Vector3(0,.649,-.737),Vector3(.911,.164,.46),.157,K.BONE,K.CLOTH)
	for j in 3:
		k.box(bed+Vector3(0,.682,.491+j*.184),Vector3(1.208,.022,.084),k.accent if j != 1 else K.MILK,K.CLOTH)
	k.solid(bed+Vector3.UP*.328,Vector3(1.22,.663,2.264))
	chest(Vector3(-3.213,0,3.136),.891,.601,.643,k.accent)
	folio(Vector3(-3.229,.643,3.123),K.LAGOON,.189)
	var wardrobe := Vector3(.687,0,-3.492)
	rack(wardrobe,1.831,1,2.025,.768)
	k.rod(wardrobe+Vector3(-.82,1.861,.016),wardrobe+Vector3(.82,1.861,.016),.032,K.GOLD)
	var wool: Array[Color] = [K.LAGOON,K.BONE,K.RED,k.accent,K.MOSS]
	for j in 5:
		var p := wardrobe+Vector3(-.606+j*.284,1.81,.055)
		k.rod(p+Vector3.UP*.053,p-Vector3.UP*.165,.027,K.CU,K.METAL,-1.,6)
		k.box(p-Vector3.UP*.213,Vector3(.202,.138,.503),wool[j],K.CLOTH)
		k.box(p-Vector3.UP*.637,Vector3(.217,.872+.101*(j%3),.406),wool[j],K.CLOTH)
	k.box(wardrobe+Vector3(0,.241,.044),Vector3(1.501,.209,.586),k.accent,K.ENAMEL)
	# A bevelled dressing mirror and the luggage under its peg rail.
	k.place(MIRROR,-PI*.5)
	board(Vector3.UP*1.458,1.185,1.913,K.INK)
	k.pad(Vector3(0,.108,.046),Vector3(1.31,.216,.486),.087,K.BEAM)
	k.box(Vector3(0,1.456,.079),Vector3(.96,1.657,.064),Color("a8d5d5"),K.GLASS)
	k.solid(Vector3.UP*1.221,Vector3(1.246,2.443,.215))
	k.place()
	var bag := Vector3(2.697,0,-2.827)
	k.pad(bag+Vector3.UP*.269,Vector3(.934,.537,.553),.114,K.OAK,K.CLOTH)
	for dx: float in K.SIDES:
		k.box(bag+Vector3(dx*.285,.274,0),Vector3(.077,.548,.569),K.BEAM,K.CLOTH)
		k.box(bag+Vector3(dx*.285,.346,.284),Vector3(.123,.096,.027),K.GOLD,K.METAL)
	k.hoop(bag+Vector3.UP*.552,Vector3.BACK,.127,.035,.057,K.BEAM,K.WOOD,10)
	k.solid(bag+Vector3.UP*.295,Vector3(.935,.59,.569))
	pendant(Vector3(-2.714,3.982,2.56),1.589,K.HONEY)
	k.place(Vector3(3.551,0,2.817),-PI*.5)
	table(Vector3.ZERO,1.676,.703)
	tea(Vector3(-.524,.76,.074))
	folio(Vector3(.153,.76,.118),K.RED,-.15)

func _cafe() -> void:
	# The broad oven mouth, cracked-open damper and chimney share an axis.
	var oven := Vector3(-1.867,0,-3.271)
	k.pad(oven+Vector3.UP*.521,Vector3(1.718,1.042,1.209),.189,K.ROCK,K.STONE)
	k.drum(oven+Vector3.UP*1.293,.824,.551,k.paint,K.TILE,.643,12)
	k.drum(oven+Vector3.UP*1.796,.708,.476,K.CU,K.METAL,.311,12)
	k.drum(oven+Vector3.UP*3.613,.278,3.251,K.PLATE,K.METAL)
	var mouth := oven+Vector3(0,1.118,.841)
	k.box(mouth,Vector3(1.094,.708,.414),K.BEAM,K.STONE)
	k.box(mouth+Vector3.BACK*.224,Vector3(.948,.583,.055),K.INK,K.METAL)
	k.box(mouth+Vector3(0,-.172,.26),Vector3(.853,.18,.031),Color("ff8025"),K.LIT)
	k.box(mouth+Vector3(0,.174,.303),Vector3(.892,.358,.088),K.PLATE,K.METAL,Basis(Vector3.RIGHT,.209))
	k.rod(mouth+Vector3(-.298,.161,.381),mouth+Vector3(.298,.161,.381),.036,K.GOLD)
	k.solid(oven+Vector3(0,.967,.184),Vector3(1.671,1.934,1.638))
	k.solid(oven+Vector3.UP*3.593,Vector3(.519,3.246,.519))
	var stove := Vector3(.879,0,-3.37)
	chest(stove,3.418,.996,.833,k.paint)
	for j in 2:
		var pot := stove+Vector3(-1.118+.768*j,.832,.021)
		k.drum(pot+Vector3.UP*.162,.226,.317,K.CU,K.METAL,.314,10)
		k.drum(pot+Vector3.UP*.356,.339,.111,K.GOLD,K.METAL,.143,10)
		k.drum(pot+Vector3.UP*.437,.064,.077,K.BEAM)
		for dx: float in K.SIDES:
			k.hoop(pot+Vector3(dx*.318,.224,0),Vector3.BACK,.086,.028,.046,K.BEAM,K.METAL,8)
	var tray := stove+Vector3(.913,.862,.14)
	k.pad(tray,Vector3(1.024,.074,.606),.111,K.BEAM)
	for i in 6:
		var bun := tray+Vector3((i%3-1)*.298,.039,-.121 if i<3 else .122)
		k.drum(bun+Vector3.UP*.061,.122,.126,K.HONEY,K.TILE,.089,7)
		k.box(bun+Vector3.UP*.129,Vector3(.135,.014,.032),K.BONE,K.CLOTH,Basis(Vector3.UP,.46))
	k.rod(Vector3(-.738,2.534,-3.773),Vector3(1.652,2.534,-3.773),.046,K.GOLD)
	for j in 4:
		var p := Vector3(-.427+.574*j,2.022,-3.743)
		k.rod(p,p+Vector3.UP*.57,.03,K.INK)
		k.rod(p,p+Vector3.BACK*.116,.182+.053*(j%2),K.CU,K.METAL,.216,10)
	pendant(Vector3(-2.731,3.984,2.56),1.864,K.RED)
	k.place(Vector3(-2.807,0,.711),PI*.5)
	table(Vector3.ZERO,2.576,.952,.711)
	bench(Vector3(0,0,-.816),2.179,k.accent)
	bench(Vector3(0,0,.786),1.914,k.paint,false)
	for i in 4:
		var spot := Vector3(-.858+.566*i,.711,.216 if i%2 else -.227)
		k.drum(spot+Vector3.UP*.047,.104,.096,K.MILK,K.ENAMEL,.185,10)
		k.drum(spot+Vector3.UP*.099,.145,.013,K.HONEY,K.TILE)
		tea(spot+Vector3(.225,0,-.081),k.accent)
	k.place(Vector3(3.545,0,2.81),-PI*.5)
	bench(Vector3.ZERO,1.587,K.RED)

func _archive() -> void:
	var chart := Vector3(0,2.027,-3.822)
	board(chart,3.131,1.986,K.BONE,K.BEAM)
	for sign_x: float in K.SIDES:
		var spool := chart+Vector3(sign_x*1.373,0,.136)
		k.drum(spool,.097,2.029,K.HONEY,K.WOOD)
		for end: float in K.SIDES:
			k.drum(spool+Vector3.UP*end*1.026,.125,.126,K.GOLD)
	# The first survey uses the actual ridge profile, north at the top.
	var coast := Coast.new(true)
	var centre := chart+Vector3(-.165,0,.088)
	var previous := Vector3.ZERO
	for i in 49:
		var a := TAU*i/48.
		var shore := coast.polar(a,coast.headland(a,3.90))
		var next := centre+Vector3(shore.x,-shore.y,0)*.662
		if i > 0:
			k.face(centre,previous,next,next,Color("97ac76"),K.CLOTH)
			line(previous+Vector3.BACK*.012,next+Vector3.BACK*.012,.027,K.BEAM)
		previous = next
	var rose := chart+Vector3(.936,.397,.094)
	k.hoop(rose,Vector3.BACK,.206,.023,.043,K.GOLD,K.METAL,12)
	for i in 4:
		var axes := Basis(Vector3.BACK,PI*i*.25)
		line(rose-axes.x*.247,rose+axes.x*.247,.017,K.BEAM)
	pin(centre+Vector3(-.071,-.023,.018),.047,K.RED)
	table(Vector3(0,0,-3.359),2.978,.963)
	folio(Vector3(-.771,.76,-3.308),k.paint,-.24)
	k.rod(Vector3(-.033,.858,-3.36),Vector3(.991,.858,-3.36),.102,K.BONE,K.CLOTH)
	for side: float in K.SIDES:
		k.place(Vector3(-3.593,0,side*1.729),PI*.5)
		rack(Vector3.ZERO,2.532,5,.446)
		_books(5,12)
	k.place(Vector3(3.522,0,-2.935),-PI*.5)
	rack(Vector3.ZERO,1.646,4,.478)
	for i in 4:
		for j in 4:
			var p := Vector3((j-1.5)*.328,.263+i*.478,-.143)
			k.rod(p,p+Vector3.BACK*.421,.126,K.BONE,K.CLOTH,-1.,7)
			k.rod(p+Vector3.BACK*.139,p+Vector3.BACK*.212,.137,K.CU,K.METAL,-1.,7)
	k.place(Vector3(3.438,0,2.752),-PI*.5)
	bench(Vector3.ZERO,1.673,K.MOSS)
	k.place()
	pendant(Vector3(0,3.976,-2.56),1.17,K.CU)

func _books(rows: int, count: int) -> void:
	var dyes: Array[Color] = [K.RED,K.LAGOON,K.OAK,K.BONE,K.INK,k.accent,K.MOSS]
	for j in rows:
		for i in count:
			if (j*3+i)%11 == 7:
				continue
			var h := .214+.027*((3*i+j*7)%6)
			var p := Vector3((i-(count-1)*.5)*.189,.129+j*.446+h*.5,.056)
			k.box(p,Vector3(.158,h,.302),dyes[(j+2*i)%7],K.CLOTH)
			k.box(p+Vector3(0,h*.213,.153),Vector3(.133,.036,.018),K.GOLD,K.METAL)

func _academy() -> void:
	var p := Vector3(0,1.873,-3.821)
	board(p,3.163,1.903,Color("224844"),K.BEAM)
	var grid := p+Vector3.BACK*.085
	# The instructor has drawn a braking curve over three approach gates.
	for i in 3:
		var gate := grid+Vector3(-1.02+i*.903,.412-.206*i,0)
		k.hoop(gate,Vector3.BACK,.311-i*.056,.027,.015,K.BONE,K.CLOTH,12)
		line(gate-Vector3.UP*.297,gate-Vector3.UP*.69,.023,k.accent)
	var prev := grid+Vector3(-1.331,.548,.015)
	for i in range(1,13):
		var t := i/12.
		var end := grid+Vector3(-1.331+2.641*t,.548-1.068*t*t,.015)
		line(prev,end,.038,K.GLINT)
		prev = end
	line(grid+Vector3(.818,-.558,0),grid+Vector3(1.398,-.558,0),.066)
	k.box(p+Vector3(0,-.923,.144),Vector3(3.128,.091,.226),K.OAK)
	k.box(p+Vector3(.819,-.857,.167),Vector3(.339,.051,.089),K.MILK,K.CLOTH)
	# A brass gimbal on a demountable stand, visible through the front door.
	var pedestal := Vector3(-2.714,0,-2.637)
	k.drum(pedestal+Vector3.UP*.129,.677,.258,K.PLATE,K.ENAMEL,.518)
	k.drum(pedestal+Vector3.UP*.476,.221,.629,K.CU,K.METAL,.141)
	k.drum(pedestal+Vector3.UP*.846,.579,.162,k.paint,K.ENAMEL,.633)
	k.solid(pedestal+Vector3.UP*.483,Vector3(1.144,.966,1.144))
	var pivot := pedestal+Vector3.UP*1.589
	k.hoop(pivot,Vector3.BACK,.714,.067,.102,K.GOLD)
	k.hoop(pivot,Vector3(.41,1.,.43),.613,.052,.078,k.light,K.LIT)
	k.hoop(pivot,Vector3(.893,-.46,0),.521,.046,.059,K.CU)
	k.rod(pivot+Vector3.LEFT*.679,pivot+Vector3.RIGHT*.679,.041,K.GOLD)
	k.drum(pivot,.341,.166,k.paint,K.ENAMEL,.167,12)
	k.solid(pivot,Vector3(1.19,1.258,.783))
	k.place(Vector3(-2.883,0,1.19),PI*.5)
	for j in 2:
		var desk := Vector3((j-.5)*1.772,0,0)
		table(desk,1.46,.687,.705)
		folio(desk+Vector3(-.336,.705,-.042),k.paint,.185)
		folio(desk+Vector3(.372,.705,.022),K.RED,-.06)
		bench(desk+Vector3(0,0,-.718),1.248,k.accent)
	k.place(Vector3(3.574,0,-2.81),-PI*.5)
	rack(Vector3.ZERO,1.846,4,.446)
	_books(4,8)
	k.place()
	planter(Vector3(3.314,0,2.847),1.518)
	pendant(Vector3(-1.078,3.966,-2.56),1.038,k.paint)

func _lab() -> void:
	var table_at := Vector3(.154,0,-3.474)
	chest(table_at,3.453,.804,.814,k.paint,3)
	var stand := table_at+Vector3(0,.825,-.169)
	k.rod(stand,stand+Vector3.UP*1.723,.072,K.CU)
	k.rod(stand+Vector3(-1.16,1.657,0),stand+Vector3(1.16,1.657,0),.059,K.GOLD)
	for side: float in K.SIDES:
		var p := stand+Vector3(side*.931,.073,.182)
		k.drum(p,.306,.138,K.PLATE,K.ENAMEL)
		k.drum(p+Vector3.UP*.08,.256,.036,k.light,K.LIT)
		for j in 3:
			var base := p+Vector3(.121*(j-1),.092,0)
			var tip := base+Vector3(.091*(j-1),.256+.132*(j%2),.017)
			k.rod(base,tip,.085,k.accent if j != 1 else k.light,K.GLASS,.023,5)
		var centre := p+Vector3(0,.803,0)
		var normal := Vector3(-side*.342,.199,1.).normalized()
		k.hoop(centre,normal,.362,.054,.108,K.GOLD)
		k.rod(centre-normal*.038,centre+normal*.038,.314,Color("78bbc6"),K.GLASS,-1.,16)
		k.rod(centre+Vector3.UP*.341,centre+Vector3(0,.75,-.179),.027,K.PLATE)
		var lamp := stand+Vector3(side*.533,1.646,0)
		var rim := lamp+Vector3(.133*side,-.279,.177)
		k.rod(lamp,rim,.074,k.paint,K.ENAMEL,.166)
		k.rod(rim,rim+Vector3(.019*side,-.037,.025),.139,k.light,K.LIT)
	k.place(Vector3(3.542,0,-2.882),-PI*.5)
	rack(Vector3.ZERO,1.703,4,.491)
	var col: Array[Color] = [K.LAGOON,K.RED,k.accent,K.MOSS,K.GLINT]
	for j in 4:
		for i in 5:
			phial(Vector3(.286*(i-2),.132+.491*j,.042),.252+.061*((i+j)%3),col[(i+j)%5])
	k.place(Vector3(-3.393,0,1.498),PI*.5)
	table(Vector3.ZERO,2.347,.771)
	var base := Vector3(-.326,.761,0)
	k.drum(base+Vector3.UP*.081,.338,.157,K.PLATE,K.METAL)
	for j in 5:
		k.hoop(base+Vector3.UP*(.226+j*.143),Vector3.UP,.254,.039,.067,K.CU,K.METAL,10)
	k.drum(base+Vector3.UP*.542,.072,.803,k.light,K.LIT)
	phial(Vector3(.59,.76,.02),.41,K.LAGOON)
	folio(Vector3(-.893,.76,.043),K.BEAM,.167)

func _magic() -> void:
	# A receiving bowl directly below the roof outlet. Ripples, rods and
	# cut stones are inert. Only the caller installs a working instrument.
	var pool := Vector3(-3.443,0,0)
	k.drum(pool+Vector3.UP*.307,.311,.614,K.PLATE,K.STONE,.188,10)
	k.drum(pool+Vector3.UP*.687,.277,.216,K.CU,K.METAL,.469,12)
	k.drum(pool+Vector3.UP*.793,.414,.029,Color("4ac4b9"),K.GLASS,-1.,12)
	k.hoop(pool+Vector3.UP*.821,Vector3.UP,.234,.016,.022,k.light,K.LIT,12)
	k.solid(pool+Vector3.UP*.409,Vector3(.795,.819,.795))
	var shelf := Vector3(.196,0,-3.461)
	table(shelf,3.11,.778,.703,K.BEAM)
	var centre := shelf+Vector3(0,1.944,-.343)
	board(centre,2.9,2.127,Color("302b53"),K.CU)
	var orbit := centre+Vector3.BACK*.113
	k.hoop(orbit,Vector3.BACK,.819,.044,.061,K.GOLD,K.METAL,24)
	k.hoop(orbit,Vector3.BACK,.497,.023,.053,k.light,K.LIT,16)
	for j in 6:
		var dir := Vector3.UP.rotated(Vector3.BACK,TAU*j/6.)
		var a := orbit+dir*.726
		var b := orbit+dir.rotated(Vector3.BACK,TAU/3.)*.726
		line(a,b,.027,K.GOLD)
		pin(a,.083,k.light)
		var foot := shelf+Vector3((j-2.5)*.445,.703,.088)
		k.drum(foot+Vector3.UP*.068,.179,.133,K.GOLD,K.METAL,.139)
		k.drum(foot+Vector3.UP*.231,.092,.198,k.accent,K.GLASS,.153,5)
		k.drum(foot+Vector3.UP*.457,.153,.252,k.light if j%2 else k.paint,K.GLASS,.011,5)
	k.place(Vector3(3.547,0,-2.783),-PI*.5)
	rack(Vector3.ZERO,1.728,1,2.271)
	for i in 3:
		var p := Vector3((i-1)*.427,.118,.033)
		var end := p+Vector3(.111,1.39+.232*i,0)
		k.rod(p,end,.056,K.OAK if i%2 else K.BEAM,K.WOOD,.039)
		k.hoop(end+Vector3.UP*.123,Vector3.BACK,.146,.039,.041,K.GOLD,K.METAL,10)
	k.place()
	planter(Vector3(-3.27,0,1.238),1.277)
	planter(Vector3(2.827,0,3.078),1.587)
	k.place(Vector3(-3.356,0,2.905),PI*.5)
	bench(Vector3.ZERO,1.43,k.paint)

func _smith() -> void:
	# A recessed cold rack of practice blades and sealed range patterns.
	var p := Vector3(.126,1.994,-3.81)
	board(p,3.139,2.071,K.INK,K.CU)
	for i in 3:
		var grip := p+Vector3(-1.229+i*.366,-.617,.134)
		var shoulder := grip+Vector3.UP*.244
		var point := shoulder+Vector3.UP*(1.044+.159*i)
		k.rod(grip-Vector3.UP*.063,shoulder,.052,K.OAK,K.WOOD)
		k.box(shoulder,Vector3(.342,.065,.091),K.GOLD,K.METAL)
		var half := Vector3.RIGHT*(.077+.011*i)
		var spine := shoulder+Vector3.BACK*.053
		var mid := point-Vector3.UP*.206
		k.face(shoulder-half,spine,point,mid-half,K.MILK,K.METAL)
		k.face(spine,shoulder+half,mid+half,point,Color("85aebb"),K.METAL)
		pin(grip-Vector3.UP*.06,.064,k.accent)
	for i in 2:
		var lock := p+Vector3(.603,.473-.8*i,.139)
		k.pad(lock,Vector3(.582,.172,.161),.035,K.PLATE,K.METAL)
		k.box(lock+Vector3(-.189,-.163,0),Vector3(.132,.347,.134),K.OAK,K.WOOD,Basis(Vector3.BACK,-.338))
		k.box(lock+Vector3(.389,.04,0),Vector3(.516,.097,.099),K.CU,K.METAL)
		k.box(lock+Vector3(.623,.041,0),Vector3(.099,.148,.119),k.accent,K.ENAMEL)
		if i == 0:
			k.beam(lock+Vector3.LEFT*.257,lock+Vector3(-.631,-.131,0),.145,.129,K.OAK)
		k.box(lock+Vector3(0,0,.084),Vector3(.188,.069,.028),k.accent,K.ENAMEL)
	chest(Vector3(.031,0,-3.491),3.536,.768,.741,K.PLATE,3)
	# The hearth is below the banded stack. Cross handling remains clear.
	k.place(Vector3(2.784,0,-2.988))
	k.pad(Vector3.UP*.404,Vector3(1.647,.808,1.476),.14,K.ROCK,K.STONE)
	k.box(Vector3(0,1.206,-.241),Vector3(1.4,.894,.644),K.BEAM,K.STONE)
	k.box(Vector3(0,1.187,.088),Vector3(.962,.716,.124),K.INK,K.METAL)
	for i in 5:
		var start := Vector3((i-2)*.187,.819,.176)
		k.rod(start,start+Vector3(.046,.224+.221*(i%2),0),.117,Color("ff8334"),K.LIT,.021,5)
	k.drum(Vector3.UP*1.86,.817,.55,K.PLATE,K.METAL,.391)
	k.drum(Vector3.UP*3.731,.357,3.244,K.INK,K.METAL)
	for i in 4:
		k.drum(Vector3.UP*(2.316+i*.787),.379,.091,K.CU)
	k.solid(Vector3.UP*1.012,Vector3(1.61,2.024,1.425))
	k.solid(Vector3.UP*3.741,Vector3(.704,3.251,.704))
	k.place(Vector3(-3.323,0,1.673),PI*.5)
	table(Vector3.ZERO,2.562,.949,.677,K.BEAM)
	var anvil := Vector3(.393,.677,0)
	k.pad(anvil+Vector3.UP*.061,Vector3(.704,.122,.466),.062,K.INK,K.METAL)
	k.box(anvil+Vector3.UP*.215,Vector3(.388,.284,.298),K.PLATE,K.METAL)
	k.box(anvil+Vector3.UP*.372,Vector3(.782,.142,.358),K.PLATE,K.METAL)
	k.rod(anvil+Vector3(-.341,.374,0),anvil+Vector3(-.827,.41,0),.138,K.PLATE,K.METAL,.025)
	k.rod(Vector3(-.871,.727,-.178),Vector3(-.502,.73,.286),.042,K.HONEY,K.WOOD)
	k.box(Vector3(-.824,.76,-.129),Vector3(.336,.166,.153),K.CU,K.METAL,Basis(Vector3.UP,.631))
	k.place(Vector3(3.49,0,2.886),-PI*.5)
	rack(Vector3.ZERO,1.507,1,1.959,.638)
	for side: float in K.SIDES:
		var base := Vector3(side*.321,1.061,.303)
		k.box(base,Vector3(.613,1.804,.091),k.paint,K.ENAMEL)
		k.box(base+Vector3(-side*.218,.101,.075),Vector3(.059,.329,.061),K.GOLD,K.METAL)
		for i in 3:
			k.box(base+Vector3(0,.497+.102*i,.048),Vector3(.406,.041,.031),K.INK,K.METAL)

func _council() -> void:
	# A relief of the neighbouring isles and the lines between them. No live
	# order or contract status is inferred from the pins or the record chest.
	var paper := Vector3(0,1.963,-3.822)
	board(paper,3.19,2.051,Color("255372"),K.HONEY)
	var last := paper+Vector3(-1.171,.166,.083)
	for j in 6:
		var p := paper+Vector3(-1.171+.458*j,.359*sin(j*1.84)+.166,.094)
		if j > 0:
			line(last,p,.039,K.GOLD)
		last = p
		var r := .142+.043*(j%3)
		k.rod(p,p+Vector3.BACK*.046,r,K.MOSS if j%2 else K.APPLE,K.LEAF,r*.792,7)
		pin(p+Vector3.BACK*.055,.056,k.light)
	for i in 3:
		line(paper+Vector3(-1.155,-.514-.108*i,.092),paper+Vector3(-.482-.148*i,-.514-.108*i,.092),.018,K.MILK)
	var floor_desk := Vector3(-.141,0,-2.914)
	table(floor_desk,3.053,1.043,.762,K.OAK)
	k.pad(floor_desk+Vector3.UP*.771,Vector3(2.756,.028,.838),.126,k.paint,K.CLOTH)
	folio(floor_desk+Vector3(.919,.784,.088),K.RED,.133)
	folio(floor_desk+Vector3(-1.026,.784,.027),K.MOSS,-.317)
	k.drum(floor_desk+Vector3(-.301,.812,.22),.162,.062,K.BEAM)
	k.rod(floor_desk+Vector3(-.238,.934,.221),floor_desk+Vector3(.263,.887,.167),.035,K.HONEY,K.WOOD)
	k.rod(floor_desk+Vector3(-.25,.941,.086),floor_desk+Vector3(-.25,.941,.352),.096,K.CU)
	for i in 3:
		pendant(Vector3(-1.01+i*1.01,3.97,-2.56),1.11+.164*(i%2),k.paint)
	k.place(Vector3(-3.478,0,.817),PI*.5)
	bench(Vector3.ZERO,2.74,k.accent)
	k.place(Vector3(-3.427,0,-2.647),PI*.5)
	chest(Vector3.ZERO,1.764,.829,1.265,K.INK,1)
	k.hoop(Vector3(0,.703,.463),Vector3.BACK,.233,.043,.101,K.GOLD,K.METAL,12)
	for j in 3:
		var axes := Basis(Vector3.BACK,j*TAU/3.)
		k.box(Vector3(0,.703,.487)+axes.y*.102,Vector3(.053,.216,.068),K.GOLD,K.METAL,axes)
	k.place(Vector3(3.433,0,2.741),-PI*.5)
	bench(Vector3.ZERO,1.661,k.paint)
	k.place()
	planter(Vector3(3.239,0,-3.186),1.74)
