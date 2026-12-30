# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A private witness statement. Store only the paid segment, never a new
## crossing, story credit, extra seat, route unlock or council outcome.
const Line=preload("../public_line.gd")

static func valid(note:Variant,now:int,punch:Dictionary)->bool:
	if not note is Dictionary:return false
	if note.is_empty():return true
	if note.size()!=3 or not note.get("shown") is bool or not Line.whole(note.get("at")):return false
	if note.at<0 or note.at>now:return false
	if note.shown and (punch.is_empty() or punch.get("at",INF)>note.at):return false
	var t:Variant=note.get("ticket")
	if not t is Dictionary or not t.has_all(["home","dest","step","leg","phase"]):return false
	if t.size()!=5+int(t.has("plan")) or not Line.travelling(t) or not Line.valid(t,int(note.at)):return false
	var line:=Line.route(t)
	if line==Line.LINK:
		if t.get("plan","") not in Line.PLANS:return false
	elif line!=Line.IRIS or t.has("plan"):return false
	# The car stays alongside during disembarkation. Do not let a late
	# landing failure attach an old ticket to a later departure.
	return note.at<Line.arrival(t)+Line.DWELL

static func restore(saved:Dictionary)->Dictionary:
	if saved.is_empty():return {}
	var note:=saved.duplicate(true)
	note.at=int(note.at)
	for key in ["home","dest","step","leg"]:note.ticket[key]=int(note.ticket[key])
	return note
