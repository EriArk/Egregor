# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Account data lives only in this session. The published service is the sole
## piece copied to the campaign for offline journeys.
const PROJECT:="orchard-v1"
const Line=preload("public_line.gd")
const JOBS:={
 "outward":["Survey east","course",15,19,"Fly your ship from Lantern Biostation to Meridian Rift. File the outbound crossing there."],
 "inward":["Survey west","course",19,15,"Fly the return corridor from Meridian Rift to Lantern Biostation. File the crossing on arrival."],
 "steel":["Pier supports","cargo",15,15,"Supply one Steel cartridge at Lantern Biostation. The council uses it to anchor the boarding ramp."],
 "fittings":["Dock fittings","work",19,19,"Supply one Aluminium cartridge at Meridian Rift for the pressure fittings."],
 "catch":["Catch survey","scan",1,1,"Land a new fish at Echo Orchard after signing up. The shift needs a catch report. You keep the fish."],
 "galley":["Feed the shift","bag",19,19,"Supply one portion of Garlic fried rice from your inventory at Meridian Rift."],
 "gangway":["Ramp inspection","work",19,19,"Allow the engineers 90 seconds to fit the ramp at Meridian Rift, then sign off on the work."],
 "trial":["Trial crossing","ship",15,19,"Pilot a test flight from the biostation to Meridian Rift with the new boarding ramp in service."]}
var enabled:=false
var state:Dictionary={}
var due:=0
var received:=0
var action:=""
var message:=""
var read_failed:=false

func poll(feed) -> bool:
 if not enabled or not feed.ready_manifest or feed.read_required or feed.site<0:return false
 var pc=feed.ship.computer
 var watching:bool=pc.visible and pc.page==pc.WORKS
 if not state.is_empty() and state.phase=="open":return false
 var now:=Time.get_ticks_msec()
 if now<due or (not watching and not state.is_empty() and now-received<300000):return false
 send(feed,"read","")
 return true

func send(feed,op:String,key:String) -> void:
 if not enabled or not feed.account_enabled() or feed.profile!=feed.ship.profile or feed.account_id!=feed.host.dispatch_player:return
 if feed.ticket!="" or not feed.host.pending.is_empty():
  feed.ship.computer.notice.text="Dispatch is busy. Try again in a moment.";return
 action=op
 feed.ticket=feed.host.send_dispatch("corridor",{"expected_player_id":feed.account_id,"project":PROJECT,
  "action":op,"key":key,"revision":int(feed.berth.get("revision",0))})
 var pc=feed.ship.computer
 if pc.visible and pc.page==pc.WORKS:
  pc.action.disabled=true;pc.notice.text="Checking with the council…"

func receive(feed,data:Dictionary,issue:String) -> void:
 var pc=feed.ship.computer
 var now:=Time.get_ticks_msec()
 due=now+15000
 if issue=="" and (data.get("player_id")!=feed.account_id or data.get("project")!=PROJECT or data.get("phase") not in ["works","ballot","open"] or not data.has_all(["options","active","done","choice","left","winner","reason"])):
  issue="invalid_council_reply"
 read_failed=issue!=""
 if read_failed:
  message="Reconnecting to the council…" if issue in ["service_busy","backend_unavailable","dispatch_timeout","dispatch_unavailable"] else issue.replace("_"," ").capitalize()
  due=now+(3000 if pc.visible and pc.page==pc.WORKS else 60000)
  if action!="read":feed.next_poll=0;feed.read_required=true
 else:
  state=data;received=now
  message={"take":"Reserved for two hours.","withdraw":"Released to the next crew.","deliver":"Contribution recorded.","vote":"Your vote is recorded."}.get(action,"")
  if action=="deliver":feed.host.refresh_workshop()
  var w=feed.ship.flight.avionics.world
  var changed:=false
  for key in state.done:
   if key not in JOBS or state.done[key]!="you":continue
   var job:Array=JOBS[key]
   if w.record.record("linden/"+key,0,"works","contributor",PROJECT+"/"+key,job[2],job[3],1,0,
     w.now if action=="deliver" else -1,job[0]):changed=true
  if state.phase=="open" and state.winner in Line.PLANS and w.corridor!=state.winner:
   # A live ticket has priority over a new published timetable.
   # A public plan can also change a live commuter or cargo run's number.
   # Keep the current service moving until the next compatible publication.
   var held:bool=w.Ticket.route(w.record.memories)!="" and not w.record.memories.has("arrived")
   if w.passage.has("plan") or w.expedition.get("prior",{}).has("plan") or held or (w.get("trade_office") and not w.trade_office.compatible(state.winner)) or not w.Exchange.valid(w.transit.snapshot(),w.now,state.winner,w.PORTS,w.districts):
    state={};message="Finish your passage to update the timetable."
   else:
    w.corridor=state.winner
    feed.ship.sync_corridor()
    changed=true
  if changed and not feed.ship.store.save(feed.ship.rows):message="Confirmed by council · Could not save locally"
 action=""
 if pc.visible and pc.page==pc.WORKS:
  var focus:String=pc.items[pc.index].id if not pc.items.is_empty() else ""
  pc.refresh()
  var index:int=pc.items.find_custom(func(row):return row.id==focus)
  if index>=0:pc.select(index)
  pc.notice.text=message
 elif pc.visible and pc.page in [pc.PASSAGE,pc.THROUGH,pc.LOGBOOK,pc.BOARD]:
  pc.refresh()

func remaining(seconds:int) -> int:
 return maxi(0,seconds-(Time.get_ticks_msec()-received)/1000)

func mine() -> String:
 for key in state.get("active",{}):
  if state.active[key].mine:return key
 return ""
