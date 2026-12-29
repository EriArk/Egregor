# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## Stationary fittings on Rooms' interior sheet. Each station inherits its
## furniture frame and footprint. Rusk remains the only service point.
const QUARTZ := Color("70cdda")
const ORE := Color("334650")

func _init(kit: K) -> void:
	k = kit

func task_light(board: Vector3) -> void:
	# Channels carry both the practice board and the folded lamp hood.
	for side: float in K.SIDES:
		k.box(board+Vector3(side*1.321,-.074,-.099),Vector3(.088,2.358,.114),JADE,K.METAL)
	var hood := board+Vector3(0,1.095,.116)
	form(hood,DECK,[
		[1.46,.272,.103,0.,GASKET,K.METAL],
		[1.46,.272,.103,.039,IVORY,K.ENAMEL],
		[1.42,.246,.092,.127,TEAL,K.ENAMEL],
		[1.32,.159,.068,.188,TEAL,K.ENAMEL,Vector2(0,.08)]],1)
	k.box(hood+Vector3(0,-.012,.179),Vector3(2.573,.029,.088),SOFT,K.LIT)

func assembly(top: Vector3) -> void:
	# Two sliding shoes support an unfinished housing. Keep the top below
	# the lower grip and the ways clear of the drawers and the wall frame.
	var bed := top+Vector3(-.394,0,.109)
	plate(bed+Y*.044,Vector3(2.293,.471,.088),.088,TEAL,K.ENAMEL,DECK,1)
	for side: float in K.SIDES:
		var way := bed+Vector3(0,.126,side*.109)
		k.rod(way-X*1.036,way+X*1.036,.028,NICKEL,K.METAL,-1.,6)
		k.box(bed+Vector3(side*1.032,.128,0),Vector3(.113,.104,.324),k.paint,K.METAL)
		var shoe := bed+X*side*.528
		k.box(shoe+Y*.163,Vector3(.204,.153,.327),IVORY,K.ENAMEL)
		for edge: float in K.SIDES:
			k.box(shoe+Vector3(0,.272,edge*.103),Vector3(.133,.104,.074),K.CU,K.METAL)
	var axis := bed+Y*.307
	form(axis,ACROSS,[
		[.061,.061,.025,-.886,NICKEL,K.METAL],
		[.073,.073,.024,-.355,K.CU,K.METAL],
		[.098,.102,.021,-.314,IVORY,K.ENAMEL],
		[.098,.102,.021,.076,k.accent,K.ENAMEL],
		[.098,.102,.021,.141,ORE,K.METAL],
		[.072,.07,.026,.252,ORE,K.METAL],
		[.072,.07,.026,.683,NICKEL,K.METAL],
		[.046,.045,.016,.834,GASKET,K.METAL]],1)
	# A matched set of replacement cells on a felt-lined parts tray.
	var tray := top+Vector3(1.229,0,.094)
	k.pad(tray+Y*.023,Vector3(.727,.046,.459),.051,BRONZE,K.METAL)
	k.box(tray+Y*.049,Vector3(.631,.012,.39),JADE,K.CLOTH)
	for i in 3:
		var cell := tray+Vector3((i-1)*.176,.11,0)
		k.rod(cell-Z*.154,cell+Z*.099,.064,ORE,K.METAL,-1.,6)
		k.rod(cell+Z*.099,cell+Z*.154,.064,K.CU,K.METAL,.048,6)

func furnace() -> void:
	# Low air intake, insulated cabinet and a rolled lip at the old hearth level.
	form(Vector3.ZERO,DECK,[
		[.691,.589,.101,0.,GASKET,K.METAL],
		[.691,.589,.101,.093,BRONZE,K.METAL],
		[.768,.644,.143,.139,TEAL,K.ENAMEL],
		[.768,.644,.143,.593,IVORY,K.ENAMEL],
		[.768,.644,.143,.652,ORE,K.METAL],
		[.726,.606,.126,.702,GASKET,K.METAL],
		[.796,.704,.142,.724,BRONZE,K.METAL],
		[.796,.704,.142,.776,NICKEL,K.METAL],
		[.762,.672,.128,.808,K.INK,K.METAL]],2)
	plate(Vector3(0,.368,.648),Vector3(.972,.349,.053),.063,GASKET,K.METAL,Basis.IDENTITY,1)
	for i in 4:
		k.box(Vector3(0,.261+i*.071,.681),Vector3(.866,.026,.054),ORE,K.METAL,Basis(X,-.47))
	for side: float in K.SIDES:
		var strap := Vector3(side*.556,.37,.652)
		k.box(strap,Vector3(.068,.456,.041),BRONZE,K.METAL)
		for edge: float in K.SIDES:
			var stud := strap+Y*edge*.187
			k.rod(stud,stud+Z*.041,.024,NICKEL,K.METAL,-1.,6)

	# Deep firebrick reveal. The return pipes enter through the ceramic
	# cheeks, leaving the crucible clear between its two lifting lugs.
	var bed := Y*.808
	form(bed,Basis.IDENTITY,[
		[.704,.789,.199,-.574,JADE,K.ENAMEL],
		[.704,.789,.199,.218,TEAL,K.ENAMEL],
		[.654,.754,.189,.329,BRONZE,K.METAL],
		[.618,.722,.178,.366,IVORY,K.TILE],
		[.502,.629,.158,.366,ORE,K.METAL],
		[.479,.601,.152,.305,GASKET,K.METAL],
		[.479,.601,.152,.233,FEED,K.TILE],
		[.451,.572,.136,.105,Color("793224"),K.TILE],
		[.414,.543,.132,-.423,K.INK,K.METAL]],2,HATCH)
	plate(bed+Vector3(0,.342,-.466),Vector3(1.014,.686,.178),.18,Color("431f23"),K.TILE)
	for side: float in K.SIDES:
		var foot := bed+Vector3(side*.567,0,.558)
		pipe(PackedVector3Array([foot,foot+Y*.346,foot+Vector3(0,.427,-.042),
				foot+Vector3(0,.466,-.117),foot+Vector3(0,.466,-.224)]),.036,K.CU)
		k.drum(foot+Y*.063,.059,.126,NICKEL,K.METAL,-1.,6)
		var inlet := foot+Y*.466
		k.rod(inlet-Z*.167,inlet-Z*.207,.058,ORE,K.METAL,.07,8)
		k.box(bed+Vector3(side*.222,.026,.253),Vector3(.084,.052,.698),ORE,K.METAL)
		k.rod(bed+Vector3(side*.28,.394,.032),bed+Vector3(side*.46,.394,.032),
			.046,NICKEL,K.METAL,.065,8)
	_crucible(bed+Z*.032)

	# The collector neck slips under the first section of the banded flue.
	form(Vector3.ZERO,DECK,[
		[.712,.582,.195,1.563,GASKET,K.METAL],
		[.738,.606,.194,1.609,BRONZE,K.METAL],
		[.738,.606,.194,1.655,IVORY,K.ENAMEL],
		[.683,.571,.211,1.72,TEAL,K.ENAMEL],
		[.452,.438,.308,1.973,JADE,K.ENAMEL],
		[.395,.395,-1.,2.038,ORE,K.METAL],
		[.395,.395,-1.,2.139,NICKEL,K.METAL]],2)

func _crucible(base: Vector3) -> void:
	# Heat is confined to the gaps in the induction jacket and the melt
	# below the refractory rim. The room keeps its existing light sources.
	turn(base,DECK,[
		[.298,.046,GASKET,K.METAL],
		[.298,.101,BRONZE,K.METAL],
		[.259,.127,Color("ac2911"),K.LIT],
		[.269,.184,K.CU,K.METAL],
		[.295,.196,ORE,K.METAL],
		[.295,.229,Color("e4571c"),K.LIT],
		[.285,.287,K.CU,K.METAL],
		[.312,.299,ORE,K.METAL],
		[.312,.332,Color("fa8a30"),K.LIT],
		[.301,.377,FEED,K.TILE],
		[.331,.398,GASKET,K.METAL],
		[.331,.433,IVORY,K.TILE],
		[.306,.456,IVORY,K.TILE],
		[.242,.456,FEED,K.TILE],
		[.226,.413,Color("ffad50"),K.LIT]],2)

func tie_downs(anvil: Vector3) -> void:
	# Two flat straps turn over the oak lip onto the reinforced apron.
	k.box(anvil+Vector3(0,-.173,.444),Vector3(.979,.118,.059),JADE,K.ENAMEL)
	for side: float in K.SIDES:
		var dog := anvil+X*side*.333
		k.box(dog+Y*.142,Vector3(.162,.042,.126),BRONZE,K.METAL)
		var bolt := dog+X*side*.049
		k.drum(bolt+Y*.094,.036,.188,NICKEL,K.METAL,-1.,6)
		var edge := bolt+Vector3(0,.003,.478)
		var a := edge-X*.042
		var b := edge+X*.042
		k.face(a-Z*.519,a,b,b-Z*.519,BRONZE,K.METAL)
		k.face(a-Y*.231,b-Y*.231,b,a,BRONZE,K.METAL)

func samples() -> void:
	# Origin on the west liner at shelf height. The four material pairings
	# follow Armory/Bench. Keep the lip inside the two glazing posts.
	plate(Vector3(0,.289,.031),Vector3(2.908,1.064,.096),.158,TEAL,K.ENAMEL)
	k.box(Vector3(0,.301,.081),Vector3(2.681,.671,.018),GASKET,K.METAL)
	k.box(Vector3(0,-.105,.18),Vector3(2.794,.21,.297),WALNUT)
	k.box(Vector3(0,-.108,.328),Vector3(2.806,.198,.027),K.GOLD,K.METAL)
	# A magnetite billet with an exposed copper seam.
	form(Vector3(-.984,0,.208),DECK,[
		[.239,.107,.032,0.,ORE,K.STONE],
		[.213,.103,.026,.135,K.CU,K.METAL],
		[.213,.103,.026,.192,NICKEL,K.METAL],
		[.206,.095,.024,.214,ORE,K.STONE],
		[.152,.073,.029,.356,K.PLATE,K.STONE,Vector2(-.041,0)]],1)
	# Keel Works' machined titanium bearing, still on its mandrel.
	var hub := Vector3(-.328,.254,.203)
	k.rod(hub-Z*.126,hub+Z*.027,.137,BRONZE,K.METAL,.111,8)
	turn(hub,Basis.IDENTITY,[
		[.207,-.094,NICKEL,K.METAL],[.207,.021,ORE,K.METAL],
		[.177,.021,NICKEL,K.METAL],[.177,.081,PEARL,K.METAL],
		[.118,.081,ORE,K.METAL],[.118,-.094,NICKEL,K.METAL]],1,RIM)
	# Woven line with quartz end stops and a loose tail.
	var spool := Vector3(.328,0,.211)
	turn(spool,DECK,[
		[.121,0.,QUARTZ,K.GLASS],[.121,.059,BRONZE,K.METAL],
		[.088,.083,K.HONEY,K.CLOTH],[.103,.289,LINEN,K.CLOTH],
		[.103,.348,BRONZE,K.METAL],[.121,.372,QUARTZ,K.GLASS],
		[.121,.423,QUARTZ,K.GLASS]],1)
	pipe(PackedVector3Array([spool+Y*.31,spool+Vector3(.136,.263,.077),
			spool+Vector3(.175,.057,.062),spool+Vector3(.224,-.009,.057)]),.018,LINEN,K.CLOTH,4)
	# A cut optical blank sits in the copper jaws of a relay.
	var relay := Vector3(.984,0,.212)
	k.box(relay+Y*.058,Vector3(.381,.116,.208),NICKEL,K.METAL)
	form(relay,DECK,[
		[.091,.059,.036,.116,LENS,K.GLASS],
		[.139,.093,.047,.254,QUARTZ,K.GLASS],
		[.111,.084,.054,.427,PEARL,K.GLASS],
		[.047,.029,.014,.51,QUARTZ,K.GLASS,Vector2(.046,0)]],1)
	for side: float in K.SIDES:
		k.box(relay+Vector3(side*.143,.168,0),Vector3(.054,.214,.143),K.CU,K.METAL)
	_stamps(Vector3(0,-.108,.345))
	_tools()

# Flat inlay on one brass edge. Same split flame, dry dock, shuttle and
# optical axis as armory_art/workshop.gd's grip cartouches.
func _cut(a: Vector3, b: Vector3) -> void:
	var width := Z.cross(b-a).normalized()*.012
	k.face(a-width,b-width,b+width,a+width,GASKET,K.METAL)

func _stamps(p: Vector3) -> void:
	var forge := p-X*.984
	_cut(forge-X*.051,forge-Y*.061)
	_cut(forge-Y*.061,forge+Vector3(.046,.059,0))
	_cut(forge-Y*.054,forge+Y*.079)
	var keel := p-X*.328
	var loom := p+X*.328
	_cut(keel-Y*.032,keel+Y*.067)
	for side: float in K.SIDES:
		_cut(keel+Vector3(side*.085,.038,0),keel-Y*.061)
		_cut(loom+X*side*.089,loom+Y*.061)
		_cut(loom+X*side*.089,loom-Y*.061)
	var lens := p+X*.984
	for i in 10:
		var a := X.rotated(Z,TAU*i/10.)
		var b := X.rotated(Z,TAU*(i+1)/10.)
		k.face(lens+a*.044,lens+a*.068,lens+b*.068,lens+b*.044,GASKET,K.METAL)
		k.face(lens,lens+a*.021,lens+b*.021,lens+b*.021,GASKET,K.METAL)

func _tools() -> void:
	# The tongs hang beside the anvil horn. Drift punches sit by their heads.
	k.box(Vector3(0,-.254,.104),Vector3(1.864,.091,.217),JADE,K.ENAMEL)
	var hinge := Vector3(-.526,-.664,.139)
	for side: float in K.SIDES:
		var pin := hinge+Z*side*.019
		var bend := Vector3(side*.067,-.146,0)
		var jaw := pin+bend
		k.beam(pin-3.*bend,jaw,.046,.036,k.accent,K.ENAMEL)
		k.beam(jaw,pin+Vector3(side*.034,-.231,0),.045,.036,NICKEL,K.METAL)
	k.rod(hinge-Z*.052,hinge+Z*.052,.052,K.CU,K.METAL,-1.,6)
	for i in 3:
		var head := Vector3(.118+i*.279,-.275,.144)
		k.drum(head-Y*.138,.054,.291,K.OAK,K.WOOD,-1.,5)
		k.drum(head-Y*.267,.063,.051,K.CU,K.METAL,-1.,5)
		k.rod(head-Y*.281,head-Y*(.459+.082*i),.046,NICKEL,K.METAL,.017,5)
