# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/comms/fluxer_voice.gd"
func prepare():
 stop()

var packets:=[]
var legacy:=false
func native()->bool:return true
func has_mixer()->bool:return not legacy
func write(command:Dictionary):
 packets.append(command.duplicate(true))
 if command.op=="mute":event.emit({"event":"muted","value":command.value})
