# SPDX-License-Identifier: GPL-3.0-or-later
extends "../workbench_surface.gd"
## Reuse the printer's cards, selectors, cartridge wells and input targets.
## A fitting never produces a quote, even when the selected plan is owned.
const Words = preload("../game_language.gd")
const Stand = preload("stand.gd")
var stand := Stand.new()
var try_button: Button
var turn_button: Button
var stock_known := false
var previous_theme: Theme
var previous_fallbacks: Array[Font]
var using_local_font := false


static func t(key: String) -> String:
	return Words.t(key, "pattern-preview")


static func shop(key: String) -> String:
	return Words.t(key, "stalls-paper")


func setup(machine):
	super.setup(machine)
	try_button = m.button(shop("Try on"), Rect2(1010, 610, 225, 48), choose_view)
	S.button(try_button, "wardrobe")
	m.place(m.sheet, stand, Rect2(421, 199, 240, 200))
	turn_button = m.button(shop("Turn"), Rect2(), stand.turn)
	S.button(turn_button, "refresh")
	try_button.hide()
	turn_button.hide()


func begin_fitting() -> void:
	if Words.current() in ["zh_Hans", "ja"]:
		using_local_font = true
		previous_theme = m.sheet.theme
		previous_fallbacks = m.bold_font.fallbacks
		m.sheet.theme = Theme.new()
		Words.apply_font(m.sheet)
		m.bold_font.fallbacks = m.sheet.theme.default_font.fallbacks


func end_fitting() -> void:
	stand.clear()
	turn_button.hide()
	if using_local_font:
		m.sheet.theme = previous_theme
		m.bold_font.fallbacks = previous_fallbacks
		using_local_font = false


func choose_view() -> void:
	if not m.trying_on:
		m.preview_pattern()
	elif stand.rig:
		stand.item_only = not stand.item_only
		m.refresh()


func present():
	super.present()
	turn_button.hide()
	try_button.visible = m.can_try_on()
	if try_button.visible:
		try_button.add_theme_font_override("font", Words.font_for(Words.current()))
	if m.trying_on:
		stand.present(m.ship, m.blueprint, m.part)
		m.art.visible = not stand.visible
		turn_button.visible = stand.visible
		turn_button.text = shop("Turn")
		place(turn_button, m.print_button.get_rect())
		try_button.visible = is_instance_valid(stand.rig)
		m.part_label.text = t("Item only · Pilot model unavailable")
		if try_button.visible:
			m.part_label.text = t("Item only") if stand.item_only else t("On your pilot")
	if try_button.visible:
		var show_item: bool = m.trying_on and not stand.item_only
		S.mark(try_button, "work" if show_item else "wardrobe", S.AQUA, 21, 11)
		try_button.text = t("View item") if show_item else shop("Try on")
		try_button.add_theme_font_size_override("font_size", 20)
		if m.empty_catalogue:
			try_button.text = Words.t("Try on clothes", "campus-break")
			place(try_button, Rect2(490, 452, 300, 52))
		else:
			place(try_button, Rect2(701 if m.shortcut_button.visible else 1010, 610, 225, 48))
			m.note.size.x = try_button.position.x - m.note.position.x - 16
	if not m.trying_on:
		return
	# The ordinary bench considers any nonempty reply to be stock. A fitting
	# can also use a local recipe with no current, attributable inventory.
	if not stock_known:
		levels.fill(0.0)
		ready_color.fill(S.MUTED)
		for i in slots.size():
			m.amounts[i].add_theme_color_override("font_color", S.MUTED)
	_fit(m.heading)
	for i in slots.size():
		# Give long material names the full well above the icon and count.
		var r: Rect2 = slots[i]
		if slots.size() > 2 and r.size.y >= 150:
			label(m.rows[i], Rect2(r.position + Vector2(3, 22), Vector2(r.size.x - 6, 26)), 17, S.INK, HORIZONTAL_ALIGNMENT_CENTER)
			place(m.ingredients[i], Rect2(r.position + Vector2(8, 49), Vector2(72, 72)))
			label(m.amounts[i], Rect2(r.position + Vector2(84, 62), Vector2(103, 45)), 22, ready_color[i])
		_fit(m.rows[i])
		_fit(m.amounts[i])
	for i in m.available_plans:
		_fit(m.names[i])


func _fit(node: Label) -> void:
	var px := node.get_theme_font_size("font_size")
	var font := node.get_theme_font("font")
	while px > 13 and font.get_string_size(node.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > node.size.x - 4:
		px -= 1
	node.add_theme_font_size_override("font_size", px)


func watch(key: String):
	if not m.trying_on:
		super.watch(key)


func part_status():
	if not m.trying_on:
		super.part_status()
		return
	var style: String = m.Garment.STYLES[m.blueprint]
	for i in m.available_parts:
		var b: Button = m.parts[i]
		b.text = t(["Top", "Bottom", "Boots", "Hat", "Full set"][i])
		b.tooltip_text = m.item_text(m.Garment.NAMES[style][i]) if i < m.SET_PART else b.text
		b.add_theme_color_override("font_color", S.GOLD if i == m.part else S.INK)


func _inventory() -> Dictionary:
	var w = m.workshop
	if not is_instance_valid(w) or not w.supported or not w.boarding_authorized:
		return {}
	var player: String = m.ship.sample_player()
	if player.is_empty() or player != w.dispatch_player or w.inventory.get("player_id") != player:
		return {}
	return w.inventory


func _valid(costs: Variant) -> bool:
	if not costs is Dictionary or costs.is_empty():
		return false
	for key in costs:
		if key not in m.MATERIALS and key != m.ship.hare.HIDE:
			return false
		var units: Variant = costs[key]
		if not (units is int or units is float) or units <= 0 or units != int(units):
			return false
	return true


func _requirements(stock: Dictionary, style: String) -> Dictionary:
	if m.part == m.SET_PART:
		var total: Variant = stock.get("sets", {}).get(style, {}).get("costs")
		if _valid(total):
			return total
	# Same fallback quantities as the computer's blueprint board. The total
	# without a set quote is the sum of four individual recipes only.
	var costs := {}
	var pieces: Dictionary = stock.get("recipes", {}).get(style, {})
	for i in m.Garment.SLOTS.size():
		if m.part != m.SET_PART and m.part != i:
			continue
		var bill: Variant = pieces.get(m.Garment.SLOTS[i].to_lower())
		if not _valid(bill):
			bill = m.REQUIREMENTS[style][i]
			m.note.text = t("Reference recipe · Trying on uses no materials.")
		for key in bill:
			costs[key] = costs.get(key, 0) + int(bill[key])
	return costs


func preview_recipe() -> void:
	m.print_button.hide()
	m.print_button.disabled = true
	m.has_materials = false
	var stock := _inventory()
	stock_known = stock.get("stock") is Array and not m.workshop.busy
	m.available_plans.assign(range(m.Garment.STYLES.size()))
	m.available_parts.assign(range(m.SET_PART + 1))
	m.group_label.text = shop("Blueprints")
	for i in m.list.size():
		m.list[i].visible = i in m.available_plans
		if not m.list[i].visible:
			continue
		var id: String = m.Garment.STYLES[i]
		var owned: bool = stock_known and m.workshop.units("blueprint", id) > 0
		m.names[i].text = Words.t(id.capitalize(), "activities-paper")
		m.subtitles[i].text = t("Plan owned") if owned else shop("Try on")
		m.list[i].tooltip_text = m.plan_title(id)
		m.thumbs[i].present(i, 0, false)
		m.highlight(m.list[i], i == m.blueprint, i == m.blueprint and not m.on_parts)
	for i in m.parts.size():
		m.highlight(m.parts[i], i == m.part, i == m.part and m.on_parts)
	var style: String = m.Garment.STYLES[m.blueprint]
	var title: String = m.names[m.blueprint].text
	m.caption.text = shop("Try on") + "   ·   " + title
	m.heading.text = m.item_text("%s set") % title if m.part == m.SET_PART else m.item_text(m.Garment.NAMES[style][m.part])
	m.art.present(m.blueprint, 0 if m.part == m.SET_PART else m.part + 1, false)
	m.note.text = t("Try on without buying a blueprint or using materials.")
	m.recipe_costs = _requirements(stock, style)
	m.section.text = t("Materials") if m.recipe_costs.has(m.ship.hare.HIDE) else t("Cartridges")
	m.quantity_heading.text = t("Held / Needed")
	var i := 0
	for key in m.recipe_costs:
		if key == m.ship.hare.HIDE:
			m.ingredients[i].hide_skin()
		else:
			m.ingredients[i].present(m.MATERIALS.find(key), 0, true)
		var held: int = m.workshop.units("material", key) if stock_known else 0
		var need: int = m.recipe_costs[key]
		m.rows[i].text = m.material_title(key)
		m.amounts[i].text = "%s / %d" % [str(held) if stock_known else "—", need]
		m.sources[i].text = t("Stock unknown")
		if stock_known:
			m.sources[i].text = t("In stock") if held >= need else t("Short by %d") % (need - held)
		m.sources[i].show()
		i += 1
