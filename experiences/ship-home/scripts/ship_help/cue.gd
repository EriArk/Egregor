# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Resolve the live layout only for the line that will actually be shown.
const L = preload("../game_language.gd")

static func key(h, action: String) -> String:
	var ui = h.prompts
	if ui.touch and not ui.gamepad:
		return ""
	match action:
		"use":
			return ui.glyph("field_interact" if ui.gamepad else "interact")
		"inventory":
			if ui.gamepad:
				return ui.glyph("pause_ship")
			return ui.bindings.caption(0, 24) if ui.bindings else ui.glyph("personal_inventory")
		"power", "brake":
			if ui.gamepad:
				return "▼" if action == "power" else h.instruments._pilot_button(JOY_BUTTON_RIGHT_SHOULDER)
			if ui.bindings:
				return ui.bindings.caption(1, 27 if action == "power" else 13)
			return "Y + ↓" if action == "power" else "Tab"
		"systems", "land", "chart", "cruise":
			return h.instruments.shortcut(action)
		"services":
			if ui.bindings and not ui.gamepad:
				return ui.bindings.caption(1, 16)
			return ui.glyph("quick_ship")
		"":
			return ""
	return ui.glyph(action)

static func line(h, id: String, action: String, brief: String, detail: String, danger := false, part := "") -> Dictionary:
	var words := L.t(brief, "ship-help")
	return {"id": id, "key": key(h, action), "hint": words % part if part != "" else words,
		"explanation": L.t(detail, "ship-help"), "danger": danger}
