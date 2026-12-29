# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A three-line physical display, not a second HUD or a modal menu.
const Lang = preload("../game_language.gd")
const Lane = preload("lane.gd")
const Bill = preload("waybill.gd")
const Sorter = preload("sorter.gd")
const DOMAIN := "city-freight"
const NAMES := ["Provisions","Samples","Components","West shipyard"]
const STATES := ["Ready","On inspection","Loading","In flight","Unloading","Returning","Received"]
var face: Label3D
var index: int
var detail := false
var _locale := ""

func build(parent: Node3D, i: int) -> void:
	index = i
	face = Label3D.new()
	face.name = "Manifest0%d"%(i+1)
	face.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	face.position = Lane.panel(i)-Vector3.BACK*.014
	face.rotation.y = PI
	face.modulate = Lane.LIGHT[i]
	face.double_sided = false
	face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	face.visibility_range_end = 21.
	face.visibility_range_end_margin = 2.
	face.font_size = 48
	face.outline_size = 0
	parent.add_child(face)

static func tr_line(key: String) -> String:
	return Lang.t(key,DOMAIN)

func caption(bill: Bill, line: Sorter) -> String:
	if detail:
		return tr_line("Show stock")
	if index==3:
		return tr_line("Check material needs")
	if index<2 and bill.active:
		return tr_line("Trace batch %d")%(bill.batches+1)
	if bill.available[index] > 0 and line.inspection>=Sorter.LOOK:
		return tr_line("Inspect pallet %02d")%(index+1)
	return tr_line("Check shipyard demand")

func _status(bill: Bill) -> String:
	if bill.casting:
		return tr_line("Casting plates")
	if bill.active:
		return tr_line("Batch %d")%(bill.batches+1)
	if bill.slots == 0:
		return tr_line("Output store full")
	if not bill.ready:
		return tr_line("Awaiting supplies")
	return tr_line("Next shift ready")

func _trace(bill: Bill) -> String:
	var n: int = bill.tracked[index]
	if n == 0:
		return tr_line("Local stores · %d")%Bill.HOME
	var port: int = bill.source[index]
	if port != bill.second[index]:
		return tr_line("Ports %d + %d")%[port,bill.second[index]]
	return tr_line("Port %d · %d units")%[port,n]

func _lines(bill: Bill, rows: Array[Sorter]) -> String:
	var name := "0%d · "%(index+1)+tr_line(NAMES[index])
	if not bill.known:
		return name+"\n"+tr_line("Stock unavailable")
	if index == 3:
		if detail:
			return name+"\n"+tr_line("Needed from suppliers")+"\n01 × %d    02 × %d"%[bill.gap.x,bill.gap.y]
		if bill.active:
			return name+"\n01 · "+tr_line(STATES[rows[0].mode])+"\n02 · "+tr_line(STATES[rows[1].mode])
		return name+"\n"+_status(bill)+"\n"+tr_line("Completed · %d")%bill.batches
	var line := rows[index]
	if detail:
		if index==2:
			return name+"\n"+_status(bill)+"\n"+tr_line("Completed · %d")%bill.batches
		if bill.active:
			return name+"\n"+_status(bill)+" · ×%d"%bill.units(index)+"\n"+_trace(bill)
		return name+"\n"+_status(bill)+"\n"+tr_line("Still needed · %d")%bill.gap[index]
	var state := _status(bill)
	if line.mode != Sorter.WAITING:
		state = tr_line(STATES[line.mode])
	if index==2 and line.mode == Sorter.WAITING:
		state = tr_line("Completed · %d")%bill.batches
	return name+"\n"+tr_line("Available · %d")%bill.available[index]+"\n"+state

func refresh(bill: Bill, rows: Array[Sorter]) -> void:
	var text := _lines(bill,rows)
	if text == face.text and _locale == Lang.current():
		return
	_locale = Lang.current()
	face.font = Lang.font_for(_locale)
	face.text = text
	var pixels := face.font.get_multiline_string_size(text,HORIZONTAL_ALIGNMENT_CENTER,-1,face.font_size)
	face.pixel_size = minf(2.04/maxf(1.,pixels.x),.971/maxf(pixels.y,1.))
