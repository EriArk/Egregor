# SPDX-License-Identifier: GPL-3.0-or-later
extends "botany.gd"
## A trade's cut flowers return on its doorstep, around the corner in a
## shared strip and in the longer terrace beds. Facing points to the road.
const Survey = preload("survey.gd")
const SOIL := Color("624239")
const SHALE := Color("655659")
const CHALK := Color("ebc18b")
const JADE := Color("1e6667")
const STONE := [Color("b88d71"),Color("ac7f61"),Color("cc9e76"),Color("b99279")]

func _init(bench: K) -> void:
	super(bench)

static func _basis(face: Vector2) -> Basis:
	var front := Survey.point(face.normalized(),0.)
	return Basis(UP.cross(front),UP,front)

static func _area(p: Vector2, face: Vector2, size: Vector2) -> Rect2:
	var axis := face.normalized().abs()
	return Survey.footprint(p,Vector2(axis.y,axis.x)*size.x + axis*size.y)

# Short single-span lantern. It shares both the stone's body and the opaque
# house finish, including the lit glass. No separate lamp or shadow atlas.
func _lantern(at: Vector3) -> void:
	k.use(K.FRAME)
	k.drum(at+UP*.078,.146,.185,JADE,K.ENAMEL,.095,6)
	k.drum(at+UP*.381,.073,.463,K.BEAM,K.WOOD,.062,6)
	k.drum(at+UP*.615,.101,.11,K.GOLD,K.METAL,.176,6)
	k.drum(at+UP*.809,.147,.307,Color("ffcf6a"),K.LIT,.181,6)
	k.drum(at+UP*.987,.231,.069,JADE,K.ENAMEL,.209,6)
	k.drum(at+UP*1.075,.207,.119,K.CU,K.METAL,.047,6)
	k.solid(at+UP*.555,Vector3(.213,1.11,.213))
	k.use(K.CARVING)
	for i in 3:
		var d := ray(i*TAU/3.)
		k.rod(at+d*.139+UP*.636,at+d*.185+UP*.981,.016,K.BEAM,K.METAL,-1.,4)
	k.drum(at+UP*1.157,.059,.084,K.GOLD,K.METAL,.018,5)
	k.drum(at+UP*.515,.084,.074,K.CU,K.METAL,-1.,6)

# The ground may fall away across the bed. One sealed contact under the
# whole cap prevents catching feet on the relief between individual stones.
func _wall(width: float, depth: float, height: float, basin: bool) -> void:
	var half := Vector3(width*.5,0.,depth*.5)
	k.use(K.FRAME)
	k.pad(-UP*(height*.5+.079),Vector3(width-.10,height-.118,depth-.10),.119,SHALE,K.STONE)
	k.solid(UP*(.048-height)*.5,Vector3(width,height+.048,depth))
	k.pad(-UP*.097,Vector3(width,.128,depth),.142,CHALK,K.STONE)
	k.pad(-UP*.016,Vector3(width-.25,.052,depth-.25),.083,
		Color("308a91") if basin else SOIL,K.GLASS if basin else K.STONE)
	for side: float in K.SIDES:
		k.box(Z*side*(half.z-.074),Vector3(width-.25,.097,.131),CHALK,K.STONE)
		k.box(X*side*(half.x-.074),Vector3(.131,.097,depth-.25),CHALK,K.STONE)
	k.use(K.CARVING)
	var tiers := maxi(1,ceili((height-.16)/.39))
	var course := (height-.16)/tiers
	for level in tiers:
		var n := ceili(width/.95)+level%2
		var step := (width-.33)/n
		var y := -.16-(level+.5)*course
		for side: float in K.SIDES:
			for j in n:
				var center := Vector3((j+.5-n*.5)*step,y,side*(half.z-.047))
				k.box(center,Vector3(step-.019,course-.016,.046),STONE[(j+level*3)%4],K.STONE)
			k.box(Vector3(side*(half.x-.047),y,0),Vector3(.046,course-.016,depth-.34),
				STONE[(level+1)%4],K.STONE)
	for sign_x: float in K.SIDES:
		var c := Vector3(sign_x*(half.x-.27),.011,0.)
		k.box(c,Vector3(.079,.087,depth+.024),K.CU,K.METAL)
		for sign_z: float in K.SIDES:
			k.box(c+Z*sign_z*(half.z-.076)+UP*.024,Vector3(.148,.038,.127),JADE,K.ENAMEL)

func _lilies(width: float, depth: float) -> void:
	# Ripple bands, lily notches and rushes are geometry above a shallow
	# glazed pan. There is no cut in the terrain and no separate water plane.
	k.use(K.CARVING)
	var ripple := Vector3(-width*.23,.02,0.)
	for r: float in [.153,.262]:
		k.hoop(ripple,UP,r,.012,.008,Color("80dad4"),K.GLASS,12)
	for i in 5:
		var p := Vector3(width*(.012+.078*i),.022+.002*i,depth*(.13 if i%2 else -.085))
		var size := .174+.041*sin(2.6*i)
		for j in 8:
			var a := j*TAU/9.+i*1.1
			var b := a+TAU/9.
			var rim := p+ray(b)*size
			k.face(p,rim,p+ray(a)*size,p+ray(a)*size,FERN if j%2 else SAGE,K.LEAF)
		if i==1 or i==4:
			head(p+UP*.022,Vector3(.15,.947,.31).normalized(),.161,"magic",i,i==1)
	for j in 3:
		var p := Vector3(-width*.35+j*.186,.012,-depth*.271)
		fan(p,.392,FERN,1.71*j)
		spike(p,.46+.063*j,1.11*j,STRAW)

func _rows(width: float, depth: float, role: String, lamp: bool) -> void:
	var colours: Array = SPECIES[role]
	var span := width-(1.05 if lamp else .79)
	var n := maxi(2,floori(span/.42)+1)
	for i in n:
		var x := span*(float(i)/(n-1)-.5)+(.12 if lamp else 0.)
		var p := Vector3(x,.007,depth*(.103 if i%2 else -.03))
		var turn := i*2.4 + width*.31
		k.use(K.CARVING)
		fan(p,.307+.056*sin(turn),colours[3],turn,8)
		flower(p,.78+.24*cos(i*1.78),role,turn,i%3==1)
		k.use(K.INSIDE)
		if i%2 == 0:
			spike(Vector3(x+.103,.006,-depth*.235),.76+.083*cos(turn),turn,colours[1])
		else:
			fan(Vector3(x,.005,-depth*.183),.29,SAGE,turn,6)
		grass(Vector3(x,.004,depth*.211),.18,turn,false)

func terrace(p: Vector2, face: Vector2, size: Vector2, role: String, lamp: bool, basin := false) -> bool:
	var area := _area(p,face,size+Vector2.ONE*.05)
	if not k.begin(area,true):
		return false
	var grade := k.survey.levels(area)
	if not grade.is_finite() or grade.x < -.58 or grade.y-grade.x > .79:
		return false
	var height := grade.y+.302
	k.frame = Transform3D(_basis(face),Survey.point(p,height))
	_wall(size.x,size.y,height-grade.x+.18,basin)
	if lamp:
		_lantern(Vector3(-size.x*.5+.239,.031,-size.y*.5+.136))
	if basin:
		_lilies(size.x,size.y)
	else:
		_rows(size.x,size.y,role,lamp)
	return k.finish_plot("pool" if basin else "wall",role,.44)

# Bring the existing outer bud of the house's wooden window box into flower.
# Local anchors are the five stems in nearshore_arch/walls.gd::_box_garden.
func sill(house: Transform3D, role: String, sign_x: float, middle: float) -> bool:
	var bottom := .69 if role == "cafe" else .97
	var stem := 4 if sign_x > 0. else 0
	var tip := Vector3(sign_x*middle+(stem-2)*.21+(stem%3-1)*.128,
		bottom+.178+.05*(stem%3),4.529)
	var at := house*tip
	var face := Survey.xz(house.basis.z)
	if not k.begin(_area(Survey.xz(at),face,Vector2(.378,.30)),false,true):
		return false
	k.frame = Transform3D(house.basis,at)
	k.use(K.INSIDE)
	# The shutter swings across the outermost bud. Lead the new stem
	# inwards, from inside the soil, keeping the outer leaf below the hinge.
	var soil := Vector3(.128*(1-stem%3),-.198-.05*(stem%3),-.071)
	var bend := Vector3((middle+.311)*sign_x-tip.x,.117,.061)
	k.rod(soil,bend,.018,STEM,K.LEAF,.011,4)
	head(bend,Vector3(.24*sign_x,.599,.764).normalized(),.141,role,.53*sign_x,false)
	leaf(soil.lerp(bend,.25),X*.123*sign_x+Z*.083+UP*.069,.063,FERN)
	leaf(soil.lerp(bend,.54),-X*.115*sign_x+Z*.096+UP*.046,.048,SAGE)
	var lip := Vector3((middle+.37)*sign_x-tip.x,soil.y+.017,.095)
	k.rod(soil,lip,.015,STEM,K.LEAF,.012,4)
	for j in 3:
		var end := lip+Vector3(.023*sign_x,-.082,.009)
		k.rod(lip,end,.011,STEM,K.LEAF,.008,4)
		leaf(lip,Vector3(.097*sign_x*(1. if j%2 else -1.),-.058,.044),.049,FERN.lerp(SAGE,.24*j))
		lip = end
	return k.finish_plot("sill",role)

# Each root follows the walk surface independently. No level float beneath
# a flower and no collision for grass, flexible stems or a low shrub.
func border(p: Vector2, face: Vector2, role: String, length: float, drift := false) -> bool:
	var area := _area(p,face,Vector2(length,.79 if drift else .97))
	if not k.begin(area,false):
		return false
	var grade := k.survey.levels(area)
	if not grade.is_finite() or grade.x < -.63 or grade.y-grade.x > .65:
		return false
	var basis := _basis(face)
	var phase := p.x*.35+p.y*.73
	var n := 8 if drift else 5
	var colours: Array = SPECIES[role]
	for i in n:
		var t := float(i)/(n-1)
		var turn := phase+i*2.4
		var offset := Vector3((length-.52)*(t-.5),0.,.137*cos(turn))
		var q := p+Survey.xz(basis*offset)
		var y := k.survey.floor_at(q)
		k.frame = Transform3D(basis,Survey.point(q,y-.026))
		var scale := .56+.39*sin(PI*t)+.051*cos(turn)
		if drift:
			k.use(K.INSIDE)
			grass(Vector3.ZERO,.327*scale,turn,i%3==0)
			if i==2 or i==4:
				spike(Vector3.ZERO,.49*scale,turn,colours[1])
		else:
			k.use(K.CARVING)
			fan(Vector3.ZERO,.295*scale,colours[3],turn,6)
			if i%2 == 0:
				flower(Vector3.ZERO,scale,role,turn,i==4)
			else:
				spike(Vector3.ZERO,.63*scale,turn,colours[1])
			k.use(K.INSIDE)
			grass(Vector3.ZERO,.223*scale,turn)
	return k.finish_plot("grass" if drift else "flowers",role,.31 if drift else .46)
