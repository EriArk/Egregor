# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const Corolla=preload("botanical_corolla.gd")
const Activity=preload("res://scripts/activity_controls.gd")
const Shore=preload("shore_text.gd")
const Guide=preload("res://scripts/conversations/field_guide.gd")
const Paper=preload("res://scripts/world_paper.gd")

const PLANTS = ["sunbell","tideflower","starbloom"]
const NAMES = ["Sunbell","Tideflower","Starbloom"]
const COLORS = ["saffron","sea-glass","aurora"]
const SWATCHES = [Color("#dfae43"),Color("#479b91"),Color("#7966c2")]
const SHORES = ["Echo Orchard", "Table Isle or Reedwater Delta", "Cinder Garden or Glass Atoll"]
const SITES = {1:0, 3:1, 5:2, 9:1, 15:2}
const PATCH_OFFSET = Vector3(-3.1,-5.35,12.0)
const BLOOMS = 5

var home:Node
var scan_point
var plant:=-1
var active:=false
var selected:=0
var picked:Array[int]=[]
var ripe:Array[int]=[]
var day:=-1
var built_plant:=-1
var next_day_check:=0
var blossoms:Array[Node3D]=[]
var roots:=PackedVector3Array()
var stems:=Node3D.new()
var shoots:=Node3D.new()
var closeup:=preload("botanical_bloom.gd").new()
var ring:=MeshInstance3D.new()
var view:=Camera3D.new()
var guide:=Guide.new()
var help:=guide.detail
var positions:Array[String]=[]
var message:=""
var sphere:=SphereMesh.new()

static func today() -> int:
 return floori(Time.get_unix_time_from_system()/86400.0)

static func valid_samples(value:Variant, catalogue:Array=PLANTS) -> bool:
 if not value is Dictionary:return false
 for key in value:
  if key not in catalogue or not value[key] is Dictionary:return false
  var entry:Dictionary=value[key]
  if not entry.get("days") is Array or not whole_day(entry.get("last")):return false
  if not entry.get("targets",{}) is Dictionary:return false
  var previous:=-1
  for d in entry.days:
   if not whole_day(d) or d<=previous:return false
   previous=int(d)
 return true

static func whole_day(value:Variant) -> bool:
 return (value is int or value is float) and value>=0 and value<=4000000 and value==int(value)

func configure(scene:Node,layer:CanvasLayer) -> void:
 home=scene;sphere.radius=0.5;sphere.height=1;sphere.radial_segments=12;sphere.rings=6
 add_child(stems);add_child(ring);add_child(view)
 stems.add_child(shoots)
 closeup.hide();add_child(closeup)
 var cursor:=TorusMesh.new();cursor.inner_radius=0.206;cursor.outer_radius=0.218;cursor.rings=56;cursor.ring_segments=6
 ring.mesh=cursor;ring.material_override=home.art.material(Color("#fff0b0"),true);ring.hide()
 view.near=0.045;view.fov=50
 for i in BLOOMS:positions.append(str(i+1))
 guide.mount(layer,"life",Paper.SOFT)
 hide()

func set_site(site:int) -> void:
 close()
 selected=0
 plant=SITES.get(site,-1)
 visible=plant>=0
 if not visible:return
 if scan_point==null:scan_point=preload("res://scripts/scan_target.gd").attach(self,"",Vector3.UP*0.55,self)
 scan_point.key=PLANTS[plant]
 var flight=home.flight
 if site==flight.terrace_berth and flight.terraces:
  global_transform=flight.terraces.parent.global_transform.translated_local(flight.terraces.BED)
 elif site==1:
  global_transform=flight.global_transform*Transform3D(Basis(Vector3.UP,2.32),flight.BERTHS[1]+Vector3(-4.50,-5.59,10.8))
 else:
  global_transform=flight.global_transform*Transform3D(Basis(Vector3.UP,2.32),flight.BERTHS[site]+PATCH_OFFSET)
 prepare_flowers()

func oval(parent:Node3D,at:Vector3,size_m:Vector3,tint:Color) -> MeshInstance3D:
 var part:=MeshInstance3D.new();part.mesh=sphere;part.position=at;part.scale=size_m
 part.material_override=home.art.material(tint);parent.add_child(part);return part

func rebuild(bloom_day:int) -> void:
 if flower_heads.is_empty():prepare_patch()
 for i in flower_beds.size():flower_beds[i].visible=plant==i
 built_plant=plant
 for head in blossoms:head.hide()
 blossoms.clear();picked.clear();ripe.clear();day=bloom_day;selected=0
 var rng:=RandomNumberGenerator.new();rng.seed=day*7919+plant*131
 var first:=rng.randi_range(0,BLOOMS-1)
 ripe.append(first);ripe.append((first+rng.randi_range(1,BLOOMS-1))%BLOOMS)
 for i in BLOOMS:
  var opened:=i in ripe
  var head:MeshInstance3D=flower_heads[plant][int(opened)][i]
  if not head.mesh:head.mesh=_model(plant,opened,Corolla.FIELD)
  head.show()
  blossoms.append(head)


# Build the bed once. The daily harvest switches shared flower meshes without
# rebuilding every stem or reading a pilot's collection during boarding.
var flower_heads:={}
var flower_beds:Array[Node3D]=[]
func prepare_patch(staged:=false) -> void:
 if not flower_heads.is_empty():return
 # A sheltered pocket of soil, low foliage and stones anchors the tall stalks.
 for species in PLANTS.size():
  flower_heads[species]=[[],[]]
  var bed:=Node3D.new();stems.add_child(bed)
  var moss:Color=[Color("#698252"),Color("#658a79"),Color("#78677c")][species]
  oval(bed,Vector3(0,-0.07,0),Vector3(2.85,0.34,1.23),moss.darkened(0.29))
  for n in 17:
   var a:=n*2.40
   var base:=Vector3(1.18*cos(a),0.035,0.45*sin(a))
   var clump:=oval(bed,base,Vector3(0.28+0.075*cos(n),0.15+0.06*sin(n),0.21),moss.lightened(0.08*roundf(sin(a))))
   clump.rotation.y=a
   if n%3==1:oval(bed,base+Vector3(0.13,0.025,0.08),Vector3(0.16,0.11,0.13),Color("#899082"))
   for j in 3:
    var blade:=oval(bed,base+Vector3(j*0.036,0.09,0),Vector3(0.042,0.20+0.11*cos(n+j),0.025),moss.lightened(0.18))
    blade.rotation.z=0.47*cos(a+j);blade.rotation.x=0.29*sin(a)
  home.art.batch_static(bed)
  for part in bed.get_children():
   if part is GeometryInstance3D:part.layers|=closeup.BLOOM_LAYER
  flower_beds.append(bed)
  if staged:await get_tree().process_frame
 var leaf:=Color("#47735b")
 var calyx:=Corolla.new().cut_calyx()
 for i in BLOOMS:
  var stem:=Node3D.new();shoots.add_child(stem)
  var x:=(i-2)*0.49
  var base:=Vector3(x+0.075*sin(i*3.1),0.045,0.24*cos(i*2.0))
  roots.append(base)
  var top:=base+Vector3(0.07*sin(i*2.4),0.65+0.15*sin(1.7*i),0)
  home.art.beam(stem,base,top,0.019,leaf)
  for side in [-1,1]:
   var blade:=oval(stem,base.lerp(top,0.39+side*0.09)+Vector3.RIGHT*side*0.10,Vector3(0.13,0.36,0.065),leaf.lightened(0.12))
   blade.rotation.z=-side*(0.68+0.13*cos(i));blade.rotation.y=0.37*sin(i+side)
  var twig:=top.lerp(base,0.48)
  var tip:=twig+Vector3(0.17*cos(i*2),0.11,0.12)
  home.art.beam(stem,twig,tip,0.009,leaf)
  oval(stem,tip,Vector3(0.072,0.105,0.068),leaf.lightened(0.18))
  var sepal:=MeshInstance3D.new();sepal.mesh=calyx;sepal.position=top;sepal.rotation.y=-i
  sepal.material_override=home.art.material(leaf);stem.add_child(sepal)
  home.art.batch_static(stem)
  for species in PLANTS.size():
   for form in 2:
    # Leave the six shared forms unbuilt until the first visit to their shore.
    var head:=MeshInstance3D.new()
    head.position=top+Vector3.UP*.04;head.rotation.x=.70
    head.hide();shoots.add_child(head)
    flower_heads[species][form].append(head)
 for bed in flower_beds:bed.hide()

static var _models:Dictionary[Vector3i,ArrayMesh]={}

static func _model(plant_index:int,opened:bool,detail:int) -> ArrayMesh:
 var key:=Vector3i(plant_index,int(opened),detail)
 if not _models.has(key):
  _models[key]=Corolla.new().build(plant_index,SWATCHES[plant_index],opened,detail)
 return _models[key]

# Studio, field guide and pickup use the same specimen, in the caller's frame.
# Keep the previous four-argument contract for their oval factories.
static func flower_head(face:Node3D,plant_index:int,open:bool,_make_oval:Callable=Callable()) -> void:
 var head:=MeshInstance3D.new()
 head.mesh=_model(plant_index,open,Corolla.SPECIMEN)
 face.add_child(head)

func prepare_flowers() -> void:
 var current_day:=today()
 if day!=current_day or built_plant!=plant:rebuild(current_day)
 picked.clear()
 var available:=not harvested()
 for i in ripe:blossoms[i].visible=available

func harvested() -> bool:
 var patch:Dictionary=home.store.botany.get(PLANTS[plant],{})
 return int(patch.get("last",-1))==day or patch.get("days",[]).any(func(sample):return int(sample)==day)

func tick() -> void:
 if visible and not active and Time.get_ticks_msec()>=next_day_check:
  next_day_check=Time.get_ticks_msec()+1000
  if today()!=day:prepare_flowers()

var previous_mouse:=Input.MOUSE_MODE_CAPTURED

func prompt()->String:
 return Shore.t(home,"Pick %s  ·  %s dye")%[Shore.t(home,NAMES[plant],"goods"),Shore.product(home,COLORS[plant])]

func hints()->Array:
 return Shore.hints(home,[["activity_select","Select"],["activity_use","Pick"],["cancel_ship","Leave"]])

func open(authorized:=false) -> void:
 if plant<0:return
 var work=home.region_session.shore.work
 if not authorized and work.PLANT in work.reserved:
  work.request(work.PLANT);return
 prepare_flowers()
 if harvested():
  home.notify(Shore.t(home,"Picked today · Fresh blooms after midnight UTC"));return
 if not authorized and not work.request(work.PLANT):return
 previous_mouse=Input.mouse_mode;Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
 active=true;message="Pick two open flowers with pollen"
 home.walker.stationary=true;home.walker.hide()
 home.Exterior.configure_camera(view,false)
 view.position=Vector3(0,1.31,2.35);view.look_at(to_global(Vector3(0,0.41,0)));view.make_current()
 shoots.hide();closeup.display(plant,SWATCHES[plant],roots,blossoms,ripe)
 guide.show();refresh()

func close() -> void:
 if not active:return
 Input.mouse_mode=previous_mouse
 active=false;ring.hide();guide.hide()
 closeup.hide();shoots.show()
 home.walker.show();home.walker.stationary=false;home.walker.camera.make_current()
 prepare_flowers()

func refresh() -> void:
 # Leave focus on the cut stalk until the player moves it.
 ring.visible=active and blossoms[selected].visible
 var center:=blossoms[selected].position
 var normal:=center.direction_to(view.position)
 ring.position=center+closeup.heads[selected].basis.y*.065
 ring.basis=Basis.looking_at(-normal)*Basis(Vector3.RIGHT,PI*.5)
 closeup.sync_heads(blossoms)
 guide.present(Shore.t(home,NAMES[plant],"goods"),Shore.t(home,message),
  "%d / 2"%picked.size(),message not in ["Pick two open flowers with pollen","Find the other open flower"],
  positions,selected,picked[0] if not picked.is_empty() else -1,Shore.t(home,"Leave","payday"))

# Cards move the cursor only. Picking still requires an explicit action or
# a tap on the same live flower. The cut stalk keeps its place in the row.
func point_at(point:Vector2)->int:
 var item:=guide.hit(point)
 if item!=Guide.NONE or guide.get_global_rect().has_point(point):return item
 var closest:=Guide.NONE
 var distance:=get_viewport().get_visible_rect().size.y*.09
 for i in blossoms.size():
  if i in picked or not blossoms[i].visible:continue
  var center:=view.unproject_position(blossoms[i].global_position)
  var d:=center.distance_to(point)
  if d<distance:closest=BLOOMS+i;distance=d
 return closest

func focus_flower(index:int)->void:
 if index==selected:return
 selected=index
 message="Find the other open flower" if not picked.is_empty() else "Pick two open flowers with pollen"
 refresh()

func control(event:InputEvent) -> void:
 if not active:return
 if event.is_action_pressed("cancel_ship"):close();return
 var direct:=false
 if Guide.pointer(event):
  if event.device==InputEvent.DEVICE_ID_EMULATION:return
  var target:=point_at(event.position)
  var tap:=guide.tap(event,target)
  if tap==Guide.LEAVE:close();return
  if tap==Guide.NONE:
   if event is InputEventMouseMotion and guide.pressed==Guide.NONE and target>=BLOOMS:focus_flower(target-BLOOMS)
   return
  focus_flower(tap%BLOOMS)
  if tap<BLOOMS:return
  direct=true
 var move:=Activity.step(event)
 if move<0 or event.is_action_pressed("ui_left",true) or (event.is_action_pressed("rotate_left") and not Activity.primary(event)):
  guide.abort_contacts();focus_flower(posmod(selected-1,BLOOMS));return
 elif move>0 or event.is_action_pressed("ui_right",true) or (event.is_action_pressed("rotate_right") and not Activity.primary(event)):
  guide.abort_contacts();focus_flower((selected+1)%BLOOMS);return
 elif direct or Activity.primary(event):
  guide.abort_contacts()
  if selected not in ripe:message="Still a bud. Look for golden pollen."
  elif selected in picked:message="Just a stem now. That flower’s been picked."
  else:
   if picked.size()==1:
    var work=home.region_session.shore.work
    if not work.confirm(work.PLANT):close();return
    var error:String=home.keep_sample(PLANTS[plant],day)
    if error!="":message=error;refresh();return
    work.finish(work.PLANT)
    close()
    var sample:=Node3D.new()
    var head:=Node3D.new();sample.add_child(head)
    head.position.y=.15;head.scale=Vector3.ONE*.46;head.rotation.x=-.58
    flower_head(head,plant,true)
    home.art.beam(sample,Vector3.DOWN*.06,head.position,.006,Color("447d53"))
    home.walker.gesture_at(global_position,sample)
    if is_instance_valid(sample):home.art.batch_static(sample)
    home.sound.cue("growth")
    home.notify(Shore.t(home,"%s sample gathered")%Shore.t(home,NAMES[plant],"goods"));return
   home.sound.cue("swish",-11.)
   picked.append(selected);blossoms[selected].hide();message="Find the other open flower"
  refresh()
