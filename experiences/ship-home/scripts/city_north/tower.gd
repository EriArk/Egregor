# SPDX-License-Identifier: GPL-3.0-or-later
extends "fabric.gd"
## Swept pressure decks. The dark equator, cellular cabins and rolled
## shoulder come from the Wayfarer; each stack has its own load line.
const Foyer = preload("foyer.gd")
const Crown = preload("crown.gd")
const PITCH := 2.94
const WINDOWS := [Color("ffcd88"),Color("d08449"),Color("ffe1ab"),Color("b56335"),
		Color("5d928d"),Color("ffbc6a"),Color("3b7883"),Color("784a37")]
var number: int

func build(kit: K, width: float, depth: float, decks: int) -> void:
	start(kit)
	Foyer.new().build(k,width,depth)
	number = Foyer.KEYS[k.kind]
	var top := Vector3.ZERO
	var span := Vector2.ZERO
	var riser := PackedVector3Array()
	for i in decks:
		var t := float(i)/(decks-1)
		var deck := _sweep(t)
		span = Vector2(width*deck.z,depth*deck.w)
		var foot := Vector3(deck.x,Foyer.BASE+PITCH*i,deck.y)
		_storey(foot,span.x,span.y,i)
		var socket := foot+Vector3(-span.x+.03,1.71,-.98)
		if i == 0:
			riser.append(socket-Y*1.31)
		riser.append(socket)
		top = foot+Y*PITCH
		if i%3 == 2:
			k.seal()
	k.seal()
	if k.kind in ["reef","lantern","rain"]:
		k.use(K.FRAME)
		pipe(riser,.26,k.paint,K.ENAMEL,6)
		k.use(K.CARVING)
		for j in range(1,riser.size()):
			k.drum(riser[j],.31,.19,BRONZE,K.METAL,-1.,8)
		k.use(K.FRAME)
		k.seal()
	Crown.new().build(k,top,span,number)
	k.seal()

# X, Z setbacks and independent beam/run ratios. The entrance hall stays
# aligned with the street even where the last residential deck is eccentric.
func _sweep(t: float) -> Vector4:
	match k.kind:
		"shell":
			return Vector4(-.53*t,-1.35*t,1.08-.24*t*t,1.03-.32*t)
		"kite":
			return Vector4(.88*t,1.89*t,1.-.23*t,.94-.16*t*t)
		"reef":
			return Vector4(-1.91*t,-.83*sin(PI*t),1.+.07*sin(t*TAU)-.28*t,
					1.+.08*sin(PI*t)-.19*t*t)
		"lantern":
			return Vector4(.79*sin(PI*t),-.78*t,.94-.2*sin(PI*t)+.055*t,
					1.-.17*sin(PI*t)-.08*t)
		_:
			return Vector4(1.05*t*t,.89*sin(t*PI),1.-.24*t*t,.94+.12*sin(t*PI)-.28*t*t)

func _storey(p: Vector3, a: float, b: float, floor_index: int) -> void:
	var r := minf(a,b)*(.31 if k.kind in ["kite","reef"] else .46)
	var stripe := (floor_index+number)%3
	var skin := k.paint if stripe == 0 else (PEARL if stripe == 1 else IVORY)
	var accent := k.accent if stripe == 2 else BRONZE
	# The negative overlap joins neighbouring caps without coincident faces.
	casting(p,[
		[a-.41,b-.38,r-.18,-.04,JADE,K.ENAMEL],
		[a+.28,b+.27,r+.28,.36,skin,K.ENAMEL],
		[a+.17,b+.15,r+.15,.77,accent,K.METAL],
		[a,b,r,.9,LENS,K.GLASS],
		[a,b,r,2.52,skin,K.ENAMEL],
		[a+.06,b+.07,r+.06,2.66,skin,K.ENAMEL],
		[a-.27,b-.28,r-.16,PITCH,IVORY,K.ENAMEL]],2)
	for face in 4:
		var yaw := PI*.5*face
		var wall := (b if face%2 == 0 else a)
		var flat := (a if face%2 == 0 else b)-r
		k.place(p+Z.rotated(Y,yaw)*wall,yaw)
		_windows(flat,floor_index,face)
		if face == (2 if stripe == 1 else 0) and (floor_index+number)%2 == 0:
			_veranda(minf(3.65,flat+.12),floor_index)
	k.place()

func _windows(flat: float, level: int, aspect: int) -> void:
	# Real setbacks and covers around an opaque glass skin. Unequal groups
	# of lit rooms, drawn curtains and a few cool unlit bays on every side.
	var seed_value := 13*number+7*level+aspect*17
	var panes := 3 if flat>3.79 else 2
	var pitch := flat*1.92/panes
	for i in panes:
		var id := (seed_value+i*(3+level%2)+level*aspect)%WINDOWS.size()
		var p := Vector3(pitch*(i-.5*(panes-1)),1.71,.022)
		var half := (pitch-.24)*.5
		var q := X*half
		var h := Y*(.53 if id%3 else .62)
		var light := id not in [4,6,7]
		var dye: Color = WINDOWS[id]
		var finish := K.LIT if light else K.GLASS
		k.face(p-q-h,p+q-h,p+q+h,p-q+h,dye,finish)
		k.use(K.CARVING)
		var middle := p+X*half*(.37 if id%2 else -.28)+Z*.013
		k.face(middle-X*.041-h,middle+X*.041-h,middle+X*.041+h,middle-X*.041+h,JADE,K.METAL)
		if light and id%2 == 0:
			var start_at := p-q+Z*.027
			var edge := start_at+X*half*.59
			k.face(start_at-h,edge-h-X*.17,edge+h,start_at+h,PLUM if id==2 else k.plaster,K.CLOTH)
		if id in [0,3,5]:
			var sill := p-h+Z*.035
			var l := sill-q*.83
			var u := l+Y*(.24 if id == 0 else .155)
			k.face(l,l+X*half,u+X*half,u,WALNUT,K.WOOD)
			spray(l+X*half*.37+Y*.17,.33,float(seed_value),MALACHITE,5)
		k.use(K.FRAME)

func _veranda(a: float, level: int) -> void:
	# The sill, open rail and planters remain separate in profile.
	var p := Vector3(0,.73,.51)
	casting(p,[
		[a-.13,.73,.41,-.24,k.paint,K.ENAMEL],
		[a,.89,.53,-.08,IVORY,K.ENAMEL],
		[a,.89,.53,.038,K.HONEY,K.WOOD]],1)
	for side: float in K.SIDES:
		var post := p+Vector3(side*(a-.35),.47,.76)
		k.box(post,Vector3(.117,.94,.122),JADE,K.ENAMEL)
	var rail := p+Vector3(0,.922,.76)
	k.box(rail,Vector3(2.*a-.49,.111,.134),BRONZE,K.METAL)
	k.solid(rail-Y*.43,Vector3(2.*a-.49,.967,.14))
	k.use(K.CARVING)
	for side: float in K.SIDES:
		var end := rail+X*side*(a-.3)
		k.beam(end,end-Z*.81,.108,.102,BRONZE,K.METAL)
	var herbs := p+Vector3(.41*a,.17,.38)
	k.box(herbs,Vector3(.65*a,.28,.47),k.paint,K.TILE)
	for j in 3:
		var spot := herbs+X*((j-1)*a*.214)+Y*.12
		spray(spot,.47,j+number,K.MOSS if j != 1 else LIME,6)
	if level%3 != 0:
		var left := rail-X*(a*.77)+Z*.086
		# Linen folded over the rail with a contrasting hem.
		k.face(left,left-Y*.63,left+X*.85-Y*.72,left+X*.85,PLUM if level%2 else k.accent,K.CLOTH)
		var hem := left-Y*.53+Z*.018
		k.face(hem,hem-Y*.054,hem+X*.85-Y*.144,hem+X*.85-Y*.09,IVORY,K.CLOTH)
	k.use(K.FRAME)
