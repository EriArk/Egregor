# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Render an immutable yard quote on the ordinary world spread. Do not turn
## a second tap on the old Sell location into consent to transfer cargo.
const P = preload("../world_paper.gd")
const Stamp = preload("../salvage_plate.gd")
const L = preload("../game_language.gd")
const LEFT := Rect2(P.SHELF.position+Vector2.ONE*P.INSET,P.SHELF.size-Vector2.ONE*P.INSET*2)
const RIGHT := Rect2(P.DETAILS.position+Vector2.ONE*P.INSET,P.DETAILS.size-Vector2.ONE*P.INSET*2)
const ACCEPT := Rect2(LEFT.position.x,P.ACTION.position.y,LEFT.size.x,P.ACTION.size.y)
var stamp: Stamp
var card: Dictionary = {}


func begin(c, row: Dictionary, appraisal: Dictionary) -> void:
	card = appraisal.duplicate(true)
	card.name = L.t(row.name,"goods")
	card.post = c.pc.exchange.caption(c.pc.latest_label.text)
	card.buyer = c.pc.atlas_count.text
	stamp = Stamp.new(row.bid.sale)
	stamp.position = LEFT.position + Vector2(6,71)
	stamp.size = Vector2(112,112)
	c.add_child(stamp)


func reset() -> void:
	if is_instance_valid(stamp):
		stamp.free()
	stamp = null
	card.clear()


static func line(c, area: Rect2, y: float, label: String, value: String, tone: Color, ink: Color) -> void:
	var r := Rect2(area.position.x,y,area.size.x,54)
	P.pill(c,r,tone)
	var amount := minf(r.size.x*.48,ceilf(P.face().get_string_size(value,0,-1,22).x)+4.)
	P.print_at(c,r.position+Vector2(20,35),label,r.size.x-54-amount,20,P.DARK)
	P.print_at(c,Vector2(r.end.x-20-amount,y+35),value,amount,22,ink,HORIZONTAL_ALIGNMENT_RIGHT)


func paint(c) -> void:
	var sale: Dictionary = c.terms
	var bid: Dictionary = sale.bid
	var desk = c.pc.exchange
	P.backdrop(c,not c.pc.ship.outside)
	P.spread(c,card.post,card.buyer,c.t("Back"),not c.proceed,c.press==0)
	P.page_heading(c,LEFT,"list",c.t("Review your choice"))
	P.page_heading(c,RIGHT,"bag",desk.caption("Buyer’s offer"),true)
	P.lines(c,Rect2(LEFT.position+Vector2(137,82),Vector2(449,86)),card.name,29,P.DARK,1000)
	line(c,LEFT,356,desk.caption("Selling"),desk.caption("%d of %d")%[bid.units,sale.aboard],P.PAPER,P.DARK)
	line(c,LEFT,421,desk.caption("You receive"),"+"+c.t("%d cr")%bid.cr,P.SOFT,P.HEAD)
	var warning: String = c.t("This offer changed. Go back to review it again.") if c.outdated else desk.caption("%d left aboard after this sale.")%(sale.aboard-bid.units)
	P.lines(c,Rect2(LEFT.position.x+6,483,LEFT.size.x-12,48),warning,19,P.ROSE if c.outdated else P.MUTED)
	var ink := P.command(c,ACCEPT,true,c.proceed,false,c.press==1,false,c.outdated)
	P.print_at(c,ACCEPT.position+Vector2(12,36),sale.action,ACCEPT.size.x-24,23,ink,HORIZONTAL_ALIGNMENT_CENTER)
	var y := 204.
	for row: Array in card.readings:
		line(c,RIGHT,y,row[0],row[1],P.PAPER,row[2])
		y += 62.
	if not card.previous.is_empty():
		c.draw_dashed_line(Vector2(RIGHT.position.x,458),Vector2(RIGHT.end.x,458),P.RULE,2.,7.)
		P.print_at(c,Vector2(RIGHT.position.x,489),desk.lot_text("Previous quote"),RIGHT.size.x,21,P.HEAD)
		P.print_at(c,Vector2(RIGHT.position.x,520),card.previous.at,RIGHT.size.x,18,P.MUTED)
		P.print_at(c,Vector2(RIGHT.position.x,553),card.previous.port,RIGHT.size.x,20,P.DARK)
		P.print_at(c,Vector2(RIGHT.position.x,586),card.previous.amount,RIGHT.size.x,22,P.HEAD)
	elif card.readings.is_empty():
		P.lines(c,Rect2(RIGHT.position.x,221,RIGHT.size.x,109),desk.caption("This price covers the whole batch."),23,P.DARK)
		line(c,RIGHT,349,desk.lot_text("Left aboard"),c.t("%d units")%(sale.aboard-bid.units),P.PAPER,P.DARK)
		line(c,RIGHT,418,desk.lot_text("Balance after sale"),c.t("%d cr")%(sale.cash+bid.cr),P.SOFT,P.HEAD)
