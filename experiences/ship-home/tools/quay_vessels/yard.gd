# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://tools/pier03/ferry/atelier.gd"
## Reuse the Reed ferry's shop tools and palette, in a +X-forward frame.
## These lofts are the dimensions of the three new small craft. Stations
## carry longitudinal position, half beam, sheer and depth below the deck.
const Boat := preload("res://scripts/quay_vessels/boat.gd")
const HANDS := [-1.,1.]
const FLAT := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)
const END := Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
enum { PACKET, WHEEL, JET }
enum { FIXED, DRIVE, ROD, SHOE, LIGHT }
const SECTIONS := [
	[Vector4(-5.84,.44,.223,1.07),Vector4(-5.51,.805,.143,1.23),
	 Vector4(-4.77,.987,.021,1.41),Vector4(-4.35,.987,0.,1.47),
	 Vector4(-2.19,.987,0.,1.49),Vector4(-1.81,1.39,0.,1.49),
	 Vector4(-1.21,1.68,0.,1.49),Vector4(1.29,1.68,0.,1.49),
	 Vector4(2.78,1.59,.014,1.44),Vector4(4.,1.343,.089,1.36),
	 Vector4(5.04,.921,.214,1.21),Vector4(5.76,.435,.382,1.073),
	 Vector4(6.13,.069,.545,.984)],
	[Vector4(-4.11,1.323,.04,1.14),Vector4(-3.91,1.55,.0,1.26),
	 Vector4(-3.35,1.657,.0,1.29),Vector4(-1.29,1.68,.0,1.29),
	 Vector4(1.32,1.68,.0,1.29),Vector4(3.12,1.646,.0,1.29),
	 Vector4(4.58,1.52,.062,1.237),Vector4(5.18,1.292,.135,1.183),
	 Vector4(5.62,.87,.236,1.08),Vector4(5.84,.317,.301,1.)],
	[Vector4(-5.01,1.27,.087,1.337),Vector4(-4.67,1.546,.065,1.48),
	 Vector4(-3.91,1.68,.0,1.536),Vector4(-1.38,1.68,.0,1.536),
	 Vector4(1.42,1.68,.0,1.536),Vector4(3.16,1.632,.038,1.511),
	 Vector4(4.35,1.389,.188,1.372),Vector4(5.61,.926,.373,1.213),
	 Vector4(5.94,.657,.441,1.093)]
]
# Height fraction, half beam fraction and colour of the band above.
const LINES := [[.0,.31,"keel"],[.12,.64,"keel"],[.293,.855,"border"],
		[.407,.918,"copper"],[.445,.94,"pearl"],[.49,.954,"sea"],
		[.802,.989,"honey"],[.835,.998,"depth"],[.91,1.,"black"],
		[.972,1.,"brass"],[1.,.99,"wood"]]
var family: int
var passenger: bool
var far: bool
var sections: Array
var joint := FIXED

func setup(which: int, ferry: bool, simple: bool) -> void:
	family = which
	passenger = ferry
	far = simple
	sections = SECTIONS[family]

func use(key: String, shade := 1.) -> void:
	super.use("lens" if key=="screen" else key,shade)
	if key=="screen": color.a = 1.
	v.y += joint*8.

func plank(p: Vector3, size: Vector3, key: String, r := .0, edge := .0) -> void:
	box(p,Vector3(size.x,size.z,size.y),key,.0 if far else r,.0 if far else edge,FLAT,2)

func badge(p: Vector3, size: Vector3, key: String, r := .0, rot := I) -> void:
	box(p,size,key,.0 if far else r,.0 if far else .011,rot,2)

func hoop(p: Vector3, a: Vector3, c: Vector3, radius: float, key: String, count := 20) -> void:
	var points := PackedVector3Array()
	if far: count = mini(10,count)
	for j in count:
		var t := j*TAU/count
		points.append(p+a*cos(t)+c*sin(t))
	tube(points,radius,key,true,4 if far else 7)

func span_at(x: float) -> Vector4:
	for j in range(1,sections.size()):
		var a: Vector4 = sections[j-1]
		var e: Vector4 = sections[j]
		if x <= e.x:
			return a.lerp(e,clampf((x-a.x)/(e.x-a.x),.0,1.))
	return sections.back()

func at(s: Vector4, height: float, width: float, hand: float) -> Vector3:
	var rake := (-.57 if s.x>.0 else .28)*pow(absf(s.x)/6.,4.)
	return Vector3(s.x+rake*(1.-height),lerpf(-s.w,s.z,height),hand*s.y*width)

func row_at(x: float, y: float, inset: float, hand: float) -> Vector3:
	var s := span_at(x)
	return Vector3(x,s.z+y,hand*(s.y-inset))

func gather(h: float, width: float, hand: float) -> PackedVector3Array:
	var row := PackedVector3Array()
	for section: Vector4 in sections:
		row.append(at(section,h,width,hand))
	return row

func planking() -> void:
	var levels := [0,2,4,5,7,8,10] if far else range(LINES.size())
	for hand: float in HANDS:
		var last := PackedVector3Array()
		var finish_key := "keel"
		for layer: int in levels:
			var line: Array = LINES[layer]
			var row := gather(line[0],line[1],hand)
			if not last.is_empty(): grid([last,row],finish_key,hand)
			finish_key = line[2]
			last = row
		if not far:
			tube(gather(.932,1.006,hand),.044,"black",false,6)
			tube(gather(.971,1.001,hand),.018,"lightgold",false,5)
			tube(gather(.736,.989,hand),.014,"pool",false,4)
	grid([gather(.0,.31,-1.),gather(.0,.31,1.)],"keel")
	grid([gather(1.,.99,-1.),gather(1.,.99,1.)],"wood",-1.)
	for index: int in [0,-1]:
		var path := PackedVector3Array()
		for hand: float in HANDS:
			for j: int in levels:
				var line: Array = LINES[j]
				path.append(at(sections[index],line[0],line[1],hand))
			if hand<.0: path.reverse()
		disk(path,"sea",X if index==-1 else -X)
	var stem: Vector4 = sections[-1]
	var foot := at(stem,.12,.0,1.)
	var top := at(stem,1.,.0,1.)
	rod(foot+X*.04,top+X*.04,.074,"brass",8,.094)
	rod(top+Y*.023,top+Y*.136,.084,"bronzite",8,.106)
	rod(top+Y*.136,top+Y*.22,.062,"warm",8,.049)

# Fixed, twin bitts above the hawse. Keep both ends of the line on
# the vessel. The host can move it away from the wharf at any time.
func cleat(x: float, hand: float) -> void:
	var p := row_at(x,.0,.245,hand)
	plank(p+Y*.042,Vector3(.41,.087,.264),"bronzite",.023)
	rod(p+Y*.075,p+Y*.21,.073,"brass",7)
	rod(p+Y*.211-X*.187,p+Y*.211+X*.187,.041,"lightgold",7)
	if not far:
		for i in 2:
			hoop(p+Y*(.116+i*.045),X*.096,Z*.096,.022,"tan",10)

func rails() -> void:
	# No rail or equipment above the central loading and boarding patch.
	for hand: float in HANDS:
		var points := PackedVector3Array()
		var lower := PackedVector3Array()
		for x: float in [1.46,2.68,3.77,4.73,5.38]:
			var p := row_at(x,.0,.102,hand)
			var high := .51 if x<3. else .611
			points.append(p+Y*high)
			lower.append(p+Y*high*.5)
			rod(p,p+Y*high,.026,"steel",5)
			if not far: rod(p,p+Y*.106,.054,"bronzite",7,.045)
		tube(points,.037,"brass",false,6)
		if not far: tube(lower,.019,"steel",false,5)
		cleat(3.11,hand)
		if not far: cleat(-1.381,hand)
		for x: float in [1.866,2.34]:
			var p := row_at(x,.0,.088,hand)
			p -= X*.044
			# A soft bumper lashed to the rail, recessed into the rub strip.
			var centre := Vector3(x,-.373,hand*1.659)
			rod(centre-Y*.208,centre+Y*.117,.094,"black",8)
			if not far:
				rod(centre-Y*.08,centre-Y*.014,.098,"steel",8)
				tube(PackedVector3Array([p+Y*.255,centre+Y*.399,centre+Y*.109]),.017,"tan",false,4)
	if far: return
	for hand: float in HANDS:
		var path := PackedVector3Array()
		for j in 20:
			var x := lerpf(3.11,5.064,float(j)/19.)
			var p := row_at(x,.025,.245+.046*sin(j*.53),hand)
			p.y += .098*pow(absf(j/9.5-1.),5.)
			path.append(p)
		tube(path,.029,"tan",false,6)
		var end := row_at(5.064,.1,.228,hand)
		rod(end-Y*.11,end+Y*.067,.095,"brass",9,.089)
		hoop(end+Y*.054,X*.098,Z*.098,.022,"tan",12)
