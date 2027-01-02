# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A field projection of the accepted order. Only the director owns proofs.
const Tales=preload("signal_tales/words.gd")
const G=preload("drift_generator.gd")
const Rescue=preload("siskin/rescue.gd")
const Words=preload("eva_words.gd")
var rescue:Rescue
const DARK=Color("182635")
const STEEL=Color("526b7b")
const SIGNAL=Color("ffe094")
const LIVE=Color("66f0cc")
var targets:Array[Dictionary]=[]
var fixtures:Array[Node3D]=[]
var step:={}
var guide:=Vector3.INF
var hint:=""
var contact:=-1
var lighting:Node3D
var last_cell:=Vector3i.MAX
var last_done:=-1

func mount(field,id:int) -> void:
 if field.zone.has("siskin"):
  rescue=Rescue.new()
  rescue.mount(field)
  return
 var f=field.home.flight
 var book=f.avionics.world.orbital
 var job:Dictionary=book.job
 if field.zone.kind=="wreck" and book.powered(id,f.avionics.world.now):energize(field)
 if job.get("target")!=id:return
 contact=id
 # Real veins are already built by the belt. No duplicate assay meshes,
 # invisible interaction discs or second route through prove().
 if job.family=="mining":return
 for i in job.steps.size():
  var spec:Dictionary=job.steps[i]
  var task:={"at":f.to_global(field.centre+spec.point),"radius":spec.radius,"title":Words.goal(spec.label),
   "contract":job.id,"step":i,"symbol":job.symbol,"family":job.family}
  if job.family=="power":task.id="relay-"+str(i)
  if job.has("message"):
   task.trace=true
   task.title=Tales.t(spec.label)
   task.reply=Tales.t(spec.reply)
   task.cue=Tales.t(Tales.CUES[spec.label])
   if job.family=="rescue" and i==0:task.family="override"
  targets.append(task)
  var root:=Node3D.new();field.add_child(root);root.position=task.at;root.basis=f.global_basis
  fixtures.append(root)
  build(root,field.home.art,task,not book.pending(i))
  root.visible=not book.pending(i) or book.actionable(i)

func energize(field) -> void:
 if lighting:return
 lighting=Node3D.new();field.add_child(lighting)
 var f=field.home.flight
 lighting.transform=Transform3D(f.global_basis,f.to_global(field.centre))
 var art=field.home.art
 var plan:Dictionary=field.zone.plan
 for cell:Vector3i in plan.rooms:
  var pos:=G.ENTRY+Vector3(cell)*G.STEP
  var next:Vector3i=plan.route[cell]-cell if cell!=Vector3i.ZERO else Vector3i.BACK
  if next.y!=0:
   for side in [-1,1]:
    for j in 3:
     art.box(lighting,pos+Vector3(side*2.56,-2.72+j*.44,0),Vector3(.135,.15,3.46),LIVE,false,true)
  else:
   var forward:=Vector3(next)
   var lateral:=forward.cross(Vector3.UP)
   var panel:=pos+forward*4.72+Vector3.UP*2.37
   var yaw:=atan2(-forward.x,-forward.z)
   art.box(lighting,panel,Vector3(2.55,.59,.34),DARK).rotation.y=yaw
   art.label(lighting,"EXIT",panel-forward*.18,yaw,83,LIVE)
   for side in [-1,1]:
    var end:Vector3=panel+lateral*side*.98-forward*.18
    art.box(lighting,end,Vector3(.34,.064,.068),LIVE,false,true).rotation.y=yaw
    for j in 3:
     var strip:Vector3=pos+forward*4.77+lateral*side*2.39+Vector3.UP*(.63-j*.33)
     art.box(lighting,strip,Vector3(.22,.126,.12),LIVE,false,true).rotation.y=yaw
 art.batch_static(lighting)

func build(root:Node3D,art,t:Dictionary,spent:bool) -> void:
 for child in root.get_children():root.remove_child(child);child.queue_free()
 var signal_color:=LIVE if spent else SIGNAL
 if t.has("trace") and not spent:
  signal_color={"override":Color("ff886b"),"rescue":Color("ff886b"),"power":SIGNAL,"recorder":Color("96e6ff"),"assay":[Color("be93ff"),Color("62cdff"),LIVE][t.step]}[t.family]
 if t.family=="assay":
  if spent:return
  var rng:=RandomNumberGenerator.new()
  rng.seed=hash(t.contract+str(t.step))
  for i in 34:
   var n:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-1.,1.),rng.randf_range(-1.,1.)).normalized()
   var r:float=t.radius
   var shard=art.cylinder(root,n*(.82*r),r*.079,r*rng.randf_range(.29,.46),Color("9377bf"),.008)
   shard.quaternion=Quaternion(Vector3.UP,n)
   var tip=art.box(root,n*(r*.965),Vector3(.046,.14,.046)*r,signal_color if t.has("trace") else Color("efabff"),false,true)
   tip.quaternion=shard.quaternion
  art.batch_static(root)
  return
 var pod:bool=t.family=="rescue"
 var width:=1.05 if pod else 1.65
 var height:=2.6 if pod else 1.12
 art.box(root,Vector3.ZERO,Vector3(width+.22,height+.19,.61),STEEL)
 art.box(root,Vector3(0,0,.3),Vector3(width,height,.18),DARK)
 for side in [-1,1]:
  art.box(root,Vector3(side*width*.47,0,.41),Vector3(.046,height*.88,.06),signal_color,false,true)
  for i in 3:
   art.box(root,Vector3((i-1)*.23,side*height*.475,.416),Vector3(.14,.042,.054),STEEL)
 if pod:
  art.box(root,Vector3(0,.5,.4),Vector3(.78,.87,.09),Color("427b86"))
  art.box(root,Vector3(0,.63,.46),Vector3(.21,.24,.05),DARK)
  art.box(root,Vector3(0,.32,.46),Vector3(.46,.24,.05),DARK)
  for wh in [Vector2(.47,.12),Vector2(.12,.47)]:
   art.box(root,Vector3(0,-.34,.45),Vector3(wh.x,wh.y,.08),LIVE,false,true)
  for i in 5:art.box(root,Vector3(0,-.71-i*.082,.4),Vector3(.64,.049,.08),STEEL)
 elif t.family=="override":
  for i in 12:
   var angle:=i*TAU/12.
   var part=art.box(root,Vector3(.37*cos(angle),.37*sin(angle),.46),Vector3(.08,.18,.12),signal_color,false,true)
   part.rotation.z=angle
  art.box(root,Vector3(0,0,.55),Vector3(.75,.11,.15),STEEL).rotation.z=PI*.5 if spent else 0.
 elif t.family=="power":
  for i in [-1,0,1]:
   var x:float=.4*i
   art.cylinder(root,Vector3(x,0,.51),.125,.71,STEEL)
   art.box(root,Vector3(x,0,.637),Vector3(.094,.48 if spent else .14,.031),signal_color,false,true)
   if spent:art.box(root,Vector3(x,-.14,.637),Vector3(.094,.29,.032),LIVE,false,true)
 else:
  for i in 14:
   art.box(root,Vector3((i-6.5)*.087,0,.418),Vector3(.048,.06+.5*absf(sin(i*1.32)),.044),signal_color,false,true)
 art.label(root,"EVAC" if pod else t.title.to_upper(),Vector3(0,height*.5+.27,.34),0,46,signal_color)
 art.batch_static(root)

func _mining(field,book,at:Vector3) -> void:
 var nearest:=INF
 var wait:=0
 var now:int=field.home.flight.avionics.world.now
 var hold=field.home.store.drift
 for site:Dictionary in field.sites:
  if site.sku!=book.job.sku or site.get("ambient",false):continue
  var rest:int=hold.wait_for(site,now)
  if rest>0:
   if wait==0 or rest<wait:wait=rest
   continue
  var distance:float=at.distance_to(site.at)-site.radius
  if distance>=nearest:continue
  nearest=distance
  step={"symbol":"ore","key":site.key}
  guide=site.at
 if not field.home.flight.avionics.world.devices.online():
  hint=book.Pay.OreWords.module_hint()
  guide=Vector3.INF
 else:
  hint=book.Pay.OreWords.progress(book.job,book.collected())
  if step.is_empty():
   if wait>0:hint+="   ·   %d:%02d"%[floori(wait/60.),wait%60]
   else:hint+="   ·   "+Tales.t("Return to %s")%field.zone.name

func update(field,at:Vector3,cell:Vector3i) -> void:
 if rescue:
  rescue.update(field,cell)
  return
 if contact<0:return
 var f=field.home.flight
 var book=f.avionics.world.orbital
 if not book.job.has("target") or book.job.target!=contact:return
 var belt:bool=field.zone.kind=="belt"
 if not belt and last_cell==cell and last_done==book.done:return
 last_cell=cell;last_done=book.done;step={};guide=Vector3.INF
 if book.ready():
  hint=Words.t("Follow the exit markers   ·   %s")%field.exit_label if field.room!="" else Words.t("Return aboard   ·   %s")%f.avionics.CATALOG[book.job.port].name
  return
 if book.job.family=="mining":
  _mining(field,book,at)
  return
 var nearest:=INF
 var left:=0
 for target in targets:
  if not book.pending(target.step):continue
  left+=1
  if not book.actionable(target.step):continue
  var distance:=at.distance_squared_to(target.at)
  if distance<nearest:nearest=distance;step=target
 if step.is_empty():return
 var spec:Dictionary=book.job.steps[step.step]
 hint="%s    %d / %d"%[step.title if step.has("trace") else Words.goal(book.job.title),targets.size()-left,targets.size()]
 guide=step.at
 if belt:return
 hint+="    ·    "+spec.room
 guide_to(field,cell,spec.cell)

func guide_to(field,cell:Vector3i,goal:Vector3i) -> void:
 var f=field.home.flight
 var plan:Dictionary=field.zone.plan
 # Every wing is reached through the central aisle. Walk up the goal's
 # exit tree when possible, otherwise go back one cell to the common path.
 if not plan.rooms.has(cell):guide=field.exit_point;return
 if cell==goal:return
 var cursor:=goal
 while cursor!=Vector3i.ZERO and plan.route[cursor]!=cell:cursor=plan.route[cursor]
 if cursor==Vector3i.ZERO:cursor=plan.route[cell]
 guide=f.to_global(field.centre+G.ENTRY+Vector3(cursor)*G.STEP)

func complete(e,action:Dictionary) -> void:
 if rescue:
  rescue.complete(e,action)
  return
 var home=e.home
 var a=home.flight.avionics
 var w=a.world
 var book=w.orbital
 var i:int=action.step
 if contact<0 or i<0 or i>=targets.size() or targets[i]!=action or e.task!=action:return
 var offset:Vector3=action.at-e.at
 if offset.length()-action.radius>e.REACH:return
 var before:Dictionary=w.snapshot()
 e.message_time=2.5
 var deed = preload("pilot_deeds/deeds.gd").watch(home,"orbit")
 if not book.prove(w,action.contract,contact,i):
  e.message=Words.t("Check free passenger seats");return
 var heading_home:bool=book.ready() and a.target==contact
 if not home.computer.save_order(book.destination() if heading_home else -1,deed):
  w.restore(before);home.store.region_state=before;e.message=Words.t("Could not save field work");return
 e.message=Words.t({"override":"Unlocked","power":"System restored","rescue":"Crew safe aboard","recorder":"Flight log copied","assay":"Crystal secured"}[action.family])
 if book.ready() and action.family=="power":
  energize(e.field);e.message=Words.t("Power restored   ·   Exit lights online")
 if action.has("reply"):
  e.message=action.reply;e.message_time=4.
  if i+1<fixtures.size():fixtures[i+1].show()
 if heading_home:a.navigate_to(book.destination())
 e.speed=Vector3.ZERO
 if action.family!="power":e.reaching=.62
 build(fixtures[i],home.art,action,true)
 e.refresh()
