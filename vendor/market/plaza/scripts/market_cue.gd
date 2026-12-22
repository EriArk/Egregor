# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/interaction_cue.gd"
## Crates may remap SDL faces for menu conventions. Use physical positions for
## walking, while UI Accept/Cancel keep their launcher-provided meanings.
var swapped_confirm:=false
var swapped_sides:=false
var mapped_guid:=""

func read_family() -> Dictionary:
	var profile:=super()
	read_remap(profile,OS.get_environment("SDL_GAMECONTROLLERCONFIG"))
	return profile

func read_remap(profile:Dictionary,mappings:String) -> void:
	swapped_confirm=false;swapped_sides=false;mapped_guid=""
	var fields:=str(profile.get("mapping","")).split(",")
	if fields.size()<4 or fields[0].length()!=32:return
	var exchanges:={}
	if not profile.get("southConfirms",true):exchanges.merge({"a":"b","b":"a"})
	if profile.get("family")=="nintendo":exchanges.merge({"x":"y","y":"x"})
	if exchanges.is_empty():return
	for i in range(2,fields.size()):
		var name:=fields[i].get_slice(":",0)
		if exchanges.has(name):fields[i]=exchanges[name]+fields[i].substr(name.length())
	# Only reverse the exact shell transformation, never a custom user mapping.
	if ",".join(fields) not in mappings.split("\n"):return
	mapped_guid=fields[0].to_lower()
	swapped_confirm=exchanges.has("a")
	swapped_sides=exchanges.has("x")

func physical_face(index:int) -> int:
	if mapped_guid=="":return index
	if active_pad>=0 and active_pad in Input.get_connected_joypads() and Input.get_joy_guid(active_pad).to_lower()!=mapped_guid:return index
	if swapped_confirm and index in [JOY_BUTTON_A,JOY_BUTTON_B]:return index ^ 1
	if swapped_sides and index in [JOY_BUTTON_X,JOY_BUTTON_Y]:return index ^ 1
	return index
