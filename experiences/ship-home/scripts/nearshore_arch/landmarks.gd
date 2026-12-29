# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## Upper accommodation, public galleries and the original dry dock. Seal
## narrow high parts independently of the pressure deck below them.
const Plant = preload("machinery.gd")

func build(kit: K) -> void:
	k = kit
	k.use(K.FRAME)
	match k.kind:
		"reception": _welcome()
		"dorm": _bunks()
		"cafe": _galley()
		"archive": _drum()
		"council": _lookout()
		_: Plant.new().build(kit)
	k.place()
	k.use(K.FRAME)
	k.seal()

# Open halves of an arrival lamp. Their hinges and rams are on the same
# cradle as the lens. Face the corner between the two street approaches.
func _welcome() -> void:
	k.place(Vector3(.55,5.236,.49),PI*.24)
	form(Vector3.ZERO,DECK,[
		[2.636,2.085,-1.,0.,GASKET,K.METAL],
		[2.54,2.052,-1.,.163,k.paint,K.ENAMEL],
		[2.335,1.904,-1.,.286,BRONZE,K.METAL],
		[2.087,1.784,-1.,.344,LENS,K.GLASS],
		[1.919,1.591,-1.,.733,LENS,K.GLASS],
		[1.72,1.441,-1.,.844,IVORY,K.ENAMEL],
		[1.612,1.336,-1.,.958,IVORY,K.ENAMEL],
		[1.203,1.058,-1.,1.056,TEAL,K.ENAMEL]],5)
	k.solid(Y*.474,Vector3(3.899,.996,3.043))
	for i in 10:
		var a := TAU*i/10.
		var foot := Vector3(2.061*sin(a),.318,1.774*cos(a))
		var end := Vector3(1.689*sin(a),.877,1.409*cos(a))
		k.rod(foot,end,.059,NICKEL,K.METAL,-1.,5)
	turn(Y*1.023,DECK,[
		[1.04,0.,GASKET,K.METAL],[1.07,.128,k.accent,K.ENAMEL],
		[.975,.209,k.light,K.LIT],[.85,.657,AMBER,K.LIT],
		[.682,.824,TEAL,K.ENAMEL],[.694,.895,IVORY,K.ENAMEL],
		[.517,.983,IVORY,K.ENAMEL],[.249,1.024,BRONZE,K.METAL]])
	k.solid(Y*1.543,Vector3(1.576,1.037,1.576))
	for side: float in K.SIDES:
		var pin := Vector3(side*1.978,.271,0.)
		var hinge := Basis(Z,-side*.493)
		form(pin,hinge*DECK,[
			[.191,1.009,.178,0.,JADE,K.ENAMEL],
			[.319,1.411,.301,.364,k.paint,K.ENAMEL],
			[.276,1.406,.26,1.06,k.paint,K.ENAMEL],
			[.139,.983,.128,1.768,k.accent,K.ENAMEL],
			[.101,.884,.09,1.858,PEARL,K.ENAMEL]])
		k.solid(pin+hinge.y*.91,Vector3(.483,1.854,2.415),hinge)
		k.rod(pin-Z*1.282,pin+Z*1.282,.172,BRONZE)
		for edge: float in K.SIDES:
			var a := Vector3(side*1.538,.207,edge*1.269)
			var b := pin+hinge.y*.956+Z*edge*1.251
			k.rod(a,b,.064,NICKEL)
			k.rod(a,a.lerp(b,.604),.112,TEAL,K.ENAMEL)
			k.rod(b-Z*.102,b+Z*.102,.13,K.GOLD)

# Independent long sleeping pods. The observation end of each opens onto
# a drying gallery. The outer lip carries folded linen and the clothes line.
func _bunks() -> void:
	for side: float in K.SIDES:
		var left := side<0.
		var z := .192 if left else -.21
		var h := 2.774 if left else 2.238
		k.place(Vector3(side*2.182,4.598,z))
		var trim := k.paint if left else TEAL
		form(Vector3.ZERO,DECK,[
			[1.832,3.828,.912,0.,JADE,K.ENAMEL],
			[2.041,4.067,1.082,.327,trim,K.ENAMEL],
			[2.102,4.128,1.154,.57,trim,K.ENAMEL],
			[2.084,4.097,1.176,.692,BRONZE,K.METAL],
			[2.024,4.018,1.126,.744,LENS,K.GLASS],
			[2.001,3.983,1.119,h-.8,SOFT if left else GLOW,K.LIT],
			[1.992,3.967,1.131,h-.641,GASKET,K.METAL],
			[2.074,4.049,1.217,h-.584,IVORY,K.ENAMEL],
			[2.048,4.018,1.251,h-.493,IVORY,K.ENAMEL],
			[1.812,3.73,1.274,h-.279,IVORY,K.ENAMEL],
			[1.251,3.386,1.23,h-.082,trim,K.ENAMEL],
			[.827,3.131,.806,h,trim,K.ENAMEL]],4)
		k.solid(Y*(h*.5),Vector3(3.894,h,7.827))
		for j in range(-2,3):
			var stirrup := Vector3(2.014*side,.662,j*1.277)
			k.rod(stirrup,stirrup+Y*(h-1.201),.083,WALNUT,K.WOOD,-1.,6)
			if j%2 == 0:
				k.use(K.CARVING)
				k.box(stirrup+Vector3(.058*side,.401,.376),
						Vector3(.128,.573,.447),k.accent if left else K.BONE,K.CLOTH)
				k.use(K.FRAME)
		for edge: float in K.SIDES:
			var post := Vector3(edge*.854,.636,4.)
			k.rod(post,post+Y*(h-1.19),.064,BRONZE)
		_gallery(side,z,trim)
		k.seal()

func _gallery(side: float, offset: float, trim: Color) -> void:
	var at := Vector3(0,.217,4.383-offset*.5)
	plate(at,Vector3(3.586,1.308,.354),.528,trim,K.ENAMEL,DECK)
	var lip := at+Vector3(0,.391,.54)
	plate(lip,Vector3(3.216,.498,.166),.154,WALNUT,K.WOOD)
	k.solid(at+Y*.228,Vector3(3.371,.785,1.183))
	for edge: float in K.SIDES:
		var end := lip+X*edge*1.527
		k.rod(end-Y*.281,end+Y*.737,.043,K.CU)
		k.rod(end+Y*.712,end+Y*.802,.069,GLOW,K.LIT)
		k.rod(end+Y*.172,end+Vector3(edge*.193,.172,-1.648),.056,K.GOLD)
	k.rod(lip+Vector3(-1.527,.68,0),lip+Vector3(1.527,.68,0),.023,JADE)
	k.use(K.CARVING)
	for i in 3:
		var peg := lip+Vector3((i-1)*.732,.679,.011)
		var hem := peg+Vector3(side*.042,-.616+.064*i,.096)
		var dye: Color = [LINEN,k.accent,K.LAGOON][i] if side<0. else [k.paint,LINEN,K.MOSS][i]
		k.beam(peg,hem,.527,.038,dye,K.CLOTH)
		k.box(hem,Vector3(.531,.062,.039),K.BONE,K.CLOTH)
		if (i==1)==(side<0.):
			k.box(peg-Y*.137,Vector3(.717,.216,.042),dye,K.CLOTH)
	k.use(K.FRAME)

func _galley() -> void:
	# Serving ledges on the gallery side. Leave the two front gardens and
	# the entire traffic band free. The return lips turn into the wall.
	k.place(Vector3(4.08,0,0),PI*.5)
	for side: float in K.SIDES:
		var p := Vector3(side*2.969,.707,.496)
		plate(p,Vector3(1.487,1.051,.147),.359,WALNUT,K.WOOD,DECK)
		k.solid(p,Vector3(1.463,.158,1.008))
		for end: float in K.SIDES:
			var foot := p+Vector3(end*.489,-.336,-.318)
			k.beam(foot,foot+Vector3(0,.292,.557),.116,.126,BRONZE,K.METAL,X)
		k.box(p+Z*.994*.5,Vector3(.898,.068,.083),k.accent,K.ENAMEL)
	k.seal()
	# The oven axis matches Rooms exactly. A smaller extraction bell serves
	# the pots. Air passes between the separated caps and the rolled lips.
	k.place(Vector3(-.527,5.095,-3.271))
	for i in 2:
		var p := X*(-1.34 if i==0 else 1.189)
		var r := .94 if i==0 else .762
		var h := 2.312 if i==0 else 1.677
		turn(p,DECK,[
			[r,0.,JADE,K.ENAMEL],[r,.196,BRONZE,K.METAL],
			[r*.98,.305,BRONZE,K.METAL],[r*.752,.574,k.paint,K.ENAMEL],
			[r*.637,h-.727,k.paint,K.ENAMEL],[r*.636,h-.401,GASKET,K.METAL],
			[r*.854,h-.285,BRONZE,K.METAL],[r*.898,h-.173,BRONZE,K.METAL],
			[r*.78,h-.108,GASKET,K.METAL],[r*.61,h-.157,GASKET,K.ENAMEL],
			[r*.467,h-.536,AMBER,K.LIT]],4)
		for j in 4:
			var leg := Z.rotated(Y,j*PI*.5)*r*.823
			k.rod(p+leg+Y*(h-.364),p+leg+Y*(h+.29),.062,NICKEL)
		turn(p+Y*h,DECK,[
			[r*1.053,.173,TEAL,K.ENAMEL],[r*1.076,.269,k.accent,K.ENAMEL],
			[r*.947,.387,k.paint,K.ENAMEL],[r*.623,.506,k.paint,K.ENAMEL],
			[r*.293,.58,BRONZE,K.METAL]],4)
		k.solid(p+Y*(h+.46)*.5,Vector3(r*1.52,h+.54,r*1.52))
	pipe(PackedVector3Array([Vector3(-1.319,.64,.376),Vector3(-.949,.791,.376),
			Vector3(-.814,.922,.376),Vector3(-.631,.981,.376),
			Vector3(.543,.981,.376),Vector3(.712,.863,.376),Vector3(1.21,.703,.376)]),
			.112,BRONZE)
	k.seal()
	# A broad glazed bread warmer follows the slope towards the terrace.
	k.place(Vector3(.024,4.662,.89))
	form(Vector3.ZERO,DECK,[
		[3.572,2.298,1.831,0.,JADE,K.ENAMEL],
		[3.663,2.354,2.021,.209,BRONZE,K.METAL],
		[3.626,2.292,2.066,.291,LENS,K.GLASS],
		[3.421,2.175,-1.,.442,LENS,K.GLASS],
		[2.703,1.717,-1.,.768,GLOW,K.LIT],
		[2.494,1.58,-1.,.812,IVORY,K.ENAMEL],
		[2.047,1.26,-1.,.931,IVORY,K.ENAMEL]],5)
	k.solid(Y*.422,Vector3(5.818,.862,3.452))
	for side: float in K.SIDES:
		pipe(PackedVector3Array([Vector3(side*3.579,.212,0),Vector3(side*3.436,.491,0),
				Vector3(side*2.716,.79,0),Vector3(side*2.035,.946,0),
				Vector3(side*1.85,.898,0)]),.069,K.GOLD)

# The oldest hull section lies athwart the dock in two timber saddles.
# Thick bearing rims and indexing wheels on the exposed ends. Half of the
# bronze casing has been replaced by a newer piece of cream enamel.
func _drum() -> void:
	k.place(Vector3(0,5.956,-.171))
	form(Vector3.ZERO,ACROSS,[
		[2.198,1.269,-1.,-4.11,BRONZE,K.METAL],
		[2.366,1.396,-1.,-4.001,k.paint,K.ENAMEL],
		[2.533,1.57,-1.,-3.698,k.paint,K.ENAMEL],
		[2.672,1.685,-1.,-2.754,IVORY,K.ENAMEL],
		[2.762,1.731,-1.,-.438,GASKET,K.METAL],
		[2.762,1.731,-1.,-.366,k.paint,K.ENAMEL],
		[2.672,1.685,-1.,2.754,BRONZE,K.METAL],
		[2.533,1.57,-1.,3.698,k.paint,K.ENAMEL],
		[2.366,1.396,-1.,4.001,BRONZE,K.METAL],
		[2.198,1.269,-1.,4.11,BRONZE,K.METAL]],6)
	k.solid(Y*.183,Vector3(7.964,2.746,4.167))
	for side: float in K.SIDES:
		var end := X*side*4.042
		var axis := ACROSS if side>0. else Basis(Z,Y,-X)
		turn(end,axis,[
			[1.264,0.,GASKET,K.METAL],[1.255,.226,WALNUT,K.WOOD],
			[1.119,.288,BRONZE,K.METAL],[.932,.286,JADE,K.ENAMEL],
			[.856,.213,GASKET,K.METAL],[.514,.213,AMBER,K.LIT],
			[.471,.296,K.GOLD,K.METAL],[.356,.411,k.paint,K.ENAMEL]],4)
		for j in 6:
			var ray := Y.rotated(X,j*TAU/6.)
			k.rod(end+axis.z*.267+ray*.352,end+axis.z*.267+ray*.963,.072,BRONZE)
		var support := X*side*2.63
		form(support,ACROSS,[
			[2.612,1.667,-1.,-.293,JADE,K.ENAMEL],
			[2.923,1.877,-1.,-.249,WALNUT,K.WOOD],
			[2.944,1.898,-1.,-.137,K.GOLD,K.METAL],
			[2.944,1.898,-1.,-.051,WALNUT,K.WOOD],
			[2.924,1.879,-1.,.254,JADE,K.ENAMEL],
			[2.603,1.643,-1.,.286,GASKET,K.METAL]],5,RIM)
		for edge: float in K.SIDES:
			var base := support+Vector3(0,-1.117,edge*3.231)
			var tip := support+Vector3(0,-.389,edge*2.752)
			k.beam(base,tip,.386,.491,BRONZE,K.METAL,X)
			k.rod(tip-X*.32,tip+X*.32,.168,TEAL,K.ENAMEL)
		k.solid(support+Y*.279,Vector3(.538,3.162,3.688))

func _lookout() -> void:
	# A curved window belt and the inset lip above it use the Wayfarer
	# canopy's change of slope. The gold meridians converge on its hub.
	k.place(Vector3(0,5.268,.499))
	form(Vector3.ZERO,DECK,[
		[3.538,3.103,-1.,0.,JADE,K.ENAMEL],
		[3.556,3.106,-1.,.146,NICKEL,K.METAL],
		[3.472,3.024,-1.,.224,GASKET,K.METAL],
		[3.381,2.936,-1.,.271,LENS,K.GLASS],
		[3.203,2.772,-1.,.817,LENS,K.GLASS],
		[2.951,2.54,-1.,1.181,GLOW,K.LIT],
		[2.843,2.428,-1.,1.288,GASKET,K.METAL],
		[2.544,2.156,-1.,1.526,k.accent,K.METAL],
		[2.612,2.193,-1.,1.611,k.paint,K.ENAMEL],
		[2.476,2.037,-1.,1.733,k.paint,K.ENAMEL],
		[1.999,1.662,-1.,1.922,IVORY,K.ENAMEL],
		[1.311,1.062,-1.,2.044,IVORY,K.ENAMEL]],7)
	for j in 12:
		var a := TAU*j/12.
		var dir := Vector3(sin(a),0.,cos(a))
		pipe(PackedVector3Array([dir*Vector3(3.473,0,3.014)+Y*.215,
				dir*Vector3(3.222,0,2.791)+Y*.814,dir*Vector3(2.974,0,2.581)+Y*1.174,
				dir*Vector3(2.528,0,2.142)+Y*1.557]),.069,BRONZE)
	k.solid(Y*.891,Vector3(5.598,1.827,4.86))
	k.seal()
	var globe := Y*2.973
	k.drum(Y*2.102,.817,.257,TEAL,K.ENAMEL,.624,16)
	k.rod(Y*2.107,globe+Y*1.212,.073,K.GOLD)
	k.hoop(globe,Y,1.31,.114,.074,BRONZE,K.METAL,24)
	k.hoop(globe,Z,.995,.106,.124,k.accent,K.METAL,24)
	var tilt := Vector3(.862,.318,.196).normalized()
	k.hoop(globe,tilt,1.153,.091,.096,TEAL,K.ENAMEL,24)
	# Shared axle through both meridians, where their planes intersect.
	var spindle := Z.cross(tilt).normalized()
	k.rod(globe-spindle*1.189,globe+spindle*1.189,.051,BRONZE)
	k.rod(globe-X*1.292,globe+X*1.292,.046,BRONZE)
	k.drum(globe,.274,.432,SOFT,K.LIT,.362,12)
	k.drum(globe+Y*1.22,.127,.172,AMBER,K.LIT,.051)
	k.solid(globe,Vector3(1.956,2.08,1.822))
