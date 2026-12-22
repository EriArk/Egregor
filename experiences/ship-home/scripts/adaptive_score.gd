# SPDX-License-Identifier: GPL-3.0-or-later
extends Node
## Two decks. Keep only compressed tracks that are currently playing or fading.
const ROOT:="res://assets/audio/music/"
const PROGRAMS:={
 "cabin":["particles","airy"],
 "port":["snow","particles","airy"],
 "orbit":["airy","sector","exploration"],
 "cruise":["outworld","exploration","pulse"],
 "approach":["exploration","particles"],
 "tension":["pulse","urgent"],
 "grove":["snow","particles","exploration"],
 "wild":["sector","pulse","airy"],
 "rift":["battle","urgent","pursuit"],
 "alert":["pursuit","eclipse","urgent"]}
# Entry cues let the first orchestral phrase surface through the engines.
# A return from combat always uses the bookmark instead.
const IN_POINT:={"outworld":15.9,"pulse":2.15,"eclipse":7.35,"sector":1.25}
const TITLE:={"pursuit":"Determined Pursuit","eclipse":"Eclipse Legion","outworld":"Outworld",
 "particles":"First Light Particles","exploration":"Exploration Theme","snow":"Through the Snow",
 "sector":"Sector","airy":"Airy","pulse":"Pulse","urgent":"Urgent","battle":"Space Battle"}
var decks:Array[AudioStreamPlayer]=[]
var levels:=[0.,0.]
var names:=["",""]
var cursor:={}
var bookmarks:={}
var current:=-1
var program:=""
var candidate:=""
var waited:=0.
var space:=0.
var pending:=""
var duck:=1.

func _ready() -> void:
 for i in 2:
  var player:=AudioStreamPlayer.new()
  player.bus=&"Music";add_child(player);decks.append(player)
  player.finished.connect(_ended.bind(i))

func _ended(index:int) -> void:
 bookmarks.erase(names[index])
 names[index]="";levels[index]=0.;decks[index].stream=null
 if current==index:
  current=-1
  cursor[program]=(cursor.get(program,0)+1)%PROGRAMS[program].size()
  space=0. if program in ["alert","rift"] else 9.

func _release(i:int) -> void:
 var player:=decks[i]
 if player.playing:
  var pos:=player.get_playback_position()
  if player.stream.get_length()-pos>5.:bookmarks[names[i]]=pos
  player.stop()
 names[i]="";player.stream=null;levels[i]=0.

func _start(track:String,stream:AudioStream) -> void:
 var index:=0 if current==1 else 1
 _release(index)
 current=index
 var player:=decks[index]
 player.stream=stream;names[index]=track;player.volume_db=-70.
 player.play(bookmarks.get(track,IN_POINT.get(track,0.)))
 bookmarks.erase(track)

func tick(zone:String,dt:float,quiet:bool,muted:bool) -> void:
 if zone!=candidate:candidate=zone;waited=0.
 waited+=dt
 var danger:=zone in ["alert","rift"]
 if zone!=program and (program.is_empty() or danger or waited>=1.1):
  program=zone;space=0.
 space=maxf(0.,space-dt)
 var track:String=PROGRAMS[program][cursor.get(program,0)]
 if not pending.is_empty():
  var path:=ROOT+pending+".ogg"
  var status:=ResourceLoader.load_threaded_get_status(path)
  if status==ResourceLoader.THREAD_LOAD_LOADED:
   var stream:AudioStream=ResourceLoader.load_threaded_get(path)
   if pending==track and not muted:_start(track,stream)
   pending=""
  elif status!=ResourceLoader.THREAD_LOAD_IN_PROGRESS:
   pending="";space=20.
 if muted:
  for i in 2:
   if decks[i].playing:_release(i)
  current=-1
  return
 if pending.is_empty() and space<=0. and (current<0 or names[current]!=track):
  if track in names:current=names.find(track)
  elif ResourceLoader.load_threaded_request(ROOT+track+".ogg","AudioStream")==OK:pending=track
  else:space=20.
 duck=move_toward(duck,.4 if quiet else 1.,dt*2.)
 for i in 2:
  if names[i].is_empty():continue
  levels[i]=move_toward(levels[i],1. if i==current else 0.,dt/(.8 if danger else 2.6))
  if levels[i]<=0.:_release(i);continue
  var gain:=.56 if names[i] in ["pursuit","urgent","eclipse"] else .445
  decks[i].volume_linear=gain*sqrt(levels[i])*duck

func title() -> String:
 return TITLE.get(names[current],"") if current>=0 else ""
