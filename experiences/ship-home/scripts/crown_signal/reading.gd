# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The copy in the logbook is a private observation. It doesn't carry a
## freight reference, spend stock, issue a reward or advance a shared rank.
const Line=preload("../public_line.gd")
const PORT:=9
const LENS:="crown-beacon"
const LAMPS:="finder"
const QUAY:="wharf"
const SERVER:="dispatch"

static func calibration(h)->String:
	var pilot=h.store.pilot
	# Shipping can predate the witness or be older than the short list of
	# receipts. Only use destination marks from the actual captain's book.
	if pilot.world.record.marks.has("lot/"+str(PORT)):return QUAY
	if pilot.link and pilot.active() and pilot.link.supplied(pilot.actor,PORT):return SERVER
	if h.store.field_scans.has(LENS) and h.store.scan_ports.get(LENS)=="crown-isle":return LAMPS
	return ""

static func plausible(control:int,lead:int)->bool:
	# Allow for the mixer sample rate. The reader measures both attacks on
	# both tracks, so the second offset must also correct for the first.
	return absi(control)<=8 and absi(lead-460)<=8

static func valid(note:Variant,now:int,room:Dictionary)->bool:
	if not note is Dictionary:return false
	if note.is_empty():return true
	if room.is_empty() or note.size()!=4 or not note.get("reference") is String:return false
	if note.reference not in [LAMPS,QUAY,SERVER]:return false
	for field in ["at","control_ms","lead_ms"]:
		if not Line.whole(note.get(field)):return false
	return note.at>=room.at and note.at<=now and plausible(int(note.control_ms),int(note.lead_ms))

static func restore(saved:Dictionary)->Dictionary:
	if saved.is_empty():return {}
	return {"at":int(saved.at),"control_ms":int(saved.control_ms),
		"lead_ms":int(saved.lead_ms),"reference":saved.reference}
