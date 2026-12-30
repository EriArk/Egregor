# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Reuse the cook's own plate atlas and the mission counter's two columns.
const Desk = preload("desk.gd")
const Table = preload("../galley_table.gd")
const Paper = preload("../world_paper.gd")
const Book = preload("res://assets/mise/cookbook.json")


static func title(row: Dictionary) -> String:
	if row.has("meal") and row.meal.choosing:
		return Desk.t("Researcher #%d") % (2 if row.meal.confirm else 1)
	return "Field expeditions"


static func tile(canvas, i: int, item: Dictionary) -> void:
	var info: Dictionary = item.meal
	var selected: bool = info.choosing
	var color := Paper.SOFT if selected else Paper.SUN
	var tag := ""
	if not selected and info.reason == "":
		tag = "+" + Desk.Lang.t("%d cr","ferries") % Desk.Orders.FEE
	var icon := "" if selected else "assigned" if info.reason == "served" else "user"
	var frame: Rect2 = canvas.tile(i,item.name,item.measure,icon,color,Paper.HEAD,tag)
	if selected:
		_plate(canvas,info.dishes.back(),frame.get_center(),frame.size.x*1.02)


static func details(canvas, row: Dictionary) -> void:
	var m: Dictionary = row.meal
	var reason := str(m.reason)
	var served := reason == "served"
	canvas.heading(Desk.t("Field kitchen"),"bag",Paper.SUN,canvas.HONEY)
	# A preview is not an automatic assignment. Show actual dishes only
	# while choosing or when reading the saved receipt.
	for i in 2:
		var visible: bool = (m.choosing or served) and i < m.dishes.size()
		_setting(canvas,Vector2(880+201*i,275),m.dishes[i] if visible else "",i)
	canvas.divider(383)
	var text := Desk.t("Want to share your lunch? The lab offers %d cr as a thank-you.") % Desk.Orders.FEE
	if served:
		text = Desk.t("Thanks from the lab · +%d cr") % Desk.Orders.FEE
	elif reason != "":
		text = Desk.reason(reason)
	elif m.confirm:
		text = Desk.t("Two portions from your stores. Same tip for any dish.")
	Paper.lines(canvas,Rect2(780,402,401,69),text,21,Paper.HEAD,950)
	if reason == "chef" and canvas.message.is_empty():
		canvas.note(Desk.t("Cook and pack two portions in the ship’s galley."))
	else:
		canvas.note()


static func _setting(canvas, centre: Vector2, sku: String, seat: int) -> void:
	var empty := sku == ""
	var tint := Paper.SOFT if seat == 0 else Paper.PEACH
	Paper.card(canvas,Rect2(centre-Vector2(94,77),Vector2(188,169)),tint,19,false)
	var who := Desk.t("Researcher #%d") % (seat+1)
	canvas.centered(centre.x,centre.y-48,who,174,18,Paper.HEAD)
	if empty:
		Paper.Icons.draw(canvas,"user",centre+Vector2.DOWN*13,56,Color(Paper.HEAD,.65))
		return
	_plate(canvas,sku,centre+Vector2.DOWN*3.,147.)
	Paper.lines(canvas,Rect2(centre+Vector2(-86,48),Vector2(172,42)),Desk.dish(sku),17,Paper.DARK,950,HORIZONTAL_ALIGNMENT_CENTER)


static func _plate(canvas, sku: String, centre: Vector2, width: float) -> void:
	var slot: int = Desk.Life.MENU.find_custom(func(item):return item[0]==sku)
	if slot >= 0:
		Table.draw_plate(canvas,Book.data.recipes.size()+slot,centre,width)
