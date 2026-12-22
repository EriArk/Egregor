# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## Local mechanical cues only. Horns and contacts can be heard together.
## The node follows the rig. The ship already owns the listener and mixer.
const CUES:={
 # Mono clip, trim in dB at one metre, minimum interval in seconds.
 "wake":[preload("res://assets/audio/companion/wake.ogg"),-13.,8.],
 "purr":[preload("res://assets/audio/companion/purr.ogg"),-15.,2.6],
 "takeoff":[preload("res://assets/audio/companion/takeoff.ogg"),-16.,.73],
 "perch":[preload("res://assets/audio/companion/perch.ogg"),-15.,.66],
 "chirp":[preload("res://assets/audio/companion/chirp.ogg"),-16.,1.7],
 "step":[preload("res://assets/audio/companion/step.ogg"),-25.,.18],
}
const GAIT:=[1.,.935,1.036,.972]
var ship
var horns:=AudioStreamPlayer3D.new()
var feet:=AudioStreamPlayer3D.new()
var muted:=false
var next:={}
var stride:=0

func _init()->void:
 set_process(false)
 for voice in [horns,feet]:
  add_child(voice)
  voice.bus=&"Effects"
  voice.unit_size=1.
  voice.max_distance=6.
  voice.attenuation_filter_cutoff_hz=6000.

func bind(home)->void:
 ship=home
 _quiet()
 next.clear();stride=0

func mute(disabled:bool)->void:
 muted=disabled
 if muted:_quiet()

func _notification(what:int)->void:
 # Home can pause the tree between play() and its first spatial mix.
 # Discard even pending contacts so they cannot fire on resuming.
 if what==NOTIFICATION_PAUSED:_quiet()

func _quiet()->void:
 horns.stop();feet.stop()
 set_process(false)

func _audible()->bool:
 if muted or not is_instance_valid(ship) or not is_visible_in_tree():return false
 if ship.paused or ship.suspended_for_focus or ship.transit_locked or ship.closing:return false
 var mix=ship.sound
 return mix.enabled and not mix.silent and mix.values.get("Game volume",0)>0 and mix.values.get("Effects",0)>0

func play_cue(event:String)->void:
 if not CUES.has(event) or not _audible():return
 var mix=ship.sound
 var time:float=mix.time
 if time<next.get(event,0.):return
 var voice:=feet if event in ["perch","step","takeoff"] else horns
 if voice.playing and event in ["step","purr"]:return
 if event=="chirp" and time<next.get("greeting",0.):return
 var cue:Array=CUES[event]
 next[event]=time+float(cue[2])
 if event=="wake":next.greeting=time+1.15
 var level:float=cue[1]
 # The floor attenuates a source on the other deck. Lowering the platform
 # opens the shaft. Never change a shared bus or a listener's placement.
 var lower:=global_position.y<0.
 if not ship.outside and lower!=(mix.spatial.ears.global_position.y<0.):
  level-=lerpf(19.,9.,smoothstep(.05,.9,-ship.studio.lift.position.y))
 voice.bus=&"Engineering" if lower and mix.spatial.room.engineering(ship) else &"Effects"
 voice.volume_db=level
 voice.max_db=level+2.
 voice.pitch_scale=1.
 if event=="step":
  voice.pitch_scale=GAIT[stride]
  stride=(stride+1)%GAIT.size()
 voice.stream=cue[0]
 voice.play()
 set_process(true)

func _process(_dt:float)->void:
 if not _audible():_quiet()
 elif not horns.playing and not feet.playing:set_process(false)
