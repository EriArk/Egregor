# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## Shore power follows the very same run of beams as the walking surface.
## No extra draw per lamp or per socket. In long views only the trunk, its
## structural saddles and the outboard edge of a bridge need to survive.
const HOT := Color("d37843")
const FOG := Color("adc4bf")
const LINE := Color("65cbb9")
const BELLY := Color("3c5157")

# In the building frame the fixed plug faces Z. The neck and ninety-degree
# bend stand beside the jamb, well clear of the width used by the crowd.
func branch(socket: Vector3, pigment: Color) -> void:
	var turn_at := socket + Z*.30
	var collar := turn_at+Z*.20
	var box := Vector3(collar.x,-.175,collar.z)
	var run := PackedVector3Array([socket-Z*.028,turn_at,
		turn_at+Vector3(0,-.026,.1),turn_at+Vector3(0,-.10,.173),
		collar-Y*.20,box])
	k.use(K.FRAME)
	pipe(run,.098,HOT,K.ENAMEL,8)
	k.rod(socket,socket+Z*.128,.119,JADE,K.METAL,.129,10)
	k.rod(box-X*.14,Vector3(1.278,-.175,box.z),.116,BELLY,K.METAL,.116,6)
	k.pad(box,Vector3(.535,.536,.556),.103,GASKET,K.METAL)
	k.pad(box+Y*.247,Vector3(.555,.158,.568),.128,IVORY,K.ENAMEL)
	k.drum(box+Y*.41,.141,.194,JADE,K.METAL,.13)
	k.solid(box+Y*.198,Vector3(.515,.524,.506))
	k.use(K.CARVING)
	k.rod(socket+Z*.129,socket+Z*.17,.116,MINT,K.LIT,.115,10)
	k.rod(socket+Z*.17,socket+Z*.235,.12,NICKEL,K.METAL,.111,10)
	k.drum(box+Y*.509,.126,.046,NICKEL,K.METAL)
	for sign_x: float in K.SIDES:
		k.drum(box+Vector3(.19*sign_x,.329,.156),.031,.021,GASKET,K.METAL,-1.,6)
	k.box(box+Vector3(0,.246,.289),Vector3(.224,.091,.018),pigment,K.ENAMEL)
	k.use(K.FRAME)

# The cutaway below the rim is broad enough to read when seen from lower
# streets. The little windows along the walking surface are visible at night.
func trunk(edge: float, length: float, bridge: bool, dock: bool) -> void:
	var side := signf(edge)
	var p := Vector3(edge,-.122,0)
	var trim := TEAL if not dock else JADE
	k.use(K.FRAME)
	k.box(p,Vector3(.182,.24,length),trim,K.ENAMEL)
	k.box(p+Vector3(.019*side,-.119,0),Vector3(.18,.088,length),NICKEL,K.METAL)
	k.box(p+Vector3(.098*side,-.004,0),Vector3(.03,.069,length),HOT if bridge else BRONZE,K.ENAMEL)
	if length < 1.5:
		return
	var sections := ceili(length/(3.96 if bridge else 5.12))
	k.use(K.CARVING)
	for i in sections:
		var at := (i+.5)*length/sections-length*.5
		var site := Vector3(edge-side*.18,.013,at)
		var light := GLOW if dock else MINT
		k.box(site,Vector3(.153,.016,.586),GASKET,K.ENAMEL)
		k.box(site+Y*.009,Vector3(.078,.012,.407),light,K.LIT)
		k.box(p+Vector3(.043*side,-.01,at),Vector3(.184,.251,.137),trim,K.ENAMEL)
	k.use(K.FRAME)

# A pair of hydraulically seated bridge legs. Rotate the sockets back into
# gravity space even where the deck is tilted. Keep the top bearings within
# the projection of the bridge to avoid a hidden lip along a running jump.
func support(half: float, z: float, drop: float, bridge: bool) -> void:
	var sign_x := signf(half)
	var upright := k.frame.basis.transposed()
	var top := Vector3(half,-.281,z)
	var heel := top-upright.y*drop
	if drop < .85:
		k.box((top+heel)*.5,Vector3(.275,drop,.32),BELLY,K.METAL,upright)
		return
	k.box((top+heel)*.5,Vector3(.246,drop,.285),TEAL,K.ENAMEL,upright)
	k.box(heel+upright.y*.246,Vector3(.466,.49,.486),BELLY,K.METAL,upright)
	k.box(heel+upright.y*.49,Vector3(.395,.092,.436),BRONZE,K.METAL,upright)
	var knee := top-upright.y*minf(.96,drop*.56)
	k.box(knee,Vector3(.337,.196,.339),NICKEL,K.METAL,upright)
	k.beam(knee,Vector3(half*.19,-.304,z),.16,.221,IVORY,K.ENAMEL)
	if not bridge:
		return
	var out := Vector3(.133*sign_x,0,.026)
	k.use(K.CARVING)
	k.rod(top+out,heel+out+upright.y*.47,.058,HOT,K.METAL,-1.,6)
	k.box(top-upright.y*.11,Vector3(.421,.213,.395),JADE,K.ENAMEL,upright)
	k.use(K.FRAME)

# A flat, three-part distributor cap rather than a raised object in the
# middle of an intersection. A gasket joins the cap to the wearing surface.
func crossing(p: Vector3, radius: float, dock: bool) -> void:
	var warm := AMBER if dock else MINT
	k.use(K.FRAME)
	k.drum(p-Y*.037,radius+.035,.077,Color("907a65") if dock else Color("8b8982"),K.STONE,radius+.028,16)
	k.drum(p-Y*.015,radius-.132,.047,Color("c8ac89") if dock else Color("c5b79e"),K.TILE,-1.,16)
	k.use(K.CARVING)
	k.hoop(p+Y*.014,Y,radius-.085,.039,.009,BRONZE,K.METAL,16)
	k.drum(p+Y*.011,.411,.01,JADE,K.ENAMEL,-1.,12)
	k.hoop(p+Y*.019,Y,.35,.03,.007,FOG,K.METAL,12)
	for i in 3:
		var a := Basis(Y,TAU*i/3.)
		k.box(p+a*Vector3(0,.019,.202),Vector3(.145,.008,.088),warm,K.LIT,a)
	k.drum(p+Y*.019,.119,.011,IVORY,K.ENAMEL,-1.,6)
	k.use(K.FRAME)

# Paving keeps the full stone wall and its contact. The survey walks the
# rim in order, including each corner once. Discount the buried 23 cm at
# both ends. At the pier only the posts continue below the waterline.
func footing(size: Vector2, depth: float, rise: PackedFloat32Array,
		posts: PackedVector3Array, freeboard: float) -> void:
	k.use(K.FRAME)
	k.box(Y*-.188,Vector3(size.x+.096,.184,size.y+.096),JADE,K.ENAMEL)
	if depth < .62:
		return
	k.box(Y*-.309,Vector3(size.x+.054,.086,size.y+.054),BRONZE,K.METAL)
	for i in posts.size():
		var h := rise[i]
		if h < .46:
			continue
		var p := posts[i]
		var top := p-Y*.31
		var height := h-.26
		k.box(top-Y*(height*.5),Vector3(.328,height,.328),BELLY,K.METAL)
		if h < .96:
			continue
		k.box(top-Y*.129,Vector3(.401,.24,.401),IVORY,K.ENAMEL)
		k.box(p-Y*(h-.245),Vector3(.448,.472,.448),K.ROCK,K.STONE)
		var next := (i+1)%posts.size()
		var exposed := minf(freeboard,minf(h,rise[next])-.23)
		if exposed >= 1.12:
			_skirt(p,posts[next],exposed)

# Broad enamel knees fan out from the posts to carry the deck. Fold the
# lower chine back into the stone. Even the crest stays under the 48 mm lip.
func _skirt(a: Vector3, b: Vector3, exposed: float) -> void:
	var width := a.distance_to(b)
	if width < .9:
		return
	var along := (b-a)/width
	var out := along.cross(Y)
	var drop := minf(1.93,exposed-.39)
	var left := a+along*.15+out*.02-Y*.34
	var right := b-along*.15+out*.02-Y*.34
	var fold := out*.026-Y*(drop-.34)
	var heel := -out*.05-Y*.24
	var flare := along*minf(.51,width*.22)
	var toe := along*.074
	var top_l := left+flare
	var top_r := right-flare
	var low_l := left+fold+toe
	var low_r := right+fold-toe
	k.face(left,left+fold,low_l,top_l,IVORY,K.ENAMEL)
	k.face(top_r,low_r,right+fold,right,IVORY,K.ENAMEL)
	k.face(left+fold,left+fold+heel,right+fold+heel,right+fold,TEAL,K.ENAMEL)
	# One broad intake bank per tall face, centred even on a rotated slab.
	var centre := (a+b)*.5
	if exposed < 2.12 or width < 1.75 or absf(centre.dot(along)) > width*.55:
		k.face(top_l,low_l,low_r,top_r,FOG.lerp(TEAL,.34),K.ENAMEL)
		return
	var tl := top_l.lerp(low_l,.28)
	var tr := top_r.lerp(low_r,.28)
	var bl := top_l.lerp(low_l,.72)
	var br := top_r.lerp(low_r,.72)
	k.face(top_l,tl,tr,top_r,FOG,K.ENAMEL)
	k.face(bl,low_l,low_r,br,JADE,K.ENAMEL)
	_intake(tl,tr,bl,br,out)

# A closed plenum survives the detail cut. Only the two pitched blades
# enter the existing near sheet, with their leading edges below the hood.
func _intake(tl: Vector3, tr: Vector3, bl: Vector3, br: Vector3, out: Vector3) -> void:
	var recess := out*.018
	k.face(tl,tl-recess,tr-recess,tr,JADE,K.ENAMEL)
	k.face(bl-recess,bl,br,br-recess,BRONZE,K.METAL)
	k.face(tl,bl,bl-recess,tl-recess,BELLY,K.METAL)
	k.face(tr-recess,br-recess,br,tr,BELLY,K.METAL)
	k.face(tl-recess,bl-recess,br-recess,tr-recess,GASKET,K.ENAMEL)
	k.use(K.CARVING)
	for t: float in [.19,.56]:
		k.face(tl.lerp(bl,t)-recess,tl.lerp(bl,t+.15),tr.lerp(br,t+.15),
				tr.lerp(br,t)-recess,NICKEL,K.METAL)
	k.use(K.FRAME)

# Recessed lift eyes on the loading side, warm deck slats on the passenger
# side. Panels finish flush with the contact surface.
func apron(size: Vector2, trade: String) -> void:
	var wet := trade == "wharf" or trade == "alder"
	var pigment := TEAL if wet else JADE
	var lamp := GLOW if wet else MINT
	for side: float in K.SIDES:
		var x := side*(size.x*.5-.301)
		k.box(Vector3(x,-.009,0),Vector3(.285,.03,size.y-.21),pigment,K.ENAMEL)
		k.box(Vector3(0,-.011,side*(size.y*.5-.278)),Vector3(size.x-.824,.032,.215),pigment,K.ENAMEL)
		var n := maxi(1,ceili(size.y/3.8))
		k.use(K.CARVING)
		for i in n:
			var p := Vector3(x,.008,((i+.5)/n-.5)*size.y)
			k.box(p,Vector3(.181,.011,.812),GASKET,K.ENAMEL)
			k.box(p+Y*.007,Vector3(.092,.008,.537),lamp,K.LIT)
		k.use(K.FRAME)
	if size.y < 5.:
		return
	for sign_x: float in K.SIDES:
		for sign_z: float in K.SIDES:
			var eye := Vector3(sign_x*(size.x*.5-.78),.005,sign_z*(size.y*.5-.85))
			k.drum(eye,.291,.019,BELLY,K.METAL,-1.,8)
			k.use(K.CARVING)
			k.hoop(eye+Y*.013,Y,.201,.046,.009,NICKEL,K.METAL,8)
			k.box(eye+Y*.014,Vector3(.239,.014,.071),BRONZE,K.METAL)
			k.use(K.FRAME)
