# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Fittings share the wall's outward axis. Coordinates are in the current bay.
## A 1.30 m resident sits at .38 m and works on a .76 m top.
const K = preload("joinery.gd")
var k: K

func table(p: Vector3, width: float, depth: float, h := .76, dye := K.HONEY) -> void:
	var top := p+Vector3.UP*(h-.057)
	k.pad(top,Vector3(width,.114,depth),.092,dye)
	k.box(top-Vector3.UP*.103,Vector3(width-.133,.12,depth-.106),K.BEAM)
	for side: float in K.SIDES:
		var end := p+Vector3.RIGHT*side*(width*.5-.155)
		for edge: float in K.SIDES:
			var base := end+Vector3.BACK*edge*(depth*.5-.133)
			k.beam(base,base+Vector3.UP*(h-.112),.108,.109,K.OAK)
		k.box(end+Vector3.UP*.139,Vector3(.073,.082,depth-.162),K.OAK)
	k.solid(p+Vector3.UP*h*.5,Vector3(width,h,depth))

func bench(p: Vector3, width: float, dye: Color, back := true) -> void:
	var depth := .47
	k.pad(p+Vector3.UP*.329,Vector3(width,.107,depth),.085,K.OAK)
	k.pad(p+Vector3.UP*.411,Vector3(width-.048,.083,depth-.046),.089,dye,K.CLOTH)
	var h := .456
	for side: float in K.SIDES:
		k.box(p+Vector3(side*(width*.5-.124),.149,0),Vector3(.134,.298,.368),K.BEAM)
	if back:
		k.box(p+Vector3(0,.637,-.209),Vector3(width,.446,.098),K.OAK,K.WOOD,Basis(Vector3.RIGHT,-.103))
		k.box(p+Vector3(0,.683,-.15),Vector3(width-.126,.223,.048),dye,K.CLOTH)
		h = .86
	k.solid(p+Vector3.UP*h*.5,Vector3(width,h,depth))

func chest(p: Vector3, w: float, d: float, h: float, colour: Color, drawers := 2) -> void:
	var centre := p+Vector3.UP*h*.5
	k.box(centre,Vector3(w-.061,h,d-.05),K.BEAM)
	k.pad(p+Vector3.UP*(h-.045),Vector3(w,.09,d),.052,K.HONEY)
	for j in drawers:
		var step := (h-.168)/drawers
		var face := p+Vector3(0,.066+(j+.5)*step,d*.5-.019)
		k.box(face,Vector3(w-.138,step-.026,.062),colour,K.ENAMEL)
		k.box(face+Vector3.BACK*.069,Vector3(.197,.053,.099),K.GOLD,K.METAL)
	k.solid(centre,Vector3(w,h,d))

# Recessed personal equipment cabinet. The pads and handle stay within
# a single collider so a traveller can slide along a row of lockers.
func field_locker(p: Vector3, yaw: float, dye: Color) -> void:
	k.place(p,yaw)
	k.pad(Vector3(0,.112,0),Vector3(1.082,.224,.665),.079,K.BEAM)
	k.pad(Vector3(0,.959,0),Vector3(1.106,1.634,.704),.105,K.PLATE,K.METAL)
	k.pad(Vector3(0,1.812,0),Vector3(1.164,.118,.754),.066,K.OAK)
	k.box(Vector3(0,.972,.352),Vector3(.936,1.48,.049),K.INK,K.METAL)
	k.pad(Vector3(0,.972,.384),Vector3(.888,1.427,.078),.036,dye,K.ENAMEL)
	for side: float in K.SIDES:
		k.box(Vector3(-.431,.965+side*.474,.418),Vector3(.061,.153,.082),K.CU,K.METAL)
		k.box(Vector3(.296,1.025+side*.126,.451),Vector3(.079,.059,.097),K.CU,K.METAL)
	k.rod(Vector3(.296,.893,.492),Vector3(.296,1.16,.492),.035,K.BONE,K.ENAMEL)
	for i in 3:
		k.box(Vector3(-.095,.409+.071*i,.424),Vector3(.47,.034,.018),K.INK,K.METAL)
	# The brass fastening mirrors the personal equipment rail on the ship.
	k.box(Vector3(-.061,1.436,.431),Vector3(.518,.18,.034),K.GOLD,K.METAL)
	k.box(Vector3(-.061,1.436,.452),Vector3(.445,.116,.018),K.INK,K.ENAMEL)
	k.box(Vector3(-.178,1.436,.466),Vector3(.118,.038,.017),K.GLINT,K.LIT)
	k.box(Vector3(.051,1.436,.466),Vector3(.109,.038,.017),K.BONE,K.ENAMEL)
	k.solid(Vector3(0,.936,.076),Vector3(1.164,1.872,.908))
	k.place()

func rack(p: Vector3, width: float, levels: int, gap: float, depth := .464) -> void:
	var h := levels*gap+.14
	k.box(p+Vector3(0,h*.5,-depth*.455),Vector3(width,h,.052),K.BEAM)
	for i in range(levels+1):
		k.box(p+Vector3.UP*(.092+i*gap),Vector3(width+.072,.075,depth),K.OAK)
	for sign_x: float in K.SIDES:
		var x := sign_x*(width*.5-.037)
		k.box(p+Vector3(x,h*.5,0),Vector3(.08,h,depth),K.BEAM)
		k.box(p+Vector3(x,h*.5,depth*.5),Vector3(.041,h,.043),K.CU,K.METAL)
	k.solid(p+Vector3.UP*h*.5,Vector3(width,h,depth))

func board(p: Vector3, w: float, h: float, dye: Color, frame_colour := K.OAK) -> void:
	k.box(p,Vector3(w,h,.102),frame_colour)
	k.box(p+Vector3.BACK*.059,Vector3(w-.114,h-.12,.028),dye,K.CLOTH)
	for s: float in K.SIDES:
		k.box(p+Vector3(0,s*(h*.5-.045),.073),Vector3(w+.047,.079,.101),K.GOLD,K.METAL)
		k.box(p+Vector3(s*(w*.5-.043),0,.052),Vector3(.069,h,.112),frame_colour)

func folio(p: Vector3, col: Color, yaw := 0.) -> void:
	var basis := Basis(Vector3.UP,yaw)
	k.box(p+Vector3.UP*.041,Vector3(.286,.082,.354),col,K.CLOTH,basis)
	k.box(p+Vector3.UP*.043+basis.z*.009,Vector3(.279,.059,.348),K.BONE,K.CLOTH,basis)
	k.box(p+Vector3.UP*.086,Vector3(.112,.012,.071),K.GOLD,K.METAL,basis)

func phial(p: Vector3, size: float, col: Color) -> void:
	k.drum(p+Vector3.UP*size*.329,size*.277,size*.658,col,K.GLASS,size*.238,7)
	k.drum(p+Vector3.UP*size*.765,size*.243,size*.215,col,K.GLASS,size*.112,7)
	k.drum(p+Vector3.UP*size*.93,size*.126,size*.14,K.CU,K.METAL,-1.,7)

func tea(p: Vector3, col := K.BONE) -> void:
	k.drum(p+Vector3.UP*.014,.124,.028,col,K.ENAMEL,.14)
	k.drum(p+Vector3.UP*.091,.062,.133,col,K.ENAMEL,.084)
	k.drum(p+Vector3.UP*.159,.069,.008,K.BEAM,K.TILE)
	k.hoop(p+Vector3(.091,.092,0),Vector3.BACK,.055,.018,.025,col,K.ENAMEL,8)

func planter(p: Vector3, size := 1.) -> void:
	k.drum(p+Vector3.UP*.184*size,.163*size,.368*size,K.CU,K.TILE,.254*size)
	k.drum(p+Vector3.UP*.362*size,.263*size,.063*size,K.GOLD,K.METAL)
	for j in 7:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,TAU*j/7.)
		var start := p+Vector3.UP*.371*size
		var stalk := start+(dir*.153+Vector3.UP*(.201+.061*(j%3)))*size
		var end := stalk+(dir*.198+Vector3.UP*(.137-.083*(j%3)))*size
		var wide := dir.cross(Vector3.UP)*.11*size
		k.face(start,stalk+wide,end,end,K.APPLE,K.LEAF)
		k.face(start,end,stalk-wide,stalk-wide,K.MOSS,K.LEAF)
	k.solid(p+Vector3.UP*.196*size,Vector3(.421,.392,.421)*size)

func pendant(ceiling: Vector3, length: float, colour: Color) -> void:
	var p := ceiling-Vector3.UP*length
	k.rod(ceiling,p,.021,K.BEAM,K.WOOD,-1.,5)
	k.drum(p-Vector3.UP*.024,.249,.181,colour,K.ENAMEL,.091,10)
	k.drum(p-Vector3.UP*.133,.266,.064,K.GOLD,K.METAL,-1.,10)
	k.drum(p-Vector3.UP*.234,.093,.166,K.GLINT,K.LIT,.172,10)

# Marks punched into the board, no text or substitute menu.
func line(a: Vector3, b: Vector3, thickness := .031, dye := K.BONE) -> void:
	k.beam(a,b,thickness,.014,dye,K.CLOTH)

func pin(p: Vector3, radius: float, dye: Color) -> void:
	k.rod(p,p+Vector3.BACK*.024,radius,dye,K.ENAMEL,-1.,8)
