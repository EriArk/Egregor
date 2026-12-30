# SPDX-License-Identifier: GPL-3.0-or-later
extends "meridian_hall.gd"
const Worker=preload("res://scripts/shift_worker.gd")
const Scan=preload("res://scripts/scan_target.gd")
const Line=preload("res://scripts/public_line.gd")
const Regions=preload("res://scripts/egregore_regions.gd")
const Archivist=preload("linden_people/archivist.gd")
var archivist:Archivist
var _archive_second:=-1
var crew:Array[Node3D]=[]
var counters:Dictionary={}
var archive_stock:Label3D
var timetable:Label3D
var active:=false
var last_second:=-1

func signboard(pos:Vector3,yaw:float,w:float,caption:String,size:int,tint:=NIGHT) -> Label3D:
 var f:=Transform3D(Basis(U,yaw),pos)
 kit.part(f,Vector3.ZERO,Vector3(w,.539,.103),tint)
 for y in [-.259,.259]:kit.part(f,U*y,Vector3(w+.062,.055,.134),GOLD)
 artist.label(parent,caption,f*(Z*.057),yaw,size,Color(IVORY))
 var label:Label3D=parent.get_child(-1)
 label.visibility_range_end=56.
 return label

func reception(at:Vector3,yaw:float,w:float,tint:String,action:String) -> void:
 var f:=Transform3D(Basis(U,yaw),at)
 var clerk:=Worker.new()
 var post:int=1+int(action.get_slice("/",1)) if action.begins_with("delegation/") else (4 if action=="assembly_board" else 0)
 clerk.place(parent,f*Vector3(0,.261,-.734),w*.184,["OldClassy_Male","Casual_Female","Kimono_Female"][post%3],Color(tint),crew.size()*4.98,"meridian/desk/"+action)
 clerk.rotation.y=PI+yaw;crew.append(clerk)
 kit.part(f,Vector3(0,.119,-.695),Vector3(w,.299,.824),TEAK)
 kit.part(f,U*.377,Vector3(w,.754,.586),tint)
 kit.collision(f.translated_local(U*.401),Vector3(w,.802,.617))
 kit.part(f,U*.781,Vector3(w+.141,.106,.743),CREAM)
 for y in [.079,.685]:kit.part(f,Vector3(0,y,.301),Vector3(w,.051,.05),GOLD)
 for k in [-1,1]:
  var end:Vector3=X*(w*.5-.1)*k
  kit.part(f,end+Z*.308+U*.374,Vector3(.085,.581,.089),GOLD)
  kit.tube(f,end+U*.793,end+U*1.084,.05,JADE)
  kit.tube(f,end+U*1.06,end+U*1.211,.108,SUN)
 for i in 3:
  kit.part(f,Vector3(w*-.328,.865+i*.06,.091),Vector3(.435,.055,.315),[NIGHT,IVORY,COPPER][i])
 counters[action]=f*(U*.861)

func records() -> void:
 var f:=Transform3D(Basis.IDENTITY,Plan.RECORDS-Z*2.924)
 pergola(f,9.872,5.616,4.153,JADE)
 signboard(f*Vector3(0,3.72,2.76),0.,5.577,"SURVEY  ARCHIVES",69)
 for side in [-1,1]:
  for i in 2:
   var shelf:=f*Vector3(side*(1.148+2.209*i),0,-1.56)
   block(shelf+U*1.779,Vector3(2.194,3.59,.693),TEAK)
   for j in 5:
    var rack:=shelf+Vector3(0,.165+j*.636,.513)
    box(rack,Vector3(2.172,.077,.406),GOLD)
    for k in 8:
     var book:=rack+X*(k-3.5)*.249
     var h:=rng.randf_range(.332,.51)
     box(book+U*h*.5,Vector3(.214,h,.324),[MINT,INDIGO,TILE_RED,CREAM,JADE][rng.randi_range(0,4)])
     box(book+Vector3(0,.174,.164),Vector3(.155,.053,.019),GOLD)
 var at:=Plan.RECORDS-Z*1.08
 reception(at,0.,4.39,JADE,"archive_exchange")
 archive_stock=signboard(at+Z*.357+U*.382,0.,3.718,"ARCHIVES",42)
 Scan.attach(parent,"meridian-records",at+U*1.729-Z*.83)

const TILE_RED:="bd5542"

func embassies() -> void:
 var c:=Plan.FORUM+Z*2.436
 pergola(Transform3D(Basis.IDENTITY,c),12.2,5.875,4.212,INDIGO)
 for i:int in Plan.MISSIONS:
  var at:=c+X*(i-1)*3.58
  reception(at-Z*1.31,PI,3.27,FLAGS[i],"delegation/"+str(i))
  signboard(at-Z*2.838+U*3.698,PI,3.519,Regions.NAMES[i].to_upper(),47,FLAGS[i])
  box(at+Z*1.782+U*2.,Vector3(2.78,4.,.147),FLAGS[i])
  solid(at+Z*1.782+U*2.,Vector3(2.78,4.,.147))
  var emblem:=at+Z*1.64+U*2.539
  ring(emblem,.739,.053,GOLD,Z,24)
  for j in 3+i:
   var ray:=U.rotated(Z,TAU*j/(3+i))
   pipe(emblem+ray*.204,emblem+ray*.602,.053,IVORY)
  oval(emblem,Vector3.ONE*.157,TIDE)
 Scan.attach(parent,"meridian-flags",c+U*1.683)

func transit() -> void:
 var p:=Plan.PIER
 # The eastern edge is open for vertical take-off.
 pergola(Transform3D(Basis.IDENTITY,p-X*3.086),3.06,8.176,3.696,INDIGO)
 signboard(p+Vector3(-3.,3.263,-3.989),PI,3.704,"04   /   IRIS",56)
 var sign_at:=p+Vector3(-2.24,1.761,0)
 timetable=signboard(sign_at,PI*.5,4.796,"GLASS ATOLL",45)
 for side in [-1,1]:
  var leg:Vector3=sign_at+Z*side*2.158
  pipe(leg-U*1.741,leg+U*.332,.061,GOLD)
  garden_light(p+Vector3(1.569,0,side*4.048))
 for i in 4:
  var edge:=p+X*1.268+Z*(i-1.5)*1.937
  box(edge+U*.031,Vector3(.074,.022,1.18),TIDE)
 Scan.attach(parent,"iris-pier",sign_at)

func construct(node:Node3D,art:ShipInterior,layer:int) -> void:
 artist=art;parent.name="Meridian";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 plaza();rotunda();gardens();marquetry();overlook();records();embassies();transit();crowd();night_lights()
 reception(Plan.DESK-X*1.09,PI*.5,5.497,INDIGO,"assembly_board")
 signboard(Plan.HALL+Vector3(8.681,5.558,0),PI*.5,5.579,"MERIDIAN   COUNCIL",58)
 signboard(Plan.DESK+Vector3(-.73,.389,0),PI*.5,4.346,"CIVIC  MISSIONS",49)
 Scan.attach(parent,"meridian-hall",Plan.DESK+Vector3(-2.,1.655,0))
 Scan.attach(parent,"meridian-orrery",Plan.ORBIT+U*2.479)
 for z in [43.85,48.15]:
  var post:=Vector3(-51.,0,z)
  pipe(post,post+U*2.368,.063,GOLD)
  signboard(post+U*2.168,PI*.5,3.07,"COUNCIL   ↑" if z<46. else "PIER  04   ←",46)
  signboard(post+U*1.574,PI*.5,3.07,"ARCHIVES  →" if z<46. else "←   EMBASSIES",42,JADE)
 kit.flush(parent,art,226.);kit.batches.clear()

func _leave_archive() -> void:
 _archive_second=-1
 counters.erase(Archivist.ACTION)
 if is_instance_valid(archivist):
  archivist.hide()
  archivist.queue_free()
 archivist=null

# The permanent counter and its clerk stay in place. Only the visitor
# between the west end of the counter and the stacks follows the manifest.
func _archive_shift(world,site:int,foot:Vector3) -> void:
 var reach:=34. if archivist else 28.
 if site!=Archivist.Shift.ARCHIVE or foot.distance_squared_to(Plan.RECORDS)>reach*reach:
  if _archive_second>=0:_leave_archive()
  return
 if _archive_second!=world.now:
  var row:=Archivist.Shift.at(world,site)
  if archivist and not archivist.matches(row):_leave_archive()
  if not row.is_empty() and not archivist:
   archivist=Archivist.new()
   parent.add_child(archivist)
   archivist.dress(world,row)
   archivist.work(artist)
  _archive_second=world.now
 if archivist:
  var prior:=archivist.position
  archivist.step(world.now+world.fraction,foot)
  if prior!=archivist.position or not counters.has(Archivist.ACTION):
   counters[Archivist.ACTION]=archivist.position+U*.95

func duty(near:bool) -> void:
 if near==active:return
 active=near
 for clerk in crew:clerk.duty(near)
 if not near:
  _leave_archive()
  for i in visitors.size():
   var person:=visitors[i]
   person.visible=false;person.paused_at=-1.
   if person.animator:person.animator.active=false
   counters.erase("citizen/"+str(i))

func tick(world,site:int,clock:float,at:Vector3,shared:bool) -> void:
 var foot:=parent.to_local(at)
 duty(foot.distance_squared_to(Plan.ORBIT)<72.*72.)
 var hour:float=climate.hour(clock)
 evening.visible=hour>=17.5 or hour<6.25
 mobile.rotation.y=fposmod(clock,61.)*TAU/61.
 if not active:return
 _archive_shift(world,site,foot)
 for clerk in crew:clerk.step(clock)
 for i in visitors.size():
  var person:=visitors[i]
  person.step(clock,climate,artist)
  var key:="citizen/"+str(i)
  if person.visible:counters[key]=person.position+U*1.06
  else:counters.erase(key)
 if last_second==world.now:return
 last_second=world.now
 var counter:Dictionary=world.districts[site]
 var available:=maxi(0,world.ports[str(site)].stock[counter.output]-world.reserved_exports(site,counter.output))
 archive_stock.text="SURVEY  FILES" if shared else "SURVEY  FILES   /   %d READY"%available
 var wait:=Line.wait_at(site,world.now,Line.IRIS)
 timetable.text="GLASS ATOLL   /   "+("BOARDING" if wait==0 else "%d:%02d"%[wait/60,wait%60])

func nearby(at:Vector3) -> String:
 var p:=parent.to_local(at)
 for key:String in counters:
  if key==Archivist.ACTION:continue
  if p.distance_to(counters[key])<(1.58 if key.begins_with("citizen/") else 1.955):return key
 # Approach from the aisle, never through the shelves or across the desk.
 if archivist and p.x<Plan.RECORDS.x-2.35 and p.z>Plan.RECORDS.z-3.72 \
   and p.distance_squared_to(archivist.position)<1.6*1.6:return Archivist.ACTION
 return ""

func caption(action:String) -> String:
 if action==Archivist.ACTION:
  return Archivist.Aboard.t("Talk")+"  ·  "+Archivist.Aboard.member(archivist.title) if archivist else ""
 if action.begins_with("citizen/"):return "Talk to "+visitors[action.get_slice("/",1).to_int()].title
 match action:
  "assembly_board":return "Council · Mission board"
  "archive_exchange":return "Survey archives · Freight"
  _:return Regions.NAMES[action.get_slice("/",1).to_int()]+" · Island directory"

func interact(home,action:String) -> void:
 if action==Archivist.ACTION:
  if archivist and nearby(home.walker.global_position)==action:archivist.chat(home)
  return
 if action.begins_with("citizen/"):
  var person:=visitors[action.get_slice("/",1).to_int()]
  person.speak(parent.to_local(home.walker.global_position))
  home.walker.acknowledge(parent.to_global(counters[action]))
  person.chat(home,"citizen",action.get_slice("/",1).to_int())
  return
 home.walker.walking=false;home.walker.velocity=Vector3.ZERO;home.walker.attend(null)
 var pc=home.computer
 pc.open_terminal()
 match action:
  "assembly_board":pc.open_service("jobs")
  "archive_exchange":pc.open_service("news" if pc.visiting() else "stock")
  _:
   pc.desk_key=action
   pc.open(pc.LOCAL,0)

func directory(pc,world,region:int) -> void:
 pc.nameplate.text=Regions.NAMES[region]+"  /  Delegation"
 pc.latest_label.text="Founding islands"
 for peer:int in world.League.FOUNDERS:
  if Regions.CONTACTS[peer].sector!=region:continue
  var district:Dictionary=world.districts[peer]
  var here:bool=peer==pc.local_port()
  var details:="%d residents   ·   %s\nExports   %s\nImports   %s"%[district.people,district.title,district.product,district.imports]
  if here:details+="\nYou are here."
  elif pc.visiting():details+="\nReturn to your ship or call it here to set a course."
  var crossing:=Regions.passage(pc.ship.flight.avionics.sector,region)
  if not here and not pc.visiting():
   details+="\n"+("Local cruise" if crossing.is_empty() else "Across regions   ·   %d jumps"%crossing.size())
  pc.add_entry(Regions.CONTACTS[peer].name,district.product,details,"district" if here or pc.visiting() else "trade-link")
  pc.items.back().peer=peer
  pc.items.back().symbol="station" if here else "chart"

# Use the same character scale, clock and blended walks as Glass Atoll.
const Resident=preload("res://scripts/atoll_resident.gd")
var visitors:Array[Resident]=[]
var climate
func paving(p:Vector2) -> Vector3:
 return Vector3(p.x,Plan.height(p.x),p.y)

func crowd() -> void:
 var archives:=[Vector2(-68.16,31.),9.,PI,"The north archive sends out new survey files every minute."]
 var hall:=[Vector2(-81.3,46.),12.,-PI*.5,"Ask the registrar for work around Meridian Rift."]
 var west:=[Vector2(-72.87,46.),2.,PI*.5,"The sphere models the three founding regions."]
 var south:=[Vector2(-72.12,50.51),0.,0.,""]
 var north:=[Vector2(-72.04,41.57),0.,0.,""]
 var garden:=[Vector2(-65.47,41.42),4.,-.737,"Take the two gates by the pad down to the prism lake."]
 var forum:=[Vector2(-68.02,59.83),8.,0.,"Ask a delegation to plot a course to its islands."]
 var dock:=[Vector2(-50.04,60.28),9.,PI*.5,"The Iris ticket includes your trip back."]
 var through:=[Vector2(-51.31,45.72),0.,0.,""]
 var ramp:=[Vector2(-63.41,45.94),0.,0.,""]
 var east:=[Vector2(-64.67,50.08),0.,0.,""]
 var visitor_paths:=[
  [hall,west,north,archives,garden,north,west],
  [forum,south,west,hall,west,south],
  [dock,through,ramp,garden,archives,garden,ramp,through],
  [archives,north,west,south,forum,south,west,north],
  [hall,west,south,[Vector2(-65.22,50.34),13.,-2.38,"I come here to watch the orrery."],south,west],
  [forum,[Vector2(-67.36,50.617),6.,PI,"The fountain is fed by the old springs."],east,ramp,garden,archives,garden,ramp,east],
  [archives,garden,ramp,through,dock,through,ramp,garden],
  [hall,west,north,garden,ramp,garden,north,west]]
 for i in visitor_paths.size():
  var resident:=Resident.new()
  var shift:=Vector2(0,24) if i in [2,4,7] else Vector2(5.+i*.47,22.-i*.23)
  var walk:Array=visitor_paths[i].duplicate(true)
  # Clerks have a long counter. Queue along its width, leaving centre access.
  for mark in walk:
   if mark[0]==hall[0]:mark[0].y+={0:-1.78,1:-.731,4:.776,7:1.802}[i]
   if mark[0]==archives[0]:mark[0].x+={0:-1.55,2:-.795,3:.024,5:.78,6:1.52}[i]
   if mark[0]==forum[0]:mark[0].x+={1:-3.49,3:.153,5:3.39}[i]
   if mark[0]==dock[0]:mark[0].y+=1.24 if i==6 else -.263
  resident.setup(parent,i,["Neri","Pia","Fenn","Rui","Orla","Eli","Mara","Kai"][i],FLAGS[i%3],shift,walk,false,"meridian")
  resident.surface=paving
  visitors.append(resident)
