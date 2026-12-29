# SPDX-License-Identifier: GPL-3.0-or-later
extends "forming.gd"
## Four outward-facing frames. The shop floor and both flush sills belong
## to Paving. Keep the gallery facing +X as legible as the main +Z lock.
const DEPTH := 4.08
const HEAD := 3.64
const TOP := 4.27
const STREET_SOCKET := Vector3(2.16,.58,4.78)
const KNEE := 3.79

static func opening(i: int) -> float:
	return 2.16 if i == 0 else (1.85 if i == 1 else 1.73)

static func planter(role: String, wall: int, side: float) -> bool:
	if wall not in [0,3]:
		return false
	return role in ["magic","cafe","dorm"] or (side < 0. and role == "reception")

func build(kit: K) -> void:
	k = kit
	for i in 4:
		var yaw := i*PI*.5
		var facing := Basis(Y,yaw)
		k.place(facing*Vector3(KNEE,0,KNEE),yaw)
		_chine(i)
		k.place(facing.z*DEPTH,yaw)
		var gap := opening(i)
		for side: float in K.SIDES:
			# Original jamb and window contacts, independent of the finish.
			k.solid(Vector3(side*gap,2.1,0),Vector3(.39,4.2,.39))
			_window(side,gap,i)
		if i < 2:
			_lock(gap,i == 0)
			if i==0 and k.kind=="reception":
				_pass_tray()
		else:
			_locker(gap,i == 2)
		k.use(K.FRAME)
		k.box(Vector3(0,4.116,.036),Vector3(7.82,.308,.41),JADE,K.ENAMEL)
		k.box(Vector3(0,3.978,-.143),Vector3(7.894,.119,.123),WALNUT)
	k.place()
	_ceiling()
	k.seal()

# The lower return, armoured waist and broad shoulder are one quarter turn.
# The profile grows into the next deck. No diagonal braces inside the room.
func _chine(wall: int) -> void:
	k.use(K.FRAME)
	var rows := _stations(wall)
	var courses: Array[Course] = []
	for row: Array in rows:
		var ring := Course.new()
		for i in 7:
			var ray := Z.rotated(Y,PI*i/12.)
			ring.points.append(ray*float(row[0])+Y*float(row[1]))
			ring.tangent.append(Y.cross(ray))
		courses.append(ring)
	_skin(courses,rows,false,false,2)
	# Return the radial edges into the neighbouring window seats.
	for j in range(2,rows.size()-1):
		for edge: int in [0,6]:
			var p := courses[j-1].points[edge]
			var q := courses[j].points[edge]
			var v := Z if edge == 0 else X
			var inner_a := Y*p.y+v*.163
			var inner_b := Y*q.y+v*.163
			if edge==0:
				k.face(p,q,inner_b,inner_a,K.PLATE,K.METAL)
			else:
				k.face(q,p,inner_a,inner_b,K.PLATE,K.METAL)
	k.solid(Vector3(DEPTH-KNEE,2.1,DEPTH-KNEE),Vector3(.39,4.2,.39))
	var angle := Basis(Y,PI*.25)
	var axis := angle.z
	# An extra tangent contact covers the outside of projecting stations
	# without moving the inside corner or the foot of either window.
	var broad := 0.
	for row: Array in rows:
		if row[1] > .25 and row[1] < 2.6:
			broad = maxf(broad,row[0])
	if broad>.714:
		k.solid(axis*(broad-.164)+Y*1.37,Vector3(broad*1.12,2.74,.301),angle)
	if k.kind in ["academy","lab","smith","magic"]:
		_manifold(angle)
	# Locate the running light on the actual casting at this height.
	var light := MINT if wall in [0,1] else AMBER
	var seat := axis*float(rows[-4][0])+Y*float(rows[-4][1])
	k.box(seat,Vector3(.441,.172,.132),GASKET,K.METAL,angle)
	k.box(seat+axis*.074,Vector3(.307,.088,.045),light,K.LIT,angle)

# Radial sections from the floor up. The outer pressure shell is continuous
# from one window to the next, with wide glazing in the public rooms and
# exposed returns where the engineering stations feed the upper deck.
func _stations(wall: int) -> Array:
	var hull := IVORY.lerp(k.plaster,.34)
	var rows := [[.145,0.,GASKET,K.METAL],[.473,0.,GASKET,K.ENAMEL]]
	match k.kind:
		"cafe","council","dorm":
			var bar := k.kind=="cafe"
			var high := k.kind=="dorm"
			var lip := .878 if high else .626
			var sill := 1.218 if bar and wall==0 else (.893 if bar else .762)
			var r := .81 if k.kind=="council" else .627
			var y := 2.337 if high else 2.728
			rows.append_array([
				[.629,.154,k.paint,K.ENAMEL],[.713,lip-.133,k.paint,K.ENAMEL],
				[sill,lip-.039,WALNUT,K.WOOD],[sill,lip+.06,BRONZE,K.METAL],
				[sill-.048,lip+.092,WALNUT,K.WOOD],[r-.056,lip+.126,JADE,K.ENAMEL],
				[r,lip+.209,LENS,K.GLASS],[r+.073,y-.437,LENS,K.GLASS],
				[r+.043,y-.17,SOFT,K.LIT],[r+.031,y,GASKET,K.METAL],
				[r+.081,y+.126,hull,K.ENAMEL],[1.027,3.361,hull,K.ENAMEL],
				[1.109,3.706,k.paint,K.ENAMEL]])
		"reception","clinic":
			# A split red dispatch shell or a single white scanner cradle.
			var scan := k.kind=="clinic"
			var r := 1.064 if scan else .933
			var control := k.paint if not scan else PEARL
			rows.append_array([
				[.618,.184,TEAL,K.ENAMEL],[r*.918,.434,control,K.ENAMEL],
				[r,.897,control,K.ENAMEL],[r,1.131,BRONZE,K.METAL],
				[r-.073,1.219,JADE,K.ENAMEL],[r-.136,1.306,LENS,K.GLASS],
				[r-.129,1.901,k.light,K.LIT],[r-.084,2.014,GASKET,K.METAL],
				[r,2.11,control,K.ENAMEL],[r+.045,2.733,control,K.ENAMEL],
				[r-.031,3.147,IVORY,K.ENAMEL],[r-.154,3.391,IVORY,K.ENAMEL],
				[r-.19,3.709,k.paint,K.ENAMEL]])
		"archive":
			rows.append_array([
				[.616,.114,BRONZE,K.METAL],[.679,.247,WALNUT,K.WOOD],
				[.782,1.311,WALNUT,K.WOOD],[.814,1.429,BRONZE,K.METAL],
				[.795,1.514,JADE,K.ENAMEL],[.711,1.631,LENS,K.GLASS],
				[.713,2.227,GLOW,K.LIT],[.754,2.403,GASKET,K.METAL],
				[.889,2.511,k.paint,K.ENAMEL],[.947,3.281,k.paint,K.ENAMEL],
				[.828,3.703,BRONZE,K.METAL]])
		_:
			# Broad aft feet under the school towers and the forge exhaust.
			var aft := wall in [1,2]
			var r := .872
			match k.kind:
				"academy": r = 1.296 if aft else .99
				"smith": r = 1.176 if wall==1 else 1.027
				"lab": r = 1.24 if wall==1 else .859
				"magic": r = .984
			rows.append_array([
				[.591,.168,k.paint,K.ENAMEL],[r*.847,.59,k.paint,K.ENAMEL],
				[r*.881,.822,BRONZE,K.METAL],[.738,.947,GASKET,K.METAL],
				[.465,1.028,JADE,K.ENAMEL],[.465,2.612,GASKET,K.METAL],
				[.741,2.701,NICKEL,K.METAL],[r*.848,2.767,hull,K.ENAMEL],
				[r*.996,3.109,hull,K.ENAMEL],[r,3.519,k.paint,K.ENAMEL],
				[r-.01,3.754,k.paint,K.ENAMEL]])
	rows.append_array([[.713,3.972,GASKET,K.METAL],[.56,4.246,hull,K.ENAMEL],
			[.145,4.246,k.plaster,K.TILE]])
	return rows

func _manifold(angle: Basis) -> void:
	# A returned pair on the technical corners. The edge of each cooler
	# tucks back into the same castings. The water jacket is translucent blue
	# in colour but uses the opaque glass finish, like the window belt.
	var axis := angle.z
	var water := k.kind=="magic"
	var core := axis*.634
	var foot := core+Y*.859
	if water:
		k.rod(foot,foot+Y*1.944,.179,k.accent,K.GLASS,-1.,12)
		k.rod(foot+Y*.436,foot+Y*.498,.197,k.light,K.LIT,-1.,12)
	else:
		for side: float in K.SIDES:
			var p := foot+angle.x*side*.108
			k.rod(p,p+Y*1.944,.093 if side<0. else .066,FEED if side<0. else NICKEL,K.ENAMEL)
	k.use(K.CARVING)
	if k.kind=="smith":
		for i in 5:
			k.box(core+Y*(1.164+i*.333),Vector3(.72,.088,.452),BRONZE,K.METAL,angle)
	elif k.kind=="lab":
		var lens := core+Y*1.828
		k.rod(lens-axis*.193,lens+axis*.144,.337,IVORY,K.ENAMEL,.288,12)
		k.rod(lens+axis*.128,lens+axis*.234,.245,LENS,K.GLASS,.201,12)
	else:
		for level: float in [1.471,2.234]:
			k.box(Y*level+axis*.601,Vector3(.456,.085,.456),BRONZE,K.METAL,angle)
	k.use(K.FRAME)

# A continuous section runs out from the reveal, across the inside liner,
# around the panel edge and back through the exterior gasket. An open
# casement has no opaque quad hiding the room behind its upper light.
func _window(side: float, gap: float, wall: int) -> void:
	var width := DEPTH-gap
	var x := (DEPTH+gap)*side*.5
	var tall := k.kind in ["cafe","council","clinic","academy"]
	var bottom := .69 if tall else .97
	var top := 2.83 if tall else 2.51
	var mid := (bottom+top)*.5
	var h := (top-bottom)*.5
	var a := width*.5-.167
	var b := a-.174
	var r := .317 if tall else (.146 if k.kind=="smith" else .252)
	if k.kind in ["lab","archive","dorm"]:
		r = minf(.571,b-.038)
	var at := Vector3(x,mid,0.)
	var shift := Vector2(0.,TOP*.5-mid)
	var body := IVORY.lerp(k.plaster,.29)
	var rim := k.paint if k.kind in ["cafe","academy","dorm","lab"] else TEAL
	var reveal := .236 if planter(k.kind,wall,side) else (.346 if tall else .291)
	var open := wall<2 and k.kind in ["cafe","council","reception","magic"]
	k.use(K.FRAME)
	form(at,Basis.IDENTITY,[
		[b,h,r,0.,WALNUT,K.WOOD],
		[b+.027,h+.027,r+.027,-.152,k.plaster,K.TILE],
		[a,TOP*.5,.068,-.127,GASKET,K.METAL,shift],
		[a,TOP*.5,.068,.126,body,K.ENAMEL,shift],
		[a-.045,TOP*.5-.092,.119,.211,body,K.ENAMEL,shift],
		[b+.101,h+.129,r+.1,reveal,rim,K.ENAMEL],
		[b+.056,h+.072,r+.058,reveal+.018,BRONZE,K.METAL],
		[b+.026,h+.032,r+.029,reveal-.033,GASKET,K.ENAMEL],
		[b,h,r,.091,GASKET,K.ENAMEL]],3,RIM)
	_lights(at,b,h,r,open)
	k.solid(Vector3(x,TOP*.5,0),Vector3(width,TOP,.27))
	# The original kick strip and sill still land on the 8.5 m floor.
	k.box(Vector3(x,.138,.046),Vector3(width-.262,.276,.36),JADE,K.METAL)
	k.box(Vector3(x,bottom-.078,.028),Vector3(2.*b+.112,.126,.46),K.HONEY)
	k.use(K.CARVING)
	var seat := Vector3(x,3.443,.238)
	if k.kind=="academy" and wall<2 and side<0.:
		_school_badge(Vector3(x,3.297,.288))
	elif k.kind in ["smith","lab","archive"] or wall==2:
		# A recessed return grille, its blades pitched down towards the street.
		plate(seat,Vector3(b*1.73,.408,.142),.13,GASKET)
		for i in 3:
			k.box(seat+Vector3(0,(i-1)*.103,.089),Vector3(b*1.442,.051,.1),
					k.paint if i==2 else NICKEL,K.METAL,Basis(X,.39))
	else:
		plate(seat,Vector3(b*1.72,.173,.098),.083,k.paint)
		k.box(seat+Z*.057,Vector3(b*.875,.044,.027),k.accent,K.ENAMEL)
	if k.kind in ["dorm","cafe","magic","archive"] and wall!=2:
		_curtain(at,b,h,side)
	if planter(k.kind,wall,side):
		_box_garden(x,bottom)
		k.solid(Vector3(x,bottom-.156,.324),Vector3(1.144,.291,.361))

# Repeat the curved turquoise sail once by each door. The upper wing can
# leave the camera frame in the last few steps under the visor.
func _school_badge(seat: Vector3) -> void:
	plate(seat,Vector3(1.131,.81,.169),.253,JADE)
	var p := seat+Z*.101
	var tack := p+Vector3(-.358,-.284,0)
	var clew := p+Vector3(.394,-.226,0)
	var peak := p+Vector3(-.241,.263,0)
	var belly := p+Vector3(.157,.091,.049)
	var tint := Color("13d9cd")
	k.face(tack,clew,belly,peak,tint,K.LIT)
	k.rod(tack-Y*.057,peak+Y*.02,.032,IVORY,K.ENAMEL,.023,6)
	k.rod(tack,clew,.027,BRONZE,K.METAL,-1.,6)
	k.rod(peak,belly,.021,K.GOLD,K.METAL,-1.,5)
	k.rod(belly,clew,.021,K.GOLD,K.METAL,-1.,5)

func _lights(at: Vector3, b: float, h: float, r: float, open: bool) -> void:
	var split := h-maxf(.34,r+.033)
	for side: float in K.SIDES:
		if side<0. and open:
			continue
		var col := SOFT if k.kind in ["clinic","lab","academy"] else GLOW
		if side < 0.:
			col = Color("56757b") if k.age<.55 else Color("75645e")
		var material := K.LIT if side>0. else K.GLASS
		var centre := at+Y*(split+h*side)*.5
		var start := at+Vector3(side*b,split,0.)
		var tail := start
		for corner in 2:
			for j in 4:
				var arc := Vector2.from_angle((corner+j/3.)*PI*.5)*r
				var point := at+side*Vector3((b-r)*(1.-2.*corner)+arc.x,h-r+arc.y,0.)
				k.face(centre,tail,point,point,col,material)
				tail = point
		var end := at+Vector3(-side*b,split,0.)
		k.face(centre,tail,end,end,col,material)
		k.face(centre,end,start,start,col,material)
	k.box(at+Y*split,Vector3(2.*b+.038,.084,.147),JADE,K.ENAMEL)
	k.box(at+Y*split+Z*.076,Vector3(2.*b-.022,.031,.027),K.GOLD,K.METAL)

func _curtain(at: Vector3, b: float, h: float, side: float) -> void:
	# Gathered fabric stays on the cabin side of the brass rebate.
	var rail := at+Vector3(0,h-.219,-.176)
	k.rod(rail-X*b,rail+X*b,.026,K.GOLD,K.METAL,-1.,6)
	for i in 3:
		var a := rail+X*side*(b-.094-.113*i)
		var tuck := at+Vector3(side*(b-.048-.042*i),.329-h,-.218)
		var hem := tuck+Vector3(-side*.044*i,-.241,.013)
		var dye := (k.accent if side<0. else k.paint).lightened(.057*i)
		k.beam(a,tuck,.124,.046,dye,K.CLOTH)
		k.beam(tuck,hem,.116,.047,dye,K.CLOTH)
	k.box(at+Vector3(side*(b-.102),.329-h,-.243),Vector3(.287,.073,.077),K.GOLD,K.CLOTH)

# The five exact bud positions are shared with shore_orchard/borders.gd.
func _box_garden(x: float, y: float) -> void:
	k.box(Vector3(x,y-.158,.36),Vector3(1.13,.29,.29),K.OAK)
	k.box(Vector3(x,y-.041,.36),Vector3(1.18,.069,.328),K.CU,K.METAL)
	for i in 5:
		var stem := Vector3(x+(i-2)*.21,y-.02,.378)
		var tip := stem+Vector3((i%3-1)*.128,.198+.05*(i%3),.071)
		k.rod(stem,tip,.108,K.MOSS if i%2 else K.APPLE,K.LEAF,.023,5)
		if i%2 == 0:
			k.drum(tip,.067,.113,K.RED if i != 2 else K.GLINT,K.LEAF,.094,5)

# The radii follow the .233 m bore and .38 m fascia of the Wayfarer well.
# Keep the existing wider mouths. The leaf stacks park in the cheeks.
func _lock(gap: float, main: bool) -> void:
	var half := gap-.195
	var reach := .437 if main else .354
	var trim := k.paint if main or k.kind=="reception" else TEAL
	k.use(K.FRAME)
	form(Vector3.ZERO,Basis.IDENTITY,[
		[half,HEAD,.233,-.19,WALNUT,K.WOOD],
		[half+.053,HEAD+.048,.281,-.223,IVORY,K.ENAMEL],
		[gap+.211,HEAD+.398,.554,-.164,JADE,K.METAL],
		[gap+.211,HEAD+.398,.554,reach-.136,trim,K.ENAMEL],
		[gap+.156,HEAD+.349,.505,reach-.037,trim,K.ENAMEL],
		[gap+.105,HEAD+.302,.458,reach,NICKEL,K.METAL],
		[gap+.046,HEAD+.243,.399,reach,GASKET,K.METAL],
		[half+.093,HEAD+.092,.323,reach-.038,BRONZE,K.METAL],
		[half+.042,HEAD+.042,.275,reach-.106,GASKET,K.ENAMEL],
		[half+.012,HEAD+.012,.245,reach-.14,JADE,K.ENAMEL],
		[half+.012,HEAD+.012,.245,.038,k.accent,K.ENAMEL],
		[half,HEAD,.233,-.018,TEAL,K.ENAMEL]],5,HATCH)
	k.solid(Y*((TOP+HEAD)*.5),Vector3(gap*2.,TOP-HEAD,.352))
	k.box(Vector3(0,4.086,0),Vector3(gap*2.+.23,.352,.316),trim,K.ENAMEL)
	for side: float in K.SIDES:
		k.use(K.FRAME)
		# Moulded lamp seats flank the clear space. Return the hard contact
		# to the original jamb line, including past the four corner bends.
		var x := side*gap
		# Close the crescent between the rolled shoulder and the straight
		# edge of the adjacent window. Keep it outside the bore.
		k.box(Vector3(x+side*.053,3.767,0),Vector3(.377,.627,.217),JADE,K.ENAMEL)
		k.solid(Vector3(x,1.872,reach*.5),Vector3(.39,3.744,reach))
		if main and side>0.:
			_inlet()
		else:
			var lamp := Vector3(x,1.78,reach)
			plate(lamp,Vector3(.237,1.225,.124),.112,BRONZE,K.METAL)
			plate(lamp+Z*.064,Vector3(.119,1.064,.048),.057,AMBER,K.LIT)
			k.use(K.CARVING)
			for y: float in [.41,.57,2.94]:
				k.box(Vector3(x,y,reach+.013),Vector3(.241,.061,.045),k.accent,K.ENAMEL)
	# Rebate the three tracks by 12 mm. Their faces stay flush with the
	# original clear width and head, even at the smaller gallery exit.
	k.use(K.CARVING)
	for j in 3:
		var z := .055*j+.069
		for side: float in K.SIDES:
			k.box(Vector3(side*(half+.013),1.686,z),Vector3(.026,3.365,.031),
					NICKEL if j==1 else GASKET,K.METAL)
		k.box(Vector3(0,HEAD+.013,z),Vector3(2.*half-.447,.026,.031),NICKEL,K.METAL)
	k.use(K.FRAME)
	_visor(gap,main)

func _pass_tray() -> void:
	# Keep Orri's pass return in the free bay opposite the sill garden.
	var at := Vector3(2.926,.794,.369)
	k.use(K.FRAME)
	plate(at,Vector3(.914,.756,.502),.148,k.paint)
	k.solid(at,Vector3(.912,.789,.49))
	k.use(K.CARVING)
	plate(at+Vector3(0,.193,.262),Vector3(.718,.146,.087),.069,BRONZE,K.METAL)
	k.box(at+Vector3(0,.193,.309),Vector3(.571,.056,.023),GASKET,K.ENAMEL)
	var fold := at+Vector3(0,-.092,.26)
	k.box(fold,Vector3(.484,.269,.025),LINEN,K.CLOTH)
	for side: float in K.SIDES:
		k.beam(fold+Vector3(side*.236,.12,.018),fold+Vector3(0,-.027,.018),
				.031,.019,BRONZE,K.METAL)
	k.use(K.FRAME)

func _inlet() -> void:
	var seat := STREET_SOCKET-Z*DEPTH
	var shell := Vector3(seat.x,.567,.467)
	plate(shell,Vector3(.366,.711,.241),.11,JADE)
	k.solid(Vector3(seat.x,.566,.532),Vector3(.376,.731,.316))
	# A dark face is usable with or without a street cable. The last flat
	# circle is exactly the coupling plane, not the back of a hollow socket.
	form(seat,Basis.IDENTITY,[
		[.177,.177,-1.,-.162,BRONZE,K.METAL],
		[.177,.177,-1.,-.089,GASKET,K.METAL],
		[.147,.147,-1.,-.069,k.accent,K.ENAMEL],
		[.147,.147,-1.,-.022,NICKEL,K.METAL],
		[.121,.121,-1.,0.,GASKET,K.ENAMEL]],2)
	k.use(K.CARVING)
	for side: float in K.SIDES:
		var foot := Vector3(seat.x+.074*side,0.,.505)
		var r := .058 if side<0. else .041
		pipe(PackedVector3Array([foot+Y*.84,foot+Y*2.764,
				foot+Vector3(0,2.867,-.043),foot+Vector3(0,2.932,-.195)]),
				r,FEED if side<0. else NICKEL,K.ENAMEL)
	for y: float in [1.127,1.94,2.647]:
		k.box(Vector3(seat.x,y,.492),Vector3(.319,.088,.171),BRONZE,K.METAL)
	k.box(Vector3(seat.x,1.94,.588),Vector3(.175,.049,.029),MINT,K.LIT)
	k.use(K.FRAME)

func _visor(gap: float, main: bool) -> void:
	var low := k.kind=="reception"
	var terrace := k.kind=="cafe"
	var projected := low or terrace or (main and k.kind in ["dorm","council"])
	var a := 3.822 if terrace else gap+(.888 if projected else .417)
	var nose := 1.171 if projected else (.863 if main else .671)
	var y := 3.611 if low else (3.738 if terrace else 3.887)
	var plate_centre := Vector3(0,y,(nose+.147)*.5)
	var b := (nose-.147)*.5
	var col := k.paint if projected else IVORY
	form(plate_centre,DECK,[
		[a-.38,b-.096,b-.122,0.,WALNUT,K.WOOD],
		[a-.154,b-.036,b-.051,.067,k.accent,K.ENAMEL],
		[a-.084,b-.014,b-.026,.113,col,K.ENAMEL],
		[a,b,b-.009,.211,col,K.ENAMEL],
		[a-.006,b-.141,b-.152,.324,col,K.ENAMEL,Vector2(0,.105)]],3)
	k.solid(plate_centre+Y*.151,Vector3(2.*a-.27,.302,b*2.))
	k.box(Vector3(0,y+.014,nose-.208),Vector3(2.*gap-.462,.057,.084),SOFT,K.LIT)
	if low or terrace:
		# Two broad inlaid bands on the leading edge, visible from the mat.
		for side: float in K.SIDES:
			var tip := Vector3(side*(gap-.214),y+.169,nose-.015)
			k.box(tip,Vector3(.632,.084,.052),k.accent,K.ENAMEL)
			k.box(tip-X*side*.421,Vector3(.103,.084,.052),PEARL,K.ENAMEL)

func _locker(gap: float, back: bool) -> void:
	k.use(K.FRAME)
	var core := Y*(TOP*.5)
	var size := Vector3(2.*gap,TOP,.252)
	k.solid(core,size)
	k.box(core,size,k.plaster,K.TILE)
	for side: float in K.SIDES:
		k.box(Vector3(side*gap,TOP*.5,0.),Vector3(.391,TOP,.337),JADE,K.ENAMEL)
	var station := Vector3(0,1.964,.171)
	var trade := k.paint if back else IVORY.lerp(k.plaster,.42)
	plate(station,Vector3(3.094,3.647,.347),.426,trade)
	k.solid(station,Vector3(3.094,3.647,.337))
	# Equipment fits inside the pressure liner. A curved set of twin mains
	# leaves the top of the heat exchanger and disappears under the cowl.
	var plenum := station+Vector3(0,.106,.176)
	plate(plenum,Vector3(2.654,1.876,.158),.293,GASKET)
	k.use(K.CARVING)
	for side: float in K.SIDES:
		var case_at := plenum+Vector3(.549*side,0.,.102)
		plate(case_at,Vector3(.991,1.595,.246),.151,IVORY if back else k.paint)
		for i in 5:
			k.box(case_at+Vector3(0.,.336-.168*i,.124),Vector3(.743,.084,.086),
					JADE,K.METAL,Basis(X,.37))
		k.box(case_at+Vector3(0.,.587,.127),Vector3(.375,.045,.033),k.accent,K.ENAMEL)
		var run := Vector3(side*.822,3.154,.41)
		pipe(PackedVector3Array([run-Y*.383,run,run+Vector3(-.132*side,.151,0),
				run+Vector3(-.42*side,.243,0),run+Vector3(-.51*side,.359,0),
				run+Vector3(-.51*side,.405,-.134)]),.063,
				FEED if side<0. else BRONZE,K.METAL)
	k.solid(plenum+Z*.11,Vector3(2.588,1.717,.216))

func _ceiling() -> void:
	k.use(K.FRAME)
	for side: float in K.SIDES:
		var at := Vector3(0,4.09,side*2.56)
		plate(at,Vector3(8.12,.316,.297),.139,JADE,K.ENAMEL,DECK)
		k.solid(Vector3(0,4.07,side*2.56),Vector3(8.12,.26,.25))
		k.box(at-Y*.135,Vector3(7.94,.049,.14),K.HONEY)
		for edge: float in K.SIDES:
			k.box(at+Vector3(edge*2.066,-.133,.117),Vector3(3.51,.058,.043),SOFT,K.LIT)
			var heel := at+X*edge*3.749
			k.box(heel,Vector3(.342,.364,.389),BRONZE,K.METAL)
	k.use(K.FRAME)
