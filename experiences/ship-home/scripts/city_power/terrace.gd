# SPDX-License-Identifier: GPL-3.0-or-later
extends "kit.gd"
## A warm public promenade between the services and the water garden.
## The east landing is shared with the street; all our paving has one floor.
const District = preload("../nearshore/district.gd")
const Parks = preload("../city_gardens/parks.gd")
const LOT: Rect2 = District.LOTS.utility[0]
const SAND := Color("c7b292")
const BARK := Color("9f6240")
const SOIL := Color("597446")
const ISLANDS := [
	[Vector3(-76.84,6,-25.044),Vector2(4.814,7.837)],
	[Vector3(-132.56,6,-15.88),Vector2(6.65,5.51)],
	[Vector3(-112.09,6,-43.64),Vector2(7.47,9.06)],
	[Vector3(-96.56,6,-7.90),Vector2(5.512,6.05)],
	[Vector3(-67.249,6,-26.174),Vector2(3.314,7.667)]]
const SOIL_Y := 6.378

func mount(parent: Node3D, layer: int) -> void:
	begin(parent,layer,"walk")
	_promenade()
	_circuits()
	_deck()
	k.seal()
	finish()
	begin(parent,layer,"groves")
	for i in ISLANDS.size():
		_bed(i,ISLANDS[i][0],ISLANDS[i][1])
		k.seal()
	_pond()
	k.seal()
	finish()

func _promenade() -> void:
	var middle := LOT.get_center()
	var at := Vector3(middle.x,LEVEL,middle.y)
	lot(at,LOT.size,Color("938c80"))
	ink(at+Y*.003,LOT.size.x,LOT.size.y,SAND,K.STONE)
	k.use(K.CARVING)
	sett(at+Y*.008,LOT.size,Vector2(4.86,3.02),SAND,false,.032)
	k.use(K.FRAME)
	# Wide uninterrupted route, then a loop through the wind and solar park.
	# Stop the drawing short of the street roundel, retain the floor to X -64.
	k.place(Vector3(-95.647,LEVEL,-16.),PI*.5)
	_alley(5.824,57.028,.017,LINEN)
	k.place(Vector3(-98.115,LEVEL,-33.07),PI*.5)
	_alley(3.438,52.41,.017,FLAG)
	for x: float in [-124.16,-101.74,-72.07]:
		var north := -42.21 if x==-101.74 else -34.668
		var south := -3.127 if x< -80. else -16.
		k.place(Vector3(x,LEVEL,(south+north)*.5))
		_alley(3.052 if x< -110. else 3.51,south-north,.032,Color("c3c7b1"))
	k.place()
	# Straight boardwalks lead out of the loop to a view across the harbour.
	for z: float in [-12.236,-3.414]:
		var p := Vector3(-95.8,LEVEL+.013,z)
		ink(p,56.,2.041,K.OAK,K.WOOD)
		k.use(K.CARVING)
		sett(p+Y*.006,Vector2(56.,1.977),Vector2(.759,1.979),HONEY,false,.025,K.WOOD)
		k.use(K.FRAME)
		for side: float in K.SIDES:
			ink(p+Z*side*.976+Y*.008,56.,.074,BRONZE,K.METAL)
	k.seal()

func _alley(width: float, length: float, h: float, colour: Color) -> void:
	var p := Y*h
	ink(p,width,length,colour.darkened(.108))
	for side: float in K.SIDES:
		var edge := p+Y*.003+X*side*(width-.269)*.5
		ink(edge,.266,length,TEAL,K.ENAMEL)
		ink(edge+Y*.003,.047,length,BRONZE,K.METAL)
		k.use(K.CARVING)
		var count := ceili(length/4.2)
		for j in count:
			var lamp := edge+Y*.006+Z*length*((j+.5)/count-.5)
			ink(lamp,.148,.549,GASKET,K.METAL)
			ink(lamp+Y*.002,.083,.396,MINT,K.LIT)
		k.use(K.FRAME)
	k.use(K.CARVING)
	sett(p+Y*.005,Vector2(width-.54,length),Vector2(1.236,.902),colour,true,.021)
	k.use(K.FRAME)

func _circuits() -> void:
	# Amber from the wind and PV inverters to both banks. Copper from
	# the receiver to heat recovery and cyan on the potable side.
	var h := LEVEL+.044
	for x: float in [-123.,-101.6,-94.94,-85.27]:
		var z := -43.3 if x< -110. else (-46.8 if x< -100. else -27.)
		conduit(Vector3(x,h,z),Vector3(x,h,-30.894),SUN)
	for x: float in [-90.,-82.,-74.]:
		conduit(Vector3(x,h,-49.22),Vector3(x,h,-39.716),SUN)
	conduit(Vector3(-90,h,-44.319),Vector3(-74,h,-44.319),SUN)
	conduit(Vector3(-82,h,-39.72),Vector3(-82,h,-30.894),SUN)
	conduit(Vector3(-123.12,h+.006,-30.894),Vector3(-81.8,h+.006,-30.894),SUN)
	conduit(Vector3(-73.3,h,-38.7),Vector3(-73.3,h,-31.424),COPPER)
	conduit(Vector3(-132,h,-25.82),Vector3(-132,h,-31.424),COPPER)
	conduit(Vector3(-132.194,h+.012,-31.424),Vector3(-73.16,h+.012,-31.424),COPPER)
	conduit(Vector3(-132,h,-24.908),Vector3(-119,h,-24.908),COPPER)
	conduit(Vector3(-119,h,-23.994),Vector3(-119,h,-8.),COLD)
	conduit(Vector3(-119,h,-19.488),Vector3(-127.043,h,-19.488),COLD)
	# Land both cabinets and the counter on the south dispatch line.
	for x: float in [-98.296,-92.,-82.47]:
		conduit(Vector3(x,h,-25.),Vector3(x,h,-19.081),SUN)
	conduit(Vector3(-127.753,h+.007,-19.081),Vector3(-82.36,h+.007,-19.081),SUN)
	for j in 3:
		var x := -128.202+j*.58
		var tone: Color = [COPPER,SUN,COLD][j]
		var z: float = [-24.908,-19.081,-19.488][j]
		conduit(Vector3(x,h+.002,z),Vector3(x,h+.002,-8.375),tone)
	k.seal()

func _deck() -> void:
	var at := Vector3(-68.955,LEVEL,-7.704)
	k.pad(at+Y*.017,Vector3(6.781,.023,7.527),1.177,WALNUT,K.WOOD)
	k.use(K.CARVING)
	for i in 18:
		var len_m := 6.638-.851*maxf(0.,2.35-minf(i,17-i))
		ink(at+Y*.031+Z*(i-8.5)*.409,len_m,.391,K.HONEY if i%2 else HONEY,K.WOOD)
	k.use(K.FRAME)
	for side: float in K.SIDES:
		_seat(at+X*side*1.597-Z*1.562,2.27,side*.173)
	_seat(Vector3(-128.49,LEVEL,-16.227),3.77,PI*.5)
	_seat(Vector3(-93.052,LEVEL,-7.68),3.644,PI*.5)
	_seat(Vector3(-76.96,LEVEL,-20.411),3.492,0.)
	_seat(Vector3(-111.514,LEVEL,-38.113),4.384,0.)

func _seat(p: Vector3, width: float, yaw: float) -> void:
	var axes := Basis(Y,yaw)
	k.box(p+Y*.244,Vector3(width-.32,.442,.604),TEAL,K.ENAMEL,axes)
	k.box(p+Y*.487,Vector3(width,.147,.857),K.HONEY,K.WOOD,axes)
	k.box(p+Y*.733-axes.z*.363,Vector3(width-.109,.481,.133),SEA,K.ENAMEL,axes*Basis(X,-.19))
	k.solid(p+Y*.467,Vector3(width,.934,.87),axes)
	k.use(K.CARVING)
	for side: float in K.SIDES:
		var at := p+axes.x*side*(width*.5-.176)+Y*.368
		k.box(at,Vector3(.091,.737,.713),BRONZE,K.METAL,axes)
		k.box(at+Y*.375,Vector3(.145,.074,.771),WALNUT,K.WOOD,axes)
	k.box(p+Y*.755-axes.z*.263,Vector3(width-.368,.383,.164),LINEN,K.CLOTH,axes*Basis(X,-.19))
	k.use(K.FRAME)

func _bed(i: int, p: Vector3, span: Vector2) -> void:
	var w := span.x
	var d := span.y
	k.pad(p+Y*.153,Vector3(w,.306,d),.971,TEAL,K.ENAMEL)
	k.pad(p+Y*.307,Vector3(w-.127,.093,d-.127),.833,BRONZE,K.METAL)
	k.pad(p+Y*.319,Vector3(w-.392,.118,d-.392),.646,SOIL,K.LEAF)
	k.solid(p+Y*.189,Vector3(w-.127,.378,d-.127))
	var soil := Vector3(p.x,SOIL_Y,p.z)
	var patch := Rect2(p.x-w*.5+.684,p.z+d*.5-2.928,w-1.368,1.968)
	Parks.lawn(root,patch,SOIL_Y)
	if i<4:
		var height: float = [7.613,7.874,8.484,7.18][i]
		var lean: float = [2.314,-1.377,.397,-1.192][i]
		_palm(soil+Vector3(-.448,0,-.933),height,lean)
		if i==1 or i==2:
			_palm(soil+Vector3(1.688,0,-.792),height*.648,lean+2.071)
	for j in 6:
		var turn := .94*j+i*1.748
		var foot := soil+Vector3(cos(turn)*(w*.5-.96),0,sin(turn)*(d*.5-1.02))
		_rosette(foot,.778+.173*((j+i)%3),turn,j%2==0)
	k.use(K.CARVING)
	for side: float in K.SIDES:
		var edge := p+X*side*w*.5
		k.box(edge+Y*.22,Vector3(.043,.077,d-2.161),SOFT,K.LIT)
	k.use(K.FRAME)

func _palm(foot: Vector3, h: float, yaw: float) -> void:
	var axis := Basis(Y,yaw)
	var bias := Vector2(axis.z.x,-axis.z.z)*h*.126
	var head := foot+Y*h+axis.z*h*.126
	form(foot,DECK,[
		[.359,.317,-1.,-.081,BARK,K.WOOD],
		[.261,.263,-1.,h*.172,WALNUT,K.WOOD,bias*.14],
		[.199,.186,-1.,h*.521,BARK,K.WOOD,bias*.83],
		[.165,.159,-1.,h*.803,BRONZE,K.WOOD,bias*1.067],
		[.229,.222,-1.,h*.937,PALM,K.LEAF,bias],
		[.144,.142,-1.,h,LEAF,K.LEAF,bias]],1)
	k.solid(foot+Y*h*.295+axis.z*h*.061,Vector3(.579,.61*h,.633),axis*Basis(X,.204))
	for i in 11:
		var bearing := Basis(Y,yaw+i*2.4)
		var span := h*(.269+.035*(i%4))
		var lift := .684+.341*(i%4)
		var fall := .133*(i%3)+.146
		var dye := Color("237c59").lerp(Color("a4d957"),.11*(i%6))
		var tip := head
		var left := head
		var right := head
		for j in range(1,7):
			var t := j/6.
			var offset := bearing.z*span*t+bearing.x*.277*t*t
			var centre := head+offset+Y*(sin(t*PI*.851)*lift-fall*span*t*t)
			var r := span*.121*sin(t*PI*.958)
			var fold := centre-Y*r*.483-bearing.z*(.099+.181*t)
			var a := fold-bearing.x*r
			var b := fold+bearing.x*r
			if j==1:
				k.face(tip,centre,a,a,dye,K.LEAF)
				k.face(tip,b,centre,centre,LEAF,K.LEAF)
			else:
				k.face(tip,centre,a,left,dye,K.LEAF)
				k.face(tip,right,b,centre,LEAF,K.LEAF)
			k.use(K.INSIDE)
			if j>1 and j<6:
				for side: float in K.SIDES:
					var rib := a if side<0. else b
					var end := rib+bearing.x*side*r*.451+bearing.z*.339-Y*.216
					k.face(tip,rib,end,end,dye,K.LEAF)
			k.use(K.FRAME)
			tip = centre
			left = a
			right = b
	k.use(K.CARVING)
	for i in 4:
		var p := head+Basis(Y,yaw+1.57*i).z*.247-Y*.331
		k.drum(p,.163,.356,HONEY if i%2 else COPPER,K.LEAF,.113,5)
	k.use(K.FRAME)

func _rosette(at: Vector3, size: float, yaw: float, flowering: bool) -> void:
	k.use(K.CARVING)
	for j in 9:
		var axes := Basis(Y,j*2.417+yaw)
		var tip := at+(axes.z*(.489+.133*(j%3))+Y*(.173+.203*(j%4)))*size
		var fold := at.lerp(tip,.583)+Y*.256*size
		var pigment := LEAF if j%2 else LIME
		for side: float in K.SIDES:
			var edge := fold+axes.x*side*.139*size-Y*.075
			k.face(at,fold,edge,edge,PALM if side<0. else LEAF,K.LEAF)
			k.face(fold,tip,edge,edge,pigment,K.LEAF)
	if flowering:
		k.use(K.INSIDE)
		var bloom := at+Y*size*.811
		k.rod(at,bloom,.021,PALM,K.LEAF,.013,4)
		for j in 4:
			var a := Basis(Y,yaw+j*1.637)
			var p := bloom+a.z*.283+Y*(.152+j*.048)
			k.face(bloom-a.x*.081,p,bloom+a.x*.081,bloom+a.x*.081,
					CORAL if j%2 else SUN,K.LEAF)
	k.use(K.FRAME)

func _pond() -> void:
	# A quiet, shallow mirror south of the station, open to the sea. Plant
	# small floating lily pads at the ends and keep the middle reflective.
	var p := Vector3(-82.34,LEVEL,-7.832)
	form(p,DECK,[
		[8.746,2.798,2.489,0.,JADE,K.ENAMEL],
		[8.96,3.062,2.916,.217,SEA,K.ENAMEL],
		[8.88,3.012,2.811,.412,WALNUT,K.WOOD],
		[8.46,2.676,2.501,.435,TEAL,K.ENAMEL],
		[8.341,2.541,2.419,.249,SKY,K.GLASS]],4)
	k.solid(p+Y*.213,Vector3(14.612,.426,5.873))
	for side: float in K.SIDES:
		var end := p+X*side*6.612
		k.solid(end+Y*.213,Vector3(4.427,.427,4.516))
		_rosette(end+Y*.271,.923,side*1.083,true)
		k.use(K.CARVING)
		for j in 9:
			var axes := Basis(Y,j*2.412)
			var at := end+axes.z*(.819+j*.138)+Y*(.254+.002*j)
			var r := .411-.054*(j%4)
			for n in 7:
				var a := at+(axes*Basis(Y,n*PI*.25)).z*r
				var b := at+(axes*Basis(Y,(n+1)*PI*.25)).z*r
				k.face(at,a,b,b,LEAF if n%2 else LIME,K.LEAF)
		k.use(K.FRAME)
	k.use(K.INSIDE)
	for j in 7:
		var ripple := p+Vector3(sin(j*2.418)*2.871,.261,.573*j-1.716)
		mark(ripple,-X*(.663+.231*(j%3)),Z*.024,COLD,K.GLASS)
	k.use(K.FRAME)
