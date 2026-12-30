# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One landing, one team log. Only the captain advances Crown. No inventory
## transaction can be requested by the crew link.
const Bloom=preload("res://scripts/crown_bloom.gd")
const R=preload("res://scripts/egregore_regions.gd")
const Icons=preload("res://scripts/bridge_symbols.gd")
const SCAN=1
const PLANT=2
const ORE=4
const CATCH=8
const TRACK=16
var bridge
var h
var net
var site:=-1
var trip:=0
var mine:=0
var scans:=0
var found:=0
var tally:={}
var complete:=false
var latest:={}
var last_tick:=-1
var next_send:=0

func setup(owner):
 bridge=owner;h=owner.h;net=owner.net
 net.records.received.connect(receive)

func reset():
 site=-1;mine=0;scans=0;found=0;tally.clear();complete=false
 latest={};last_tick=-1;next_send=0

func start(where:int,number:int):
 reset();site=where;trip=number

func active()->bool:
 return site>=0 and h.outside and h.visit_berth()==site and not h.fold_space

func record(bit:int):
 if active():mine|=bit

func rescan()->bool:
 return active() and not (mine&SCAN) and not complete

func report()->Array:
 var input=[0]
 if active() and site==Bloom.SITE:
  var reading=h.computer.visible and h.computer.portable
  input=[2] if reading else h.region_session.garden.input(h.kit.available() and h.walker.vitals.health>0)
 return [trip,mine,input]

static func valid(v)->bool:
 return v is Array and v.size()==3 and Bloom.integers(v.slice(0,2),2) and v[0]>=0 and v[1]>=0 and v[1]<=31 and Bloom.valid_input(v[2])

func snapshot()->Array:
 return [site,trip,scans,found,int(complete)]

static func accepts(a)->bool:
 return Bloom.integers(a,5) and a[0]>=-1 and a[0]<R.BERTH_CONTACT.size() and a[1]>=0 and a[2]>=0 and a[2]<=4 and a[3]>=0 and a[3]<=31 and a[4]>=0 and a[4]<=1

func step():
 if not net.admitted or net.releasing or not net.linked:
  if site>=0:reset()
  return
 if bridge.guest:
  var a=bridge.crew.telemetry.get("field",[])
  if not a or not bridge.docked or int(a[0])!=h.flight.berth:
   if site>=0:reset()
   return
  if site!=a[0] or trip!=a[1]:start(int(a[0]),int(a[1]))
  scans=int(a[2]);found=int(a[3])
  if a[4] and not complete:finish()
  return
 if not bridge.crew.captain or not net.is_host() or not bridge.vessel()[0] or (not R.ISLANDS.has(R.BERTH_CONTACT[h.flight.berth]) and not h.flight.trails.has(h.flight.berth)):
  if site>=0:reset()
  return
 if site!=h.flight.berth and site>=0:reset()
 if site<0:
  if not bridge.ashore:return
  start(h.flight.berth,trip+1)
 tally[net.visit]=mine
 for key in net.poses:
  var body=shore_pose(key)
  if body and int(body[10][0])==trip:
   tally[key]=int(tally.get(key,0))|int(body[10][1])
 for key in tally.keys():
  if not net.members.has(key):tally.erase(key)
 scans=0;found=0
 for bits in tally.values():
  if bits&SCAN:scans+=1
  found|=bits
 if not complete and site!=Bloom.SITE and scans>0 and (scans>=2 or found>1):finish()

func finish():
 complete=true
 h.notify("Crew survey complete  ·  "+h.flight.NAMES[site])
 h.sound.cue("clear")

func shore_pose(id:String)->Array:
 var packet=net.poses.get(id,[])
 if packet.size()!=14 or packet[13].size()!=11:return []
 var p=packet[13]
 if int(p[0])!=bridge.SHORE or int(p[8])!=site:return []
 return p

func crown()->bool:
 return site==Bloom.SITE and (bridge.crew.captain or bridge.guest)

func simulate(session,dt:float):
 var garden=session.garden
 session.actor=net.visit
 if bridge.guest:
  if latest:
   if garden.restore(latest):last_tick=garden.tick
   latest={}
  garden.acknowledge(net.visit)
  return
 var poses={}
 if active():poses[net.visit]=session._pose()
 for peer in net.poses:
  var p=shore_pose(peer)
  if not p or p[10][0]!=trip:continue
  var origin:Vector3=h.flight.to_local(Vector3(p[1],p[2],p[3]))-h.flight.BERTHS[site]
  poses[peer]=[2,site,origin.x,origin.y,origin.z,p[5],int(p[6]>.1),p[10][2]]
 garden.advance(dt,poses)
 garden.acknowledge(net.visit)
 if not complete and garden.harvested>0:finish()
 var now=Time.get_ticks_msec()
 if poses.is_empty() or now<next_send:return
 next_send=now+125
 # Separate records keep flight controls and the lift live even at peak bloom.
 var frame=garden.snapshot()
 var envelope={"epoch":net.generation,"trip":trip,"bloom":frame}
 var raw=JSON.stringify(envelope).to_utf8_buffer()
 while raw.size()>8192 and frame.o.size()>1:
  frame.o.pop_front();raw=JSON.stringify(envelope).to_utf8_buffer()
 if raw.size()>8192:return
 var data=Marshalls.raw_to_base64(raw)
 for id in net.records.links:
  var link=net.records.links[id]
  if id in poses and link.connected and link.credit<2:net.records.send(id,data)

func receive(peer:String,packet:Dictionary):
 if not packet.has("bloom") or peer!=net.host or not bridge.guest or not active() or not crown():return
 if not net.admitted or net.releasing or packet.get("epoch")!=net.generation or packet.get("trip")!=trip:return
 var frame=packet.bloom
 if not frame is Dictionary or not Bloom.integers(frame.get("n"),5) or frame.n[3]<=last_tick:return
 latest=frame

func draw(hud):
 if not active():return
 var tone=Color("9ee9d3") if complete else Color("ffe2a4")
 var text="Crew survey complete" if complete else "Crew  ·  Scan a specimen"
 var glyph="assigned" if complete else "scan"
 if not complete:
  if crown():
   var g=h.region_session.garden
   text=Bloom.Lodge.watch_text("Crew · Crack open a bud") if g.buds else Bloom.Lodge.watch_text("Crew · Moths %d/%d")%[g.kills%Bloom.GOAL,Bloom.GOAL]
   glyph="focus"
  elif scans>0:
   text="Crew  ·  Gather or scan with a teammate"
   glyph="bag"
  if found>1 and not scans:text="Crew  ·  Sample secured, scan a specimen"
 var at=Vector2(hud.size.x*.5,36.)
 var width=ThemeDB.fallback_font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
 hud.label(at+Vector2(12,0),text,tone,17)
 Icons.draw(hud,glyph,at-Vector2(width*.5+7,6),19,tone)
