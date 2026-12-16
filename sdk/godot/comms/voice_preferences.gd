# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Local preferences are scoped to one Fluxer account on this device.
## Do not write a roster, display names, room grants or session credentials.
var push:=false
var suppress:=true
var path:=""
var owner:=""
var config:=ConfigFile.new()

func bind(account:String):
 var key=account.sha256_text() if account else ""
 if key==owner:return
 owner=key;config.clear();push=false;suppress=true
 path="user://field-audio-"+owner+".cfg" if owner else ""
 if path and config.load(path)==OK:
  push=config.get_value("voice","push",false)==true
  suppress=config.get_value("voice","suppress",true)!=false

func save()->bool:
 if not path:return false
 config.set_value("voice","push",push)
 config.set_value("voice","suppress",suppress)
 return config.save(path)==OK

func gain(id:String)->int:
 var value=config.get_value("volume",(owner+id).sha256_text(),100)
 return clampi(value,0,200) if value is int else 100

func adjust(id:String,percent:int):
 var key=(owner+id).sha256_text()
 if percent==100:
  if config.has_section_key("volume",key):config.erase_section_key("volume",key)
 else:config.set_value("volume",key,clampi(percent,0,200))

func settings(ids:Array)->Dictionary:
 var gains={}
 for id in ids:
  var level=gain(id)
  if level!=100:gains[id]=level
 return {"op":"voice-mix","gains":gains,"suppress":suppress}
