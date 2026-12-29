# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Projection in local kilometres. Only a signal in the current region can
## be targeted. Returning from the view preserves the entire atlas camera.
const Pointer:=preload("res://scripts/menu_pointer.gd")
const Paper:=preload("res://scripts/world_paper.gd")
const NOTE:=Rect2(21,84,782,118)
const RINGS:=Rect2(573,523,231,44)
const Card:=preload("atlas_card.gd")
const Region:=preload("atlas_region_plan.gd")
const Echo:=preload("atlas_echo_mesh.gd")
const Symbols:=preload("bridge_symbols.gd")
const FAR:=91.
const NEAR:=9.8
const Lore:=preload("beacon_lore.gd")
const Landmark:=preload("lost_landmark.gd")
var story:Dictionary={}
var notice:=""
var plan:Region
var meshes:Array[MeshInstance3D]=[]
var pins:Dictionary={}
var selected:=-1
var yaw:=.12
var pitch:=.87
var centre:=Vector3.ZERO
var distance:=FAR
var goal:=FAR
var grid:MeshInstance3D
var labels:Dictionary={}

func open(c,slot:=-1) -> void:
 plan=Region.new(c.scene.catalog,c.remote)
 if plan.echoes.is_empty():return
 story=Lore.lookup(c.helm.a,plan.id)
 if not story.is_empty():Lore.reveal(plan,story,Lore.stage(c.helm.a,story))
 c.scene.field.hide()
 grid=MeshInstance3D.new()
 var disc:=PlaneMesh.new()
 disc.size=Vector2(70.,70.)
 grid.mesh=disc
 grid.layers=c.scene.LAYER
 grid.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 grid.material_override=ShaderMaterial.new()
 grid.material_override.shader=preload("res://shaders/atlas_range.gdshader")
 c.scene.add_child(grid)
 c.helm.cursor=0
 # First project the layout. Only the focused signal needs a full mesh.
 for e:Dictionary in plan.echoes:
  var node:=MeshInstance3D.new()
  node.layers=c.scene.LAYER
  node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  node.position=e.p*.001
  node.basis=Basis(Vector3.UP,e.turn)*Basis(Vector3.FORWARD,e.tilt)
  node.material_override=ShaderMaterial.new()
  if e.kind in ["knot","tear"]:
   node.material_override.shader=preload("res://shaders/atlas_anomaly.gdshader")
  else:node.material_override.shader=preload("res://shaders/atlas_echo.gdshader")
  c.scene.add_child(node)
  meshes.append(node)
 var found:bool=plan.echoes.back().kind=="memory"
 var book=c.helm.f.get_parent().store.frontier
 # Resolve only one mesh. A full address selects the preview, never the
 # expedition's course, logbook pin or remembered signal.
 if slot>=0 and slot<meshes.size()-int(found):
  choose(c,slot)
  goal=NEAR
 else:
  choose(c,meshes.size()-1 if found else book.bearing(plan.id,plan.echoes))
  if found:goal=NEAR
 update(c,0.)

func close(c) -> void:
 grid.hide();grid.queue_free()
 for model in meshes:
  model.hide()
  model.queue_free()
 meshes.clear()
 c.helm.cursor=0

func resolve(c,i:int) -> void:
 var node:=meshes[i]
 if node.mesh:return
 var e:=plan.echoes[i]
 var geo:=Landmark.new().build(e) if e.kind=="memory" else Echo.new().build(e,c.helm.f.coast)
 var ratio:=5.2/geo.get_aabb().size[geo.get_aabb().size.max_axis_index()]
 node.mesh=geo
 node.scale=Vector3.ONE*ratio
 node.position-=node.basis*geo.get_aabb().get_center()

func choose(c,i:int) -> void:
 notice=""
 if selected>=0:meshes[selected].material_override.set_shader_parameter("accent",0.)
 selected=posmod(i,meshes.size())
 resolve(c,selected)
 meshes[selected].material_override.set_shader_parameter("accent",1.)
 c.helm.cursor=0
 c.queue_redraw()

func letter(i:int) -> String:
 return "+" if plan.echoes[i].kind=="memory" else Region.LABELS[i]

func actions(c) -> Array:
 if story.is_empty():
  if c.helm.f.expedition.region==plan.id and not c.helm.f.expedition.moving():return ["Zoom","Map","Target signal"]
  return ["Zoom","Map"]
 var n:=Lore.stage(c.helm.a,story)
 if n<3:return ["Zoom","Map","Match echo"]
 if n==3 and plan.echoes[selected].kind=="memory":return ["Zoom","Map"]+story.choices
 return ["Zoom","Map"]

func action(c,index:int) -> void:
 if index==0:
  goal=FAR if goal<FAR*.68 else NEAR
 elif index==1:c.end_sounding()
 elif index==2 and story.is_empty() and actions(c).size()>2:
  var trip=c.helm.f.expedition
  trip.choose(c.helm.f,selected)
  c.helm.open("")
 elif index>=2 and index<actions(c).size():
  var n:=Lore.stage(c.helm.a,story)
  notice=Lore.record(c.helm.f,story,plan.echoes[selected].label,index-2 if n==3 else -1)
  if notice=="" and n>=2:
   c.end_sounding()
   c.start_sounding()
  c.queue_redraw()

func target(i:int) -> Vector3:return plan.echoes[i].p*.001

func rotate_by(delta:Vector2) -> void:
 yaw=wrapf(yaw+delta.x,-PI,PI)
 pitch=clampf(pitch+delta.y,-1.42,1.42)

func zoom(change:float) -> void:
 goal=clampf(goal*exp(change),NEAR,FAR)

func update(c,dt:float) -> void:
 var keys:=Input.get_vector("walk_key_left","walk_key_right","walk_key_forward","walk_key_back")
 var stick:Vector2=Vector2.ZERO if Pointer.steering() else c.helm.pilot.sticks.look_stick()
 rotate_by((keys+stick).limit_length()*dt*1.8)
 var thrust:=Input.get_axis("pilot_fire","pilot_thrust")
 if Input.is_physical_key_pressed(KEY_X):thrust=-1.
 elif Input.is_physical_key_pressed(KEY_Z):thrust=1.
 if absf(thrust)>.05:zoom(thrust*dt*1.75)
 var blend:=1.-exp(-dt*10.)
 distance=exp(lerpf(log(distance),log(goal),blend))
 var to:=target(selected)*(1.-smoothstep(NEAR,FAR,distance))
 centre=to+(centre-to).limit_length(distance*.20)*(1.-blend)
 var normal:=Vector3(sin(yaw)*cos(pitch),sin(pitch),cos(yaw)*cos(pitch))
 var look:=centre+Vector3(cos(yaw),0,-sin(yaw))*distance*.19
 c.camera.position=look+normal*distance
 c.camera.look_at(look,Vector3.UP)
 c.camera.near=.08
 c.camera.far=180.
 grid.material_override.set_shader_parameter("fade",smoothstep(36.,72.,distance))
 var loaded:=false
 for i in meshes.size():
  var node:=meshes[i]
  node.visible=i==selected or distance>35.
  if node.visible and not node.mesh and not loaded and dt>0.:
   resolve(c,i);loaded=true
 c.queue_redraw()

func tap(c,p:Vector2) -> void:
 if c.PREV.has_point(p):choose(c,selected-1);return
 if c.NEXT.has_point(p):choose(c,selected+1);return
 for i in actions(c).size():
  if c.row(i).has_point(p):action(c,i);return
 if not story.is_empty() and NOTE.has_point(p):return
 if distance>35. and RINGS.has_point(p):return
 if not c.PLOT.has_point(p):return
 for i:int in labels:
  if labels[i].has_point(p):
   if i==selected:action(c,0)
   else:choose(c,i)
   return
 var best:=34.
 var hit:=-1
 for i:int in pins:
  var d:=p.distance_to(pins[i])
  if d<best:best=d;hit=i
 if hit==selected:action(c,0)
 elif hit>=0:choose(c,hit)

# Only localise presentation. Narrative checks, generator keys and journal
# addresses keep the same canonical labels across language changes.
static func t(source:String)->String:return Card.L.t(source,"atlas-sounding")

static func caption(e:Dictionary)->String:
 if e.kind=="memory":return Card.paper(e.label)
 return Card.L.t(e.label,"frontier-relic") if e.kind=="relic" else t(e.label)

func draw(c,pad:bool,tab:String) -> void:
 var item:=plan.echoes[selected]
 var tint:Color=item.tint
 var code:String=c.scene.catalog.title(plan.id)
 Card.caption(c,Rect2(605,13,378,47),code+"   /   "+t("Signals"),Paper.HEAD,20)
 pins.clear();labels.clear()
 if distance<=35.:
  pins[selected]=c.project(target(selected))
 else:
  draw_markers(c)
  Paper.pill(c,RINGS,Paper.CREAM)
  Card.caption(c,RINGS,t("10 km per ring"),Paper.HEAD,17)
 c.side_sheet(tint)
 Card.label(c,Vector2(840,124),Card.t("Signal")+" "+letter(selected),c.INK,26,190)
 var count:=Rect2(1036,97,83,32)
 Paper.pill(c,count,Paper.SOFT)
 Card.caption(c,count,"%d / %d"%[selected+1,plan.echoes.size()],Paper.HEAD,17)
 c.contact_label(149,t("LONG-RANGE ESTIMATE"),c.DIM,16)
 c.button(c.PREV,"Prev");c.button(c.NEXT,"Next")
 c.contact_label(255,caption(item),Card.dye(tint),24)
 var details:=""
 var feature:=""
 match item.kind:
  "memory":
   details=t("Unlisted transmission")
   feature=t("Private chart overlay")
  "island":
   details=Card.L.t(Region.Biome.PALETTES[item.habitat.biome].name,"frontier")
   feature=Card.L.t(Region.League.DISTRICTS[item.district].title,"frontier-signs") if item.has("district") else t("Water span  ~%d m")%roundi(item.land.radius*Echo.Coast.SEA_RADIUS*2.)
  "station":
   details=Region.Atlas.COALITIONS[Region.Atlas.ALLEGIANCE[c.scene.catalog.zones[plan.id]]]
   feature=t("Civilian transponder")
  "relic":
   if item.style=="excavation":
    details=t("Two paths to the core")
    feature=t("Low gravity  ·  Current")
   else:
    details=t("%d levels  ·  %d lifts")%[item.decks,item.decks-1]
    feature=t("Paired walkways") if Region.Machine.Catalog.is_ark(item) else t("Spiral causeway")
  _:
   details=t("%d field strands")%item.folds
   feature=preload("frontier_fold.gd").t("Focus the beams" if item.kind=="tear" else "Combine the tones")
 c.contact_label(290,details,c.INK,19)
 c.contact_label(323,feature,c.DIM,18)
 c.button(c.row(0),"All signals" if goal<FAR*.68 else "Inspect shape",c.helm.cursor==0)
 c.button(c.row(1),"Region map",c.helm.cursor==1)
 var rows:=actions(c)
 if rows.size()<3:c.contact_label(498,t("Distortion   %d%%")%roundi(plan.strength*100.),c.DIM,17)
 if rows.size()<4:
  var access:=t("Atlas  ·  Fly-by route")
  var book=c.helm.f.get_parent().store.frontier
  var id:int=book.site(plan.id,selected)
  if item.kind=="station":
   access=book.t("Freight exchange") if book.yards.office==id and not book.yards.aboard() else book.t("Flight office")
  if item.kind in ["relic","tear","knot"]:
   access=book.t("Survey complete") if book.studies.get(id,0)==63 else book.t("Signal survey")
  if item.kind=="island":
   access=book.t("Land") if not book.sites.has(id) else book.status(id)
   if item.has("district"):access=book.t("Trade post")
   if book.yards.ready(id) or (book.yards.order==id and book.yards.aboard()):
    access=book.Yards.Lang.t("Workshop","frontier-workshop")
   elif book.yards.running(id):
    var craft:String=item.get("district",book.Yards.Survey.COLONIES[item.habitat.biome])
    access=book.Yards.title(craft)
  Paper.pill(c,Rect2(840,524,280,38),Paper.SOFT)
  Card.caption(c,Rect2(849,524,262,38),access,c.SEA,17)
 for i in range(2,rows.size()):c.button(c.row(i),rows[i],c.helm.cursor==i)
 if not story.is_empty():
  var n:=Lore.stage(c.helm.a,story)
  var line:String
  if n<3:line=Card.paper(story.clues[n-1])
  elif item.kind!="memory":line=t("Select +   %s   to hear the reply.")%Card.paper(story.site)
  else:line=Card.paper(story.find if n==3 else story.ends[n-4])
  Paper.card(c,NOTE)
  var heading:=Card.paper(story.title)+"    /    "+(t("%d of 2")%n if n<3 else Card.paper(story.site))
  Card.label(c,Vector2(42,116),heading,c.SEA,20,730 if notice=="" else 367)
  if notice!="":Card.label(c,Vector2(418,116),Card.paper(notice),Paper.ROSE,17,363,HORIZONTAL_ALIGNMENT_RIGHT)
  Paper.lines(c,Rect2(42,123,740,70),line,20,Paper.DARK)
 var hints:Array=c.orbit_hints(pad)
 hints.append(["← →",Card.t("Signal")])
 hints.append(["↑ ↓",t("Action")])
 hints.append([c.confirm_key(),t("Confirm")])
 hints.append([tab,Card.t("Places")])
 c.legend(hints)
 c.button(c.PLUS,"+");c.button(c.MINUS,"−")

func draw_markers(c) -> void:
 var taken:Array[Rect2]=[c.PLUS,c.MINUS,RINGS]
 if not story.is_empty():taken.append(NOTE)
 var empty:Array[Vector2]=[]
 var radius:=clampf(2340./distance,22.,47.)
 # Reserve all silhouettes before placing even the first text label.
 for j in plan.echoes.size():
  var i:=posmod(j+selected,plan.echoes.size())
  var anchor:=target(i)
  if c.camera.is_position_behind(anchor):continue
  var pos:Vector2=c.project(anchor)
  if not c.PLOT.has_point(pos):continue
  pins[i]=pos
  var mark:Color=plan.echoes[i].tint
  taken.append(Rect2(pos-Vector2.ONE*radius,Vector2.ONE*radius*2.))
  if absf(anchor.y)>1.:
   var foot:Vector2=c.project(Vector3(anchor.x,0.,anchor.z))
   c.draw_dashed_line(foot,pos,Color(mark,.45),1.3,4.)
   c.draw_circle(foot,2.5,mark)
  if i==selected:c.marker_ring(pos,radius,mark)
 for i:int in pins:
  var pos:Vector2=pins[i]
  var e:=plan.echoes[i]
  var text:String=letter(i)+"   "+caption(e)
  var width:=Card.font().get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x
  for slot in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
   var centre_at:Vector2=pos+slot*Vector2(radius+width*.5+14.,radius+20.)
   var box:Rect2=c.field_box(centre_at,width,17,5.)
   if not c.caption_fits(box.grow(2.),taken,empty):continue
   labels[i]=c.field_caption(centre_at,text,e.tint if i==selected else Paper.CREAM,17,5.)
   taken.append(box.grow(2.))
   break
