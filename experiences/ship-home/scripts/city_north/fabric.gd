# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## The same stations drive the pressing and the contacts. A street, porch,
## arch or ramp is never closed across its opening by a common bounds box.
const Household = preload("../nearshore_arch/household.gd")
const SOIL := Color("3d6049")
const MALACHITE := Color("207463")
const LIME := Color("b4d665")
const CORAL := Color("ef7352")
const PLUM := Color("783f56")
const LAKE := Color("2d8284")
const ICE := Color("aeeddf")
var home := Household.new()

func start(kit: K) -> void:
	k = kit
	home.k = k
	k.use(K.FRAME)
	k.place()

func contact(points: PackedVector3Array) -> void:
	var shell := ConvexPolygonShape3D.new()
	shell.points = points
	var shape := CollisionShape3D.new()
	shape.transform = k.frame
	shape.shape = shell
	k.body.add_child(shape)

func casting(p: Vector3, rows: Array, cuts := 2) -> void:
	# Keep the rings while lofting. The original section, cap and stitching
	# methods avoid both a second sampling pass and a second contour model.
	var rings: Array[Course] = []
	var points := PackedVector3Array()
	for row: Array in rows:
		var ring := _section(p,DECK,row,cuts,false)
		rings.append(ring)
		points.append_array(ring.points)
	for i: int in [0,rows.size()-1]:
		var row: Array = rows[i]
		var centre := Vector3.ZERO
		for at: Vector3 in rings[i].points:
			centre += at-p
		_cap(rings[i],p+centre/rings[i].points.size(),Y,row[4],row[5],i>0)
	_skin(rings,rows,true,true,4)
	contact(points)

# Overlapping woody joints need no hidden end caps. One shared pressing
# per stem with a real taper into the leaf crown.
func stem(a: Vector3, b: Vector3, r: float, tip: float, colour: Color, sides := 3) -> void:
	var axes := K.span(a,b)
	var last := axes.y
	for j in range(1,sides+1):
		var angle := TAU*j/sides
		var ray := axes.y*cos(angle)+axes.z*sin(angle)
		k.face(a+last*r,a+ray*r,b+ray*tip,b+last*tip,colour,K.WOOD)
		last = ray

func bud(p: Vector3, colour: Color, finish: int) -> void:
	var last := X*.101
	for j in range(1,5):
		var ray := X.rotated(Y,j*PI*.5)*.101
		k.face(p+last,p+ray,p+Y*.074,p+Y*.074,colour,finish)
		k.face(p+ray,p+last,p-Y*.151,p-Y*.151,colour,finish)
		last = ray

# A centre fold catches the sky on the underside as well. Broadleaf
# whorls grow out of the joint where each branch terminates.
func frond(p: Vector3, ray: Vector3, length: float, rise: float, width: float,
		curve: float, dye: Color) -> void:
	var wing := Y.cross(ray)*width
	var tip := p+ray*length+Y*rise
	var spine := p.lerp(tip,.49)+Y*curve
	var rib := spine-Y*width*.42
	k.face(p,spine,rib+wing,rib+wing,dye,K.LEAF)
	k.face(spine,tip,rib+wing,rib+wing,dye.lightened(.09),K.LEAF)
	k.face(p,rib-wing,spine,spine,dye.darkened(.15),K.LEAF)
	k.face(spine,rib-wing,tip,tip,dye,K.LEAF)

func spray(p: Vector3, size: float, angle: float, dye: Color, count := 7) -> void:
	for j in count:
		var ray := X.rotated(Y,angle+TAU*j/count)
		var f := float((j*7+3)%5)/5.
		frond(p,ray,size*(.73+f*.34),size*(.04+f*.7),size*.29,size*.27,
				dye.lerp(LIME,.41*f))

# A canopy of overlapping cups. The pale buds hang below the leaf line so
# that the crown has a different reading from the veranda and from the air.
func tree(p: Vector3, height: float, yaw: float, bloom: Color) -> void:
	preload("../city_gardens/botany_street.gd").tree(k,p,height,yaw,bloom)
	# The lower trunk is inside the raised bed. Keep a real camera stop
	# beyond its rim height without making the leaves into an invisible wall.
	k.solid(p+Y*height*.29,Vector3(height*.13,height*.58,height*.13))

func cushion_bed(p: Vector3, half: Vector2, dye: Color, light: Color) -> void:
	k.use(K.FRAME)
	var a := half.x
	var b := half.y
	casting(p,[
		[a-.18,b-.18,.52,0.,JADE,K.ENAMEL],
		[a,b,.7,.28,dye,K.TILE],
		[a,b,.7,.43,BRONZE,K.METAL],
		[a-.12,b-.12,.58,.49,SOIL,K.LEAF]],1)
	k.use(K.CARVING)
	for side: float in K.SIDES:
		k.box(p+Vector3(0,.34,side*b),Vector3(a,.041,.026),light,K.LIT)
	k.use(K.FRAME)

# The repeated Wayfarer light sits between a base shoe and its rain cowl.
func bollard(p: Vector3, h: float, colour: Color) -> void:
	k.use(K.FRAME)
	turn(p,DECK,[
		[.263,0.,JADE,K.METAL],[.175,.32,TEAL,K.ENAMEL],
		[.184,h-.46,colour,K.LIT],[.197,h-.095,IVORY,K.ENAMEL],
		[.24,h-.072,IVORY,K.ENAMEL],[.131,h,PEARL,K.ENAMEL]],0)
	k.solid(p+Y*h*.5,Vector3(.33,h,.33))

func mat(p: Vector3, width: float, depth: float, colour: Color, finish := K.TILE) -> void:
	var a := X*width*.5
	var b := Z*depth*.5
	k.face(p-a+b,p+a+b,p+a-b,p-a-b,colour,finish)
