# SPDX-License-Identifier: GPL-3.0-or-later
extends "../workrooms/postcard.gd"
## A paper-cut close-up of the counter. Match the seven positions on
## the carbon copy exactly, including the intact paper in position two.


static func _tag(p: CanvasItem) -> void:
	_shape(p,INK,[33,96,202,72,229,191,53,210])
	_shape(p,WHITE,[33,88,203,65,223,184,51,205])
	_shape(p,RUST,[33,88,203,65,206,85,36,108])
	_line(p,HONEY,3,[46,98,188,79])
	_shape(p,SEA,[66,120,119,113,112,129,77,134])
	_shape(p,SEA,[76,107,107,104,108,115,77,118])
	for x in [80,91,102]:_line(p,WHITE,3,[x,110,x+1,115])
	_line(p,SEA,3,[126,111,165,106])
	_line(p,SEA,3,[127,120,185,113])
	_line(p,HONEY,2,[57,151,202,134])
	for i in 7:
		var at := Vector2(68+22*i,178-2.8*i)
		p.draw_arc(at,8,0,TAU,24,GOLD,1.5,true)
		if i != 1:p.draw_circle(at,5,INK,true,-1,true)


static func _punch(p: CanvasItem) -> void:
	# Opposed brass jaws, a pin and two slim lacquered grips.
	_shape(p,INK,[116,92,163,59,206,65,284,93,394,138,391,161,369,163,268,116,213,95,168,80,146,92])
	_shape(p,HONEY,[121,90,164,61,202,67,274,93,267,111,168,76,143,89])
	_shape(p,SEA,[266,91,279,93,390,139,386,157,368,159,259,112])
	_line(p,JADE,4,[277,99,364,136,383,142])
	_shape(p,INK,[116,92,155,91,202,78,279,48,376,24,390,27,395,43,387,51,265,80,166,112,125,111])
	_shape(p,HONEY,[121,95,154,94,211,77,268,56,272,74,163,108,129,108])
	_line(p,GOLD,4,[129,99,157,98,202,82])
	_shape(p,SEA,[256,59,278,49,376,27,387,30,391,41,383,48,263,77])
	_line(p,JADE,4,[272,57,374,34])
	for r in [[21,INK],[18,HONEY],[13,GOLD],[7,INK],[4,WHITE]]:
		p.draw_circle(Vector2(209,85),r[0],r[1],true,-1,true)
	_line(p,INK,4,[250,87,259,81,267,86,275,80,283,88,289,82,298,91])


static func _cup(p: CanvasItem) -> void:
	p.draw_circle(Vector2(366,135),28,INK)
	p.draw_circle(Vector2(366,135),23,WHITE)
	p.draw_circle(Vector2(366,135),16,SEA)
	_shape(p,INK,[206,171,324,148,411,161,396,182,253,202])
	_shape(p,WHITE,[208,169,322,149,402,160,381,176,256,195])
	_shape(p,HONEY,[240,100,363,88,351,152,330,174,281,179,253,166])
	_shape(p,SEA,[239,98,356,85,345,144,326,165,283,173,253,161])
	_shape(p,JADE,[249,117,276,116,290,168,269,161])
	_shape(p,WHITE,[238,96,271,83,334,78,363,86,352,101,274,111,241,105])
	_shape(p,RUST,[253,98,283,90,331,85,351,89,346,96,284,104])
	_line(p,GOLD,4,[272,97,304,92])
	for i in [0,28]:
		_line(p,WHITE,4,[282+i,74,288+i,62,278+i,49,279+i,37,289+i,27])


static func _beret(p: CanvasItem) -> void:
	# The same red slouch, gold cord and clasp as the Merchant pattern.
	_shape(p,INK,[237,183,251,167,264,105,295,105,307,167,327,183,310,195,250,195])
	_shape(p,HONEY,[258,169,272,110,287,110,296,168,278,175])
	_shape(p,GOLD,[245,181,261,170,298,170,317,181,300,186,256,186])
	_shape(p,INK,[173,87,186,65,232,47,278,37,339,41,375,72,385,96,378,115,342,128,215,123,192,111])
	_shape(p,RUST,[178,88,191,69,227,56,280,42,331,41,366,67,381,95,354,116,248,106,192,104])
	_shape(p,Color("ee8e64"),[205,67,267,51,319,50,345,62,276,60,229,76])
	_line(p,HONEY,5,[189,88,216,84,277,92,375,111])
	p.draw_circle(Vector2(221,88),12,GOLD,true,-1,true)
	p.draw_circle(Vector2(221,88),8,INK,true,-1,true)
	_line(p,HONEY,3,[217,88,221,83,226,90,221,94,217,88])


# A folded trial slip beside the counterfoil. Echo Orchard and the atoll
# take the outer lines. Leave the centre empty, just like the framed sheet.
static func _schedule(p: CanvasItem) -> void:
	_shape(p,INK,[193,37,380,20,405,42,421,171,210,194])
	_shape(p,PAPER,[193,31,380,14,403,35,416,164,209,188])
	_shape(p,HONEY,[380,14,403,35,381,38])
	_line(p,RUST,2,[242,27,258,182])
	for dy in [0,49]:_line(p,GOLD,3,[199+dy/10,83+dy,406+dy/10,61+dy])
	for dy in [0,98]:
		var c:=Vector2(219+dy*.11,57+dy)
		p.draw_circle(c,16,SEA,true,-1,true)
		if dy==0:
			p.draw_circle(c+Vector2.DOWN,8,RUST,true,-1,true)
			_line(p,JADE,3,[219,50,225,45])
		else:
			p.draw_arc(c,9,0,TAU,24,WHITE,2.,true)
		_line(p,INK,5,[261+dy/10,49+dy,363+dy/10,38+dy])
		_line(p,SEA,3,[262+dy/10,61+dy,330+dy/10,54+dy])


static func render(p: CanvasItem, row: Dictionary) -> void:
	if row.ink=="souvenir":
		preload("../meridian_watch/keepsake.gd").draw(p,row.outcome)
		return
	if row.ink=="hands":
		preload("../meridian_watch/plate.gd").draw(p,row.history)
		return
	if row.ink=="reel":
		preload("../crown_signal/plate.gd").draw(p,row.history)
		return
	Plate._reach(p,"wharf")
	_shape(p,SEA,[10,48,181,22,430,61,430,216,10,216])
	_shape(p,SEA_LIGHT,[10,60,190,37,430,72,430,216,10,216])
	_shape(p,INK,[10,148,430,98,430,216,10,216])
	_shape(p,GOLD,[10,155,430,105,430,216,10,216])
	for y: int in [177,207,237]:
		_line(p,HONEY,3,[12,mini(y,215),430,y-48])
	_tag(p)
	if row.ink=="timetable":_schedule(p)
	elif row.ink=="beret":_beret(p)
	elif row.ink == "tea":_cup(p)
	else:_punch(p)
