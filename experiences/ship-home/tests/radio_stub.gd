# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/comms/fluxer_voice.gd"
func prepare():
 stop()

var packets:=[]
func native()->bool:return true
func write(command:Dictionary):
 packets.append(command.duplicate(true))
 if command.op=="mute":event.emit({"event":"muted","value":command.value})
