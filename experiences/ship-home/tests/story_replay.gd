# SPDX-License-Identifier: GPL-3.0-or-later
extends "field_atlas.gd"
const W=preload("res://scripts/region_director.gd")
const Jobs=preload("res://scripts/journal_entries.gd")
const Repeat=W.Replay
const T=W.Ticket

func roundtrip(w,reason:String):
 var data=JSON.parse_string(JSON.stringify(w.snapshot()))
 check(W.valid_save(data),"Validate "+reason)
 if W.valid_save(data):w.restore(data)

func run():
 var w=W.new()
 var legacy:Dictionary=w.snapshot()
 legacy.erase("replays")
 check(W.valid_save(legacy),"Original campaign")
 w.restore(legacy)
 for key in [Repeat.CAT,Repeat.LARK,T.CASE,"letter/loaf","non-story"]:
  check(Repeat.start(w,key)!="" and w.replays.is_empty(),"No premature replay "+key)
 check(T.choose(w,"met",1,true) and T.choose(w,"boarded",1,true) and T.land(w,14),"Original orchard ending")
 var original:Dictionary=w.record.snapshot()
 var amount:int=w.captain_credits
 for option in ["arranged","boarded"]:
  check(Repeat.start(w,T.CASE)=="","Start Sella again")
  check(T.choose(w,"met",1,true) and T.choose(w,option,1,true),"A fresh crossing")
  roundtrip(w,"new crossing")
  if option=="arranged":
   w.advance(T.due(w.now)-w.now,0)
  else:
   check(w.passengers()==1 and not T.land(w,15),"Seat and wrong pier")
   check(T.land(w,14) and not T.land(w,14),"Exact pier and single payout")
  amount+=24
  check(w.record.snapshot()==original and w.captain_credits==amount and w.passengers()==0,"Sella keeps the first crossing")
  roundtrip(w,"settled crossing")
 var post=w.record.post
 w.record.Post.occasion(post,"company","after",0,w.now,"Pia")
 var id:="post/company"
 var t:Array=w.record.Post.story(post,id)
 for i in 4:
  check(w.record.Post.act(w.record,id,i,0 if i==1 else -1,[0,t[4],t[6][2],0][i],w.now),"File generated letter")
 w.record.Post.occasion(post,"company","second",14,w.now,"Pia")
 var sequel:Array=w.record.Post.story(post,id+"/reply")
 check(Repeat.start(w,"letter/"+id)=="","Replay generated story")
 check(Repeat.answer(w,id,1,1,t[4]),"Choose alternate reply")
 roundtrip(w,"changed answer")
 check(Repeat.answer(w,id,2,-1,t[7][2]) and Repeat.answer(w,id,3,-1,0),"Finish new ending")
 check(w.record.post[id].both and w.record.Post.story(w.record.post,id+"/reply")==sequel,"The first postcard still drives the sequel")
 roundtrip(w,"both postcards")
 var bad=w.snapshot()
 bad.replays={"call/lark":{"phase":"aboard"}}
 check(not W.valid_save(bad),"No invented survivor replay")
 bad=w.snapshot();bad.replays={"letter/"+id:{"at":0,"step":4}}
 check(not W.valid_save(bad),"No paid replay in flight")

 ship=load("res://main.tscn").instantiate();root.add_child(ship)
 ship.avatar_client.unavailable.disconnect(ship._identity_lost);ship.avatar_client.disconnect_host()
 ship.store.directory="user://replay-"+str(Time.get_ticks_usec())
 ship._load_profile("captain");await frames(7);ship._pause(false);ship.training.dismiss_intro()
 var f=ship.flight;var a=f.avionics
 w=a.world
 w.rescue_story="declined";w.cat_story="left"
 roundtrip(w,"two earlier refusals")
 check(Jobs.history(ship).is_empty() and Jobs.later(ship).size()==2,"Refusal is not completion")
 check(Jobs.replay(ship,Repeat.LARK)!="" and Jobs.replay(ship,Repeat.CAT)!="","No reward for starting a declined story")
 ship.store.writable=false
 check(Jobs.resume(ship,Repeat.LARK)!="" and w.rescue_story=="declined","Failed resume is still available")
 ship.store.writable=true
 for key in [Repeat.LARK,Repeat.CAT]:
  check(Jobs.resume(ship,key)=="" and Jobs.resume(ship,key)!="","Resume once "+key)
 check(w.cat_story=="found" and w.rescue_story=="answered" and Jobs.later(ship).is_empty(),"Back at the original choices")
 check(Jobs.release(ship,Repeat.LARK,"lark")=="" and Jobs.release(ship,Repeat.CAT,"cat")=="","Decline through journal")
 w.rescue_story="delivered";w.record.lark(w.now);w.cat_story="returned"
 original=w.record.snapshot();amount=w.captain_credits
 var cash:int=w.ports["15"].credits
 check(Jobs.replay(ship,Repeat.LARK)=="" and Jobs.replay(ship,Repeat.LARK)!="","One replay per story")
 check(Jobs.release(ship,Repeat.LARK,"replay")=="" and w.ports["15"].credits==cash,"Cancel refunds the reserved fee")
 check(Jobs.replay(ship,Repeat.LARK)=="" and Jobs.replay(ship,Repeat.CAT)=="","Independent simultaneous replays")
 roundtrip(w,"two missions")
 ship.walker.sit();f.mode=f.Mode.FLYING
 a.select(a.Rescue.POD);f.location=a.position_of(a.target)+Vector3.RIGHT*16
 f.velocity=Vector3.RIGHT*8
 check(not a.story_action("board"),"Use real boarding speed")
 f.velocity=Vector3.ZERO
 check(a.story_action("board") and w.passengers()==2,"Board real crew")
 check(Jobs.release(ship,Repeat.LARK,"replay")!="","Cannot abandon survivors")
 roundtrip(w,"crew aboard")
 f.reset(f.Regions.BERTH_CONTACT.find(a.Rescue.INFIRMARY))
 ship.store.writable=false
 check(not a.story_action("land") and w.passengers()==2 and w.captain_credits==amount,"Failed rescue save")
 ship.store.writable=true
 check(a.story_action("land") and w.captain_credits==amount+24 and w.passengers()==0,"Replay rescue paid once")
 check(w.rescue_story=="delivered" and not a.story_action("land"),"Original ending remains logged")
 f.reset(4);f.mode=f.Mode.FLYING;a.select(a.Cat.CACHE);f.location=a.position_of(a.target)+Vector3.RIGHT*20
 a.cat_action("inspect_case");a.cat_action("take_cat")
 check(w.cat_phase()=="aboard","Another real passenger")
 roundtrip(w,"cat aboard")
 f.reset(2);f.mode=f.Mode.FLYING;a.select(a.Cat.CALLER);f.location=a.position_of(a.target)+Vector3.RIGHT*20
 a.cat_action("answer_caller");a.cat_action("return_cat");a.cat_action("return_cat")
 check(w.captain_credits==amount+48 and w.replays.is_empty(),"One cat reward")
 check(w.record.snapshot()==original and w.cat_story=="returned","No new event receipt, letter or unlock")
 roundtrip(w,"two successful replays")
 print("STORY REPLAY: ","PASS" if failures.is_empty() else failures)
 quit(int(not failures.is_empty()))
