# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Keep both stands in place. Only the lit marker can enter the scanner's aim pass.
const Copy = preload("text.gd")
const Plan = Copy.Plan


static func _label(parent: Node3D, caption: String, height: float, tone: Color) -> void:
	var badge := parent.get_node_or_null("FieldDuty") as Label3D
	if caption == "":
		if badge:
			badge.hide()
		return
	if not badge:
		badge = Label3D.new()
		badge.name = "FieldDuty"
		badge.position.y = height
		badge.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		badge.font_size = 32
		badge.outline_size = 8
		badge.pixel_size = 0.004
		badge.visibility_range_end = 15.0
		parent.add_child(badge)
	badge.font = Copy.Lang.font_for(Copy.Lang.current())
	badge.modulate = tone
	badge.text = caption
	badge.show()


static func refresh(camp, e: Dictionary) -> void:
	var duty := e.has("duty")
	var open := Plan.open_samples(e)
	for i in camp.markers.size():
		var marker: Node3D = camp.markers[i]
		marker.visible = not duty or bool(open & (1 << i))
		var caption := "▼  " + Copy.sample(i) if duty and marker.visible else ""
		_label(marker, caption, .76, Color("ffe594"))
	for i in camp.people.get_child_count():
		var label := Copy.badge(e, i) if duty else ""
		var tone := Color("aff5e1") if i == 0 else Color("ffce9f")
		_label(camp.people.get_child(i), label, 1.93, tone)
