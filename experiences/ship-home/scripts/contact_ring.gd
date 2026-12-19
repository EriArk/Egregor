# SPDX-License-Identifier: GPL-3.0-or-later
extends Control
## A tap changes the selected contact. A hold always acts on the contact
## that was displayed at press time, including when other contacts vanish.
const Ring=preload("action_ring.gd")
const HOLD:=.28
var ship
var elapsed:=-1.
var device:=-1
var selected:=-1
var subject:=-1
var sector:=-1
var leg:=-1
var kite:=false
var rows:Array=[]
var wait_stick:=false
var dial:=Ring.new()
var wait_left:=false

func _ready():
 set_anchors_and_offsets_preset(PRESET_FULL_RECT)
 mouse_filter=MOUSE_FILTER_IGNORE
 hide()

func reset():
 elapsed=-1.;selected=-1;device=-1
 if visible:
  wait_stick=dial.source==1
  wait_left=dial.source==0
  ship.walker.require_neutral=true
  hide()

func allowed()->bool:
 if not ship.cabin_ready or ship.paused or ship.suspended_for_focus or ship.computer.visible or ship.dock.visible or ship.transit_locked:return false
 if ship.fighter.active:return not ship.fighter.returning and not ship.fighter.crew_remote
 var f=ship.flight
 return ship.walker.seated and not f.expedition.away() and not f.remote_helm and ship.instruments.page=="" and f.mode==f.Mode.FLYING and f.avionics.transit<=0 and not f.avionics.raid.pulling

func cycle():
 var a=ship.flight.avionics
 var contacts:Array=a.contacts()
 if contacts.is_empty():return
 var current:int=ship.fighter.contact if kite else a.target
 var id:int=contacts[(contacts.find(current)+1)%contacts.size()]
 a.select(id)
 if kite:
  ship.fighter.marked=id;ship.fighter.contact=id;ship.fighter.report=a.CATALOG[id].name;ship.fighter.report_time=2.
 else:
  if id==a.hostile_id and a.blocker("lock")=="" and a.lock_id!=id:a.acquire()
  else:a.say(a.CATALOG[id].name)

func route(event:InputEvent)->bool:
 if elapsed<0 and not event is InputEventJoypadButton:return false
 if elapsed>=0 and not allowed():reset()
 if not event is InputEventJoypadButton:
  return visible and not event.is_action("pause_ship")
 var key:int=ship.desktop_input.logical(3,event.button_index) if ship.desktop_input else event.button_index
 if elapsed>=0:
  if event.device!=device:return true
  if key==JOY_BUTTON_START:
   reset();return false
  if key!=JOY_BUTTON_X:
   if event.pressed:
    var was_open:=visible
    reset()
    return was_open
   return visible
  if event.pressed:return true
  var tap:=not visible
  var choice:Dictionary=rows[selected] if selected>=0 else {}
  reset()
  if tap:cycle()
  elif not choice.is_empty():execute(choice)
  return true
 if key!=JOY_BUTTON_X or not event.pressed or ship.modifier or not allowed():return false
 var a=ship.flight.avionics
 kite=ship.fighter.active
 subject=ship.fighter.contact if kite and ship.fighter.contact>=0 else a.target
 sector=a.sector;leg=a.route
 device=event.device;elapsed=0.;selected=-1
 dial.begin(left_axis(),ship.walker.sticks.look_stick())
 return true

func option(id:String,label:String,icon:String,reason:=""):
 rows.append({"id":id,"label":label,"icon":icon,"reason":reason})

func options():
 rows.clear()
 var f=ship.flight
 var a=f.avionics
 var item:Dictionary=a.CATALOG[subject]
 if kite:
  option("mark","Identify","radar")
  option("group","Pulse" if ship.fighter.lance else "Lance","charge")
  option("recall","Return","ship")
  if f.mode==f.Mode.FLYING:option("follow","Hold carrier" if ship.fighter.follow else "Follow","auto")
  return
 option("cruise","Exit cruise" if a.cruise else "Cruise","cruise",a.blocker("cruise"))
 if f.autopilot.active():option("stop","Stop auto","manual")
 elif item.has("site") or item.has("drift") or item.has("stand_off"):option("pilot","Autopilot","auto")
 if a.route>=0:option("jump","Cancel jump" if a.charge>0 else "Jump","jump",a.blocker("jump"))
 else:option("chart","Plot route","chart")
 if item.kind=="hostile":
  option("lock","Unlock" if a.lock_id==subject else "Lock","focus",a.blocker("lock"))
  option("arms","Stow" if a.deployed else "Deploy","charge",a.blocker("arms"))
 else:
  var label:="Request pad" if item.kind=="station" and a.permit!=subject else "Hail"
  if item.kind=="fauna":label="Listen"
  if item.kind in ["island","relic"]:label="Site info"
  if subject==a.Regions.BEACON:label="Fragment" if a.world.lumi else "Reply"
  option("hail",label,"radio",a.blocker("hail"))
  if item.kind=="fauna":option("scan","Scan","scan",a.blocker("scan_contact"))
  var intent:String=f.guidance.contact_intent(f)
  if intent in ["inspect_case","answer_caller","crew","cat","return","rescue"]:
   option("context/"+intent,f.guidance.LABELS[intent],"sos" if intent in ["crew","rescue"] else "scan",f.guidance.reason(f,intent))
 option("details","Contact","list")

func valid_contact()->bool:
 var a=ship.flight.avionics
 return kite==ship.fighter.active and sector==a.sector and subject in a.contacts() and (a.target==subject if not kite else ship.fighter.contact in [-1,subject])

func execute(choice:Dictionary):
 var f=ship.flight
 var a=f.avionics
 if not allowed() or not valid_contact():return
 options()
 # A changed cruise, lock, or jump state must never invert an action on release.
 var i:=rows.find_custom(func(row):return row.id==choice.id and row.label==choice.label)
 if i<0 or (choice.id=="jump" and a.route!=leg):a.say("Flight changed");return
 if rows[i].reason!="":a.say(rows[i].reason);return
 match choice.id:
  "cruise":a.toggle_cruise()
  "jump":a.jump()
  "pilot":f.autopilot.engage(f,subject)
  "stop":f.autopilot.manual(f)
  "chart":ship.instruments.open("Chart")
  "hail":a.hail()
  "scan":a.scan_contact()
  _ when choice.id.begins_with("context/"):f.guidance.operate(f)
  "lock":a.acquire()
  "arms":a.hardpoints()
  "details":ship.instruments.open("Contact")
  "mark":ship.fighter.identify(subject)
  "recall":ship.fighter.returning=true
  "follow":ship.fighter.follow=not ship.fighter.follow
  "group":ship.fighter.lance=not ship.fighter.lance

func left_axis()->Vector2:
 return ship.walker.sticks.read("pilot_left","pilot_right","pilot_up","pilot_down",false)

func _physics_process(dt:float):
 if elapsed<0 and not wait_stick and not wait_left:return
 var left:=left_axis()
 if wait_left and left.length()<.2:wait_left=false
 var axis:Vector2=ship.walker.sticks.look_stick()
 if wait_stick and axis.length()<.2:wait_stick=false
 if elapsed<0:return
 if not allowed() or kite!=ship.fighter.active:reset();return
 elapsed+=dt
 if elapsed<HOLD:return
 if not valid_contact():reset();ship.flight.avionics.say("Contact lost");return
 if not visible:
  options();show()
 selected=Ring.sector(dial.aim(left,axis),rows.size(),selected)
 queue_redraw()

func _draw():
 if not visible or subject<0:return
 var a=ship.flight.avionics
 var distance:float=ship.fighter.bearing(subject).length() if kite else a.range_to(subject)
 Ring.paint(self,rows,selected,a.CATALOG[subject].name,a.Regions.range_text(distance))
