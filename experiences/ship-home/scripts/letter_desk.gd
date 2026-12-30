# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One mailbox shared by the port directory and the captain's log.
const Post=preload("personal_post.gd")
const Quay=preload("linden_supply/desk.gd")
const Meridian=preload("meridian_watch/album.gd")

static func row(pc,title:String,sub:String,body:String,op:="",cta:="",key:="",step:=-1,choice:=-1) -> void:
 pc.add_entry(title,sub,body,"letter/"+op+"/"+key+"/"+str(choice))
 pc.items.back().merge({"symbol":"pin" if op=="course" else "chat","letter":op,
  "cta":cta,"key":key,"step":step,"choice":choice})

static func available(book,site:int) -> Array:
 # Actions here, active journeys, incoming mail, distant leads, keepsakes.
 var groups:=[[],[],[],[],[]]
 for key:String in Post.Stories.TALES.keys()+book.post.keys().filter(func(id):return id not in Post.Stories.TALES):
  if not Post.ready(book,key):continue
  var s:Dictionary=book.post.get(key,{})
  var t:=Post.story(book.post,key)
  var step:int=s.get("step",0)
  var rank:=4 if step==4 else 2 if s.get("withdrawn",false) else 0 if Post.destination(t,s)==site else 1 if step>0 else 2 if not s.is_empty() else 3
  groups[rank].append(key)
 return groups

static func entry(pc,only_here:=false) -> void:
 if pc.ship.crew.bridge.guest:return
 var w=pc.ship.flight.avionics.world
 var groups:=available(w.record,pc.local_port())
 if only_here and groups[0].is_empty():return
 var sub:=Post.caption("Letters from the quay  ·  No deadline")
 var note:=Post.caption("Call in at the sender’s port when you can. Where you go next and which postcard comes home with you depend on your reply.")
 if not groups[0].is_empty():
  var t:=Post.story(w.record.post,groups[0][0])
  note=Post.display_writer(t[1])+"  ·  "+Post.display_title(t[0])+"\n"+Post.caption("Read the next letter here at %s.")%Post.place(pc.local_port())
 row(pc,"Port stories",sub,note,"inbox","Read letters")

static func inbox(pc,local_only:=false) -> void:
 var book=pc.ship.flight.avionics.world.record
 if pc.ship.crew.bridge.guest:
  if not local_only:row(pc,"Private letters","Local captain","Return to your own ship.")
  return
 var groups:=available(book,pc.local_port())
 if not local_only:pc.latest_label.text=preload("game_language.gd").t("Port stories","services-paper")
 for rank in groups.size():
  if local_only and rank!=0:continue
  if rank==2:
   Meridian.inbox(pc)
   Quay.inbox(pc)
  for key:String in groups[rank]:
   var s:Dictionary=book.post.get(key,{})
   var t:=Post.reading(book.post,key)
   var step:int=s.get("step",0)
   var port:=Post.place(Post.destination(t,s))
   var body:String=t[3]
   if step==1:body=t[5] if rank==0 else t[3]
   elif step==2:body=t[6+int(s.path)][3 if rank==0 else 1]
   elif step>=3:
    var branch:Array=t[6+int(s.path)]
    body=branch[5] if step==4 or rank==0 else "A reply is waiting at "+port+"."
   var withdrawn:bool=s.get("withdrawn",false)
   var label:="Read letter" if step==0 or withdrawn else "View postcard" if step==4 else "Continue story"
   row(pc,t[0],str(t[1])+"  /  "+port,body,"open",label,key,step)
   pc.items.back().merge({"rank":rank,"sender":t[1],"port":port,"withdrawn":withdrawn})

static func read_letter(pc) -> void:
 var h=pc.ship
 var book=h.flight.avionics.world.record
 var key:String=pc.letter_key
 if key==Meridian.KEY and Meridian.read(pc):return
 if key==Quay.KEY and not h.crew.bridge.guest and Quay.read(pc):return
 if h.crew.bridge.guest or not Post.ready(book,key):
  row(pc,"Private letters","Local captain","Return to your own log.");return
 var t:=Post.reading(book.post,key)
 var s:Dictionary=book.post.get(key,{})
 var step:int=s.get("step",0)
 var goal:=Post.destination(t,s)
 var where:=Post.place(goal)
 var sender:String=t[1]
 pc.latest_label.text=Post.display_writer(sender)+"   /   "+Post.display_title(t[0])
 var local:bool=pc.local_port()==goal
 var branch:Array=t[6+int(s.get("path",0))]
 if s.get("withdrawn",false):
  row(pc,t[0],sender+"  ·  "+where,"Resume at "+where+". You keep your previous replies and any postcard.","resume","Resume",key,step)
 elif step==4:
  row(pc,branch[4],sender+"  ·  Home again",branch[5])
 elif not local:
  var lead:String=[t[3],"Visit "+where+" and open this letter in your journal to choose a reply.",branch[1],"Return to "+where+" for a last letter."][step]
  var can_track:bool=h.store.recall.is_empty() and (not h.outside or h.visit_berth()==h.flight.berth)
  if not can_track:lead+="\n\nTravel as a passenger or return to your ship to set course."
  if step==0:row(pc,"Next  ·  "+where,sender+"  /  Awaiting you",lead,"course","Set course" if can_track else "",key,step)
  else:row(pc,"Next  ·  "+where,sender+"  /  Awaiting you",lead,"journal","Open journal",key,step)
 elif step==0:
  row(pc,t[0],sender+"  ·  "+where,t[3],"answer","Accept",key,step)
 elif step==1:
  for path in 2:
   var fork:Array=t[6+path]
   row(pc,fork[0],"Choose one  /  "+Post.place(fork[2]),t[5]+"\n\n"+fork[1],"answer","Choose this path",key,step,path)
 elif step==2:
  row(pc,branch[0],sender+"  ·  "+where,branch[3],"answer","Keep the postcard",key,step)
 else:
  row(pc,"Back at "+where,sender+"  ·  Postscript",branch[5],"answer","File in album",key,step)
 if step>=3:row(pc,branch[4],Post.place(branch[2])+"  ·  Souvenir",branch[3])
 if step>=2:row(pc,"Your choice",branch[0],t[5]+"\n\n"+branch[1])
 if step>0:row(pc,"First letter",sender+"  ·  "+Post.place(t[2]),t[3])

static func present(pc,r:Dictionary) -> void:
 pc.action.visible=r.cta!="";pc.action.disabled=pc.ship.crew.bridge.guest;pc.action.text=r.cta

static func commit(h,r:Dictionary,site:int) -> String:
 if h.crew.bridge.guest or h.passage_site()!=site:return "You can send your reply at the port."
 var w=h.flight.avionics.world
 var before:Dictionary=w.record.post.duplicate(true)
 var previous:String=h.store.tracked_job
 var state:Dictionary=w.record.post.get(r.key,{})
 if r.letter=="resume":
  if not state.get("withdrawn",false) or state.step!=r.step:return "Letter changed. Check your log."
  state.erase("withdrawn")
 elif not Post.act(w.record,r.key,r.step,r.choice,site,w.now):return "Letter changed. Check your log."
 elif r.step==3 and previous==Post.job_key(r.key):h.store.tracked_job=""
 if not h.store.save(h.rows):
  w.record.post=before;h.store.tracked_job=previous
  if h.store.region_state.has("record"):h.store.region_state.record.post=before.duplicate(true)
  return "Could not save. Your letter is unchanged."
 return ""

static func submit(h,r:Dictionary,site:int) -> String:
 var error:=commit(h,r,site)
 if error!="":return error
 if r.letter=="resume":return "Resumed  ·  Start → Journal"
 return ["Accepted  ·  Start → Journal","Your reply was sent","Postcard kept","Filed in your album"][r.step]

static func activate(pc,r:Dictionary) -> void:
 var h=pc.ship
 if h.crew.bridge.guest:return
 var book=h.flight.avionics.world.record
 if r.letter=="inbox":
  pc.mail_back=pc.page;pc.memory[pc.LETTERS]=0;pc.select_page(pc.LETTERS);return
 if r.get("window",false):Meridian.open(pc,r);return
 if r.get("quay",false):Quay.activate(pc,r);return
 if not Post.ready(book,r.key):return
 if r.letter=="open":
  pc.reply_back=pc.page
  pc.letter_key=r.key;pc.memory[pc.REPLY]=0;pc.select_page(pc.REPLY);return
 if pc.page!=pc.REPLY or pc.letter_key!=r.key:return
 if r.letter=="journal":
  var current:Dictionary=book.post.get(r.key,{})
  if not Post.active(current) or current.step!=r.step:pc.refresh();return
  h.menu.desk_journal(Post.job_key(r.key))
 elif r.letter=="course":
  if not h.store.recall.is_empty() or (h.outside and h.visit_berth()!=h.flight.berth):return
  var state:Dictionary=book.post.get(r.key,{})
  if r.step!=0 or r.step!=state.get("step",0):pc.refresh();return
  var goal:=Post.destination(Post.story(book.post,r.key),state)
  var nav=h.flight.avionics
  pc.notice.text=nav.reply if nav.navigate_to(goal) else "Route unavailable"
 elif r.letter in ["answer","resume"]:
  var msg:=submit(h,r,pc.local_port())
  pc.index=0;pc.scroll.scroll_vertical=0;pc.refresh();pc.notice.text=msg
