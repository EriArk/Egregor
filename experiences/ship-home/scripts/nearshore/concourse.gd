# SPDX-License-Identifier: GPL-3.0-or-later
extends "../nearshore_arch/forming.gd"
## Hardscape built in the same frame as the floor below it. Only the top
## is tessellated. The foundation carries a single continuous collision.
const ROAD := Color("475762")
const FLAG := Color("b9b4a5")
const SILL := Color("d5c6ad")
const EDGING := Color("88aca8")
const KERB := Color("718182")
const SAFETY := Color("f5af50")
const STEEL := Color("364753")

func ink(p: Vector3, w: float, d: float, dye: Color, finish := K.TILE) -> void:
	var x := X*w*.5
	var z := Z*d*.5
	k.face(p-x-z,p-x+z,p+x+z,p+x-z,dye,finish)

# Opposite rows end with half pavers. All grout is the exposed subgrade,
# not hundreds of intersecting strips. No row coincides with a kerb.
func sett(p: Vector3, span: Vector2, cell: Vector2, dye := FLAG,
		stagger := true, gap := .016, finish := K.STONE) -> void:
	var w := span.x
	var d := span.y
	var cols := maxi(1,roundi(w/cell.x))
	var rows := maxi(1,roundi(d/cell.y))
	var pitch := w/cols
	var step := d/rows
	for row in rows:
		var shift := stagger and row%2==1
		var z := step*(row+.5)-d*.5
		for col in (cols+1 if shift else cols):
			var start := maxf(0.,pitch*(col-(.5 if shift else 0.)))
			var end := minf(w,start+pitch*(.5 if shift and col==0 else 1.))
			if end-start <= gap:
				continue
			var tint := float((row*17+col*37+row*col*3)%11)/10.
			var tint2 := float((col*7+row*11)%5)/4.
			var base := dye.lerp(SILL,tint2*.09).darkened(.052*tint)
			ink(p+Vector3((start+end-w)*.5,0,z),end-start-gap,step-gap,base,finish)

func walk(span: float, length: float, low: bool) -> void:
	var gutter := .14
	var w := span-gutter*2.
	var stripe := .45 if w < 3.65 else .68
	var apron := Vector3(0,.007,0)
	ink(apron-Y*.012,w+.125,length,KERB,K.STONE)
	var clear := w-2.*stripe
	if low:
		ink(apron,clear-.02,length,ROAD,K.STONE)
	else:
		sett(apron,Vector2(clear,length),Vector2(1.05,.71),FLAG)
	for sign_x: float in K.SIDES:
		var p := apron+X*sign_x*(w-stripe)*.5
		sett(p,Vector2(stripe,length),Vector2(.77,1.36),SILL,false)
		ink(p-X*sign_x*stripe*.5+Y*.0025,.066,length,TEAL if not low else SAFETY)
	# Slender directional lamps travel with the conduit in shore_power.
	# The freight lanes have a white broken median, never on the plaza.
	if low and length > 6. and span >= 3.9:
		var count := maxi(2,roundi(length/3.45))
		for i in count:
			ink(apron+Vector3(0,.003,length*((i+.5)/count-.5)),.105,1.36,SILL)

func lot(center: Vector3, size: Vector2, tint := ROAD, thickness := .57) -> void:
	k.use(K.FRAME)
	var dim := Vector3(size.x,thickness,size.y)
	k.solid(center-Y*thickness*.5,dim)
	k.box(center-Y*(thickness*.5+.026),dim,STEEL,K.STONE)
	ink(center,size.x,size.y,tint,K.STONE)
	k.seal()

# An inset passenger route through a space shared with freight. The frame
# may be pitched; positive Y remains the direction out of the deck.
func footway(p: Vector3, width: float, length: float, tone := FLAG) -> void:
	k.use(K.FRAME)
	ink(p-Y*.008,width,length,KERB,K.STONE)
	sett(p,Vector2(width,length),Vector2(1.25,.86),tone,true,.022)
	for sign_x: float in K.SIDES:
		var edge := p+X*sign_x*(width*.5-.111)
		ink(edge+Y*.006,.22,length,TEAL)
		ink(edge+Y*.008,.056,length,SILL)
	k.use(K.CARVING)
	for i in floori(length/5.):
		var edge := p+Z*((i+.5)*5.-length*.5)+X*(width*.5-.111)
		for point: Vector3 in [edge,edge-X*(width-.222)]:
			ink(point+Y*.012,.147,.57,GASKET,K.METAL)
			ink(point+Y*.015,.085,.38,MINT,K.LIT)
	k.use(K.FRAME)

func curb(p: Vector3, extent: float, axis := Basis.IDENTITY) -> void:
	k.box(p+Y*.086,Vector3(.23,.172,extent),EDGING,K.STONE,axis)
	k.box(p+Y*.176,Vector3(.193,.027,extent),SILL,K.TILE,axis)
	k.solid(p+Y*.09,Vector3(.23,.18,extent),axis)

# Waist high barriers use the smoothed bronze cap of the ship's interior.
# The continuous solid avoids catching a boot or a shoulder on each stanchion.
func rail(p: Vector3, size: float, side: float, guard := true) -> void:
	if size <= .28:
		return
	k.use(K.FRAME)
	var count := maxi(1,ceili(size/3.36))
	for i in count+1:
		var base := p+Z*(size*i/count-size*.5)
		k.box(base+Y*.112,Vector3(.176,.224,.19),STEEL,K.METAL)
		k.box(base+Y*.47,Vector3(.125,.659,.108),TEAL,K.ENAMEL)
		var cap := base+Y*.791
		k.beam(cap-Y*.182,cap+X*.067*side,.095,.108,TEAL,K.METAL)
		if i == 0 or i == count:
			k.box(cap,Vector3(.196,.16,.242),IVORY,K.ENAMEL)
			k.box(cap-Y*.11,Vector3(.157,.069,.144),MINT,K.LIT)
	k.box(p+Y*.766+X*side*.06,Vector3(.14,.076,size+.08),BRONZE,K.METAL)
	k.box(p+Y*.38,Vector3(.071,.069,size),TEAL,K.ENAMEL)
	if guard:
		k.solid(p+Y*.401,Vector3(.157,.802,size+.09))
	k.use(K.CARVING)
	k.box(p+Y*.728+X*side*.115,Vector3(.024,.031,size),GLOW,K.LIT)
	k.use(K.FRAME)
