# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The wharf print and the carbon copy share the book's four inks,
## postcard mask and cut-paper silhouettes with the earlier rescue.
const Plate = preload("../siskin/postcard.gd")
const INK = Plate.INK
const SEA = Plate.PINE
const SEA_LIGHT = Plate.JADE
const JADE = Plate.MINT
const PAPER = Plate.PAPER
const WHITE = Plate.LIGHT
const HONEY = Plate.HONEY
const RUST = Plate.RUST
const GOLD = Plate.GOLD


static func _shape(p: CanvasItem, c: Color, xy: Array[int], at := Vector2.ZERO) -> void:
	Plate._cut(p,c,xy,at)


static func _line(p: CanvasItem, c: Color, width: float, xy: Array[int], at := Vector2.ZERO) -> void:
	Plate._stroke(p,c,width,xy,at)


static func _crate(p: CanvasItem, at: Vector2) -> void:
	_shape(p,INK,[0,0,44,-5,65,2,65,34,22,42,0,33],at)
	_shape(p,RUST,[2,4,22,10,22,39,2,32],at)
	_shape(p,HONEY,[23,10,63,4,63,32,23,39],at)
	_shape(p,GOLD,[1,1,44,-4,64,2,23,8],at)
	_line(p,SEA,4,[31,37,31,8,10,0],at)
	_line(p,SEA,4,[56,33,56,5,36,-3],at)
	_shape(p,PAPER,[37,14,50,12,50,21,37,23],at)
	_line(p,INK,2,[39,17,47,16],at)


static func _ticket(p: CanvasItem) -> void:
	_shape(p,Color("172e3580"),[261,98,382,75,408,188,285,211])
	_shape(p,WHITE,[254,93,378,70,402,182,279,204])
	_shape(p,Color("f6d48c"),[254,93,378,70,382,86,258,109])
	_line(p,INK,4,[267,99,306,92])
	for y: int in [116,127,138,149]:
		_line(p,SEA,2,[271+(y-116)/5,y,325+(y-116)/5,y-10])
		_line(p,HONEY,2,[334+(y-116)/5,y-12,346+(y-116)/5,y-14])
	_line(p,HONEY,2,[281,158,387,140])
	p.draw_arc(Vector2(361,151),26,0.,TAU,32,RUST,3.,true)
	p.draw_arc(Vector2(361,151),21,0.,TAU,32,RUST,1.4,true)
	_line(p,RUST,3,[352,145,357,144,360,147,361,156,359,160,354,161,351,158,349,149,352,145])
	_line(p,RUST,3,[363,143,371,141,367,149,373,151,373,155,366,158])
	# The missing tooth is on the left, as described by the captain.
	for i: int in 7:
		if i!=1: p.draw_circle(Vector2(289+7*i,188-i*1.3),2.3,INK)


static func draw(p: CanvasItem, row: Dictionary) -> void:
	Plate._reach(p,"wharf")
	_shape(p,SEA_LIGHT,[10,140,81,136,179,140,238,130,303,137,395,128,431,121,431,216,10,216])
	_shape(p,Color("ffdd917f"),[215,164,293,142,356,138,325,149,393,151,297,157,341,159,232,174])
	for i: int in 6:
		_line(p,JADE,1.5,[11,0,55+i*4,-2],Vector2(145+i*27,144+9*i))
	# A timber quay, the shade of a striped canopy and the loading gantry.
	_shape(p,INK,[10,90,104,69,139,89,139,143,115,154,10,175])
	_shape(p,SEA,[10,95,97,79,97,147,10,162])
	for pos in [Vector2(21,102),Vector2(45,98),Vector2(69,94)]:
		_shape(p,GOLD,[0,0,16,-3,16,16,0,19],pos)
		_line(p,RUST,2,[8,-2,8,18],pos)
	_shape(p,RUST,[10,79,95,61,158,69,126,82,10,104])
	_shape(p,HONEY,[10,79,95,61,126,82,10,104])
	for i: int in 4:
		_shape(p,PAPER,[1,0,13,-2,37,17,25,20],Vector2(11+i*21,79-i*4))
	_line(p,INK,5,[131,72,131,146])
	_line(p,INK,7,[162,137,162,51,183,27,248,57])
	_line(p,HONEY,3,[165,137,165,52,183,31,247,60])
	_line(p,INK,3,[162,65,234,51])
	_line(p,INK,2,[241,56,241,90,237,94,233,90])
	p.draw_circle(Vector2(183,26),4,GOLD)
	_line(p,INK,1.6,[241,92,221,110,261,110,241,92])
	_shape(p,RUST,[220,108,262,108,262,132,220,132])
	_shape(p,HONEY,[220,108,253,108,253,132,220,132])
	for x: int in [226,245]: _line(p,INK,3,[x,108,x,132])
	_shape(p,INK,[10,151,163,132,270,153,307,216,10,216])
	_shape(p,Color("956041"),[10,160,155,139,259,155,273,169,153,216,10,216])
	for i: int in 5:
		_line(p,Color("d29256"),2,[16,169+i*11,176+i*20,144+i*6])
	_crate(p,Vector2(55,158))
	_crate(p,Vector2(120,152))
	_crate(p,Vector2(91,120))
	if row.ink=="stamp": _ticket(p)
	else:
		# A moored courier or a departing run, seen in profile.
		var at := Vector2(361,60) if row.ink in ["pilot","aboard"] else Vector2(340,160)
		_shape(p,INK,[-61,-4,-40,-13,-8,-24,15,-24,31,-10,62,-4,65,2,22,16,-36,13,-64,3],at)
		_shape(p,PAPER,[-59,-4,-40,-11,14,-11,57,-4,41,1,-47,0],at)
		_shape(p,SEA,[-32,-12,-7,-21,11,-21,24,-12],at)
		_line(p,JADE,3,[-21,-14,-6,-18,11,-18],at)
		_line(p,HONEY,4,[-44,4,43,6],at)
		for x: int in [-37,27]:
			_shape(p,INK,[-6,0,6,0,4,9,-4,9],at+Vector2(x,10))
			_line(p,JADE,3,[-5,9,6,9],at+Vector2(x,10))
