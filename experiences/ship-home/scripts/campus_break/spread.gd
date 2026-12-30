# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The personal book's exact tabs, trim, lettering, action and legend. Keep
## all hit rectangles in this sheet's units, including the movable tracing.
const P = preload("../world_paper.gd")
const Book = preload("../pilot_card/spread.gd")
const L = preload("../game_language.gd")
const Plates = preload("plates.gd")
const Survey = Plates.Survey
const HEADING := Rect2(P.INSPECTOR.position,Vector2(P.INSPECTOR.size.x,98))
const BODY := Rect2(P.INSPECTOR.position.x,252,P.INSPECTOR.size.x,190)
const VERB := Rect2(P.ACTION.position+Vector2(19,3),P.ACTION.size-Vector2(38,6))
const REST_ICONS := ["user","clock"]
const TAB_ICONS := {
	"tray":["tea","clock"], "bread":["tea","work"], "letter":["course","ship","clock"],
	"trace":["ticket","globe","work"], "scroll":["chart","scan"],
}


static func book(source: String) -> String:
	return L.t(source,"pilot-card")


static func targets(state: Dictionary) -> Dictionary:
	var result := {"back":P.BACK_HIT,"action":P.ACTION}
	var tag := P.face().get_string_size(state.location,0,-1,20).x
	var start := Vector2(ceilf(P.HEADER.position.x+tag+96.),P.HEADER.get_center().y-P.TAB_HEIGHT*.5)
	var span := P.BACK.position.x-start.x-16.
	for i in state.tabs.size():
		result["tab/"+str(i)] = P.tab_area(start,span,state.tabs.size(),i)
	if state.scene == "bread" and state.index == 0:
		result["bread"] = Rect2(P.CATALOGUE.position+Plates.HALF-Vector2(34,56),Vector2(68,112))
	if state.scene == "trace":
		result["tracing"] = Rect2(P.CATALOGUE.position+Survey.WINDOW.position,Survey.WINDOW.size)
	return result


static func _tabs(c: Control, state: Dictionary) -> void:
	for i in state.tabs.size():
		var key := "tab/"+str(i)
		var r: Rect2 = state.targets[key]
		var ink := P.tab_pill(c,r,i==state.index,key==state.hot,key==state.focus)
		var icons: Array = REST_ICONS if state.after_rest else TAB_ICONS[state.scene]
		P.Icons.draw(c,icons[i],r.position+Vector2(25,23),22,ink)
		Book._text(c,r.grow_individual(-46,0,-15,0),state.tabs[i],22,ink,950)


static func paint(c: Control, state: Dictionary) -> void:
	P.spread(c,state.location,"",book("Back"),state.focus=="back",state.hot=="back")
	Book.Seal.fold(c)
	_tabs(c,state)
	P.page_heading(c,P.CATALOGUE,state.icon,state.title)
	Plates.paint(c,state)
	if state.focus == "tracing" or state.hot == "tracing":
		c.draw_rect(state.targets.tracing,P.HONEY if state.focus=="tracing" else P.SEA,false,3.,true)
	Book._text(c,P.DESCRIPTION,state.caption,21,P.ROSE if state.failed else P.MUTED,850,3)
	Book._text(c,HEADING,state.heading,33,P.HEAD,1000,2)
	Book._text(c,BODY,state.body,24,P.INK,850,6)
	var centre := Vector2(P.INSPECTOR.get_center().x,480)
	for sign_x: float in [-1.,1.]:
		c.draw_line(centre+Vector2(39*sign_x,0),centre+Vector2(152*sign_x,0),P.RULE,2.,true)
		c.draw_circle(centre+Vector2(31*sign_x,0),3.,P.GOLD,true,-1.,true)
	Book.Seal.gate(c,centre,18.,P.GOLD)
	var ink := P.command(c,state.targets.action,true,state.focus=="action",state.hot=="action",state.pressed=="action")
	Book._text(c,VERB,state.verb,23,ink,950,1,HORIZONTAL_ALIGNMENT_CENTER)
	P.pill(c,P.FOOTER,P.HEAD)
	P.legend(c,state.hints,Book.STRIP)
