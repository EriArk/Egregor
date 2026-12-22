# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An optical call is local to the pilot. Discovery belongs to their save,
## never to the shared atlas or a network room.
const FRAGMENT:=1204 # A quiet return on the far rim in atlas v2, outside the jump graph.
const TITLE:="Lumi · Pale Harbour"
const ANCHOR:=Vector3(105,146,-5410)
const MOOR:=ANCHOR+Vector3(24.32,0.,29.26)
const REGION:=1
const REACH:=420.
const LAMPS:=preload("res://addons/avatar/lumi/light_phrase.gd")
const VESSELS:=["Sundial","Tidewing","Bellflower"]
const REPLIES:=["Sundial  ·  Our chart ends where yours begins.","Tidewing  ·  We follow the returning current.","Bellflower  ·  We saw your lights across the mist."]
var time:=-1.
var reply:=0.
var announced:=false

static func entries()->Array:
 var rows:=[{"name":"Flickering beacon","kind":"signal","sector":REGION,"p":ANCHOR,"visitor":-1,"stand_off":MOOR}]
 # Camera and navigation both use Regions.contact_position. Different
 # altitudes and radii keep the visitors' circuits physically separated.
 for i in 3:
  rows.append({"name":VESSELS[i],"kind":"stranger","sector":REGION,"role":"Lumi","visitor":i,
   "p":ANCHOR+Vector3.UP*[7.,-9.,18.][i],"orbit":[Vector2(68,50),Vector2(105,85),Vector2(146,127)][i],
   "period":[66.,118.,164.][i]})
 return rows

func visible(a,id:int)->bool:
 if a.sector!=REGION:return false
 return id==a.Regions.BEACON or (a.world.lumi and time<0.)

func nearby(a)->bool:
 return a.sector==REGION and not a.world.lumi and a.enabled[2] and a.range_to(a.Regions.BEACON)<=REACH

func blocker(a)->String:
 if a.world.lumi:return "Chart fragment received"
 return departure_issue(a)

func in_range(a)->bool:
 return a.sector==REGION and a.range_to(a.Regions.BEACON)<=REACH

func departure_issue(a)->String:
 if a.f.mode!=a.f.Mode.FLYING or a.f.remote_helm or a.raid.pulling or a.incoming>0 or a.transit>0 or a.charge>0:return "Normal flight required"
 if a.route>=0 or a.f.autopilot.mark_sector>=0 or a.f.autopilot.active():return "Resume manual flight"
 if not a.enabled[2]:return "Power sensors"
 if not in_range(a):return "Approach within 420 m"
 if a.deployed:return "Stow hardpoints"
 if a.cruise:return "Exit cruise"
 return ""

func answer(a)->bool:
 var reason:=blocker(a)
 if reason!="":a.say(reason);return false
 a.world.lumi=true
 if a.save_campaign.is_valid() and not a.save_campaign.call():
  a.world.lumi=false
  a.say("Chart not saved  ·  Reply again")
  return false
 a.select(a.Regions.BEACON)
 time=0.
 a.say("Sending a reply  ·  Navigation lights")
 return true

func tick(a,dt:float)->void:
 if time>=0.:
  time+=dt
  reply=LAMPS.intensity(LAMPS.REPLY,time)
  if time>=1.42 or a.sector!=REGION:
   time=-1.;reply=0.
   if a.sector==REGION:a.say("Lumi answered  ·  Chart fragment received")
 if not announced and nearby(a) and a.f.mode==a.f.Mode.FLYING and a.transit<=0 and a.reply_time<=0 and not a.raid.pulling and a.incoming<=0:
  announced=true
  a.say("Blinking lights  ·  Flickering beacon in Contacts")

func light(a,kind:int)->float:
 if time>=0.:return reply if kind<0 else 0.
 var cycle:=fposmod(a.orbit_time,4.8)
 if kind<0:return LAMPS.intensity(LAMPS.CALL,cycle)
 return LAMPS.intensity(LAMPS.REPLY,cycle-1.42-kind*.48)
