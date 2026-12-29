# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore/concourse.gd"
## Full-size construction kit. The wall lies in XY, doors look along Z.
## An assembly can move as one mesh, retaining its own distance cut-offs.
const COLORSET := ["1a6b74", "e2a667", "efdec7", "f9cc86", .35]
const SHADOW := Color("212f37")
const PAINT := Color("d87242")
const SAND := Color("d3baa2")
const PATINA := Color("538a85")
const TURQUOISE := Color("1c8185")
const SIGNAL := Color("f45737")
const COOL := Color("b8f6f4")
const FROST := Color("719ca2")

var hulls: Array[AABB] = []

func begin(key: String, p: Vector3, mask: int, axes := Basis.IDENTITY) -> void:
	k = K.new(key,Transform3D(axes,p),mask,COLORSET)

func end(parent: Node3D, flight := true) -> Node3D:
	var assembly := k.install(parent)
	if flight:
		hulls.append_array(assembly.hulls)
	k = null
	return assembly.root

func door(p: Vector3, half: float, h: float, corner: float, depth: float,
		rim: float, tone: Color, lit := false) -> void:
	var l := depth*.5
	var inner := maxf(.22,corner-rim*.71)
	var lip := minf(.23,depth*.22)
	var near := minf(rim*.22,.215)
	form(p,Basis.IDENTITY,[
		[half,h,corner,-l, tone,K.ENAMEL],
		[half,h,corner,l-lip, tone,K.ENAMEL],
		[half-near,h-near,corner-near,l, tone,K.ENAMEL],
		[half-rim+near,h-rim+near,inner+near,l, BRONZE,K.METAL],
		[half-rim,h-rim,inner,l-lip, MINT if lit else SHADOW,K.LIT if lit else K.METAL],
		[half-rim,h-rim,inner,l-lip-.083, STEEL,K.METAL],
		[half-rim,h-rim,inner,-l, JADE,K.ENAMEL]],4,HATCH)

# A double insulated continuous clerestory. Keep the broad dark band at
# horizon distance. Only the near mesh carries sills and lighting inside.
func glazing(p: Vector3, w: float, h: float, count: int, side := Basis.IDENTITY,
		warm := true) -> void:
	var u := side.x
	var v := side.z
	var face := p+v*.121
	k.box(p,Vector3(w+.14,h+.13,.232),GASKET,K.METAL,side)
	k.box(face,Vector3(w,h,.063),LENS if warm else FROST,K.GLASS,side)
	k.box(p+Y*h*.54,Vector3(w+.36,.176,.59),SAND if warm else TEAL,K.ENAMEL,side)
	k.box(p-Y*h*.56,Vector3(w+.08,.147,.394),TEAL,K.ENAMEL,side)
	var stride := w/count
	for i in count+1:
		var at := face+u*(stride*i-w*.5)
		k.box(at,Vector3(.145,h+.047,.236),JADE,K.ENAMEL,side)
		if i < count and (i*5+count)%7 > 1:
			k.box(at+u*stride*.5+Y*h*.316+v*.039,Vector3(stride*.73,.108,.034),
				GLOW if warm else COOL,K.LIT,side)
	k.use(K.CARVING)
	k.box(face+v*.073-Y*h*.23,Vector3(w,.051,.073),NICKEL,K.METAL,side)
	for i in count:
		if i%4 != 3:
			continue
		var at := face+u*(stride*(i+.5)-w*.5)+v*.095
		for j in 3:
			k.box(at+Y*(.366-j*.106)*h,Vector3(stride-.14,.084,.191),TEAL,K.ENAMEL,side)
	k.use(K.FRAME)

# A dock lamp with a load-bearing lower neck, flags on the windward
# side, two coloured optical elements and an independent bonding cable.
func fin(p: Vector3, height: float, pigment := SIGNAL) -> void:
	var head := p+Y*height
	k.drum(p+Y*.42,.518,.84,JADE,K.ENAMEL,.341)
	k.rod(p+Y*.8,head,.132,STEEL,K.METAL,.062,6)
	k.box(p+Y*height*.61,Vector3(.258,height*.29,.299),IVORY,K.ENAMEL)
	k.drum(head-Y*.117,.244,.421,pigment,K.LIT,.195)
	k.drum(head+Y*.145,.154,.13,GASKET,K.METAL)
	k.box(head-Vector3(.15,1.08,0),Vector3(1.53,.145,.171),JADE,K.METAL)
	k.box(head-Vector3(.759,.963,0),Vector3(.271,.114,.205),MINT,K.LIT)
	k.use(K.CARVING)
	k.rod(p+Y*.72+Z*.31,head+Z*.149-Y*.785,.033,BRONZE,K.METAL,-1.,5)
	k.use(K.FRAME)
	k.seal()

func cap(p: Vector3, r: float, paint := TEAL) -> void:
	turn(p,DECK,[[r,.0,SHADOW,K.METAL],[r,.25,paint,K.ENAMEL],
		[r*.91,.37,paint,K.ENAMEL],[r*.74,.37,BRONZE,K.METAL],
		[r*.67,.29,GASKET,K.METAL],[r*.56,.29,FROST,K.GLASS]],4)
	k.use(K.CARVING)
	for j in range(-2,3):
		var dz := r*j*.192
		k.box(p+Z*dz+Y*.324,Vector3(2.*sqrt(.333*r*r-dz*dz),.082,.106),NICKEL,K.METAL)
	k.use(K.FRAME)

func pier(p: Vector3, width: float, h: float, depth: float, tone := IVORY) -> void:
	k.box(p+Y*h*.5,Vector3(width,h,depth),JADE,K.ENAMEL)
	k.box(p+Y*.67,Vector3(width+.33,1.36,depth+.2),SHADOW,K.METAL)
	k.box(p+Y*1.41,Vector3(width+.35,.24,depth+.24),PAINT,K.ENAMEL)
	k.box(p+Y*(.5*h+.78)+Z*(depth*.5+.04),Vector3(.71*width,h-2.5,.31),tone,K.ENAMEL)
	k.box(p+Y*(h-.5),Vector3(width+.3,1.,depth+.36),TEAL,K.ENAMEL)
	k.solid(p+Y*h*.5,Vector3(width+.216,h,depth+.295))
	k.use(K.CARVING)
	for sx: float in K.SIDES:
		k.box(p+Vector3(sx*.414*width,.5*h,depth*.5),Vector3(.078,.71*h,.184),BRONZE,K.METAL)
		k.box(p+Vector3(sx*.31*width,2.15,depth*.5+.202),Vector3(.089,.76,.03),SOFT,K.LIT)
	k.use(K.FRAME)
	k.seal()

# Raised service markings are actual stencils. They remain sharp without
# extra bitmap atlases and are readable from pedestrian and elevated paths.
func number(p: Vector3, numeral: int, h: float, dye: Color, axes := Basis.IDENTITY) -> void:
	var bits: int = [63,6,91,79,102,109,125,7,127,111][numeral%10]
	for i in 7:
		if (bits & (1<<i)) == 0:
			continue
		var along := i in [0,3,6]
		var x := 0. if along else (.25 if i in [1,2] else -.25)
		var y := [.46,.23,-.23,-.46,-.23,.23,0.][i] as float
		var size := Vector3(.469*h,.093*h,.034) if along else Vector3(.084*h,.415*h,.034)
		k.box(p+axes*Vector3(x*h,y*h,0.),size,dye,K.ENAMEL,axes)
