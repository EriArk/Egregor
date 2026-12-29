# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The passenger company owns the pier. The market faces west across an
## uninterrupted square. Its display samples are never collectible stock.
const K = preload("bench.gd")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const HUB := Vector3(-10.502,2.213,48.292)
const BALANCE := 1.058
const COVER := Vector3(-10.824,0,48.508)
const TRAYS := [Vector3(-9.935,.826,45.736),Vector3(-9.935,.826,51.096)]
const BLUE := Color("225578")
const SEA := Color("1b968d")
var k: K
var arm: MeshInstance3D
var pans: Array[MeshInstance3D] = []
var fruit: MeshInstance3D
var cogs: MeshInstance3D
var flask: MeshInstance3D
var receipt: MeshInstance3D
var burgee: MeshInstance3D
var beacon: OmniLight3D

func build(bench: K) -> void:
	k = bench
	_canopy()
	_overseas()
	k.seal()
	_cart()
	_cases()
	_scale()
	k.seal()
	_goods()
	k = null

func _canopy() -> void:
	preload("pressure_dock.gd").new().canopy(k,COVER)
	var fulcrum := Vector3(-6.111,6.683,51.459)
	k.begin_part()
	k.rod(-X*.197,X*.923,.034,K.CU)
	k.face(Vector3(.084,.026,0),Vector3(.862,.026,0),Vector3(1.19,-.184,.062),Vector3(.087,-.113,.056),K.OXIDE,K.CLOTH)
	k.face(Vector3(.087,-.113,.056),Vector3(.896,-.155,.057),Vector3(1.09,-.393,.096),Vector3(.103,-.297,.109),K.SAIL,K.CLOTH)
	burgee = k.part(k.root,"WindPennant",fulcrum,0.,87.)
	# Signed extremes over the entire pivot arc, not just the rest pose.
	k.hulls.append(AABB(fulcrum+Vector3(-.24,-.41,-.656),Vector3(1.49,.47,.91)))
	k.place()

func _overseas() -> void:
	# A worn, three-layer silhouette cut into the fold-down shutters. Lit
	# windows and waterfall chutes suggest the settlements across the water.
	k.place(COVER,PI*.5)
	k.pad(Vector3(0,.264,4.678),Vector3(7.43,.528,.372),.129,K.ROCK,K.STONE)
	k.box(Vector3(0,2.412,4.726),Vector3(7.29,3.919,.175),BLUE,K.ENAMEL)
	k.solid(Vector3(0,2.17,4.716),Vector3(7.418,4.34,.275))
	k.box(Vector3(0,.756,4.548),Vector3(7.48,.114,.616),K.HONEY)
	k.use(K.CARVING)
	k.rod(Vector3(1.641,3.29,4.643),Vector3(1.641,3.29,4.579),.724,K.LEMON,K.ENAMEL,-1.,20)
	for i in 3:
		var p := Vector3(-2.349+2.206*i,2.129+.362*sin(i*2.),4.513-i*.096)
		var width := .83 + .216*i
		var ridge := p-Y*.317
		var tone := K.PATINA if i != 1 else K.JADE
		k.face(p-X*width,p+X*width,ridge+X*.568,ridge-X*.57,tone,K.STONE)
		k.face(ridge-X*.57,ridge+X*.568,p-Y*.754,p-Y*.754,K.TAR,K.STONE)
		k.box(p,Vector3(width*2.,.076,.072),K.APPLE,K.LEAF)
		for j in 4:
			var h := .383+.135*((i+2*j)%3)
			var base := p+X*(j-1.5)*.297
			k.box(base+Y*h*.5,Vector3(.238,h,.115),K.CU if j%2 else K.BONE,K.TILE)
			var top := base+Y*h
			k.face(top-X*.181-Z*.087,top+X*.181-Z*.087,top+Y*.175-Z*.087,top+Y*.175-Z*.087,K.OXIDE,K.ENAMEL)
			k.box(base+Vector3(0,h*.5,-.069),Vector3(.064,.098,.038),K.GLINT,K.LIT)
		for j in 2:
			k.box(p+Vector3(.714+j*.072,-.457+j*.11,-.029),Vector3(.045,.88-.22*j,.058),K.CYAN,K.GLASS)
	for side: float in K.SIDES:
		for i in 3:
			var p := Vector3(side*(.36+i*.225),3.487+.124*i,4.521)
			k.beam(p,p+Vector3(.106,.067,0),.03,.028,K.MILK,K.ENAMEL)
			k.beam(p,p+Vector3(-.092,.075,0),.03,.028,K.MILK,K.ENAMEL)
	k.use(K.FRAME)
	k.place()

func _cart() -> void:
	k.place(Vector3(-7.414,0,51.38),-.22)
	k.box(Y*.553,Vector3(2.048,.174,1.016),K.TAR,K.METAL)
	k.solid(Y*.437,Vector3(2.154,.874,1.37))
	for i in 7:
		k.box(Vector3((i-3)*.286,.683,0),Vector3(.269,.106,.971),K.HONEY if i%2 else K.OAK)
	for i in 2:
		var axle := Vector3((2*i-1)*.673,.334,0)
		k.rod(axle-Z*.624,axle+Z*.624,.061,K.INK)
		for side: float in K.SIDES:
			k.wheel(axle+Z*side*.568,Z,.333,K.OXIDE)
			if i == 1:
				k.rod(axle+Z*side*.356,Vector3(1.058,1.161,side*.356),.051,K.CU)
	k.rod(Vector3(1.058,1.161,-.462),Vector3(1.058,1.161,.462),.072,K.BEAM,K.WOOD)
	# Folded cargo net with brass rings; the cart stays when the hold empties.
	k.use(K.INSIDE)
	for i in 6:
		k.hoop(Vector3(-.272,.76+i*.033,.014),Y,.339-i*.012,.056,.037,K.SAIL,K.CLOTH,10)
	k.use(K.FRAME)
	k.place()

func _cases() -> void:
	for i in TRAYS.size():
		k.place(TRAYS[i],PI*.5)
		k.pad(-Y*.436,Vector3(1.715,.776,1.242),.076,K.JADE if i == 0 else K.OXIDE,K.ENAMEL)
		k.pad(-Y*.061,Vector3(1.859,.122,1.324),.082,K.OAK)
		k.solid(-Y*.326,Vector3(1.858,1.,1.309))
		for s: float in K.SIDES:
			k.box(Vector3(s*.624,-.435,-.639),Vector3(.111,.628,.063),K.GOLD,K.METAL)
			k.box(Vector3(0,.125,s*.471),Vector3(1.49,.218,.081),K.HONEY)
			k.box(Vector3(.709*s,.145,0),Vector3(.091,.279,1.043),K.BEAM)
			k.box(Vector3(0,.293,s*.471),Vector3(1.542,.067,.079),K.HONEY)
		k.box(Vector3(0,-.319,-.642),Vector3(.392,.074,.054),K.TAR,K.METAL)
	k.place()

func _scale() -> void:
	# A true balance. Both pans hang vertically under the ends of the
	# crosshead. The brass poise is locked at the calibration mark.
	k.place(Vector3(HUB.x,0,HUB.z))
	k.pad(Vector3(.393,.171,0),Vector3(1.498,.342,3.372),.136,K.TAR,K.METAL)
	k.pad(Vector3(.393,.411,0),Vector3(1.397,.143,3.269),.137,K.OAK)
	k.solid(Vector3(.383,.624,0),Vector3(1.465,1.248,3.364))
	k.column(Vector3(.653,.472,0),2.497,.275,BLUE)
	k.rod(Vector3(-.203,HUB.y,0),Vector3(.696,HUB.y,0),.121,K.CU)
	k.rod(Vector3(.352,HUB.y,0),Vector3(.294,HUB.y,0),.624,K.TAR,K.ENAMEL,-1.,20)
	k.hoop(Vector3(.272,HUB.y,0),X,.616,.043,.072,K.GOLD,K.METAL,20)
	for i in range(-6,7):
		var angle := Basis(X,i*.148)
		k.box(Vector3(.224,HUB.y,0)+angle.y*.486,Vector3(.044,.097 if i%3 else .166,.031),K.GLINT if i == 0 else K.BONE,K.LIT if i == 0 else K.ENAMEL,angle)
	k.solid(Vector3(.387,1.814,0),Vector3(.981,2.02,.585))
	k.rod(Vector3(-.262,HUB.y,0),Vector3(-.201,HUB.y,0),.154,K.GOLD)
	k.stud(Vector3(-.271,HUB.y,0),-X,.081,K.JADE)
	k.begin_part()
	k.box(Vector3.ZERO,Vector3(.182,.153,2.276),K.CU,K.METAL)
	k.beam(Y*.077,Y*.531,.057,.063,K.CYAN,K.LIT,X)
	for s: float in K.SIDES:
		var eye := Z*BALANCE*s
		k.hoop(eye,X,.124,.042,.212,K.GOLD,K.METAL,10)
		k.beam(eye,Y*.186,.058,.078,BLUE,K.ENAMEL,X)
	k.box(-Z*.528,Vector3(.246,.237,.161),K.OXIDE,K.ENAMEL)
	arm = k.part(k.root,"WeighBeam",HUB,0.,63.)
	for i in 2:
		k.begin_part()
		for j in 3:
			var rim := Basis(Y,TAU*j/3.).x*.362
			k.rod(-Y*.036,rim-Y*1.074,.014,K.PLATE,K.METAL,-1.,5)
		k.drum(-Y*1.158,.239,.142,K.CU,K.METAL,.404,12)
		k.hoop(-Y*1.079,Y,.412,.037,.062,K.GOLD,K.METAL,12)
		if i == 0:
			for j in 3:
				var foot := Vector3(0,-1.09,(j-1)*.195)
				k.drum(foot+Y*(.076+j*.031),.089,.154+j*.062,K.TAR,K.METAL,.068)
				k.hoop(foot+Y*(.172+j*.062),X,.049,.017,.031,K.GOLD,K.METAL,8)
		pans.append(k.part(k.root,"Suspension%d" % i,HUB,0.,63.))
	k.hulls.append(AABB(HUB+Vector3(-.422,-1.42,-1.49),Vector3(.846,1.98,2.98)))
	beacon = OmniLight3D.new()
	beacon.name = "ScalesLantern"
	beacon.position = HUB+Vector3(.095,.525,-.722)
	beacon.omni_range = 4.91
	beacon.light_color = Color("ffd487")
	beacon.light_energy = 1.38
	beacon.shadow_enabled = false
	k.root.add_child(beacon)
	k.rod(beacon.position+Y*.213,beacon.position+Y*.584,.022,K.TAR)
	k.lantern(beacon.position,.178)
	pose(0.,false)

func _goods() -> void:
	k.begin_part()
	for j in 3:
		for i in 5:
			var p := Vector3(.241*(i-2)+.028*sin(i*3+j),.235+.055*cos(i+j),.267*(j-1))
			var tone := K.LEMON if (j+i)%3 else K.RED
			k.drum(p-Y*.066,.09,.186,tone,K.LEAF,.145,7)
			k.drum(p+Y*.162,.145,.098,tone,K.LEAF,.069,7)
			k.box(p+Y*.228,Vector3(.118,.032,.061),K.MOSS,K.LEAF,Basis(Z,.329))
	fruit = k.part(k.root,"Provisions",TRAYS[0],PI*.5,41.)
	k.begin_part()
	for i in 3:
		var p := X*(i-1)*.397
		k.rod(p-Z*.348+Y*.224,p+Z*.223+Y*.224,.177,K.STEEL,K.METAL)
		for s: float in K.SIDES:
			k.hoop(p+Vector3(0,.224,.241*s),Z,.214,.074,.138,K.CU,K.METAL,10)
		k.box(p+Y*.456,Vector3(.118,.083,.41),K.TAR,K.METAL)
	cogs = k.part(k.root,"ReplacementParts",TRAYS[1],PI*.5,44.)
	k.begin_part()
	k.drum(Y*.069,.174,.138,K.JADE,K.ENAMEL)
	k.drum(Y*.242,.149,.247,K.CYAN,K.GLASS,.132,10)
	k.drum(Y*.39,.158,.079,K.GOLD)
	k.drum(Y*.459,.086,.069,K.OXIDE,K.ENAMEL)
	for s: float in K.SIDES:
		k.box(Y*.217+X*s*.141,Vector3(.046,.314,.063),K.MILK,K.ENAMEL)
	flask = k.part(pans[1],"Samples",Vector3(0,-1.085,0),0.,41.)

	# The Alder parcel is the case belonging to the sample on display.
	# A shipment in transit has no place on this handcart.
	k.begin_part()
	k.pad(Y*.196,Vector3(.661,.391,.787),.073,BLUE,K.ENAMEL)
	k.pad(Y*.407,Vector3(.684,.067,.81),.071,K.BONE,K.ENAMEL)
	for s: float in K.SIDES:
		k.box(Z*.233*s+Y*.236,Vector3(.708,.448,.059),K.CU,K.METAL)
	k.hoop(Y*.483,Z,.109,.031,.078,K.GOLD,K.METAL,10)
	k.rod(X*-.356+Y*.236,X*-.381+Y*.236,.09,K.CYAN,K.GLASS)
	var cart := Vector3(-7.414,0,51.38)
	receipt = k.part(k.root,"AlderParcel",cart+Basis(Y,-.22)*Vector3(.51,.736,0),-.22,42.)

func display(available: Vector3i, arrived: bool) -> void:
	fruit.visible = available.x > 0
	cogs.visible = available.y > 0
	flask.visible = available.z > 0
	receipt.visible = arrived and flask.visible

func pose(t: float, nearby: bool) -> void:
	beacon.visible = nearby
	var bias := .056 if is_instance_valid(flask) and flask.visible else -.064
	var angle := bias+.069*sin(t*1.947)+.027*sin(t*3.894)
	arm.rotation.x = angle
	for i in 2:
		pans[i].position = HUB+arm.basis.z*((2*i-1)*BALANCE)
	burgee.rotation.y = .269+.184*sin(1.78*t)+.096*sin(3.109*t)
