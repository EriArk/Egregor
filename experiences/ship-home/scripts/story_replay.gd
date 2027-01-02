# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Temporary progress for completed personal stories only. The original
## ending stays authoritative for discoveries, subsequent mail and world state.
const Post=preload("personal_post.gd")
const Ticket=preload("orchard_passage.gd")
const Rescue=preload("derelict_rescue.gd")
const Flight=preload("shore_income/story_flight.gd")
const LARK=Flight.LARK
const CAT=Flight.CAT
const PREFIX="letter/"
const Postage=preload("shore_income/postage.gd")

static func fee(key:String,w=null)->int:
 if key in [LARK,CAT,Ticket.CASE]:
  if w and w.replays.has(key):return int(w.replays[key].get(Flight.KEY,Flight.LEGACY))
  return Flight.quote(key)
 if not key.begins_with(PREFIX):return 0
 return Postage.fee(w,key) if w else Postage.LEGACY

static func port(w,key:String)->int:
 match key:
  LARK:return Rescue.INFIRMARY
  CAT:return Post.R.GATE_CONTACT[Post.R.CONTACTS[w.Cat.CALLER].sector]
  Ticket.CASE:return Ticket.ATOLL
 return Post.story(w.record.post,key.trim_prefix(PREFIX))[2]

static func completed(key:String,lark:String,cat:String,book:Dictionary)->bool:
 match key:
  LARK:return lark=="delivered"
  CAT:return cat=="returned"
  Ticket.CASE:return book.get("memories",{}).has("arrived")
 return key.begins_with(PREFIX) and book.get("post",{}).get(key.trim_prefix(PREFIX),{}).get("step")==4

static func start(w,key:String)->String:
 if w.replays.has(key):return "This replay is already active."
 if not completed(key,w.rescue_story,w.cat_story,{"post":w.record.post,"memories":w.record.memories}):return "This story is not in your history."
 # Reserve only uncommitted campaign funds. No second account receipt,
 # tradeable reward, story event or regional production effect.
 var price:=fee(key,w)
 var payer:=port(w,key)
 if key in [LARK,CAT,Ticket.CASE] and w.new_work_budget(payer)<price:
  return "No local reward available yet. Try again later."
 if price<=0 or w.pay_local(payer,price)!=price:
  return "No local reward available yet. Try again later."
 w.captain_credits-=price
 match key:
  LARK:w.replays[key]={"phase":"answered",Flight.KEY:price}
  CAT:w.replays[key]={"phase":"silent",Flight.KEY:price}
  Ticket.CASE:w.replays[key]={Flight.KEY:price}
  _:w.replays[key]={"step":1,"at":w.now,Postage.KEY:price}
 return ""

static func locked(key:String,run:Dictionary)->bool:
 if key==Ticket.CASE:return run.has("boarded") or run.has("arranged")
 return run.get("phase") in ["aboard","called"]

# The desk saves this choice and its refund together. Never charge the
# treasury again for the courier or pay the pilot the difference.
static func release_flight(w)->void:
 var run:Dictionary=w.replays.get(Ticket.CASE,{})
 if not run.has(Flight.KEY):return
 if not run.has("arranged") and (not run.has("boarded") or w.guest_parties.has(Ticket.PARTY)):return
 var surplus:=int(run[Flight.KEY])-Flight.LEGACY
 if surplus<=0:return
 w.ports[str(Ticket.ATOLL)].credits+=surplus
 run[Flight.KEY]=Flight.LEGACY

static func close(w,key:String,success:bool)->bool:
 if not w.replays.has(key):return false
 var run:Dictionary=w.replays[key]
 if key in [LARK,CAT,Ticket.CASE] and not success and locked(key,run):return false
 if success and key==LARK and run.get("phase")!="aboard":return false
 if success and key==CAT and run.get("phase")!="called":return false
 if success and key==Ticket.CASE:
  if run.has("arranged"):
   if w.now<Ticket.due(int(run.arranged)):return false
  elif not run.has("boarded") or w.guest_parties.has(Ticket.PARTY):return false
 var price:=fee(key,w)
 if success:w.captain_credits+=price
 else:w.ports[str(port(w,key))].credits+=price
 w.replays.erase(key)
 return true

static func answer(w,letter:String,step:int,choice:int,site:int)->bool:
 var key:=Post.job_key(letter)
 if not w.replays.has(key):return false
 var run:Dictionary=w.replays[key]
 if not Post.advance(Post.story(w.record.post,letter),run,step,choice,site,w.now):return false
 if run.step==4:
  var original:Dictionary=w.record.post[letter]
  if run.path!=original.path:original.both=true
  close(w,key,true)
 return true

static func escrow(v:Dictionary)->int:
 var runs:Variant=v.get("replays",{})
 if not runs is Dictionary or runs.size()>Post.Stories.TALES.size()+Post.SOURCES.size()*2+3:return -1
 var amount:=0
 for key in runs:
  var run:Variant=runs[key]
  if not key is String or not run is Dictionary or not completed(key,v.rescue_story,v.cat_story,v.get("record",{})):return -1
  match key:
   LARK,CAT:
    var allowed:=["answered","aboard"] if key==LARK else ["silent","found","aboard","called"]
    var fields:=2 if run.has(Flight.KEY) else 1
    if run.size()!=fields or run.get("phase") not in allowed:return -1
   Ticket.CASE:
    if run.has("met") and not Post.integer(run.met,0,v.now):return -1
    for op in run:
     if op==Flight.KEY:continue
     if op not in ["met","asked","boarded","arranged"] or not Post.integer(run[op],0,v.now):return -1
     if not run.has("met") or run[op]<run.met:return -1
    if run.has("arranged") and (run.has("boarded") or Ticket.due(int(run.arranged))<=v.now):return -1
   _:
    var held:=Postage.escrow(v,key,run)
    if held<0:return -1
    amount+=held
    continue
  var reserved:=Flight.held(key,run)
  if reserved<0:return -1
  amount+=reserved
 return amount

static func restore(v:Dictionary)->Dictionary:
 var runs:Dictionary=v.get("replays",{}).duplicate(true)
 for run:Dictionary in runs.values():
  for field in run:
   if field!="phase":run[field]=int(run[field])
 return runs
