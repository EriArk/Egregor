# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Confirmation belongs to this opening of the map. Back, changing rows,
## hiding the book and returning to the tour all discard it.
const Site = preload("stations.gd")
var _pending := ""
var _seen := false


static func insert(h, tour: Array) -> void:
	if not h or not h.get("kit") or not h.kit.get("works") or not h.day.pilot.course.graduated:
		return
	var at := Site.console(h)
	if at == "":
		return
	var place := "utility" if at == "meter" else "forge"
	for i in tour.size():
		if tour[i].key == place:
			var rows: Array = h.kit.works.rows(h, place)
			for j in rows.size():
				tour.insert(i + j + 1, rows[j])
			return


func pending() -> bool:
	return not _pending.is_empty()


func cancel() -> bool:
	var pending := _pending != ""
	_pending = ""
	_seen = false
	return pending


func drawn(row: Dictionary) -> void:
	_seen = _pending != "" and row.key == _pending


func verb(row: Dictionary) -> String:
	return Site.t("Confirm setting") if _pending == row.key else row.verb


func accept(row: Dictionary) -> bool:
	if row.disabled:
		return false
	if row.order.op != "set":
		cancel()
		return true
	if _pending != row.key:
		_pending = row.key
		_seen = false
		return false
	if not _seen:
		return false
	cancel()
	return true


static func review_text() -> String:
	return Site.t("Apply this setting? Back cancels.")
