# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const W=preload("res://scripts/region_director.gd")
const P=preload("res://scripts/personal_post.gd")
const Mail=preload("res://scripts/letter_desk.gd")
const Jobs=preload("res://scripts/journal_entries.gd")
var errors:=0

class Reader:
 var crew:={"bridge":{"guest":false}}
 var flight:Dictionary
 func passage_site()->int:return -1

func pages(book,key:String,history:=false,guest:=false)->Array:
 var reader:=Reader.new()
 reader.flight={"avionics":{"world":{"record":book,"replays":{}}}}
 reader.crew.bridge.guest=guest
 var rows:=[]
 Jobs.letters(reader,history,rows)
 return rows.filter(func(row):return row.key==P.job_key(key))

func check(ok:bool,reason:String) -> void:
 if not ok:
  errors+=1
  push_error(reason)

func finish(book,key:String,choice:int) -> void:
 var t:=P.story(book.post,key)
 var end:Array=t[6+choice]
 check(pages(book,key).is_empty() and pages(book,key,true).is_empty(),"No invitation in journal")
 for stage in 4:
  var port:int=[t[2],t[4],end[2],t[2]][stage]
  var pick:=choice if stage==1 else -1
  check(P.sender_port(port),"Reachable "+key)
  check(not P.act(book,key,stage,pick,1 if port==0 else 0,100),"Out of port")
  check(P.act(book,key,stage,pick,port,100),"Visit "+key)
  check(not P.act(book,key,stage,pick,port,100),"Replay "+key)
  var data=JSON.parse_string(JSON.stringify(book.post))
  check(P.valid(data,100,book.memories),"Validate "+key)
  book.post=P.restore(data)
  check(P.story(book.post,key)==t,"Stable letter after loading")
  var current:=pages(book,key,stage==3)
  check(current.size()==1 and current[0].step==stage+1,"One current entry "+key)
  check(pages(book,key,stage!=3).is_empty() and pages(book,key,stage==3,true).is_empty(),"No duplicates or guest mail")
  if stage==0:check(current[0].steps.size()==2,"No future branch in journal")
  if stage==3:
   check(current[0].goal==-1 and current[0].drop=="" and end[4] in current[0].tip,"Archived postcard")
   check(not P.withdraw(book,key),"Archived letter cannot be abandoned")
   continue
  var next:int=[t[4],end[2],t[2]][stage]
  check(current[0].goal==next,"Chosen branch destination")
  check(P.withdraw(book,key) and not P.withdraw(book,key),"Can withdraw once")
  var paused=JSON.parse_string(JSON.stringify(book.post))
  check(P.valid(paused,100,book.memories),"Valid withdrawn letter "+key)
  book.post=P.restore(paused)
  check(pages(book,key).is_empty() and pages(book,key,true).is_empty(),"Withdrawn mail is outside the journal")
  check(not P.act(book,key,stage+1,choice if stage==0 else -1,next,100),"Cannot reply before resuming")
  book.post[key].erase("withdrawn")
 check(book.post[key].path==choice and book.post[key].step==4,"Correct ending")
 check(not P.act(book,key,4,-1,t[2],101),"No duplicate ending")

func _initialize() -> void:
 for choice in 2:
  var w=W.new()
  check(not P.ready(w.record,"chime"),"No premature sequel")
  w.record.memories.arrived=0
  for key in P.Stories.TALES:finish(w.record,key,choice)
  check(Mail.available(w.record,0)[4].size()==P.Stories.TALES.size(),"No duplicate in album")
  for track:String in P.SOURCES:
   var book=W.Record.new()
   var key:="post/"+track
   P.occasion(book.post,track,"first",14,1,"Remy")
   var original:=P.story(book.post,key)
   finish(book,key,choice)
   P.occasion(book.post,track,"first",14,100)
   check(book.post.size()==1,"Repeated receipt")
   P.occasion(book.post,track,"next",19,100,"Pia")
   var reply:=P.story(book.post,key+"/reply")
   check(reply[1]==original[1] and original[6+choice][4].to_lower() in reply[3],"Writer remembers branch")
   finish(book,key+"/reply",1-choice)
 var world=W.new()
 var initial:Dictionary=world.snapshot()
 initial.record.erase("post")
 check(W.valid_save(initial),"Old save")
 world.restore(initial)
 check(world.record.post.is_empty(),"No invented history")
 world.record.lark(0)
 check(world.record.post.has("post/rescue"),"Confirmed rescue")
 for serial in 18:
  world.advance(1,0)
  world.record.record("lot/1",serial,"freight","carrier","lot",0,1,1,0,world.now,"Delivered")
 var saved:Dictionary=JSON.parse_string(JSON.stringify(world.snapshot()))
 check(W.valid_save(saved),"Campaign with mail")
 world.restore(saved)
 check(world.record.post["post/freight"].proof=="lot/1/0","Survives receipt eviction")
 P.occasion(world.record.post,"company","charter",1,2,"Juno")
 P.occasion(world.record.post,"field","team",15,3)
 check(world.record.post.size()==P.PENDING,"Bounded mail")
 saved.record.post["post/freight"].withdrawn=true
 check(not W.valid_save(saved),"Reject withdrawn invitation")
 saved.record.post["post/freight"].step=1
 saved.record.post["post/freight"].withdrawn="yes"
 check(not W.valid_save(saved),"Reject malformed flag")
 saved.record.post["post/freight"].erase("withdrawn")
 saved.record.post["post/freight"].step=2
 check(not W.valid_save(saved),"Reject missing route")
 world.restore(initial)
 check(world.record.post.is_empty(),"Fresh profile")
 if not errors:print("PASS: journal, suspension, both endings per story, generated replies, travel, legacy saves, receipt eviction and profile isolation")
 quit(1 if errors else 0)
