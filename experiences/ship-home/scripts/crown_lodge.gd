# SPDX-License-Identifier: GPL-3.0-or-later
extends "crown_canopy.gd"
const Worker=preload("res://scripts/shift_worker.gd")
const Scan=preload("res://scripts/scan_target.gd")
const Resident=preload("res://scripts/atoll_resident.gd")
const HUNTS:="raven_jobs"
const FOOD:="raven_supplies"
const FIND:="raven_watch"
const Tape=preload("crown_signal/station.gd")
var recorder:Tape
const PERCH:=Plan.HALL+Vector3(3.384,0.,1.933)
var flock:Array[Node3D]=[]
var climate
var counters:={}
var staff:Array[Node3D]=[]
const RANGERS:=["Fern","Tess","Nox","Rue"]
var crew:Array[Resident]=[]
var sign_language:=""
var active:=false
var finder:=Node3D.new()
var bulbs:Array[Node3D]=[]
var tally:Label3D
var supplies:Label3D
var previous:=-1.
var last_tick:=-1
var nearest:=0
var last_count:=-1
var last_buds:=-1

func kiosk(code:int,yaw:float,action:String) -> void:
 var point:Vector3=Plan.STOPS[code][1]
 var f:=Transform3D(Basis(U,yaw),point)
 var hunt:=action==HUNTS
 pavilion(point,yaw,hunt)
 var clerk:=Worker.new()
 var counter:=f*Vector3(0,.382,-.709)
 var sign_on:=plaque(counter,yaw,3.823,"Local contracts" if hunt else "PROVISIONS",45)
 if not hunt:supplies=sign_on
 clerk.place(parent,f*Vector3(0,.272,-1.944),.612,"OldClassy_Male" if hunt else "Casual_Female",Color(DYE if hunt else TILE),staff.size()*3.14,"crown/desk/%d"%code)
 clerk.rotation.y=PI+yaw
 staff.append(clerk)
 counters[action]=f*Vector3(0,.846,-1.113)
 Scan.attach(parent,"crown-guild" if hunt else "crown-stores",f*Vector3(0,2.697,.366))

func instrument() -> void:
 var at:Vector3=Plan.STOPS[-3][1]-X*1.135
 counters[FIND]=at+U*.86
 solid(at+U*.776,Vector3(1.173,1.549,2.97))
 drum(at,.783,1.244,VINE)
 for i in 5:
  var foot:=at+Z*(i-2)*.641
  pipe(foot,foot+U*.967,.103,BARK)
  pipe(foot+U*.827,foot+U*.946,.174,GOLD)
  oval(foot+U*1.081+X*.653,Vector3.ONE*.159,SHADE)
 tally=plaque(at+U*.501+X*.872,PI*.5,3.97,"Watch tree",42)
 for s:float in [-1.,1.]:
  var pole:=at+Z*s*2.199
  pipe(pole,pole+U*4.016,.139,BARK)
  pipe(pole+U*3.804,at+U*4.184,.119,GOLD)
  pendant(pole+U*3.357+X*.217,.877,MOON)
 plaque(at+U*3.817,PI*.5,4.797,"Watch tree",55,VINE)
 fire(at+U*2.31+X*.49,5.81,"79ebb6")
 Scan.attach(parent,"crown-beacon",at+U*2.142+X*.29)
 # The scope and the individual count lamps have their own instance buffers.
 var fixed:=kit
 kit=Settlement.new();kit.body.free()
 parent.add_child(finder);finder.position=at+U*2.153
 pipe(-U*.919,Vector3.ZERO,.101,GOLD)
 for i in 2:
  var last:=X*.829
  for j in range(1,25):
   var point:=(X*.829).rotated(Z,j*TAU/24.).rotated(X,i*.885)
   pipe(last,point,.041,GOLD if i==0 else TILE);last=point
 pipe(-Z*.862,Z*.763,.261,NIGHT)
 pipe(Z*.682,Z*1.116,.334,GOLD)
 pipe(Z*1.082,Z*1.13,.266,VINE)
 box(Z*1.139,Vector3(.282,.282,.027),MOON)
 kit.flush(finder,artist,88.)
 for i in 5:
  var bulb:=Node3D.new()
  parent.add_child(bulb)
  bulb.position=at+Z*(i-2)*.641+U*1.081+X*.713
  kit.batches.clear();box(Vector3.ZERO,Vector3.ONE*.225,HOT)
  kit.flush(bulb,artist,49.);bulb.visible=false;bulbs.append(bulb)
 kit=fixed

func construct(node:Node3D,art:ShipInterior,layer:int) -> void:
 artist=art;parent.name="RavenLodge";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 parent.add_child(lamps);lamps.visible=false
 rng.seed=197401
 trail.build(parent)
 bridges();gate()
 great_tree(Plan.HALL+Vector3(-3.877,0,4.393),11.1,1.19)
 great_tree(Plan.STORES+Vector3(3.936,0,-3.849),12.65,1.239)
 great_tree(Plan.WATCH+Vector3(-3.317,0,-4.665),12.55,1.1)
 great_tree(Vector3(-64.,0.,34.),16.32,1.08)
 kiosk(-2,PI-.429,HUNTS);kiosk(-4,0.,FOOD);instrument()
 recorder=Tape.new()
 parent.add_child(recorder)
 recorder.name="FieldRecorder"
 recorder.position=Plan.WATCH-Z*3.46
 recorder.build()
 solid(recorder.position+U*.84,Vector3(1.36,1.68,.78))
 counters[Tape.ACTION]=recorder.position+U*.98+Z*.28
 Scan.attach(parent,"crown-cap",Plan.GATE+Vector3(.724,1.03,-1.927))
 lookout_details()
 bird(PERCH,-2.218);bird(Plan.WATCH+Vector3(-.561,0.,4.931),2.77)
 bird(Plan.STORES+Vector3(3.19,0.,1.014),-1.413)
 Scan.attach(parent,"crown-raven",PERCH+U*1.618)
 patrol()
 translate_lodge()
 crowns.flush(parent,true)
 kit.flush(parent,art,201.);kit.batches.clear()

static func surface(p:Vector2) -> Vector3:
 var here:=Vector3(p.x,0.,p.y)
 for lane in Plan.LANES:
  var a:=Plan.end_at(lane[0],lane[1])
  var b:=Plan.end_at(lane[1],lane[0])
  var axis:=(b-a).slide(U)
  var v:=(here-a).slide(U)
  var t:=v.dot(axis)/axis.length_squared()
  if t>0. and t<1. and (axis*t-v).length()<1.411:
   var n:=ceili(a.distance_to(b)/.62)
   var rise:=clampf((t*n-1.)/(n-2.),0.,1.)
   here.y=lerpf(a.y,b.y,rise)-2.64*rise*(1.-rise)
   return here
 for point:Vector3 in [Plan.HALL,Plan.STORES,Plan.WATCH]:
  if (point-here).slide(U).length()<=Plan.RADIUS+.31:
   here.y=point.y;break
 return here

func patrol() -> void:
 var stops:={
  Plan.HALL:[Vector2(-56.32,50.21),11.,0.,"The raven keeps watch over our contract board."],
  Plan.STORES:[Vector2(-54.62,19.45),9.,PI,"The roost and the cargo wharf share their provisions."],
  Plan.WATCH:[Vector2(-78.31,32.68),12.,-PI*.5,"The five lamps count moths. Use the lens to find a closed bloom."]}
 for i in 4:
  var path:=[]
  for j in 3:
   var lane:Array=Plan.LANES[(i+j)%3]
   var a:Vector3=lane[0];var b:Vector3=lane[1]
   path.append([Vector2(a.x,a.z),0.,0.,""])
   if j==0:
    var pause:Array=stops[a].duplicate()
    if i==3:pause[0].x-=1.244
    path.append(pause)
    path.append([Vector2(a.x,a.z),0.,0.,""])
   for end:Vector3 in [Plan.end_at(a,b),Plan.end_at(b,a)]:path.append([Vector2(end.x,end.z),0.,0.,""])
  if i%2==1:path.reverse()
  var walker:=Resident.new()
  walker.setup(parent,i,RANGERS[i],[DYE,TILE,BRASS,VINE][i],Vector2(0.,24.) if i!=3 else Vector2(17.,6.),path,false,"crown")
  walker.surface=surface;crew.append(walker)

func translate_lodge()->void:
 sign_language=Plan.WatchWords.current()
 for sign:Label3D in wayboards:
  write_sign(sign,Plan.watch_text(wayboards[sign][0]).to_upper())
 for i in crew.size():
  # Player-facing title only. Keep the route, outfit and conversation id.
  crew[i].title=Plan.watch_text(RANGERS[i])
 last_tick=-1
 last_count=-1

func duty(near:bool) -> void:
 if active==near:return
 active=near;lamps.visible=near
 for worker in staff:worker.duty(near)
 if not near:
  previous=-1.
  for i in crew.size():
   var member:=crew[i]
   member.visible=false;member.paused_at=-1.
   if member.animator:member.animator.active=false
   counters.erase("ranger/"+str(i))

func tick(home,clock:float,position:Vector3) -> void:
 var p:=parent.to_local(position)
 duty(p.distance_squared_to(Plan.HALL)<73.*73.)
 if not active:return
 if sign_language!=Plan.WatchWords.current():translate_lodge()
 for i in flock.size():
  var head:=flock[i]
  var phase:=clock*1.23+2.34*i
  head.rotation.y=float(head.get_meta("rest"))+.694*tanh(5.*cos(phase))
  head.rotation.x=.39*pow(maxf(sin(phase*1.87),.0),6)
 for worker in staff:worker.step(clock)
 for i in crew.size():
  var member:=crew[i]
  member.step(clock,climate,artist)
  var key:="ranger/"+str(i)
  if member.visible:counters[key]=member.position+U
  else:counters.erase(key)
 var garden=home.region_session.garden
 var count:int=garden.kills%garden.GOAL
 if count!=last_count or last_buds!=garden.buds or (nearest>0 and not garden.entities.has(nearest)):
  last_buds=garden.buds
  last_count=count
  for i in bulbs.size():bulbs[i].visible=i<count
  nearest=closest_bud(garden)
  write_sign(tally,Plan.watch_text("MOTHS %d/%d · CLOSED BUDS %d")%[count,garden.GOAL,garden.buds])
 var target:Vector3=garden.entities[nearest].p if nearest else Plan.STOPS[-5][1]
 var heading:=atan2(target.x-finder.position.x,target.z-finder.position.z)
 finder.rotation.y=rotate_toward(finder.rotation.y,heading,clampf(clock-previous,0.,.15)*1.839) if previous>=0. else heading
 previous=clock
 var world=home.flight.avionics.world
 if last_tick==world.now:return
 last_tick=world.now
 var site:int=home.passage_site()
 var output:int=world.districts[site].output
 var ready:=maxi(0,world.ports[str(site)].stock[output]-world.reserved_exports(site,output))
 write_sign(supplies,Plan.watch_text("PROVISIONS") if home.computer.use_shared_freight() else Plan.watch_text("PROVISIONS · %d READY")%ready)

func closest_bud(garden) -> int:
 var chosen:=0
 var best:=INF
 for id:int in garden.entities:
  var bud:Dictionary=garden.entities[id]
  if bud.kind!=2:continue
  var gap:=finder.position.distance_squared_to(bud.p)
  if gap<best:best=gap;chosen=id
 return chosen

func nearby(at:Vector3) -> String:
 var p:=parent.to_local(at)
 for key:String in counters:
  if key==Tape.ACTION and (p.z<recorder.position.z+.34 or absf(p.x-recorder.position.x)>1.36):continue
  if p.distance_to(counters[key])<(1.482 if key.begins_with("ranger/") else 1.988):return key
 return ""

func caption(action:String) -> String:
 if action==Tape.ACTION:return Tape.Words.t("approach")
 match action:
  HUNTS:return Plan.watch_text("Hunters’ guild · Contracts")
  FOOD:return Plan.watch_text("Provisions · Freight")
  FIND:return Plan.watch_text("Track nearest bud") if nearest else Plan.watch_text("Mark Fen trail")
  _:return Plan.watch_text("Talk to %s")%crew[action.get_slice("/",1).to_int()].title

func interact(home,action:String) -> void:
 if action==Tape.ACTION:
  recorder.listen(home)
  return
 if action==FIND:
  var next:=closest_bud(home.region_session.garden)
  home.echoes.tracked=next if next else -5
  home.notify(Plan.watch_text("Closed bud %02d marked on your visor.")%next if next else Plan.watch_text("No closed buds. Fen trail marked. A new bud grows for every five moths down."))
  return
 if action.begins_with("ranger/"):
  var member:=crew[action.get_slice("/",1).to_int()]
  member.speak(parent.to_local(home.walker.global_position))
  home.walker.acknowledge(parent.to_global(counters[action]))
  if member==crew[Tape.RANGER] and recorder.ranger(home,member):return
  member.chat(home,"ranger",action.get_slice("/",1).to_int())
  return
 home.walker.walking=false;home.walker.velocity=Vector3.ZERO;home.walker.attend(null)
 var pc=home.computer
 pc.open_terminal()
 pc.open_service("jobs" if action==HUNTS else ("news" if pc.visiting() else "stock"))

func bird(p:Vector3,yaw:float) -> void:
 pipe(p,p+U*1.14,.077,BARK)
 pipe(p+U*.067,p+U*.217,.207,GOLD)
 solid(p+U*.561,Vector3(.211,1.127,.211))
 var f:=Transform3D(Basis(U,yaw),p+U*1.113)
 kit.tube(f,-X*.367,X*.367,.068,BRASS)
 kit.round_part(f*Transform3D(Basis(X,-.52).scaled_local(Vector3(.186,.239,.344)),U*.348),NIGHT,true)
 for side:float in [-1.,1.]:
  kit.tube(f,X*side*.079,X*side*.079+U*.214,.024,GOLD)
  for i in 4:
   var wing:=f*Transform3D(Basis(X,-.39),Vector3(side*(.149+.012*i),.248+.035*i,-.115+i*.016))
   kit.round_part(wing.scaled_local(Vector3(.043,.043,.331)),["273059","33294c","2e4165",VINE][i],true)
  kit.part(f*Transform3D(Basis(X,-.31)*Basis(U,side*.105),Vector3(side*.055,.184,-.391)),Vector3.ZERO,Vector3(.105,.067,.452),NIGHT)
 var head:=Node3D.new()
 parent.add_child(head);flock.append(head)
 head.transform=f.translated_local(Vector3(0,.571,.147))
 head.set_meta("rest",yaw)
 var fixed:=kit;kit=Settlement.new();kit.body.free()
 oval(Vector3.ZERO,Vector3(.178,.182,.2),SHADE)
 for s:float in [-1.,1.]:
  oval(Vector3(.134*s,.034,.112),Vector3(.056,.061,.046),NIGHT)
  oval(Vector3(.143*s,.034,.127),Vector3(.041,.044,.035),GOLD)
  oval(Vector3(.148*s,.033,.145),Vector3(.028,.029,.022),NIGHT)
  oval(Vector3(.155*s,.048,.158),Vector3.ONE*.01,CREAM)
  oval(Vector3(.066*s,.132,-.091),Vector3(.054,.047,.144),NIGHT,Basis(X,.198))
 # Overlapping tapered mandibles and the hooked tip.
 oval(Vector3(0,-.023,.214),Vector3(.089,.059,.116),"526278",Basis(X,.093))
 oval(Vector3(0,-.056,.289),Vector3(.055,.037,.079),"82929c",Basis(X,.55))
 oval(Vector3(0,-.093,.336),Vector3(.022,.023,.04),GOLD,Basis(X,.92))
 oval(Vector3(0,-.083,.228),Vector3(.061,.024,.091),NIGHT,Basis(X,.03))
 kit.flush(head,artist,42.);kit=fixed
