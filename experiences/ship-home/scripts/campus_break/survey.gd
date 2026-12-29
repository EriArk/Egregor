# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## North is up. Left is the same ridge profile as Rooms._archive. On the
## right the original path stays fixed under a movable, blue modern plan.
const Story = preload("story.gd")
const Coast = preload("../island_coast.gd")
const Site = Story.Site
const P = preload("../world_paper.gd")
const PIN := Vector2(413,146)
const SCALE := 2.86
const WINDOW := Rect2(259,12,309,268)
const PARCHMENT := Color("f4dfac")
const SEPIA := Color("845631")
const INK := Color("24566c")
const RED := Color("b44432")
const LEAF := Color("748e58")
static var _shore := PackedVector2Array()


static func point(mark: int, align: int) -> Vector2:
	return PIN+(Story.offset(align)-Story.offset(mark))*SCALE


static func closest(at: Vector2) -> int:
	var best := INF
	var mark := 0
	for i in Story.MARKS.size():
		var distance := Story.offset(i).distance_squared_to(at / SCALE)
		if distance < best:
			mark = i
			best = distance
	return mark


static func _map(c: Control) -> void:
	var origin := Vector2(132,137)
	if _shore.is_empty():
		var coast := Coast.new(true)
		for i in 48:
			var angle := i*TAU/48.
			_shore.append(origin+coast.polar(angle,coast.headland(angle,Site.ANGLE))*79.)
		_shore.append(_shore[0])
	c.draw_circle(origin,111.,Color("e1cc9e"),true,-1.,true)
	for r in [98.,105.,111.]:
		c.draw_arc(origin,r,0.,TAU,64,SEPIA,1.2,true)
	for i in 32:
		var dir := Vector2.from_angle(i*TAU/32.)
		c.draw_line(origin+dir*105.,origin+dir*(112. if i%4 else 118.),SEPIA,1.5,true)
	c.draw_colored_polygon(_shore.slice(0,48),Color("a3b376"))
	c.draw_polyline(_shore,SEPIA,2.5,true)
	var here := origin + Vector2(Site.LANDING.x,Site.LANDING.z)*(79./Site.RADIUS)
	for i in 4:
		var at := here + Vector2(26+i*19,-55+i*3)
		c.draw_line(at+Vector2(-9,4),at+Vector2(0,-3),LEAF,2.,true)
		c.draw_line(at+Vector2(0,-3),at+Vector2(9,4),LEAF,2.,true)
	c.draw_dashed_line(here,Vector2(WINDOW.position.x,113),SEPIA,1.8,6.)
	c.draw_circle(here,12.,Color("ffefbd"),false,2.,true)
	c.draw_circle(here,6.,RED,true,-1.,true)
	# A brass compass and a hand-drawn north point.
	var rose := Vector2(209,225)
	c.draw_circle(rose,22.,PARCHMENT,true,-1.,true)
	c.draw_circle(rose,19.,SEPIA,false,2.,true)
	for i in 4:
		var direction := Vector2.UP.rotated(i*TAU/4.)
		var side := direction.orthogonal()*4.
		c.draw_colored_polygon(PackedVector2Array([rose-side,rose+direction*26.,rose+side]),RED if i==0 else SEPIA)


static func _old(c: Control) -> void:
	var roof := point(0,1)
	var apron := point(2,1)
	c.draw_line(roof,PIN,SEPIA,5.,true)
	c.draw_line(roof,PIN,PARCHMENT,1.7,true)
	# Dry store, the boots mentioned in the margin and two slip rollers.
	c.draw_rect(Rect2(roof-Vector2(10,4),Vector2(20,13)),SEPIA,false,2.,true)
	c.draw_polyline(PackedVector2Array([roof+Vector2(-14,-2),roof+Vector2(0,-12),roof+Vector2(14,-2)]),SEPIA,3.,true)
	for side: float in [-1.,1.]:
		var boot := PIN+Vector2(5.*side,18)
		c.draw_line(boot,boot+Vector2(0,7),SEPIA,4.,true)
		c.draw_line(boot+Vector2(0,7),boot+Vector2(5,7),SEPIA,3.,true)
		var roller := apron+Vector2(9.*side,6)
		c.draw_circle(roller,4.,SEPIA,false,2.,true)
	c.draw_polyline(PackedVector2Array([apron+Vector2(-20,-9),apron+Vector2(-13,0),
			apron+Vector2(10,0),apron+Vector2(22,-9)]),SEPIA,3.,true)
	c.draw_line(apron+Vector2(-20,-9),apron+Vector2(22,-9),SEPIA,1.8,true)
	for dx in [-44,-29]:
		var shoulder := apron+Vector2(dx,-6)
		c.draw_circle(shoulder+Vector2(1,-5),2.6,SEPIA,true,-1.,true)
		c.draw_line(shoulder,shoulder+Vector2(8,-2),SEPIA,2.,true)
		c.draw_polyline(PackedVector2Array([shoulder,shoulder+Vector2(-4,7),shoulder+Vector2(-10,12)]),SEPIA,2.,true)
	for i in 3:
		c.draw_dashed_line(Vector2(445,229+i*8),Vector2(539-i*13,229+i*8),SEPIA,1.2,6.)


static func _blue(c: Control, mark: int) -> void:
	var d := Story.offset(mark)*SCALE
	# A grid which visibly moves with the survey, under the brass rim.
	c.draw_rect(WINDOW,Color("badbdb48"))
	for i in 12:
		var x := 259.+fposmod(d.x,26.)+26.*i
		var y := 12.+fposmod(d.y,26.)+26.*i
		if x < WINDOW.end.x:
			c.draw_line(Vector2(x,12),Vector2(x,280),Color("355f7244"),1.,true)
		if y < WINDOW.end.y:
			c.draw_line(Vector2(259,y),Vector2(568,y),Color("355f7244"),1.,true)
	var desk := point(0,mark)
	var arch := point(1,mark)
	var yard := point(2,mark)
	c.draw_dashed_line(desk,arch,INK,2.5,4.)
	c.draw_dashed_line(arch,yard,INK,2.,5.)
	c.draw_rect(Rect2(desk-Vector2(13,13),Vector2(26,26)),INK,false,2.,true)
	c.draw_arc(arch,12.,PI*.91,2.09*PI,20,INK,4.,true)
	c.draw_line(arch-Vector2(13,-6),arch+Vector2(13,6),INK,3.,true)
	for i in 3:
		c.draw_line(yard+Vector2(-17,i*7-8),yard+Vector2(17,i*7-8),INK,2.5,true)
	for i in 3:
		c.draw_circle(point(i,mark),3.5,INK,true,-1.,true)


static func paint(c: Control, state: Dictionary) -> void:
	c.draw_style_box(P.frame(PARCHMENT,Color("be8d54"),0,0,15,2),Rect2(0,0,587,292))
	_map(c)
	c.draw_rect(WINDOW,Color("fcebc5"))
	_old(c)
	if state.scene != "scroll":
		var mark: int = {"roof":0,"joined":1,"yard":2}.get(state.scene,state.index)
		_blue(c,mark)
	else:
		for x in [522.,530.,538.]:
			c.draw_line(Vector2(x,16),Vector2(x,274),P.HONEY if x==530. else SEPIA,12.,true)
		for y in [22.,268.]:
			c.draw_rect(Rect2(514,y-7,32,14),Color("c78541"))
	c.draw_rect(WINDOW,SEPIA,false,2.,true)
	c.draw_circle(PIN,20.,P.SEA if state.scene == "joined" else RED,false,3.,true)
	c.draw_circle(PIN,5.,RED,true,-1.,true)
	c.draw_circle(PIN,2.,P.CREAM,true,-1.,true)
