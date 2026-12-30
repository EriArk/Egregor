# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Three prints for the same paper mount. The book supplies the tilt and tape.
const P = preload("../siskin/postcard.gd")
const Watch = preload("plate.gd")
const WALNUT := Color("733732")
const OLD_BRASS := Color("c69a57")


static func draw(p: CanvasItem, outcome: String) -> void:
	match outcome:
		"public": _window(p)
		"science": _desk(p)
		"private": _bench(p)


# Tisa's view through Reed's window. The two optical rims are now on
# opposite sides of the passenger, with the old concourse visible between.
static func _window(p: CanvasItem) -> void:
	p.draw_polygon(P._points([10,10,431,10,431,216,10,216],Vector2.ZERO),
			PackedColorArray([P.GOLD,P.HONEY,P.LIGHT,P.PAPER]))
	P._cut(p,P.LIGHT,[16,132,401,113,423,163,27,186])
	P._cut(p,P.JADE,[28,139,402,121,401,127,29,149])
	P._cut(p,P.IRON,[25,158,127,147,333,140,410,134,401,198,29,196])
	for x: int in [138,304]:
		var arch := Vector2(x,103-(x-138)*.05)
		p.draw_arc(arch,74,PI,TAU,28,P.PINE,13,true)
		p.draw_arc(arch,68,PI,TAU,28,P.HONEY,4,true)
		P._stroke(p,P.PINE,9,[-74,0,-74,64],arch)
		P._stroke(p,P.PINE,9,[74,0,74,64],arch)
	P._cut(p,WALNUT,[18,10,417,10,416,31,24,50])
	P._cut(p,P.HONEY,[24,42,416,23,415,28,24,47])
	P._cut(p,P.INK,[25,48,417,29,417,35,25,54])
	for at: Vector2 in [Vector2(137,82),Vector2(307,73)]:
		P._stroke(p,P.INK,4,[0,-40,0,-9],at)
		P._cut(p,P.INK,[-18,-7,0,-17,18,-7,12,11,0,16,-12,11],at)
		P._cut(p,P.LIGHT,[-13,-5,13,-5,8,9,0,12,-8,9],at)
		P._cut(p,P.GOLD,[-17,-7,0,-14,17,-7],at)
	# The alternating upholstery from the café photograph.
	for i in 5:
		var at := Vector2(121+i*50,143-i*2)
		P._cut(p,WALNUT,[-21,32,-21,0,-16,-6,16,-6,21,-1,21,32,15,32,15,13,-15,13,-15,32],at)
		P._cut(p,P.JADE if i%2 == 0 else P.RUST,[-16,-2,16,-2,16,9,-16,9],at)
	_clock(p,Vector2(221,93))
	Watch._lens(p,Vector2(146,107),Vector2(68,76),Watch.SUN,-1)
	Watch._lens(p,Vector2(298,92),Vector2(57,58),Watch.TIDE,1)
	P._cut(p,Color("fff9dc55"),[48,39,70,24,155,174,130,179])
	P._cut(p,Color("fff9dc42"),[315,22,329,20,406,113,406,134])
	_frame(p)


static func _clock(p: CanvasItem, at: Vector2) -> void:
	for side in [-1,1]:
		var pin := at+Vector2(14*side,0)
		P._stroke(p,P.INK,7,[0,-66,0,-45],pin)
		P._stroke(p,P.GOLD,3,[0,-66,0,-45],pin)
	p.draw_arc(at+Vector2(0,54),4.5,0.,TAU,18,P.RUST,3,true)
	p.draw_circle(at,53,P.INK,true,-1,true)
	p.draw_circle(at,49,P.HONEY,true,-1,true)
	p.draw_arc(at,47,2.92,5.44,26,P.GOLD,5,true)
	p.draw_circle(at,44,P.PINE,true,-1,true)
	p.draw_circle(at,41,P.LIGHT,true,-1,true)
	for i in 12:
		var ray := Vector2.UP.rotated(i*TAU/12.)
		p.draw_line(at+ray*33,at+ray*39,P.INK,3.5,true)
	P._stroke(p,P.INK,6,[-15,-10,0,0,24,-15],at)
	# The open sights in the old print are forty seconds apart.
	for i in 2:
		var ray := Vector2.UP.rotated(.20+TAU*i/3.)
		var dye := Watch.TURQUOISE if i == 0 else Watch.RED
		p.draw_line(at-ray*11,at+ray*38,dye,3.6,true)
		p.draw_circle(at+ray*31,5.5,dye,true,-1,true)
		p.draw_circle(at+ray*31,2.6,P.LIGHT,true,-1,true)
	p.draw_circle(at,6,P.INK,true,-1,true)
	p.draw_circle(at,3.5,P.GOLD,true,-1,true)


static func _frame(p: CanvasItem) -> void:
	# Wrap the corners of the glass without changing the book's transform.
	P._cut(p,P.INK,[10,10,431,10,431,183,404,183,404,53,393,36,374,30,
			65,44,47,51,36,66,36,196,10,196])
	P._cut(p,P.INK,[10,180,431,161,431,216,10,216])
	P._cut(p,P.PINE,[10,10,431,10,431,166,414,166,414,50,401,30,378,20,
			63,34,40,42,25,64,25,179,10,179])
	P._stroke(p,P.GOLD,4,[29,177,29,65,43,46,64,38,376,24,398,32,410,52,410,163])
	P._stroke(p,P.INK,9,[30,162,410,145])
	P._stroke(p,P.HONEY,5,[30,161,410,144])
	P._stroke(p,P.LIGHT,2,[50,159,387,144])
	P._cut(p,P.RUST,[10,190,431,169,431,216,10,216])
	P._cut(p,P.HONEY,[10,190,431,169,431,180,10,202])
	P._cut(p,P.PINE,[10,207,431,185,431,216,10,216])
	# An apple from Reed's welcome tray catches the light on the sill.
	P._cut(p,WALNUT,[71,196,156,187,184,191,145,200,86,203])
	P._stroke(p,P.INK,4,[117,164,116,152,121,145])
	P._cut(p,P.PINE,[116,155,103,154,90,142,105,142,113,146])
	P._cut(p,P.INK,[116,159,130,154,142,159,147,171,143,184,133,195,121,194,
			108,198,97,190,90,175,92,163,103,156])
	P._cut(p,P.RUST,[116,163,130,158,139,162,143,173,138,184,131,191,120,190,107,194,97,184,94,170,101,161])
	P._cut(p,P.FLARE,[116,163,130,158,139,162,130,176,112,188,101,185,94,170,101,161])
	P._cut(p,P.LIGHT,[100,172,102,165,111,164,106,172])


static func _desk(p: CanvasItem) -> void:
	p.draw_polygon(P._points([10,10,431,10,431,216,10,216],Vector2.ZERO),
			PackedColorArray([P.HONEY,P.GOLD,P.RUST,WALNUT]))
	P._stroke(p,WALNUT,3,[420,19,418,72,425,151])
	P._stroke(p,P.HONEY,3,[204,214,330,206,412,198])
	P._cut(p,P.PAPER,[10,10,83,10,235,216,136,216,10,60])
	P._cut(p,P.INK,[29,46,382,17,397,28,409,178,398,190,55,215,39,204])
	P._cut(p,P.PINE,[31,43,380,14,393,24,405,174,394,185,53,211,40,201])
	P._stroke(p,OLD_BRASS,2,[50,74,47,54,377,27,391,168,381,174,152,191])
	P._cut(p,Color("99f5cf36"),[31,43,102,37,227,198,136,204,34,99])
	# The previous cup left a ring in the sun.
	var cup := Vector2(58,45)
	p.draw_arc(cup+Vector2(56,3),24,-1.12,3.84,32,OLD_BRASS,3,true)
	p.draw_circle(cup+Vector2(5,5),30,P.INK,true,-1,true)
	p.draw_arc(cup+Vector2(28,-4),11,-2.,1.9,18,P.PAPER,7,true)
	p.draw_circle(cup,29,P.PAPER,true,-1,true)
	p.draw_circle(cup,24,P.LIGHT,true,-1,true)
	p.draw_circle(cup,21,WALNUT,true,-1,true)
	p.draw_circle(cup+Vector2(0,-2),18,P.INK,true,-1,true)
	p.draw_arc(cup,17,.4,1.8,14,P.HONEY,3,true)
	_readings(p)
	_loupe(p)
	# A stub of charcoal with the wood pared back on one side.
	P._cut(p,P.INK,[18,190,124,161,167,158,136,181,30,212,21,205])
	P._cut(p,P.IRON,[20,192,126,163,133,175,25,207])
	P._cut(p,P.INK,[24,200,130,170,134,177,25,208])
	P._stroke(p,P.MINT,2,[27,192,115,168])
	P._cut(p,P.GOLD,[123,163,155,160,157,165,132,178,133,169,128,171,129,166])
	P._cut(p,P.HONEY,[133,169,155,162,157,165,132,178])
	P._cut(p,P.INK,[150,160,168,157,154,166])


# One turquoise interval, as on the recorder. The red beat continues
# across the five seconds after the stern clears the second band.
static func _readings(p: CanvasItem) -> void:
	P._cut(p,P.INK,[39,86,341,47,355,143,56,184,39,166])
	P._cut(p,P.LIGHT,[51,79,353,40,348,50,357,57,352,66,360,74,355,83,
			362,90,358,99,365,107,361,116,368,124,364,136,65,176,53,163])
	P._cut(p,P.PAPER,[39,167,348,127,348,136,49,176])
	P._cut(p,P.GOLD,[35,79,57,76,67,148,62,162,49,176,37,163])
	P._cut(p,P.PAPER,[35,79,50,77,61,155,49,176,39,165,32,93])
	P._stroke(p,Watch.RED,3.6,[80,111,93,110,91,96,99,95,101,109,118,107,
			116,93,124,92,126,106,143,104,141,90,149,89,151,103,164,101])
	P._stroke(p,Watch.RED,3.6,[258,89,278,86,276,72,284,71,286,85,303,83,
			301,69,309,68,311,82,328,80,326,66,334,65,336,79,348,77])
	P._cut(p,P.MINT,[75,125,156,115,159,135,78,145])
	P._stroke(p,Watch.TURQUOISE,4,[67,146,78,145,75,125,156,115])
	P._stroke(p,Watch.TURQUOISE,4,[231,125,330,112])


static func _loupe(p: CanvasItem) -> void:
	var glass := Vector2(212,104)
	p.draw_circle(glass+Vector2(6,8),64,Color("172e3560"),true,-1,true)
	P._cut(p,P.INK,[246,137,261,114,296,131,310,131,384,166,393,180,
			390,193,379,202,366,201,291,160,285,151])
	P._cut(p,WALNUT,[292,149,300,135,311,136,381,170,387,182,381,193,369,196])
	P._cut(p,P.RUST,[299,143,304,135,313,137,380,171,385,180,370,176])
	P._cut(p,P.GOLD,[250,134,259,119,301,135,292,154])
	P._stroke(p,P.HONEY,6,[311,138,301,158])
	P._stroke(p,OLD_BRASS,5,[380,172,369,195])
	# Enlarge the two traces together inside the bevel.
	p.draw_circle(glass,64,P.INK,true,-1,true)
	p.draw_circle(glass,60,P.HONEY,true,-1,true)
	p.draw_arc(glass,56,2.6,5.76,42,P.GOLD,8,true)
	p.draw_circle(glass,51,P.LIGHT,true,-1,true)
	P._cut(p,P.MINT,[164,114,198,109,202,133,184,135,168,124])
	P._stroke(p,Watch.TURQUOISE,5.5,[162,114,198,109,202,133,258,126])
	P._stroke(p,Watch.RED,5,[162,101,175,100,172,81,183,80,186,99,207,96,
			204,77,215,76,218,95,239,92,236,73,246,72,249,91,263,89])
	P._cut(p,Color("99f5cf55"),[181,67,195,57,246,139,232,150])
	p.draw_arc(glass,51,0.,TAU,56,P.INK,5,true)
	p.draw_arc(glass,44,3.77,4.81,18,Color.WHITE,5,true)
	p.draw_arc(glass,44,.15,.54,9,Color.WHITE,3,true)


# A memory of the find, with a blade of window light below the short leg.
static func _bench(p: CanvasItem) -> void:
	p.draw_polygon(P._points([10,10,431,10,431,216,10,216],Vector2.ZERO),
			PackedColorArray([P.PAPER,P.PINE,P.IRON,P.JADE]))
	P._cut(p,P.LIGHT,[10,43,170,20,98,115,10,126])
	P._cut(p,OLD_BRASS,[10,122,431,101,431,216,10,216])
	P._cut(p,P.GOLD,[10,122,96,118,306,216,10,216])
	P._cut(p,P.LIGHT,[10,141,215,131,105,162,10,166])
	P._cut(p,P.PAPER,[10,182,136,175,227,216,96,216])
	P._cut(p,Color("73373256"),[70,125,197,119,395,216,339,216])
	P._cut(p,P.IRON,[35,170,75,168,185,187,99,188])
	P._cut(p,P.IRON,[359,173,410,169,431,174,431,186,386,183])
	# Cast brackets and dulled brass shoes.
	P._cut(p,P.INK,[40,51,162,49,126,85,95,96,77,134,78,151,32,153,
			35,134,57,82,55,69])
	P._cut(p,P.PINE,[71,64,141,61,120,79,88,89,70,131,44,132])
	P._cut(p,P.JADE,[71,64,82,64,57,129,44,132])
	P._cut(p,OLD_BRASS,[39,132,72,130,73,147,37,149])
	P._cut(p,P.GOLD,[39,132,56,131,48,148,37,149])
	P._cut(p,P.PINE,[55,147,60,139,67,143,72,135,73,147])
	P._cut(p,P.INK,[281,45,393,42,380,74,401,144,409,151,411,172,363,175,
			361,154,347,98,321,87])
	P._cut(p,P.PINE,[314,60,369,53,394,149,368,150,352,91,329,81])
	P._cut(p,OLD_BRASS,[366,152,405,150,406,168,368,170])
	P._cut(p,P.JADE,[366,152,376,154,376,162,396,156,389,169,368,170])
	P._stroke(p,P.GOLD,3,[369,155,402,153])
	# Edge of the seat and the worn strip along its apron.
	P._cut(p,P.INK,[10,10,431,10,431,52,10,71])
	P._cut(p,WALNUT,[10,29,431,13,431,47,10,65])
	P._cut(p,P.RUST,[10,31,431,15,431,26,10,46])
	P._cut(p,P.JADE,[10,10,431,10,431,14,10,33])
	P._cut(p,OLD_BRASS,[10,45,431,26,431,41,10,61])
	P._cut(p,P.JADE,[10,51,54,49,43,54,106,53,89,58,10,61])
	P._cut(p,P.PINE,[294,39,357,36,344,31,431,26,431,41,305,47,335,42])
	P._stroke(p,P.GOLD,3,[13,46,241,36,399,29])
	for at: Vector2 in [Vector2(83,50),Vector2(355,38)]:
		p.draw_circle(at,6,P.INK,true,-1,true)
		p.draw_circle(at-Vector2(1,1),4,OLD_BRASS,true,-1,true)
	_case(p)


static func _case(p: CanvasItem) -> void:
	P._cut(p,Color("172e35b8"),[107,171,292,139,415,186,392,195,182,211,130,200])
	# Round leather lid, rubbed through along the top edge.
	P._cut(p,P.INK,[122,150,104,135,95,112,97,98,108,86,130,79,
			270,66,295,69,311,81,322,102,321,116,308,131])
	P._cut(p,WALNUT,[125,145,108,132,99,111,101,99,111,89,131,83,
			270,70,293,73,306,83,317,103,315,116,302,126])
	P._stroke(p,P.RUST,6,[105,114,106,102,116,91,134,86,269,74,291,77,303,86])
	P._stroke(p,P.HONEY,3,[111,95,127,87,164,84])
	P._stroke(p,OLD_BRASS,3,[181,83,198,81])
	_cuff(p)
	# The two shallow hollows are empty.
	P._cut(p,P.INK,[107,155,113,143,133,136,300,120,319,122,337,131,
			353,151,355,165,351,178,333,187,163,205,141,203,124,195,111,176])
	P._cut(p,WALNUT,[111,155,149,145,322,128,349,151,351,165,346,175,
			331,183,163,201,143,199,128,192,115,174])
	P._cut(p,P.RUST,[113,159,130,166,150,185,234,181,214,196,157,201,134,194,119,180])
	P._cut(p,OLD_BRASS,[110,153,121,142,139,137,298,122,319,125,335,134,
			349,151,346,163,330,171,163,189,140,185,124,176])
	P._cut(p,P.INK,[116,152,126,144,301,126,320,130,340,147,342,158,
			326,166,164,183,142,180,127,171])
	P._cut(p,P.PAPER,[123,155,137,146,298,130,316,133,335,149,334,157,
			322,163,165,179,145,176,133,169])
	for at: Vector2 in [Vector2(184,161),Vector2(276,152)]:
		P._cut(p,Color("caa77b"),[-37,2,-31,-7,-10,-12,18,-12,32,-7,38,1,
				27,8,2,12,-24,11],at)
		P._stroke(p,P.LIGHT,3,[-30,9,-12,12,13,10,30,5],at)
	P._stroke(p,Color("caa77b"),4,[216,157,223,153,234,152,242,154])
	P._stroke(p,OLD_BRASS,6,[132,140,157,137])
	P._stroke(p,OLD_BRASS,6,[272,126,296,124])
	P._cut(p,P.INK,[224,179,260,175,261,190,253,197,235,198,226,193])
	P._cut(p,P.GOLD,[228,181,257,178,256,189,250,193,236,194,230,190])
	P._stroke(p,WALNUT,3,[235,186,252,184])


static func _cuff(p: CanvasItem) -> void:
	# Shirt cotton folded over the lip. Keep the bound buttonhole visible
	# at the small scale of the book, even when the stripes disappear.
	P._cut(p,P.PAPER,[114,116,115,105,127,95,268,81,287,83,300,92,309,108,
			303,117,135,135,123,130])
	for i in 4:
		var seam := Vector2(123+23*i,100-2*i)
		P._cut(p,Color("70b4ad"),[0,0,7,-1,23,31,16,32],seam)
	P._cut(p,OLD_BRASS,[201,88,223,87,248,123,222,126])
	P._cut(p,P.LIGHT,[206,87,271,81,287,84,301,96,307,109,300,117,226,125])
	P._stroke(p,OLD_BRASS,2,[216,92,272,86,284,89,295,98,301,108,296,113,230,120])
	P._stroke(p,P.JADE,13,[245,106,282,102])
	P._stroke(p,P.INK,5,[246,106,281,102])
	p.draw_circle(Vector2(245,106),7,P.JADE,true,-1,true)
	p.draw_circle(Vector2(245,106),3.5,P.INK,true,-1,true)
	P._stroke(p,P.PINE,4,[280,94,282,110])
