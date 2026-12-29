# SPDX-License-Identifier: GPL-3.0-or-later
extends "sculpt.gd"
## Seven related palettes, seven independent body plans. The coarse cuts
## keep the leading and trailing contours, tails and silhouette landmarks.
const COLOURS := {
	"orchard": ["391d37","892d39","ed6137","ffbe58","ffefd0"],
	"autumn": ["231732","6e2936","f5822a","ffda55","fffadc"],
	"reed": ["0f2940","145875","35b6b1","9defe0","ffd651"],
	"steppe": ["211833","293268","385a9c","72cbde","ffc651"],
	"prism": ["230e4c","4e36a0","497edb","65f4f0","ff80aa"],
	"ember": ["251529","672034","b73724","ff8142","ffe389"],
	"fen": ["262250","4646a3","6581d2","55efda","f8b5f4"]
}

func _init(id: String, distant: bool) -> void:
	super(distant,COLOURS[id])
	match id:
		"orchard": _dormouse()
		"autumn": _swallowtail()
		"reed": _darner()
		"steppe": _horn()
		"prism": _sailfish()
		"ember": _bat()
		"fen": _bell()

func _dormouse() -> void:
	oval(Vector3(0.,.01,.02),Vector3(.192,.149,.403),dark,.0,10,MILK)
	oval(Vector3(0.,.076,-.298),Vector3(.203,.187,.203),dye,.0,10,MILK)
	part = FORE
	wing([Vector4(.064,-.26,.064,.30),Vector4(.33,-.34,.24,.39),
			Vector4(.62,-.40,.37,.46),Vector4(.78,-.39,.50,.27),
			Vector4(.92,-.32,.70,.16),Vector4(.96,-.28,.88,.07),
			Vector4(1.,-.17,.98,-.06)],
			[ink,bright,dye,dye,dark,bright,dark,ink],.039)
	for h: float in SIDES:
		oval(Vector3(.95*h,.045,-.204),Vector3(.06,.046,.095),dark,.0,6)
		if small: continue
		oval(Vector3(.384*h,.0,.421),Vector3(.061,.043,.085),ink,.0,6,Color.TRANSPARENT,Basis(Vector3.UP,h*.35),1.)
		for j in 3:
			oval(Vector3(h*(.93+.034*j),.052,-.276+.029*j),Vector3(.023,.027,.061),MILK,.0,5)
	part = BODY
	eyes(.126,.096,-.428,.056,bright)
	for h: float in SIDES:
		var tilt := Basis(Vector3.BACK,-h*.45)
		oval(Vector3(h*.151,.216,-.239),Vector3(.088,.118,.052),dark,.0,7,Color.TRANSPARENT,tilt)
		if small: continue
		oval(Vector3(h*.166,.244,-.275),Vector3(.051,.073,.024),PINK,.0,6,Color.TRANSPARENT,tilt)
		oval(Vector3(h*.088,.03,-.44),Vector3(.072,.062,.055),MILK,.0,7)
		spine([Vector3(.089*h,.189,-.4),Vector3(.129*h,.18,-.362),Vector3(.18*h,.13,-.324)],
				[.006,.019,.0],[MILK],.0,4)
	if not small:
		oval(Vector3(.0,.064,-.505),Vector3(.047,.03,.026),ink,.0,6)
	# A brush tail curled over the back, with a dab of cream on its tip.
	part = TAIL
	spine([Vector3(0.,0.,.27),Vector3(0.,.028,.45),Vector3(0.,.096,.68),Vector3(.02,.191,.85),
			Vector3(.031,.315,.89),Vector3(.035,.408,.83),Vector3(.05,.434,.68),Vector3(.078,.388,.57)],
			[.04,.077,.146,.17,.149,.116,.08,0.],[dark,dye,dark,dye,dye,bright,MILK],.0,8)

func _swallowtail() -> void:
	oval(Vector3(0.,0.,.128),Vector3(.064,.063,.31),ink)
	oval(Vector3(0.,.026,-.13),Vector3(.113,.104,.17),dark,.0,8,bright)
	oval(Vector3(0.,.062,-.28),Vector3(.095,.089,.09),ink)
	eyes(.069,.067,-.322,.046,BRASS)
	part = FORE
	wing([Vector4(.064,-.208,.064,.022),Vector4(.284,-.397,.20,.052),
			Vector4(.545,-.56,.34,.06),Vector4(.736,-.63,.50,.087),
			Vector4(.91,-.62,.63,.04),Vector4(.978,-.56,.76,.048),
			Vector4(1.,-.456,.87,-.06),Vector4(.991,-.374,.945,-.154),
			Vector4(.982,-.31,.975,-.268)],
			[ink,dark,dye,bright,ink,bright,ink,ink],.08,
			Vector4(.689,-.332,.112,.14),true,.55)
	part = AFT
	wing([Vector4(.064,.0,.064,.29),Vector4(.276,.031,.17,.483),
			Vector4(.494,.05,.282,.57),Vector4(.59,.035,.39,.525),
			Vector4(.695,.02,.46,.593),Vector4(.787,.036,.538,.524),
			Vector4(.847,.008,.632,.677),Vector4(.88,.019,.678,.505),
			Vector4(.916,.031,.83,.30),Vector4(.924,.12,.91,.234)],
			[dark,dye,dye,bright,ink,bright,ink,dark],-.027,
			Vector4(.485,.356,.1,.097),true,.38)
	# Forked hind pennants are attached to the moving hindwing.
	for h: float in SIDES:
		panel(Vector3(h*.60,0.,.54),Vector3(h*.659,0.,.547),Vector3(h*.67,-.04,.836),
				Vector3(h*.644,-.044,.927),ink,Vector4.ONE,.0,dye)
	part = FEELER
	for h: float in SIDES:
		spine([Vector3(h*.037,.09,-.326),Vector3(h*.088,.164,-.444),Vector3(h*.18,.202,-.51),
				Vector3(h*.191,.216,-.539)],[.012,.009,.024,.0],[ink,ink,bright],.08,4)

func _darner() -> void:
	oval(Vector3(0.,0.,-.023),Vector3(.113,.112,.228),dark,.0,9,BRASS)
	oval(Vector3(0.,.059,-.261),Vector3(.162,.117,.13),ink)
	eyes(.105,.081,-.307,.099,bright)
	if not small:
		for z: float in [-.105,-.016,.068]:
			oval(Vector3(.0,.079,z),Vector3(.102,.047,.023),rim,.26,6)
		for h: float in SIDES:
			for j in 3:
				spine([Vector3(h*.05,-.048,-.138+.059*j),Vector3(h*.13,-.126,-.035+.09*j),
						Vector3(h*.049,-.19,-.132+.103*j)],[.014,.012,.0],[dark,ink],.0,4)
	part = TAIL
	var path := []
	var widths := []
	for i in 13:
		path.append(Vector3(.0,.036*sin(i*.41),.088+.086*i))
		widths.append(.043-.0017*i+.017*sin(1.57*i))
	spine(path,widths,[bright,dark,dye,ink],.17,6)
	for h: float in SIDES:
		spine([path[-2],path[-1],path[-1]+Vector3(.054*h,.035,.106)],[.027,.029,.0],[rim,ink],.12,4,1.,.91,1.)
	# Narrow forewings sweep forwards. The broader hindwings carry most
	# of the load and reverse before the front pair in a hovering stroke.
	part = FORE
	wing([Vector4(.064,-.131,.064,-.04),Vector4(.241,-.22,.23,-.074),
			Vector4(.422,-.30,.40,-.105),Vector4(.59,-.365,.566,-.154),
			Vector4(.781,-.389,.75,-.186),Vector4(.93,-.365,.89,-.224),
			Vector4(1.,-.317,.985,-.275)],
			[ink,rim,dye,bright,dark,bright,dye,dark],.052,Vector4.ZERO,true,.42)
	part = AFT
	wing([Vector4(.064,.018,.064,.14),Vector4(.263,.053,.204,.306),
			Vector4(.44,.11,.37,.398),Vector4(.59,.156,.552,.459),
			Vector4(.74,.231,.713,.493),Vector4(.885,.326,.84,.468),
			Vector4(.958,.391,.945,.43)],
			[ink,dye,dye,bright,dark,rim,dye,ink],-.045,Vector4.ZERO,true,.65)

func _horn() -> void:
	# A blue desert browser with a white throat, swept horns and a forked
	# pennant. The sail tapers into one long finger on each side.
	oval(Vector3(0.,.022,.06),Vector3(.141,.145,.472),dark,.0,10,MILK)
	oval(Vector3(0.,.065,-.304),Vector3(.177,.151,.212),dye,.0,9,MILK)
	oval(Vector3(0.,.018,-.496),Vector3(.106,.072,.11),ink)
	eyes(.118,.104,-.407,.044,rim)
	for h: float in SIDES:
		spine([Vector3(h*.083,.14,-.319),Vector3(h*.17,.267,-.27),Vector3(h*.217,.31,-.102),
				Vector3(h*.191,.262,.055),Vector3(h*.128,.265,.188)],
				[.069,.049,.035,.026,0.],[rim,bright,rim,MILK],.11,6,.73)
		if small: continue
		oval(Vector3(h*.114,-.06,.356),Vector3(.051,.059,.178),ink,.0,6,
				Color.TRANSPARENT,Basis(Vector3.RIGHT,.34))
		for j in 3:
			spine([Vector3(h*.121,.038,-.34+.094*j),Vector3(h*.159,-.027,-.214+.09*j),
					Vector3(h*.162,-.12,-.127+.091*j)],[.026,.04,.0],[bright,rim],.0,4,.49)
	part = FORE
	wing([Vector4(.064,-.227,.064,.22),Vector4(.26,-.253,.235,.354),
			Vector4(.412,-.251,.39,.214),Vector4(.608,-.206,.51,.336),
			Vector4(.778,-.136,.647,.239),Vector4(.904,-.02,.73,.347),
			Vector4(.96,.157,.82,.307),Vector4(1.,.38,.905,.426),Vector4(.975,.63,.958,.666)],
			[ink,rim,dye,dark,bright,rim,dye,ink],.129,
			Vector4(.571,.052,.151,.078),false,.07)
	part = TAIL
	for h: float in SIDES:
		spine([Vector3(0.,0.,.334),Vector3(h*.072,.014,.544),Vector3(h*.11,.022,.737),
				Vector3(h*.182,.114,.955),Vector3(h*.231,.132,1.12),Vector3(h*.296,.145,1.258)],
				[.056,.027,.019,.032,.073,.0],[dark,rim,bright,dye,rim],.21,5,.32)

func _sailfish() -> void:
	oval(Vector3(0.,0.,-.047),Vector3(.18,.212,.549),dye,.0,11,SKY)
	oval(Vector3(0.,.03,-.444),Vector3(.146,.157,.181),dark,.0,9,bright)
	eyes(.102,.051,-.53,.059,rim)
	# A glassy dorsal comb rises above the pectoral fins. Its triangulated
	# facets are visible from the side when the animal banks past a cliff.
	for j in 5:
		var a := -.379+.134*j
		var b := a+.14
		var h := .48-.036*j
		panel(Vector3(.0,.102,a),Vector3(.0,.102,b),Vector3(.0,h-.06,b+.129),
				Vector3(.0,h,a+.13),dye if j%2 else dark,Vector4.ZERO,.39,rim)
	for h: float in SIDES:
		if small: continue
		for j in 6:
			var p := Vector3(h*(.181-.009*(j-2)*(j-2)*.45),.017+.033*cos(j*1.5),-.243+j*.11)
			oval(p,Vector3(.016,.032,.019),bright,.67,5)
	part = FORE
	wing([Vector4(.064,-.221,.064,.161),Vector4(.309,-.218,.26,.232),
			Vector4(.437,-.199,.414,.448),Vector4(.588,-.147,.52,.301),
			Vector4(.724,-.125,.698,.568),Vector4(.88,-.053,.807,.318),
			Vector4(.953,.064,.913,.468),Vector4(1.,.23,.98,.36)],
			[ink,rim,dye,bright,dye,rim,dark,ink],.078,Vector4.ZERO,true,.77)
	part = AFT
	wing([Vector4(.064,.25,.064,.38),Vector4(.194,.332,.142,.57),Vector4(.315,.438,.22,.742),
			Vector4(.363,.69,.314,.852)],[dark,rim,dye,bright,dark,bright,dye,ink],-.45)
	part = TAIL
	spine([Vector3(0.,0.,.166),Vector3(0.,.0,.428),Vector3(0.,.034,.65),
			Vector3(0.,.071,.824)],[.121,.086,.039,.034],[dye,dark,bright],.0,7,1.35,.0,.56)
	for h: float in SIDES:
		panel(Vector3(0.,h*.037,.656),Vector3(0.,0.,.797),Vector3(0.,h*.187,.97),
				Vector3(0.,h*.329,1.073),dark,Vector4(.4,.58,.78,1.),.44,rim)
		spine([Vector3(.09*h,-.054,-.54),Vector3(h*.185,-.16,-.658),
				Vector3(h*.257,-.181,-.712),Vector3(h*.293,-.107,-.731)],
				[.014,.011,.009,.0],[bright,rim,rim],.71,4,.95,.0,.25)

func _bat() -> void:
	oval(Vector3(.0,.011,.052),Vector3(.151,.125,.359),ink,.0,9,dark)
	oval(Vector3(.0,.05,-.21),Vector3(.173,.161,.184),dark,.0,9,dye)
	eyes(.101,.063,-.337,.049,BRASS)
	oval(Vector3(.0,-.002,-.385),Vector3(.081,.051,.041),ink,.0,6)
	for h: float in SIDES:
		spine([Vector3(h*.079,.103,-.22),Vector3(h*.133,.232,-.173),
				Vector3(h*.194,.369,-.15),Vector3(h*.235,.452,-.111)],
				[.066,.089,.046,.0],[ink,dark,dye],.0,6,.53)
		if small: continue
		panel(Vector3(h*.086,.155,-.246),Vector3(h*.137,.17,-.225),Vector3(h*.19,.327,-.186),
				Vector3(h*.15,.269,-.219),dye,Vector4.ZERO,.19,bright)
		for j in 4:
			oval(Vector3(h*.135,-.017,.041+.063*j),Vector3(.016,.062-.009*j,.013),bright,.54,5)
	part = FORE
	wing([Vector4(.064,-.152,.064,.361),Vector4(.19,-.218,.196,.54),
			Vector4(.348,-.298,.32,.301),Vector4(.476,-.403,.43,.213),
			Vector4(.57,-.446,.583,.377),Vector4(.642,-.436,.664,.158),
			Vector4(.794,-.328,.731,.106),Vector4(.861,-.241,.802,.194),
			Vector4(.898,-.18,.874,.032),Vector4(.963,-.049,.955,.042),
			Vector4(1.,.147,.983,.116)],
			[ink,bright,dark,dye,dark,bright,dye,ink],.055,Vector4.ZERO,true,.74)
	for h: float in SIDES:
		spine([Vector3(h*.521,.019,-.398),Vector3(h*.552,.107,-.491),Vector3(h*.534,.128,-.527)],
				[.028,.015,.0],[dye,rim],.12,4,.95,0.,.01)
	part = TAIL
	panel(Vector3(-.137,.0,.222),Vector3(.137,.0,.222),Vector3(.028,.05,.492),
			Vector3(0.,.04,.601),ink,Vector4(.0,.0,.67,1.),.28,bright)

func _bell() -> void:
	# An inverted bell with an ember under the rim and five streaming arms.
	part = BELL
	oval(Vector3(0.,.123,-.09),Vector3(.346,.341,.325),dye,.08,12,dark)
	oval(Vector3(0.,-.093,-.082),Vector3(.414,.117,.398),dark,.0,11,bright)
	oval(Vector3(0.,-.168,-.081),Vector3(.279,.191,.28),bright,.57,10,rim)
	if not small:
		for j in 14:
			var a := j*TAU/14.
			oval(Vector3(.389*sin(a),-.117,-.082+.378*cos(a)),Vector3(.033,.05,.033),
					rim if j%2 else SKY,.85,6)
		for j in 8:
			var a := (j+.5)*TAU/8.
			spine([Vector3(0.,.45,-.09),Vector3(.177*sin(a),.41,-.09+.177*cos(a)),
					Vector3(.319*sin(a),.258,-.09+.319*cos(a)),Vector3(.339*sin(a),.04,-.09+.339*cos(a))],
					[.018,.026,.014,.008],[bright,rim,bright],.29,4)
	part = BODY
	eyes(.156,.051,-.37,.072,SKY)
	part = FORE
	wing([Vector4(.194,-.24,.194,.044),Vector4(.41,-.348,.371,.168),
			Vector4(.578,-.412,.487,.321),Vector4(.749,-.406,.647,.368),
			Vector4(.879,-.284,.82,.371),Vector4(.943,-.188,.943,.285),
			Vector4(1.,.012,.996,.164)],
			[dark,bright,dye,dye,dark,bright,dye,ink],.157,
			Vector4(.666,-.069,.116,.144),false,.73)
	part = TAIL
	for j in range(-2,3):
		var x := j*.099
		var w := 1.-.144*absf(j)
		var reach := 1.-.09*absf(j)
		spine([Vector3(x,-.175,-.061),Vector3(x*1.17,-.293,.18),Vector3(x*1.49,-.387,.377),
				Vector3(x*1.47,-.432,.659*reach),Vector3(x*1.72,-.405,.977*reach),
				Vector3(x*1.74,-.371,1.104*reach),Vector3(x*1.73,-.397,1.198*reach)],
				[.041,.051*w,.032*w,.021,.016,.044*w,.0],[dye,bright,dye,dark,rim,SKY],.43,5)
