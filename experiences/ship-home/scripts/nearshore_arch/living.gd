# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## Soft furnishings and galley fittings for the two residential bays.
## Work on Rooms' current sheet. Furniture and contacts stay with Rooms.
const Places = preload("../campus_break/places.gd")

func _init(kit: K) -> void:
	k = kit

func coats(rack: Vector3) -> void:
	var rail := rack+Vector3(0,1.861,.016)
	k.rod(rail-X*.86,rail+X*.86,.032,K.GOLD)
	k.box(rack+Vector3(0,2.058,.331),Vector3(1.531,.048,.084),JADE,K.ENAMEL)
	k.box(rack+Vector3(0,2.055,.375),Vector3(1.352,.023,.015),SOFT,K.LIT)
	_jacket(rail-X*.573,.61,1.123,k.paint,LINEN)
	_jacket(rail,-.08,.948,TEAL,k.accent)
	_jacket(rail+X*.573,-.72,.859,LINEN,K.LAGOON)
	k.place()

func _jacket(p: Vector3, yaw: float, drop: float, wool: Color, trim: Color) -> void:
	# The hook stays across the bar while the shoulders turn on its stem.
	k.place(p,yaw)
	var bow := Basis(Y,-yaw).z*.052
	pipe(PackedVector3Array([-Y*.132,-Y*.067,bow-Y*.027,bow+Y*.022,
			Y*.042,-bow+Y*.022,-bow-Y*.027]),.012,K.GOLD,K.METAL,5)
	var rib := wool.darkened(.34)
	form(Vector3.ZERO,DECK,[
		[.159,.086,.045,-drop,rib,K.CLOTH,Vector2(0,-.022)],
		[.155,.087,.045,.048-drop,wool,K.CLOTH,Vector2(0,-.022)],
		[.118,.081,.042,-.604,wool,K.CLOTH],
		[.178,.102,.057,-.322,wool,K.CLOTH],
		[.169,.098,.051,-.262,trim,K.CLOTH],
		[.079,.069,.036,-.204,rib,K.CLOTH],
		[.084,.071,.033,-.164,GASKET,K.CLOTH]],1)
	k.beam(Vector3(0,-drop,.114),Vector3(0,-.605,.086),.016,.013,rib,K.CLOTH)
	k.beam(Vector3(0,-.605,.086),Vector3(0,-.346,.106),.016,.013,rib,K.CLOTH)
	for s: float in K.SIDES:
		k.beam(-Y*.124,Vector3(s*.179,-.243,0),.034,.043,K.HONEY)
		# Cuffs swing forward below the elbow, clear of the flared hem.
		var wrist := Vector2(s*.217,-.073)
		var cuff := -.752 if drop < .9 else -.817
		form(Vector3.ZERO,DECK,[
			[.048,.052,-1.,cuff,rib,K.CLOTH,wrist],
			[.054,.057,-1.,cuff+.054,trim,K.CLOTH,wrist],
			[.055,.059,-1.,cuff+.086,wool,K.CLOTH,wrist],
			[.064,.073,-1.,-.511,wool,K.CLOTH,Vector2(s*.217,-.023)],
			[.073,.084,-1.,-.319,trim,K.CLOTH,Vector2(s*.178,0)],
			[.046,.061,-1.,-.246,wool,K.CLOTH,Vector2(s*.142,0)]],1)
		var lapel := Vector3(s*.006,-.404,.096)
		k.face(lapel,Vector3(s*.119,-.26,.098),Vector3(s*.054,-.182,.069),
				Vector3(s*.015,-.239,.114),trim,K.CLOTH)
		var tuck := Vector3(s*.05,-.568,.083)
		var ridge := Vector3(s*.081,-drop+.013,.134)
		k.face(tuck,Vector3(s*.047,-drop,.108),ridge,ridge,rib,K.CLOTH)
		var edge := Vector3(s*.109,-drop,.108)
		k.face(tuck,ridge,edge,edge,wool.lightened(.09),K.CLOTH)

func berth(p: Vector3) -> void:
	plate(p+Y*.204,Vector3(1.211,2.255,.408),.154,WALNUT,K.WOOD,DECK)
	plate(p+Vector3(.594,.197,0),Vector3(1.885,.272,.036),.104,JADE,K.ENAMEL,ACROSS)
	for side: float in K.SIDES:
		k.box(p+Vector3(.61,.211,side*.494),Vector3(.018,.042,.575),BRONZE,K.METAL)
	k.pad(p+Y*.491,Vector3(1.156,.172,2.156),.127,K.MILK,K.CLOTH)
	k.box(p+Vector3(0,.463,-1.096),Vector3(1.265,.929,.124),K.BEAM)
	form(p+Z*Places.PILLOW_Z,DECK,[
		[.408,.19,.131,.569,LINEN,K.CLOTH],[.464,.238,.146,.64,K.MILK,K.CLOTH],
		[.401,.209,.159,.72,K.MILK,K.CLOTH],[.287,.123,.099,.738,LINEN,K.CLOTH]],2)
	# The letter lies on the flat centre. Fold the striped throw over the foot.
	form(p+Z*.333,DECK,[
		[.604,.803,.091,.547,k.paint,K.CLOTH],[.606,.802,.094,.626,k.paint,K.CLOTH],
		[.543,.754,.108,Places.QUILT_TOP,k.paint,K.CLOTH]],2)
	var falls: Array[Vector3] = [Vector3(-.617,.452,0),Vector3(-.613,.653,0),Vector3(-.55,.683,0),
			Vector3(.544,.683,0),Vector3(.617,.645,0),Vector3(.624,.401,0)]
	var bands: Array[float] = [.432,.51,.557,.89,.937,1.015]
	var dyes: Array[Color] = [TEAL,LINEN,K.LAGOON,LINEN,TEAL]
	for i in dyes.size():
		for j in range(falls.size()-1):
			var a: Vector3 = p+falls[j]
			var b: Vector3 = p+falls[j+1]
			k.face(a+Z*bands[i],a+Z*bands[i+1],b+Z*bands[i+1],b+Z*bands[i],dyes[i],K.CLOTH)

func alarm(top: Vector3) -> void:
	var dial := top+Vector3(.282,.151,-.104)
	var axes := Basis(Y,1.96)
	turn(dial,axes,[
		[.104,-.065,TEAL,K.ENAMEL],[.131,-.033,TEAL,K.ENAMEL],
		[.132,.042,BRONZE,K.METAL],[.109,.059,JADE,K.ENAMEL],
		[.098,.05,LINEN,K.ENAMEL]],2)
	var hub := dial+axes.z*.053
	for s: float in K.SIDES:
		var toe := dial+axes.x*s*.081-Y*.15
		k.rod(toe,toe+Y*.076,.021,K.GOLD,K.METAL,-1.,5)
		k.beam(hub,hub+axes.x*s*.052+Y*(.042+s*.021),.018,.012,JADE,K.ENAMEL,axes.z)
	k.drum(dial+Y*.136,.042,.038,K.GOLD)

func desk() -> void:
	# Reading light on a bent stem. Keep the aisle side clear for Folio.
	var foot := Vector3(.61,.76,-.171)
	turn(foot,DECK,[[.154,0.,JADE,K.ENAMEL],[.159,.037,BRONZE,K.METAL],
			[.095,.068,TEAL,K.ENAMEL]],1)
	var neck := foot+Vector3(-.174,.521,.081)
	pipe(PackedVector3Array([foot+Y*.059,foot+Y*.397,foot+Y*.472-X*.036,neck]),
			.025,K.GOLD)
	turn(neck,Basis(Z,-.4)*DECK,[
		[.179,-.176,SOFT,K.LIT],[.19,-.155,BRONZE,K.METAL],
		[.186,-.13,TEAL,K.ENAMEL],[.111,-.023,TEAL,K.ENAMEL],
		[.053,.016,JADE,K.ENAMEL]],2)
	# Red logbook, held open at a plotted island crossing.
	var spine := Vector3(.012,.76,.083)
	for side: float in K.SIDES:
		var page := spine+X*side*.139
		k.box(page+Y*.012,Vector3(.278,.024,.364),K.RED,K.CLOTH)
		k.box(page+Y*.042,Vector3(.263,.045,.342),LINEN,K.CLOTH)
		for i in 3:
			k.box(page+Vector3(0,.065,.052+i*.033),Vector3(.182,.008,.012),WALNUT,K.CLOTH)
		var dot := page+Vector3(side*.026,.065,-.085)
		k.drum(dot,.054,.009,K.LAGOON,K.CLOTH,-1.,7)
	k.beam(spine+Vector3(-.15,.068,-.096),spine+Vector3(.16,.068,-.053),.021,.009,
			K.RED,K.CLOTH,Y)

func oven(p: Vector3) -> void:
	# A rolled firebox tapers into the gallery's existing flue.
	form(p,DECK,[
		[.776,.526,.238,0.,JADE,K.ENAMEL],[.84,.601,.304,.128,K.ROCK,K.STONE],
		[.84,.601,.334,.703,BRONZE,K.METAL],[.852,.605,.356,.779,k.paint,K.TILE],
		[.806,.598,.476,1.246,k.paint,K.TILE],[.714,.533,.494,1.514,BRONZE,K.METAL],
		[.68,.51,.499,1.592,BRONZE,K.METAL],[.361,.325,-1.,1.939,TEAL,K.ENAMEL],
		[.312,.309,-1.,2.076,TEAL,K.ENAMEL]],2)
	k.drum(p+Y*3.613,.278,3.251,K.PLATE,K.METAL,-1.,12)
	k.drum(p+Y*2.144,.302,.088,BRONZE,K.METAL,-1.,12)
	var mouth := p+Vector3(0,1.118,.841)
	form(mouth,Basis.IDENTITY,[
		[.609,.407,.288,-.457,JADE,K.ENAMEL],[.614,.418,.296,.126,BRONZE,K.METAL],
		[.55,.383,.28,.239,K.GOLD,K.METAL],[.463,.284,.211,.244,GASKET,K.METAL],
		[.45,.274,.204,.126,GASKET,K.ENAMEL]],2,RIM)
	plate(mouth+Z*.114,Vector3(.942,.576,.062),.218,Color("ff832d"),K.LIT)
	for i in 2:
		k.box(mouth+Vector3(0,-.205+i*.083,.188),Vector3(.91,.036,.071),JADE,K.METAL)
	plate(mouth+Vector3(0,.123,.249),Vector3(.922,.361,.066),.162,TEAL,K.ENAMEL,Basis(X,-.22))
	pipe(PackedVector3Array([mouth+Vector3(-.294,.094,.26),mouth+Vector3(-.253,.094,.376),
			mouth+Vector3(.253,.094,.376),mouth+Vector3(.294,.094,.26)]),.034,K.GOLD)

func range_top(p: Vector3) -> void:
	form(p,DECK,[
		[1.596,.411,.113,0.,JADE,K.ENAMEL],[1.596,.411,.113,.096,JADE,K.ENAMEL],
		[1.681,.452,.122,.143,k.paint,K.ENAMEL],[1.681,.452,.122,.736,BRONZE,K.METAL],
		[1.709,.498,.127,.774,WALNUT,K.WOOD],[1.685,.473,.105,.833,K.HONEY,K.WOOD]],2)
	var front := p+Vector3(-.734,0,.458)
	plate(front+Y*.585,Vector3(1.623,.274,.069),.109,LINEN)
	plate(front+Y*.307,Vector3(1.426,.222,.055),.086,GASKET)
	for i in 3:
		k.box(front+Vector3(0,.25+i*.059,.031),Vector3(1.211,.023,.041),NICKEL,K.METAL,Basis(X,.34))
	plate(p+Vector3(-.734,.846,.021),Vector3(1.619,.813,.032),.11,GASKET,K.ENAMEL,DECK)
	for j in 2:
		var pot := p+Vector3(-1.118+.768*j,.832,.021)
		var knob := front+Vector3((j-.5)*.768,.586,.036)
		turn(knob,Basis.IDENTITY,[[.102,0.,BRONZE,K.METAL],[.098,.031,JADE,K.ENAMEL],
				[.083,.076,TEAL,K.ENAMEL]],1)
		k.box(knob+Vector3(0,.033,.078),Vector3(.025,.071,.013),K.GLINT,K.ENAMEL)
		turn(pot,DECK,[[.347,.027,JADE,K.METAL],[.347,.051,AMBER,K.LIT],
				[.311,.068,GASKET,K.ENAMEL]],2)
		if j == 0:
			_stockpot(pot)
		else:
			_skillet(pot)
	var doors := p+Vector3(.828,.431,.455)
	for s: float in K.SIDES:
		plate(doors+X*s*.375,Vector3(.719,.536,.075),.086,LINEN)
		k.rod(doors+Vector3(s*.107,.092,.022),doors+Vector3(s*.107,.092,.084),.044,BRONZE)

# Ladle carries the utensil. Leave both mouths open to the cook.
func _stockpot(p: Vector3) -> void:
	turn(p,DECK,[
		[.195,.067,JADE,K.ENAMEL],[.272,.121,K.CU,K.METAL],
		[.287,.252,K.CU,K.METAL],[.272,.329,TEAL,K.ENAMEL],
		[.304,.348,NICKEL,K.METAL],[.3,.371,LINEN,K.ENAMEL],
		[.265,.37,JADE,K.ENAMEL],[.252,.321,Color("ef9c3a"),K.TILE]],3)
	for s: float in K.SIDES:
		pipe(PackedVector3Array([p+Vector3(s*.249,.244,-.094),p+Vector3(s*.356,.293,-.081),
				p+Vector3(s*.356,.293,.081),p+Vector3(s*.249,.244,.094)]),.026,JADE,K.ENAMEL,5)
	_roots(p+Y*.321)

func _skillet(p: Vector3) -> void:
	turn(p,DECK,[
		[.207,.067,TEAL,K.ENAMEL],[.254,.094,k.paint,K.ENAMEL],
		[.306,.207,BRONZE,K.METAL],[.314,.226,LINEN,K.ENAMEL],
		[.286,.234,GASKET,K.ENAMEL],[.246,.146,FEED,K.TILE]],3)
	var joint := p+Vector3(.397,.227,.109)
	k.rod(p+Vector3(.247,.158,.068),joint,.035,BRONZE)
	k.rod(joint,p+Vector3(.666,.284,.183),.046,JADE,K.ENAMEL,.056)
	_roots(p+Y*.146)

func _roots(p: Vector3) -> void:
	for i in 7:
		var at := p+X.rotated(Y,i*2.4)*(.029+.024*i)
		k.drum(at,.047,.038,K.HONEY if i%2 else K.BONE,K.TILE,.032,5)

func pans() -> void:
	var bar := Vector3(-.738,2.534,-3.773)
	k.rod(bar,bar+X*2.39,.046,K.GOLD)
	for edge: float in [0.,2.39]:
		var mount := bar+X*edge
		k.rod(mount,mount-Z*.207,.061,TEAL,K.ENAMEL)
	for j in 4:
		var r := .174 if j%2 else .231
		var p := bar+Vector3(.311+.574*j,-.512+.064*(j%2),.03)
		k.rod(p+Y*r*.6,Vector3(p.x,bar.y+.032,p.z),.042,JADE,K.ENAMEL,.028,6)
		turn(p,Basis.IDENTITY,[
			[r*.68,0.,K.CU,K.METAL],[r,.121,K.GOLD,K.METAL],
			[r*.9,.127,BRONZE,K.METAL],[r*.65,.049,TEAL if j%2 else K.CU,K.ENAMEL]],2)

func rolls(tray: Vector3) -> void:
	k.pad(tray,Vector3(1.024,.074,.606),.111,K.BEAM)
	for i in 6:
		var bun := tray+Vector3((i%3-1)*.298,.037,-.121 if i<3 else .122)
		var axis := Basis(Y,.19 if i%2 else -.21)
		form(bun,axis*DECK,[
			[.102,.083,-1.,0.,K.OAK,K.TILE],[.143,.112,-1.,.051,K.HONEY,K.TILE],
			[.122,.093,-1.,.106,Color("efac55"),K.TILE],[.068,.058,-1.,.136,K.HONEY,K.TILE]],1)
		for s: float in K.SIDES:
			var cut := bun+axis.x*s*.037+Y*.138
			var tip := axis*Vector3(.032,0,.073)
			k.face(cut+axis.x*.015,cut-tip-Y*.028,cut-axis.x*.015,cut+tip-Y*.028,LINEN,K.TILE)

func runner() -> void:
	# Woven border under the middle places. The near bread tray stays on wood.
	var bands: Array[float] = [-.541,-.499,-.461,.461,.499,.541]
	for i in 5:
		var a := Vector3(bands[i],.713,-.475)
		var b := Vector3(bands[i+1],.713,-.475)
		k.face(a,a+Z*.95,b+Z*.95,b,FEED if i%2 else LINEN,K.CLOTH)

func lunch(p: Vector3, i: int) -> void:
	# Keepsakes places herbs at .108 over the first two bowls.
	turn(p,DECK,[
		[.081,0.,JADE,K.ENAMEL],[.108,.017,TEAL,K.ENAMEL],
		[.151,.054,LINEN,K.ENAMEL],[.172,.112,K.LAGOON,K.ENAMEL],
		[.155,.119,LINEN,K.ENAMEL],[.143,.1055,Color("ef9c3a"),K.TILE]],2)
	for j in 3:
		var crumb := p+Y*.109+X.rotated(Y,i+2.17*j)*.101
		k.box(crumb,Vector3(.034,.019,.032),K.HONEY if j else LINEN,K.TILE,Basis(Y,i+j*.72))
	var cup := p+Vector3(.225,0,-.081)
	var glaze := k.accent if i%2 else K.LAGOON
	turn(cup,DECK,[
		[.099,0.,glaze,K.ENAMEL],[.116,.019,LINEN,K.ENAMEL],
		[.052,.023,glaze,K.ENAMEL],[.061,.155,LINEN,K.ENAMEL],
		[.049,.15,K.BEAM,K.TILE]],1)
	pipe(PackedVector3Array([cup+Vector3(.047,.129,0),cup+Vector3(.103,.118,0),
			cup+Vector3(.102,.069,0),cup+Vector3(.046,.055,0)]),.014,glaze,K.ENAMEL,5)
