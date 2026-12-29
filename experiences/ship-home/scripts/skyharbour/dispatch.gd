# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## The officer, relief map and desk read one offer. Only the desk can
## send a clearance. The final berth and a recall always need confirmation.
const Book=preload("ledger.gd")
const P=Book.Lights
const Plate=preload("plate.gd")
const Branch=preload("terminal_desk.gd")
const PAGE:=5

static func t(text:String)->String:return Book.t(text)
static func addr(v,id:int)->String:return v.Log.address(id)

static func menu(v,rows:Array,contact:String,select:=-1)->void:
 rows.append(["close",v.t("Back")])
 v.open_menu(rows,contact,false)
 if select>=0 and select<rows.size()-1:v.cursor=select
 v.panel.reset()

static func line(v,h)->String:
 var stop:int=h.book(v).line(v.id)
 if stop<0:return t("No regular ferry")
 return t("Regular service to %s")%addr(v,stop)

static func guide(v,h,key:String)->void:
 v.close_menu()
 v.guide=key
 v.notify(h.label(key))

static func open(v,h,key:String)->void:
 if key=="sky_signal":
  signal_view(v,h);return
 var orders:Book=h.book(v)
 var pending:=orders.incoming(v.id)
 var rows:=[]
 var talk:=t("Choose a village. Three lights bring the ferry home.")
 if pending>=0:
  rows.append(["sky_show",t("Go to the signal desk"),v.id,"sky_signal"])
  rows.append(["sky_release",t("Recall the ferry"),v.id,pending])
  talk=t("The ferry is holding for us. The lights wait for you.")
  if h.flight.moving() and not h.flight.held:talk=t("Watch the ferry from the front window.")
  elif h.flight.phase==P.BERTH:talk=t("The hatch is open. Welcome the ferry at the desk.")
 elif orders.line(v.id)>=0:
  rows.append(["sky_show",t("Go to the signal desk"),v.id,"sky_signal"])
  if Book.stops(v.ship.store.frontier,v.id).size()>1:rows.append(["sky_list",t("Choose another village"),v.id,0])
  talk=t("The village can trade again after three minutes.")
  if orders.terminal.phase(v.id)==Book.Terminal.RUNNING:
   talk=Branch.t("Your terminal keeps supplies moving to %s.")%addr(v,orders.terminal.stop(v.id))
 else:
  rows.append(["sky_list",t("Choose a village"),v.id,0])
 Branch.entry(v,h,rows)
 if key=="sky_officer":
  rows.append(["sky_show",h.label("sky_map"),v.id,"sky_map"])
 else:rows.append(["sky_show",h.label("sky_officer"),v.id,"sky_officer"])
 rows.append(["sky_show",h.label("sky_door"),v.id,"sky_door"])
 menu(v,rows,key)
 if key=="sky_officer":
  h.room.focus(v,"officer")
  var note:=line(v,h) if pending<0 else t("Incoming from %s")%addr(v,pending)
  v.conversation.show(v,h.label(key),talk,note,h.room.speaker())
 else:h.room.focus(v,"chart")

static func routes(v,h,contact:String,page:int)->void:
 var book=v.ship.store.frontier
 var routes:=Book.stops(book,v.id)
 routes.erase(book.berths.line(v.id))
 if routes.is_empty():open(v,h,contact);return
 var first:=clampi(page*PAGE,0,floori((routes.size()-1)/float(PAGE))*PAGE)
 var rows:=[]
 for i in range(first,mini(first+PAGE,routes.size())):
  var stop:int=routes[i]
  var climate:String=h.room.loft.climate(stop)
  var origin:String=book.t(Book.Plan.Biome.PALETTES[climate].name) if climate!="" else t("Trade post")
  rows.append(["sky_call",addr(v,stop)+"    ·    "+origin,v.id,stop])
 if first+PAGE<routes.size():rows.append(["sky_list",t("Next villages"),v.id,page+1])
 if first>0:rows.append(["sky_list",t("Previous villages"),v.id,page-1])
 rows.append(["sky_back",t("Back to the watch"),v.id])
 menu(v,rows,contact)
 h.room.preview(v,h.flight)
 h.room.focus(v,"chart")

static func signal_view(v,h)->void:
 var craft:P=h.flight
 var stop:=craft.destination
 var rows:=[]
 var focus:="signal"
 var cursor:=0
 if craft.phase==P.READY:
  rows.append(["sky_list",t("Choose a village"),v.id,0])
  rows.append(["sky_show",h.label("sky_officer"),v.id,"sky_officer"])
 elif craft.phase==P.LINE:
  if Book.stops(v.ship.store.frontier,v.id).size()>1:rows.append(["sky_list",t("Choose another village"),v.id,0])
  rows.append(["sky_show",h.label("sky_door"),v.id,"sky_door"])
 elif craft.phase==P.WAIT:
  for i in 3:
   rows.append(["sky_light",t(P.LAMP_NAMES[i])+("   ✓" if craft.lamp[i]>.5 else ""),v.id,stop,i])
  cursor=craft.wanted()
  rows.append(["sky_assist",t("Let the crew guide it"),v.id,stop])
 elif craft.moving():
  rows.append(["sky_hold",t("Resume approach") if craft.held else t("Hold position"),v.id,stop])
  rows.append(["sky_skip",t("Skip to the next signal") if craft.step<3 else t("Skip to the hatch"),v.id,stop])
  focus="follow"
 elif craft.phase==P.BERTH:
  rows.append(["sky_berth",t("Welcome the ferry"),v.id,stop])
  focus="follow"
 if not craft.moving():
  if h.detail:focus="signal" if focus=="follow" else "follow"
  rows.append(["sky_watch",t("Look at the desk") if focus=="follow" else t("Watch the ferry"),v.id,stop])
 if h.book(v).incoming(v.id)>=0:rows.append(["sky_release",t("Recall the ferry"),v.id,stop])
 if craft.phase==P.LINE and rows[0][0]=="sky_list":cursor=1
 menu(v,rows,"sky_signal",cursor)
 h.room.focus(v,focus)

static func confirm(v,h,row:Array)->void:
 var copy:=row.duplicate()
 copy[1]=t("Open the line to %s")%addr(v,row[3]) if row[0]=="sky_berth" else t("Recall from %s")%addr(v,row[3])
 v.open_menu([["close",v.t("Back")],copy],v.contact,false)
 v.confirm=true
 h.assisted=false;h.error=""
 v.panel.reset()

static func clear_leg(v,h,lane:int)->bool:
 var craft:P=h.flight
 if v.contact!="sky_signal" or craft.phase!=P.WAIT or lane not in [0,1,2]:return false
 if craft.wanted()!=lane:
  h.room.song.touch("select",lane)
  h.mark_timer=1.36;h.mark_lane=lane
  h.error=t("Match the flashing light")
  return false
 var result:String=h.book(v).change(v.ship,"sky_light",v.id,craft.destination,lane)
 if result!="":
  h.error=result;h.assisted=false;h.mark_timer=0.;h.mark_lane=-1
  return false
 h.error="";h.mark_timer=0.;h.mark_lane=-1
 craft.advance_to(lane)
 h.detail=false
 signal_view(v,h)
 return true

static func choose(v,h,row:Array)->void:
 if not row.is_empty() and row[0].begins_with("sky_terminal_"):
  Branch.choose(v,h,row);return
 if row.size()<3 or row[2]!=v.id or v.ship.paused:return
 var action:String=row[0]
 if action=="sky_show":
  if row.size()!=4:return
  if row[3]==h.LIFT and h.ready(v) or h.inside() and h.Room.SPOTS.has(row[3]):guide(v,h,row[3])
  return
 if not h.inside() or v.contact not in ["sky_officer","sky_map","sky_signal"] or v.contact!=h.nearby(v):return
 if action=="sky_back":open(v,h,v.contact);return
 if row.size()<4:return
 var token:int=row[3]
 var orders:Book=h.book(v)
 var craft:P=h.flight
 if action=="sky_list":
  if orders.incoming(v.id)<0:routes(v,h,v.contact,token)
  return
 if action in ["sky_call","sky_release","sky_berth"]:
  if action!="sky_call" and not v.confirm:confirm(v,h,row);return
  var result:=orders.change(v.ship,action,v.id,token)
  if result!="":h.error=result;return
  h.error=""
  if action=="sky_berth":
   h.assisted=false
   craft.welcome()
   h.detail=true
   v.guide="sky_door"
   signal_view(v,h)
   return
  h._prepare(v)
  if action=="sky_call":
   h.room.song.touch("begin")
   if v.contact!="sky_signal":guide(v,h,"sky_signal");return
  v.guide=h.next(v)
  open(v,h,v.contact)
  return
 if token!=craft.destination or v.contact!="sky_signal":return
 match action:
  "sky_light":
   if row.size()==5:clear_leg(v,h,row[4])
  "sky_assist":
   if craft.wanted()>=0:h.assisted=clear_leg(v,h,craft.wanted())
  "sky_hold":
   if craft.hold(not craft.held):signal_view(v,h)
  "sky_skip":
   if craft.moving():
    h.assisted=false;craft.skip();h.tick(v,0.)
  "sky_watch":
   if not craft.moving():h.detail=not h.detail;signal_view(v,h)

static func hint(v,h,row:Array)->String:
 if row[0].begins_with("sky_terminal_"):return Branch.hint(v,h,row)
 if h.error!="":return h.error
 var orders:Book=h.book(v)
 var regular:=orders.line(v.id)
 var pending:=orders.incoming(v.id)
 match row[0]:
  "sky_show":return h.label(row[3]) if row[3]!=h.LIFT else t("Find the plate with three lights")
  "sky_list","sky_call":return t("One regular line per station")
  "sky_light":
   if h.flight.wanted()>=0:return t("Light the way")+"    ·    "+t(P.LAMP_NAMES[h.flight.wanted()])
  "sky_assist":return t("You decide when to open the line")
  "sky_hold","sky_skip","sky_watch":
   if pending>=0:return t("Incoming from %s")%addr(v,pending)
  "sky_berth":
   if orders.terminal.phase(v.id)==Book.Terminal.RUNNING:
    var island:=orders.terminal.stop(v.id)
    if island==regular:return Branch.t("Your terminal keeps supplies moving to %s.")%addr(v,island)
    if island==pending:return t("Replace the line to %s")%addr(v,regular)+"  ·  "+Book.Terminal.t("Barter every 120 s")
   if regular>=0:return t("Replace the line to %s")%addr(v,regular)
   return t("Ordinary barter every 180 s")
  "sky_release":
   if regular>=0:return t("Keep the line to %s")%addr(v,regular)
   return t("Return the lights to standby")
 return line(v,h)

