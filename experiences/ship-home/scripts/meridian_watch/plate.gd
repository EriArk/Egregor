# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Sun Orrery. The journal sets the paper angle, frame and binding tape.
const P = preload("../siskin/postcard.gd")
const DIAL := Vector2(117,115)
const SWEEP := .453 # About 4.3 seconds clockwise from twelve.
const RED := Color("ce3120")
const TURQUOISE := Color("00768b")
const SUN := Color("ffcf68")
const TIDE := Color("65ffeb")


static func draw(p: CanvasItem, measured: bool) -> void:
	_hall(p)
	# The stern has cleared the gold rim. The bow passes behind the near
	# cheek of the second lens, leaving the coach and its doors unobscured.
	var first := Vector2(255,105)
	var last := Vector2(384,90)
	_lens(p,first,Vector2(22,49),SUN,1)
	_lens(p,last,Vector2(20,44),TIDE,1)
	_reed(p)
	_lens(p,first,Vector2(22,49),SUN,-1)
	_lens(p,last,Vector2(20,44),TIDE,-1)
	_yoke(p)
	_clock(p,measured)
	if measured:
		_strip(p)


static func _hall(p: CanvasItem) -> void:
	p.draw_polygon(P._points([10,10,431,10,431,216,10,216],Vector2.ZERO),
			PackedColorArray([P.GOLD,Color("398084"),P.PAPER,P.HONEY]))
	# Long shafts of light between the swept ribs of the gallery.
	P._cut(p,Color("fff9dc66"),[130,10,212,10,395,149,281,158])
	P._cut(p,Color("fff9dc40"),[229,10,251,10,405,127,397,137])
	P._cut(p,P.IRON,[10,10,68,10,39,37,26,80,10,101])
	P._cut(p,P.PINE,[10,10,41,10,20,33,10,66])
	P._cut(p,P.INK,[10,103,43,68,74,72,199,151,215,216,10,216])
	P._cut(p,P.JADE,[10,134,42,99,37,196,10,208])
	P._cut(p,P.IRON,[431,10,431,152,396,155,411,89,405,44,381,10])
	P._cut(p,P.INK,[431,10,431,151,413,148,420,78,410,36,391,10])
	P._cut(p,P.GOLD,[385,10,393,10,408,39,414,70,403,38])
	# Only the lower teeth of the suspended wheel enter the print.
	P._cut(p,P.INK,[211,10,398,10,375,27,370,21,354,29,357,37,336,44,
			332,36,313,39,312,47,289,47,289,38,270,34,266,42,245,34,249,26,233,18,227,24])
	P._cut(p,P.RUST,[222,10,388,10,352,25,318,32,286,32,254,25])
	P._cut(p,P.HONEY,[231,10,382,10,345,22,317,27,287,27,259,21])
	P._cut(p,P.PINE,[244,10,368,10,336,18,305,21,276,18])

	# The high return walk and the straight span below it.
	P._cut(p,P.IRON,[167,143,222,156,286,162,350,157,431,128,431,216,179,216])
	P._cut(p,P.INK,[176,155,230,167,288,173,353,167,431,139,431,216,197,216])
	P._stroke(p,P.MINT,3,[193,153,231,161,287,167,351,161,427,134])
	P._cut(p,P.HONEY,[10,199,431,149,431,216,10,216])
	P._cut(p,P.GOLD,[10,199,431,149,431,161,10,213])
	P._cut(p,P.RUST,[19,216,431,167,431,216])
	P._cut(p,P.INK,[115,216,431,178,431,216])
	P._cut(p,P.PINE,[214,216,431,191,431,216])
	P._stroke(p,P.HONEY,4,[264,212,309,207,341,192,416,184])


# Two inclined half-hoops with a gap at each tip, as on the optical bench.
static func _lens(p: CanvasItem, at: Vector2, radii: Vector2, dye: Color, side: int) -> void:
	var bow := PackedVector2Array()
	for i in 19:
		var a := lerpf(-1.19,1.19,i/18.)
		bow.append(at+Vector2(side*radii.x*cos(a)-4.*sin(a),radii.y*sin(a)))
	p.draw_polyline(bow,P.PINE,9,true)
	p.draw_polyline(bow,dye,5,true)
	for tip: Vector2 in [bow[0],bow[-1]]:
		p.draw_circle(tip,4.5,P.PINE,true,-1,true)
		p.draw_circle(tip,2.5,P.LIGHT,true,-1,true)
	var stud := bow[9]
	P._cut(p,P.INK,[-7,0,0,-8,7,0,0,8],stud)
	P._cut(p,dye,[-4,0,0,-5,4,0,0,5],stud)


# Reed 03 in profile. The pale impact shell wraps up to the windshield.
static func _reed(p: CanvasItem) -> void:
	P._cut(p,P.LIGHT,[206,110,251,103,286,99,285,105,250,108])
	P._cut(p,P.MINT,[224,120,285,109,292,113])
	P._cut(p,P.INK,[274,95,280,86,287,82,313,79,313,74,321,73,323,78,
			343,76,354,78,364,85,366,91,371,96,368,103,359,108,291,117,280,114,275,107])
	P._cut(p,P.PINE,[278,96,286,86,342,79,354,82,363,91,365,100,356,105,290,113,280,109])
	P._cut(p,P.JADE,[282,91,287,85,342,79,352,81,337,85])
	P._stroke(p,P.GOLD,3,[281,91,343,83,352,84])
	P._cut(p,P.INK,[279,95,340,87,352,86,362,92,343,98,278,105])
	P._cut(p,P.LIGHT,[338,99,363,93,367,97,365,101,356,105,340,107])
	P._cut(p,P.MINT,[342,89,352,88,357,91,343,94])
	for x: int in [284,296,326]:
		var at := Vector2(x,95-(x-284)*.12)
		P._cut(p,P.MINT,[0,0,9,-1,9,5,0,6],at)
	P._cut(p,P.PAPER,[307,89,324,87,324,108,307,110])
	P._cut(p,P.IRON,[309,92,322,90,322,99,309,101])
	P._stroke(p,P.PAPER,2.5,[315,91,315,101])
	P._stroke(p,P.PINE,2.5,[315,101,315,109])
	P._stroke(p,P.GOLD,3,[284,111,340,104])
	p.draw_circle(Vector2(346,101),3.5,P.HONEY,true,-1,true)
	p.draw_circle(Vector2(281,107),3,P.FLARE,true,-1,true)


static func _yoke(p: CanvasItem) -> void:
	# Bronze posts pass behind the trunnions and meet the cropped plinth.
	for s in [-1,1]:
		var at := DIAL+Vector2(90*s,0)
		P._cut(p,P.INK,[-9,0,9,0,13,88,-13,88],at)
		P._cut(p,P.HONEY,[-5,0,4,0,7,88,-8,88],at)
		P._cut(p,P.GOLD,[-5,18,-1,14,-3,86,-8,88],at)
	P._cut(p,P.INK,[14,216,14,204,24,196,204,196,219,204,225,216])
	P._cut(p,P.JADE,[20,207,26,200,202,200,214,207])
	P._stroke(p,P.GOLD,4,[19,211,218,211])
	p.draw_arc(DIAL,90,PI,TAU,48,P.INK,11,true)
	p.draw_arc(DIAL,90,PI,TAU,48,P.HONEY,5,true)
	p.draw_arc(DIAL,90,3.45,4.49,18,P.GOLD,5,true)
	for a: float in [-.88,-.19,.19,.88]:
		var ray := Vector2.UP.rotated(a)
		p.draw_line(DIAL+ray*77,DIAL+ray*94,P.INK,10,true)
		p.draw_line(DIAL+ray*81,DIAL+ray*92,P.GOLD,4,true)
	for s in [-1,1]:
		var at := DIAL+Vector2(90*s,0)
		p.draw_circle(at,13,P.INK,true,-1,true)
		p.draw_circle(at,9,P.GOLD,true,-1,true)
		p.draw_circle(at,5,P.PINE,true,-1,true)
	P._cut(p,P.INK,[104,26,117,12,130,26,117,40])
	P._cut(p,P.GOLD,[108,26,117,17,126,26,117,35])
	p.draw_circle(Vector2(117,26),4,P.RUST,true,-1,true)
	p.draw_circle(Vector2(117,204),10,P.INK,true,-1,true)
	p.draw_arc(Vector2(117,204),6,0.,TAU,20,P.GOLD,3,true)


static func _clock(p: CanvasItem, measured: bool) -> void:
	# Stepped green casting, rolled brass lip and a deep seat for the enamel.
	p.draw_circle(DIAL+Vector2(0,3),83,P.INK,true,-1,true)
	p.draw_circle(DIAL,82,P.INK,true,-1,true)
	p.draw_circle(DIAL,79,P.PINE,true,-1,true)
	p.draw_arc(DIAL,77,2.79,5.32,38,P.JADE,4,true)
	p.draw_circle(DIAL,75,P.HONEY,true,-1,true)
	p.draw_arc(DIAL,72,2.82,5.76,40,P.GOLD,6,true)
	p.draw_arc(DIAL,72,3.51,4.16,14,P.LIGHT,3,true)
	p.draw_arc(DIAL,72,.32,1.39,18,P.RUST,4,true)
	p.draw_circle(DIAL,69,P.INK,true,-1,true)
	p.draw_circle(DIAL,66,P.PAPER,true,-1,true)
	p.draw_circle(DIAL+Vector2(1,3),62,P.LIGHT,true,-1,true)
	p.draw_arc(DIAL,49,0.,TAU,60,Color("e4b973"),2,true)
	for i in 60:
		var ray := Vector2.UP.rotated(TAU*i/60.)
		if i%5 == 0:
			p.draw_line(DIAL+ray*52,DIAL+ray*63,P.INK,4,true)
		else:
			p.draw_line(DIAL+ray*60,DIAL+ray*63,P.IRON,1.6,true)
	# The two short blades sit below the open sights of the sweeps.
	_blade(p,4.34,33.,8.)
	_blade(p,1.81,46.,6.)
	_sweep(p,-.82,RED)
	if measured:
		P._cut(p,Color("99f5cfad"),[0,0,0,-48,10,-47,21,-43],DIAL)
		p.draw_arc(DIAL,48,-PI*.5,-PI*.5+SWEEP,12,TURQUOISE,3.5,true)
	_sweep(p,SWEEP if measured else 0.,TURQUOISE)
	p.draw_circle(DIAL,9,P.INK,true,-1,true)
	p.draw_circle(DIAL,6.5,P.GOLD,true,-1,true)
	p.draw_circle(DIAL,3,P.RUST,true,-1,true)


static func _blade(p: CanvasItem, angle: float, reach: float, width: float) -> void:
	var ray := Vector2.UP.rotated(angle)
	p.draw_line(DIAL,DIAL+ray*reach,P.INK,width,true)
	p.draw_line(DIAL+ray*13,DIAL+ray*(reach-4.),P.GOLD,2.,true)


static func _sweep(p: CanvasItem, angle: float, dye: Color) -> void:
	var ray := Vector2.UP.rotated(angle)
	var tail := DIAL-ray*17
	var eye := DIAL+ray*55
	p.draw_line(tail,DIAL+ray*64,dye,4.6,true)
	p.draw_circle(tail,5,dye,true,-1,true)
	p.draw_circle(tail,2.3,P.GOLD,true,-1,true)
	p.draw_circle(eye,7.5,dye,true,-1,true)
	p.draw_circle(eye,3.5,P.LIGHT,true,-1,true)


static func _strip(p: CanvasItem) -> void:
	# A single interval between the rims, then five seconds of level trace.
	P._cut(p,P.INK,[199,168,392,146,412,156,419,194,208,216])
	P._cut(p,P.LIGHT,[196,163,389,141,408,152,405,158,411,163,407,169,
			413,174,409,180,415,186,202,211])
	P._cut(p,P.PAPER,[202,204,410,179,415,186,202,211])
	P._cut(p,P.HONEY,[389,141,408,152,391,157])
	P._cut(p,P.MINT,[249,173,310,166,312,184,251,191])
	P._stroke(p,TURQUOISE,4.5,[231,193,251,191,249,173,310,166,312,184,383,176])
	P._cut(p,P.INK,[207,159,222,157,225,180,219,187,210,182])
	P._cut(p,P.HONEY,[210,161,219,160,221,179,217,182,213,179])
	p.draw_circle(Vector2(216,168),3.5,P.LIGHT,true,-1,true)
