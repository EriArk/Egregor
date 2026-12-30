# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Watch tree. The book supplies the tilt, paper border and strip of tape.
const P = preload("../siskin/postcard.gd")


static func draw(p: CanvasItem, measured: bool) -> void:
	_canopy(p)
	_lookout(p)
	_walkway(p)
	_recorder(p,measured)
	if measured:
		_tracing(p)


static func _canopy(p: CanvasItem) -> void:
	p.draw_polygon(P._points([10,10,431,10,431,216,10,216],Vector2.ZERO),
			PackedColorArray([P.IRON,P.JADE,P.PAPER,P.GOLD]))
	p.draw_circle(Vector2(114,88),57,Color("ffda8538"))
	p.draw_circle(Vector2(114,88),49,Color("ffda85"),true,-1,true)
	P._cut(p,Color("fff9dc88"),[57,87,165,71,194,72,147,79,105,80])
	P._cut(p,Color("fff9dc78"),[229,42,259,34,280,33,295,28,340,26,316,34,282,36])
	P._cut(p,P.JADE,[10,115,58,97,79,106,96,127,158,123,181,99,215,95,
			231,114,365,127,394,106,421,99,431,86,431,216,10,216])
	# The split trunk frames the glass. Keep the binding tape above the fork.
	P._cut(p,P.INK,[10,10,212,10,181,20,148,25,135,33,115,31,94,40,69,39,
			49,68,78,51,117,44,153,31,139,44,88,57,59,77,48,104,58,140,
			93,169,57,167,39,148,32,177,10,188,10,136,23,108,26,73,10,50])
	P._cut(p,P.PINE,[10,10,173,10,140,16,117,26,96,23,62,33,49,55,56,30,24,42,10,38])
	P._cut(p,P.JADE,[10,10,106,10,74,19,53,17,28,29,34,19,10,22])
	P._cut(p,P.PINE,[10,67,28,86,25,122,10,156])
	P._cut(p,P.RUST,[39,91,46,78,41,112,56,143,38,127])
	P._cut(p,P.INK,[130,18,161,18,181,27,150,29])
	P._cut(p,P.PINE,[161,18,183,15,195,22,180,25])
	P._cut(p,P.INK,[151,23,165,23,173,38,171,52,165,35,158,41])


static func _lookout(p: CanvasItem) -> void:
	# The two pendant lights, ring sight and bank of five lamps on the terrace.
	P._stroke(p,P.INK,5,[64,135,64,67,111,57,158,63,158,135])
	P._stroke(p,P.HONEY,3,[63,65,111,55,160,61])
	for at: Vector2 in [Vector2(65,79),Vector2(158,75)]:
		p.draw_circle(at,13,Color("99f5cf55"))
		P._cut(p,P.INK,[-7,-9,7,-9,8,6,0,13,-8,6],at)
		P._cut(p,P.MINT,[-4,-6,4,-6,5,3,0,8,-5,3],at)
	P._stroke(p,P.INK,6,[111,99,111,126])
	p.draw_arc(Vector2(111,92),17,0,TAU,24,P.INK,4,true)
	P._cut(p,P.INK,[81,98,130,78,135,73,143,88,137,87,84,104])
	P._stroke(p,P.PINE,4,[103,94,131,83])
	P._stroke(p,P.MINT,4,[134,74,141,88])
	P._cut(p,P.INK,[37,131,74,114,148,111,181,127,163,141,110,145,65,141])
	P._cut(p,P.PINE,[40,131,112,135,177,127,163,136,109,141,60,137])
	for i in 5:
		p.draw_circle(Vector2(81+i*15,124-i),4.5,P.GOLD,true,-1,true)
	P._cut(p,P.INK,[42,138,66,138,87,160,102,143,118,143,86,181,52,188,70,166])


static func _walkway(p: CanvasItem) -> void:
	# Sagging handrails lead from the lookout to the boards under the recorder.
	P._cut(p,P.INK,[151,129,179,139,224,149,228,175,177,151,150,136])
	P._stroke(p,P.HONEY,4,[154,132,182,142,212,149])
	P._stroke(p,P.INK,3,[157,99,178,114,205,122])
	P._stroke(p,P.INK,4,[178,110,178,146])
	P._cut(p,P.INK,[10,172,201,149,431,135,431,216,10,216])
	P._cut(p,P.HONEY,[10,178,190,155,431,141,431,216,10,216])
	P._cut(p,P.GOLD,[10,178,190,155,142,169,10,191])
	P._stroke(p,P.RUST,4,[11,196,200,166,427,150])
	P._stroke(p,P.RUST,4,[66,214,265,178,429,170])
	P._cut(p,P.INK,[156,216,214,199,372,177,431,184,431,205,314,216])


static func _recorder(p: CanvasItem, measured: bool) -> void:
	# Crop the legs at the edge of the print. Both loops disappear behind the case.
	P._cut(p,P.INK,[235,184,263,184,231,216,202,216])
	P._cut(p,P.RUST,[238,197,248,197,227,216,215,216])
	P._cut(p,P.INK,[340,182,366,179,406,216,373,216])
	P._cut(p,P.RUST,[358,186,373,190,396,216,382,216])
	P._stroke(p,P.INK,7,[221,63,195,84,187,115,192,153,203,165,217,148])
	P._stroke(p,P.INK,7,[381,63,407,81,418,110,418,141,407,155,391,140])
	P._stroke(p,P.INK,10,[265,80,267,55,275,49,305,47,314,52,319,77])
	P._stroke(p,P.HONEY,4,[275,48,305,46])
	P._cut(p,P.INK,[207,72,229,39,263,67,265,80,246,90])
	P._cut(p,P.HONEY,[230,47,257,68,260,79,243,80])
	P._cut(p,P.INK,[325,76,333,56,364,31,389,57,370,78])
	P._cut(p,P.HONEY,[330,72,337,57,364,38,349,72])
	P._cut(p,P.INK,[199,89,210,78,367,65,388,70,396,81,404,169,395,183,382,193,222,206,209,195])
	P._cut(p,P.RUST,[364,69,385,74,392,82,400,168,389,182,378,166])
	P._cut(p,P.GOLD,[204,91,213,82,366,69,378,80,387,178,379,189,224,201,213,191])
	P._cut(p,P.PINE,[210,94,216,87,364,75,373,83,381,176,374,184,227,196,219,188])
	_bell(p,Vector2(213,61),-1)
	_bell(p,Vector2(379,49),1)
	P._stroke(p,P.INK,6,[232,119,230,151,235,156,350,147,354,141,349,110])
	P._stroke(p,P.HONEY,2.5,[232,119,230,151,235,156,350,147,354,141,349,110])
	P._cut(p,P.RUST,[281,147,307,145,310,154,284,156])
	for at: Vector2 in [Vector2(232,153),Vector2(352,144)]:
		p.draw_circle(at,5,P.GOLD,true,-1,true)
	_reel(p,Vector2(257,119),-2.12)
	_reel(p,Vector2(329,113),-.74)
	P._cut(p,P.GOLD,[280,89,291,94,302,87,300,97,293,100,292,107,289,101,282,99])
	_gauge(p,Vector2(261,176),P.GOLD,measured)
	_gauge(p,Vector2(333,170),P.MINT,false)


# Folded brass lips and recessed diaphragms, turned out from the handle.
static func _bell(p: CanvasItem, at: Vector2, side: int) -> void:
	var lip := P._points([-7,-34,7,-34,12,-28,20,-28,29,-19,28,-10,34,-5,34,6,
			28,11,28,20,18,29,10,28,5,34,-6,34,-11,28,-20,28,-29,18,-28,10,
			-34,5,-34,-7,-28,-12,-28,-20,-18,-29,-11,-28],Vector2.ZERO)
	p.draw_colored_polygon(Transform2D(0.,at)*lip,P.INK)
	p.draw_colored_polygon(Transform2D(0.,Vector2(.86,.86),0.,at)*lip,P.GOLD)
	p.draw_circle(at,23,P.HONEY,true,-1,true)
	P._cut(p,P.RUST,[-22,-6,-13,-18,2,-23,17,-15,23,-2,16,9,1,2,-18,10],at)
	P._cut(p,P.LIGHT,[-22,8,-15,13,0,17,13,13,20,10,12,19,-3,22,-16,17],at)
	var centre := at+Vector2(-5*side,3)
	p.draw_circle(centre,12,P.INK,true,-1,true)
	p.draw_circle(centre,8,P.MINT,true,-1,true)
	p.draw_circle(centre,4.5,P.HONEY,true,-1,true)


static func _reel(p: CanvasItem, at: Vector2, phase: float) -> void:
	p.draw_circle(at,30,P.INK,true,-1,true)
	p.draw_arc(at,24,0,TAU,30,P.GOLD,5,true)
	for i in 3:
		var spoke := Vector2.from_angle(phase+TAU*i/3.)
		p.draw_line(at,at+spoke*23,P.PAPER,8,true)
	p.draw_circle(at,9,P.PINE,true,-1,true)
	p.draw_circle(at,5,P.GOLD,true,-1,true)
	p.draw_circle(at+Vector2.from_angle(phase)*23,4,P.FLARE,true,-1,true)


static func _gauge(p: CanvasItem, at: Vector2, tint: Color, raised: bool) -> void:
	P._cut(p,P.INK,[-34,-10,-29,-15,26,-19,32,-14,34,9,29,14,-26,18,-32,13],at)
	P._cut(p,tint,[-29,-8,-26,-11,24,-15,28,-11,29,7,26,10,-24,14,-28,10],at)
	p.draw_arc(at+Vector2(0,9),17,-2.77,-.54,12,P.RUST,2.5,true)
	P._stroke(p,P.INK,4,[0,8,11 if raised else -14,-6 if raised else -2],at)
	p.draw_circle(at+Vector2(0,8),4,P.INK,true,-1,true)


static func _tracing(p: CanvasItem) -> void:
	# First the long room, then the short strike. The fold follows the plank.
	P._cut(p,P.INK,[20,170,155,149,178,157,189,203,105,216,26,216])
	P._cut(p,P.LIGHT,[18,165,154,145,174,155,183,198,62,216,27,216])
	P._cut(p,P.HONEY,[154,145,174,155,157,160])
	P._stroke(p,P.RUST,3.5,[32,183,58,179,63,175,68,163,73,185,79,170,84,179,89,171,95,174,162,164])
	P._stroke(p,P.PINE,3.5,[36,205,103,195,110,192,116,177,121,200,126,187,132,191,169,185])
