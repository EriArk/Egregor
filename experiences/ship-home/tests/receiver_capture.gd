# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Use both axes and the real capture timer, never start the decoder directly.
static func centre(tuner,row:Dictionary):
 tuner.search.position=Vector2(row.mhz,row.elevation)
 tuner.activate()
 for i in 45:tuner._process(.09)

static func receive(a,id:String)->bool:
 var row:Dictionary=a.world.calls.carrier(a)
 if row.get("key")!=id:return false
 var transfer:=preload("res://scripts/radio_filters.gd").new()
 transfer.begin(row,a.sector)
 transfer.mode=transfer.target_mode;transfer.adjust(-transfer.error())
 if not a.world.calls.link(a,transfer):return false
 transfer.receive(transfer.duration*1.6)
 return a.world.calls.decode(a,transfer)
