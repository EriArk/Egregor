# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A local receiver shared by the cockpit and the dock handover. Captions
## come from flight events, independent of the mixer or the recorded voice.
const L=preload("game_language.gd")
const TEXT:={
 "clear":"Pad 01. Cleared to land.",
 "busy":"Pad occupied. Please wait.",
 "free":"Pad clear. Call us back.",
 "cancel":"Landing cancelled",
 "launch":"Cleared for takeoff.",
 "obstacle":"Caution. Traffic ahead.",
 "moor":"Contact confirmed. Welcome aboard."
}
const LEVEL:=-4.5
const REPEAT:=5.
const BANKS:={"ru":["","ru-2/"],"en":["en-1/","en-2/"]}
const MINT:=Color("8af4d7")
const AMBER:=Color("ffcf81")
var helm
var lesson:Control
var left_edge:=0.
var player:=AudioStreamPlayer.new()
var line:=""
var station:=-1
var locale:=""
var nameplate:=""
var caption:=""
var remaining:=0.
var cooldown:Dictionary={}
var pending:AudioStream
var fade:=0.
var badge:=StyleBoxFlat.new()

func bind(display)->void:
 helm=display
 display.get_parent().add_child(self)
 mouse_filter=MOUSE_FILTER_IGNORE
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 badge.bg_color=Color("041d29ed")
 badge.set_corner_radius_all(13)
 add_child(player)
 player.bus=&"Effects"
 player.volume_db=LEVEL
 hide();set_process(false)

func _silence()->void:
 pending=null;fade=0.
 player.stop();player.stream=null

func _notification(what:int)->void:
 # The tree can pause between issuing a permit and the next audio frame.
 if what==NOTIFICATION_PAUSED:_silence()

func reset()->void:
 _silence()
 station=-1;line="";caption="";remaining=0.
 cooldown.clear();hide();set_process(false)

static func _station(f,index:int)->bool:
 if index<0 or index>=f.Regions.BERTH_CONTACT.size():return false
 return f.Regions.CONTACTS[f.Regions.BERTH_CONTACT[index]].kind=="station"

static func clip_path(f,index:int,event:String,language:String)->String:
 if not BANKS.has(language) or not TEXT.has(event) or not _station(f,index):return ""
 # Keep a port's voice across visits and distinguish a sector's shipyard
 # from its other station. Only the captain's pad (01) grants clearance.
 var contact:Dictionary=f.Regions.CONTACTS[f.Regions.BERTH_CONTACT[index]]
 var voice:=(int(contact.sector)+int(not contact.get("shipyard",false)))%2
 return "res://assets/audio/port-radio/"+BANKS[language][voice]+event+".ogg"

func _audible(f)->bool:
 var home=f.get_parent()
 if not f.avionics.enabled[3] or f.avionics.incoming>0. or f.remote_helm:return false
 if home.paused or home.suspended_for_focus or home.closing or not home.sound.enabled or home.sound.silent:return false
 var effects:=AudioServer.get_bus_index(&"Effects")
 return effects>=0 and not AudioServer.is_bus_mute(0) and not AudioServer.is_bus_mute(effects)

func _expired(f)->bool:
 if f.remote_helm:return true
 # A release and a welcome refer to the actual takeoff and hull contact,
 # independent of the next navigation target or a spent landing permit.
 if line in ["launch","moor","cancel"]:return false
 var id:int=f.Regions.BERTH_CONTACT[station]
 if f.destination!=station or f.avionics.target!=id or f.mode not in [f.Mode.FLYING,f.Mode.LANDING]:return true
 match line:
  "clear":return f.avionics.permit!=id
  "busy":return f.landing.waiting!=station
  "free":return f.avionics.permit==id or f.landing.busy(f,f.landing_point(station))
  "obstacle":return not f.landing.traffic.waiting
 return false

func call_port(f,index:int,event:String)->void:
 if not TEXT.has(event) or f.remote_helm or not _station(f,index):return
 var key:="%d/%s"%[index,event]
 if cooldown.has(key) and line==event and station==index:return
 # A denied or cancelled approach may be cleared again inside the normal
 # repeat interval. Do not suppress a newly issued clearance.
 if event in ["busy","cancel"]:cooldown.erase("%d/clear"%index)
 station=index;locale=L.current();line=event
 nameplate=f.NAMES[index]
 caption=L.t(TEXT[event],"landing")
 remaining=3.45
 # Keep one short transmission. A changed obstruction or a withdrawal
 # replaces the old clearance instead of adding stale calls to a queue.
 var path:=clip_path(f,index,event,locale)
 pending=null
 if not cooldown.has(key) and path!="" and _audible(f) and ResourceLoader.exists(path):
  pending=load(path)
 cooldown[key]=REPEAT
 fade=.08 if player.playing else 0.
 set_process(true);queue_redraw()

func _process(dt:float)->void:
 for key in cooldown.keys():
  cooldown[key]-=dt
  if cooldown[key]<=0.:cooldown.erase(key)
 var f=helm.f
 if line!="" and _expired(f):
  reset()
  return
 if line!="" and locale!=L.current():
  _silence()
  locale=L.current();caption=L.t(TEXT[line],"landing");queue_redraw()
 if (pending or player.playing) and not _audible(f):_silence()
 if fade>0.:
  fade=maxf(0.,fade-dt)
  player.volume_db=LEVEL-42.*(1.-fade/.08)
  if fade==0.:player.stop()
 if pending and fade==0.:
  player.stream=pending;pending=null;player.volume_db=LEVEL
  player.play()
 if player.playing:
  var sound=f.get_parent().sound
  sound.duck=maxf(sound.duck,.18)
 remaining=maxf(0.,remaining-dt)
 visible=remaining>0. and helm.pilot.seated and (helm.visible or (line=="moor" and not get_viewport().disable_3d))
 # The first-flight lesson occupies the top left until dismissed. Its
 # compact dock form lives below the controls and needs no reservation.
 var inset:=0.
 if lesson and lesson.is_visible_in_tree() and lesson.position.y<size.y*.08:
  inset=lesson.position.x+lesson.size.x*lesson.scale.x
 if inset!=left_edge:left_edge=inset;queue_redraw()
 if remaining<=0.:
  if line!="":_silence()
  line="";station=-1
  if cooldown.is_empty():set_process(false)

func _draw()->void:
 if line=="":return
 var scale_factor:=minf(size.x/1280.,size.y/720.)
 if scale_factor<=0.:return
 var font:=L.font_for(L.current())
 var message:=nameplate+"   ·   "+caption
 var available:=minf(920.,(size.x-left_edge)/scale_factor-104.)
 if available<=0.:return
 var px:=21
 while px>15 and font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>available:px-=1
 var width:=minf(available,font.get_string_size(message,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)
 draw_set_transform(Vector2((size.x+left_edge)*.5+13.*scale_factor,33.*scale_factor),0.,Vector2.ONE*scale_factor)
 draw_style_box(badge,Rect2(-width*.5-43.,-20.,width+60.,40.))
 var ink:=AMBER if line in ["busy","obstacle","cancel"] else MINT
 var x:=-width*.5-31.
 for i in 4:
  var height:=float([7,17,12,6][i])
  draw_rect(Rect2(x+i*5.,-height*.5,2.6,height),ink)
 draw_string(font,Vector2(-width*.5,7.),message,HORIZONTAL_ALIGNMENT_LEFT,width+1.,px,ink)
