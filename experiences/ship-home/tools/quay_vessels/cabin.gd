# SPDX-License-Identifier: GPL-3.0-or-later
extends "engine.gd"
## The helm stays enclosed even from a crossing camera high over the water.
## Freight and passenger vessels share a bridge, mast and anchor windlass.

func bridge() -> void:
	var width: float = [.902,1.138,1.212][family]
	var roof: float = [1.907,2.051,1.802][family]
	var timber := "chestnut" if family==WHEEL else "depth"
	var centre := X*-2.773
	plank(centre+Y*.444,Vector3(2.355,.894,2.*width),timber,.165,.018)
	plank(centre+Y*.112,Vector3(2.419,.167,2.*width+.069),"sea",.142,.023)
	plank(centre+Y*.835,Vector3(2.421,.086,2.*width+.052),"brass",.187,.012)
	var sill := .884
	var height := roof-sill
	var middle := roof-height*.5
	# Rounded outside coamings are solid at the corners. Recessed glazing
	# on four faces masks the helm without relying on sorted transparency.
	plank(centre+Y*middle,Vector3(2.33,height+.034,2.*width),"pearl",.153)
	for hand: float in HANDS:
		var h := Z*hand
		var door := X*-3.346+h*width
		badge(door+Y*.946+h*.03,Vector3(.776,1.605,.068),"cocoa",.123)
		badge(door+Y*.954+h*.076,Vector3(.681,1.49,.054),"sea",.102)
		var port := door+Y*1.346+h*.109
		rod(port-h*.019,port+h*.012,.236,"screen",9 if far else 16)
		hoop(port+h*.016,X*.24,Y*.24,.034,"brass",16)
		var glass := Vector3(-2.336,middle,hand*width)
		var size := Vector3(1.07,height-.14,.055)
		badge(glass,size,"dark",.128)
		badge(glass+h*.024,size-Vector3(.084,.084,.016),"screen",.105)
		var windscreen := Vector3(-2.773+1.164*hand,middle,0.)
		size = Vector3(2.*width-.242,height-.119,.053)
		badge(windscreen,size,"dark",.103,END)
		badge(windscreen+X*hand*.028,size-Vector3(.084,.084,.01),"screen",.09,END)
		for dx: float in [-1.,1.]:
			var post := windscreen+X*hand*.058+Z*dx*(width-.135)/3.
			box(post,Vector3(.045,height-.099,.058),"pearl")
		var trim := "honey" if family!=WHEEL else "brass"
		rod(glass-Y*(height*.5)+h*.059-X*.572,glass-Y*(height*.5)+h*.059+X*.572,.033,trim,6)
		if not far:
			rod(door+X*.19+Y*.885+h*.143,door+X*.22+Y*1.017+h*.143,.024,"brass",7)
			for y: float in [.885,1.017]:
				var dx := .19 if y<1. else .22
				rod(door+X*dx+Y*y+h*.097,door+X*dx+Y*y+h*.149,.023,"lightgold",6)
			rim(door+Y*.563+h*.106,Vector2(.497,.397),.042,.018,"rim",I,2,5)
			rod(glass+h*.056+X*.155-Y*height*.42,glass+h*.056+X*.155+Y*height*.42,.023,"age",6)
			box(glass+h*.048+Y*(height*.5-.145),Vector3(.825,.043,.05),"diffuser")
			for y: float in [.461,1.502]:
				badge(door-X*.355+Y*y+h*.093,Vector3(.145,.072,.056),"brass",.011)
		if family!=PACKET:
			life_ring(X*-2.325+h*(width+.122)+Y*.486,hand)
		if not far: wiper(windscreen,hand,height)
	var crown := centre+Y*roof
	plank(crown,Vector3(2.602,.145,width*2.+.335),"sea",.248,.026)
	plank(crown+Y*.065,Vector3(2.638,.052,width*2.+.357),"honey",.239,.012)
	plank(crown+Y*.139,Vector3(2.419,.119,width*2.+.204),"pearl",.182,.024)
	for hand: float in HANDS:
		var lamp := crown+X*.94+Z*hand*(width-.083)+Y*.191
		rod(lamp,lamp+Y*.116,.113,"bronzite",8,.092)
		rod(lamp+Y*.114,lamp+Y*.235,.083,"red" if hand<.0 else "teal",8)
		rod(lamp+Y*.235,lamp+Y*.267,.099,"brass",8,.073)
	var deck_level := roof+.19
	mast(deck_level)
	if family==JET:
		intakes(deck_level)
	else:
		stack_pipe(deck_level,.0 if family==PACKET else .786)
		if family==WHEEL: stack_pipe(deck_level,-.786)
	if family==PACKET: afterdeck()

func wiper(glass: Vector3, hand: float, height: float) -> void:
	if hand<.0: return
	var shoe := glass+X*.084+Y*(height*.5-.083)-Z*.035
	var blade := glass+X*.084-Y*.069+Z*.096
	rod(shoe-X*.049,shoe+X*.035,.042,"steel",6)
	rod(shoe,blade,.016,"black",5)
	rod(blade-Z*.119-Y*.122,blade+Z*.119+Y*.122,.021,"black",6)

func life_ring(p: Vector3, hand: float) -> void:
	var h := Z*hand
	var count := 12 if far else 24
	hoop(p,X*.273,Y*.273,.073,"leather",count)
	if far: return
	hoop(p,X*.38,Y*.38,.013,"tan",20)
	for j in 4:
		var a := (j+.5)*PI*.5
		var n := X*cos(a)+Y*sin(a)
		var d := Y*cos(a)-X*sin(a)
		rod(p+n*.271-d*.056,p+n*.271+d*.056,.076,"pearl",8)
		rod(p+n*.326,p+n*.396,.016,"tan",5)
	if family==PACKET:
		var hanger := p+Y*.27
		rod(hanger-h*.119,hanger+h*.043,.043,"brass",6)
	else:
		for dx: float in HANDS:
			var clip := p+X*dx*.221+Y*.184
			rod(clip-h*.129,clip+h*.027,.034,"brass",6)

func mast(y: float) -> void:
	# The lamp tilts slowly about a fixed mechanical turntable.
	var base_p := Vector3(-2.52,y,0.)
	rod(base_p,base_p+Y*.193,.182,"bronzite",10,.116)
	rod(base_p+Y*.184,base_p+Y*.227,.141,"brass",10)
	var lamp := base_p+Y*.466
	joint = LIGHT
	for hand: float in HANDS:
		rod(base_p+Y*.209+Z*hand*.084,lamp+Z*hand*.168,.035,"brass",6)
		rod(lamp+Z*hand*.123,lamp+Z*hand*.207,.053,"bronzite",7)
	rod(lamp-X*.21,lamp+X*.163,.094,"depth",12,.192)
	rod(lamp+X*.132,lamp+X*.193,.197,"brass",12)
	rod(lamp+X*.194,lamp+X*.211,.155,"warm",12,.143)
	joint = FIXED
	var staff := base_p+X*.558
	var high: float = [.915,1.117,.773][family]
	var cap := staff+Y*high
	rod(staff,cap,.048,"bronzite",7,.027)
	rod(cap-Y*.018,cap+Y*.116,.064,"lit",8)
	rod(cap+Y*.116,cap+Y*.149,.079,"brass",8,.037)
	rod(cap-Y*.242-Z*.423,cap-Y*.242+Z*.423,.025,"brass",6)
	if not far:
		for hand: float in HANDS:
			var end := cap-Y*.242+Z*hand*.408
			rod(end,staff+Z*hand*.649,.009,"steel",4)
			rod(staff+Z*hand*.649,staff+Z*hand*.649+Y*.055,.037,"bronzite",6)

func stack_pipe(y: float, z: float) -> void:
	var foot := Vector3(-3.422,y,z)
	var deep := family==PACKET
	var axis := Vector3(-.197,1.,0.).normalized()
	var r := .249 if deep else .144
	var cap := foot+axis*(1.132 if deep else 1.337)
	rod(foot-Y*.021,foot+axis*.186,r*1.28,"brass",12,r*1.07)
	rod(foot+axis*.152,cap,r,"sea" if deep else "bronzite",14)
	rod(cap-axis*.432,cap-axis*.206,r*1.02,"honey",12)
	rod(cap-axis*.185,cap-axis*.132,r*1.065,"pearl",12)
	rod(cap-axis*.11,cap+axis*.047,r*1.04,"bronzite",14,r*1.231)
	rod(cap+axis*.046,cap+axis*.053,r*.972,"black",14)
	if far: return
	hoop(cap+axis*.045,axis.cross(Z)*r*1.207,Z*r*1.207,.024,"brass",16)
	var pipe := foot+X*(r+.123)
	rod(pipe,pipe+Y*.566,.038,"copper",8)
	rod(pipe+Y*.551,pipe+Y*.661,.068,"brass",8,.087)
	rod(pipe+Y*.661,pipe+Y*.699,.094,"brass",8,.066)

func intakes(y: float) -> void:
	for hand: float in HANDS:
		var offset := Vector3(-3.25,y+.117,hand*.676)
		var rot := Basis(Z,-.268)
		box(offset,Vector3(1.142,.344,.694),"depth",.072,.017,rot,2)
		box(offset+rot.y*.171,Vector3(.961,.035,.61),"brass",0.,0.,rot)
		for i in (2 if far else 5):
			var p := offset+rot.y*.203+rot.x*(.36-i*(.18 if not far else .72))
			box(p,Vector3(.095,.069,.554),"dark",.0,.0,rot)
		var fin := offset+Z*hand*.444
		badge(fin+Y*.127,Vector3(1.059,.46,.071),"sea",.103,Basis(Z,-.43))
		rod(fin+Y*.566-X*.37,fin+Y*.207+X*.409,.038,"honey",6)

func afterdeck() -> void:
	plank(Vector3(-4.681,.199,0.),Vector3(1.316,.361,1.518),"depth",.158,.021)
	plank(Vector3(-4.681,.393,0.),Vector3(1.36,.117,1.584),"pearl",.183,.019)
	for hand: float in HANDS:
		var p := Vector3(-4.772,.471,hand*.794)
		rod(p-Y*.448,p+Y*.417,.039,"bronzite",6)
		rod(p+Y*.383,Vector3(-3.834,1.006,hand*.886),.035,"brass",7)
		life_ring(p+Z*hand*.103+Y*.074,hand)
	if not far:
		for j in 4:
			plank(Vector3(-5.02+.205*j,.461,0.),Vector3(.073,.047,1.08),"smoke",.023)

func windlass() -> void:
	# Twin warping ends and a line to the stem fairlead.
	var p := Vector3(4.012,span_at(4.012).z+.317,0.)
	plank(p-Y*.281,Vector3(.835,.131,1.238),"depth",.111,.016)
	rod(p-Z*.82,p+Z*.82,.079,"bronzite",8)
	rod(p-Z*.343,p+Z*.343,.171,"cocoa",12)
	for hand: float in HANDS:
		var h := Z*hand
		badge(p+h*.459-Y*.092,Vector3(.458,.427,.114),"sea",.111)
		rod(p+h*.329,p+h*.384,.221,"brass",10)
		rod(p+h*.562,p+h*.737,.202,"bronzite",10,.136)
		rod(p+h*.719,p+h*.781,.182,"brass",10)
		if not far: rod(p+h*.806,p+h*.84,.066,"lightgold",6,.04)
	if far: return
	for i in 9: hoop(p+Z*(i-4)*.069,X*.193,Y*.193,.034,"tan",12)
	var end := row_at(5.376,.189,span_at(5.376).y,1.)
	rod(end-Y*.192,end+Y*.013,.131,"bronzite",9,.121)
	rod(end,end+Y*.065,.151,"brass",9)
	tube(PackedVector3Array([p+Y*.191,p+X*.588+Y*.116,end+Y*.036]),.032,"tan",false,6)
