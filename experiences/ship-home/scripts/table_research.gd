# SPDX-License-Identifier: GPL-3.0-or-later
extends "table_observatory.gd"
const Worker=preload("res://scripts/shift_worker.gd")
const Scan=preload("res://scripts/scan_target.gd")
const Resident=preload("res://scripts/atoll_resident.gd")
const Regions=preload("res://scripts/egregore_regions.gd")
const TINTS:=[BLUE,JADE,IRIS,DUSK]
var counters:Dictionary={}
var stock:Label3D
var keeper:=Worker.new()
var team:Array[Resident]=[]
var climate
var active:=false
var last_second:=-1
var prev_clock:=-1.
var swimmers:Array[Node3D]=[]
var fins:Array[Node3D]=[]

func sprig(p:Vector3,scale:float,blossom:bool) -> void:
 var turn:=rng.randf_range(-PI,PI)
 for j in 7:
  var b:=Basis(U,turn+2.399*j)*Basis(Z,.34+.166*j)
  oval(p+b*U*.38*scale,Vector3(.144,.462,.086)*scale,["116660","328977","69b985"][j%3],b)
 if not blossom:return
 var bud:=p+U*1.196*scale
 pipe(p,bud,.026*scale,JADE)
 for j in 7:
  var b:=Basis(U,turn+TAU*j/7.)*Basis(Z,.916)
  oval(bud+b*U*.22*scale,Vector3(.086,.288,.142)*scale,["d05885","a361bf","ee8086"][j%3],b)
 oval(bud+U*.17*scale,Vector3(.16,.246,.16)*scale,GOLD)

func planter(p:Vector3,w:float,d:float) -> void:
 block(p+U*.211,Vector3(w,.465,d),JADE)
 box(p+U*.433,Vector3(w+.076,.099,d+.076),GOLD)
 box(p+U*.498,Vector3(w-.078,.064,d-.078),TEAK)
 for i in ceili(w*d*1.1):
  var at:=p+Vector3(rng.randf_range(-.42,.42)*w,.49,rng.randf_range(-.41,.41)*d)
  sprig(at,rng.randf_range(.37,.878),i%3==0)

func lamp(p:Vector3) -> void:
 pipe(p,p+U*.47,.171,BLUE)
 pipe(p+U*.42,p+U*2.38,.059,GOLD)
 for y in [1.86,2.534]:pipe(p+U*y,p+U*(y+.075),.239,BLUE)
 box(p+U*2.219,Vector3(.287,.647,.287),HONEY)
 for i in 4:
  var offset:=X.rotated(U,TAU*i/4.+PI*.25)*.213
  pipe(p+U*1.875+offset,p+U*2.612+offset,.024,GOLD)
 oval(p+U*2.633,Vector3(.21,.137,.21),IRIS)

func glasshouse() -> void:
 var base:=Plan.LAB-Z*1.1-X*2.23
 hull(base+U*3.4,Vector3(16.,7.,11.))
 block(base-U*.242,Vector3(16.,.502,11.),"dcb686")
 # A barrel vault with open front arches and a shaded, ribbed back wall.
 for i in 7:
  var c:=base+Vector3((i-3)*2.59,2.049,0)
  for sign_z:float in [-1.,1.]:
   if i not in [0,3,5,6] and sign_z>0.:continue
   var post:=c+Z*sign_z*5.173
   pipe(post-U*2.04,post+U*.12,.157,JADE)
   solid(post-U*.954,Vector3(.32,2.22,.32))
   for y in [-1.72,-.17]:pipe(post+U*y,post+U*(y+.124),.215,GOLD)
  for j in 18:
   var a:=PI*j/18.
   var b:=PI*(j+1)/18.
   var lo:=c+Vector3(0,4.94*sin(a),5.174*cos(a))
   var hi:=c+Vector3(0,4.94*sin(b),5.174*cos(b))
   pipe(lo,hi,.121,JADE)
   if i<6:
    if j in [0,3,6,8,9,12,15,17]:pipe(lo,lo+X*2.59,.065,GOLD)
    if j in [0,1,7,8,9,10,16,17]:
     box(lo.lerp(hi,.5)+X*1.295,Vector3(2.611,.899,.085),WHITE if i%2==0 else "9ddacb",0.,-(a+b)*.5)
 block(base-Z*5.124+U*1.044,Vector3(15.761,2.1,.21),BLUE)
 for i in 6:
  var p:=base+Vector3((i-2.5)*2.58,0,-4.624)
  block(p+U*.919,Vector3(2.429,1.803,.882),TEAK)
  for j in 3:
   var shelf:=p+U*(.675+j*.567)+Z*.519
   box(shelf,Vector3(2.429,.08,.422),GOLD)
   for k in 7:
    var jar:=shelf+X*(k-3)*.312
    pipe(jar,jar+U*.409,.105,TINTS[(i+k+j)%4])
    box(jar+U*.197+Z*.094,Vector3(.137,.147,.033),WHITE)
    pipe(jar+U*.402,jar+U*.453,.122,BRASS)
 var desk:=Plan.LAB-Z*1.19
 block(desk+U*.348,Vector3(5.,.741,.706),JADE)
 box(desk+U*.78,Vector3(5.179,.103,.846),WHITE)
 for i in 2:
  var bench:=desk+X*(i*2-1)*1.7+U*.83
  box(bench+U*.064,Vector3(.582,.128,.398),BLUE)
  pipe(bench,bench+U*.67,.057,GOLD)
  pipe(bench+U*.67,bench+U*.67+Z*.259,.055,GOLD)
  pipe(bench+U*.483+Z*.18,bench+U*.822+Z*.324,.079,BLUE)
  box(bench+U*.225+Z*.121,Vector3(.394,.043,.305),IRIS)
 stock=plaque(desk+Z*.42+U*.391,0.,4.211,"FIELD SAMPLES",44)
 keeper.place(parent,desk+Vector3(0,.262,-.737),.735,"OldClassy_Male",Color(JADE),2.4,"table/research","scholar")
 keeper.rotation.y=PI
 box(desk+Vector3(0,.106,-.719),Vector3(3.7,.298,.774),TEAK)
 plaque(base+Vector3(2.23,2.692,5.339),0.,5.854,"BOTANY   /   FIELD  LAB",65,JADE)
 for s:float in [-1.,1.]:
  var hook:=base+Vector3(2.23+s*2.44,2.95,5.339)
  pipe(hook,hook+U*.524-Z*.346,.041,GOLD)
 planter(Vector3(-55.43,0.,21.206),3.816,5.131)
 planter(Vector3(-44.29,0.,23.87),2.3,5.913)
 var bloom:=Plan.FLOWER-Z*1.278
 pipe(bloom,bloom+U*.742,.726,IRIS)
 pipe(bloom+U*.61,bloom+U*.739,.805,GOLD)
 solid(bloom+U*.369,Vector3(1.411,.738,1.411))
 sprig(bloom+U*.739,1.51,true)
 plaque(bloom+Z*.761+U*.41,0.,2.46,"LANTERN ORCHID",39)
 Scan.attach(parent,"table-bloom",bloom+U*2.851)
 Scan.attach(parent,"table-slides",desk+X*1.692+U*1.458)
 counters.sample_exchange=desk+U*.788
 light_at(desk+U*2.737,"ffe4ae",6.)
 light_at(bloom+U*2.516,"efaaff",4.)

func fish(index:int) -> void:
 var fixed:=kit
 var animal:=Node3D.new()
 parent.add_child(animal);swimmers.append(animal)
 kit=Settlement.new();kit.body.free()
 var tint:String=["4086b6","9258a5","1f749e"][index]
 oval(Vector3.ZERO,Vector3(.426,.144,.58),tint)
 oval(-U*.054,Vector3(.387,.125,.518),CREAM)
 for side:float in [-1.,1.]:
  var eye:=Vector3(.185*side,.116,.283)
  oval(eye,Vector3.ONE*.062,BLUE)
  oval(eye+Z*.039+U*.032,Vector3.ONE*.021,WHITE)
 for j in 8:
  var a:=Vector3(.137*sin(j*.519),.053*j,-.397-.179*j)
  var b:=Vector3(.137*sin((j+1)*.519),.053*(j+1),-.397-.179*(j+1))
  pipe(a,b,.056-j*.005,GOLD)
 kit.flush(animal,artist,66.)
 for side:float in [-1.,1.]:
  var fin:=Node3D.new()
  animal.add_child(fin);fins.append(fin)
  fin.position=X*side*.222
  kit.batches.clear()
  for i in 8:
   var offset:=Vector3(side*i*.102,.013*i,-.041*i)
   oval(offset,Vector3(.148,.082-i*.006,.492-i*.053),tint if i<7 else GOLD)
   if i%2==0:oval(offset+U*(.081-i*.006),Vector3(.049,.021,.067),CREAM)
  kit.flush(fin,artist,66.)
 animal.scale=Vector3.ONE*(.83-index*.128)
 kit=fixed

const REEF:=Plan.TANK-Vector3(3.034,0.,0.)
func gallery() -> void:
 hull(REEF+U*2.64,Vector3(6.653,5.38,10.15))
 block(REEF+U*.254,Vector3(3.949,.523,9.724),BLUE)
 block(REEF-X*1.887+U*2.3,Vector3(.172,4.303,9.55),"19517a")
 solid(REEF+U*2.197,Vector3(3.868,4.37,9.564))
 for y in [.58,4.173,4.703]:
  box(REEF+U*y,Vector3(4.256,.156,9.991),GOLD if y<4.5 else BLUE)
 for k in 14:
  box(REEF+Vector3(-1.77,2.29,(k-6.5)*.68),Vector3(.082,3.51,.681),["226d86","287493","246386"][k%3])
 for s:float in [-1.,1.]:
  var side:=REEF+Z*s*4.738
  box(side+U*2.31,Vector3(3.96,3.862,.178),JADE)
  for j:int in [-1,1]:
   var edge:=side+X*j*1.904
   pipe(edge,edge+U*4.633,.2,BLUE)
   pipe(edge+U*.59,edge+U*4.299,.108,GOLD)
  planter(side+Z*s*.873,4.37,1.41)
 for j in 33:
  var sprout:=REEF+Vector3(rng.randf_range(-1.46,1.55),.691,rng.randf_range(-4.34,4.34))
  oval(sprout,Vector3(.467,.158,.383),["709bb5","9b878d","448c98"][j%3])
  sprig(sprout,.42+absf(sprout.z-REEF.z)*.205,false)
  if j%3==0:
   for k in 5:oval(sprout+Vector3(-.12,k*.417+.19,.17*cos(k)),Vector3.ONE*.037,"96ede4")
 for i in 3:fish(i)
 for i in 6:
  var strip:=REEF+Z*(i-2.5)*1.608+U*4.018
  box(strip,Vector3(3.97,.071,.052),AZURE)
 plaque(REEF+Vector3(2.011,4.456,0),PI*.5,9.64,"TIDAL  LIFE    /    RIBBON  RAYS",72)
 plaque(REEF+Vector3(2.03,.288,0),PI*.5,3.05,"RESEARCH",41)
 # A faint transparent pane keeps the animals readable on low graphics.
 var glass:=MeshInstance3D.new()
 var panel:=PlaneMesh.new()
 panel.size=Vector2(3.495,9.242)
 var glaze:=StandardMaterial3D.new()
 glaze.albedo_color=Color(.26,.86,.97,.158);glaze.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 panel.material=glaze;glass.mesh=panel;glass.rotation.z=-PI*.5
 glass.position=REEF+Vector3(1.964,2.384,0)
 glass.visibility_range_end=59.;parent.add_child(glass)
 Scan.attach(parent,"table-rays",REEF+Vector3(1.988,1.819,0))
 counters.ray_atlas=REEF+Vector3(1.954,1.148,0)
 light_at(REEF+U*2.772+X*.184,"8deeff",6.)

func landscape() -> void:
 for p in [Vector3(-44.42,0,33.16),Vector3(-44.42,0,41.),Vector3(-51.62,0,31.26),Vector3(-51.62,0,42.16)]:
  planter(p,2.45,5.318)
 for p in [Vector3(-57.,0.,31.),Vector3(-56.,0.,41.827),Vector3(-44.19,0.,52.31)]:
  planter(p,5.478,2.35)
 for x in [-45.74,-50.26]:
  for z in [39.46,45.72,50.28]:lamp(Vector3(x,0,z))
 for z in [33.98,38.02]:
  lamp(Vector3(-60.31,2,z))
  lamp(Vector3(-52.,0,z))
 for side:float in [-1.,1.]:
  var tower:=Plan.UPPER+Vector3(-1.53,0.,side*4.866)
  planter(tower,2.626,2.76)
  var dish:=Plan.DOME+Vector3(-5.82,0.,side*4.88)
  planter(dish,2.629,2.808)
  for k in 11:
   var mark:=Plan.UPPER+Vector3(-1.78-k*1.136,.019,side*6.491)
   box(mark,Vector3(1.076,.017,.095),GOLD)
 var pole:=Plan.POOL+Vector3(2.499,0,-2.422)
 pipe(pole-X*.142,pole-X*.142+U*2.766,.087,BLUE)
 plaque(pole+U*2.51,PI*.5,3.951,"↑   RAY GALLERY",52)
 plaque(pole+U*1.924,PI*.5,3.951,"BOTANY   /   LAB   →",52,JADE)
 plaque(pole+U*1.34,PI*.5,3.951,"OBSERVATORY   →",49,IRIS)
 light_at(Plan.CROSS+U*2.59,"ffcf8b",6.6)

func roster() -> void:
 var pier:=[Vector2(-48.,48.),0.,0.,""]
 var path:=[Vector2(-48.,36.),0.,0.,""]
 var aquarium:=[Vector2(-55.88,47.18),11.,-PI*.5,"The adult rays hunt by the basalt at the end of our fishing pier."]
 var biology:=[Vector2(-48.86,24.11),8.,PI,"The quay and this lab share their field samples."]
 var plant:=[Vector2(-53.44,26.35),16.,PI,"Try scanning the pollen cup above the orchid."]
 var scope:=[Vector2(-61.43,35.32),15.,-PI*.5,"Set a destination at the telescope and watch the roof turn."]
 var walks:=[[aquarium,pier,path,scope,path,pier],[biology,plant,biology,path,scope,path],[plant,biology,path,pier,aquarium,pier,path,biology],[scope,path,biology,path]]
 for i in walks.size():
  var route:Array=walks[i].duplicate(true)
  for stop in route:
   if stop[0]==scope[0]:stop[0].y+=i*.54
   elif stop[0]==aquarium[0]:stop[0].y+=i*.947
   elif stop[0]==biology[0]:stop[0].x+=i*.586
  var member:=Resident.new()
  member.setup(parent,i,["Ibis","Rue","Theo","Uma"][i],TINTS[i],Vector2(0.,24.) if i%2==0 else Vector2(6.,19.),route)
  member.surface=func(at:Vector2):return Vector3(at.x,Plan.height(at.x,at.y),at.y)
  team.append(member)

func construct(node:Node3D,art:ShipInterior,layer:int) -> void:
 artist=art;parent.name="ResearchGardens";node.add_child(parent)
 kit.body.collision_layer=layer;kit.body.collision_mask=0;parent.add_child(kit.body)
 parent.add_child(evening);evening.visible=false
 trail.build(parent);rng.seed=83126
 paths();bearing();glasshouse();gallery();landscape();arboretum();roster()
 counters.sky_index=Plan.SCOPE+Vector3(-1.112,1.,0)
 Scan.attach(parent,"table-lens",Plan.SCOPE+Vector3(-1.86,2.661,0))
 kit.flush(parent,art,211.);kit.batches.clear()
 swim(0.)

func duty(near:bool) -> void:
 if near==active:return
 active=near;keeper.duty(near)
 if not near:
  evening.visible=false
  prev_clock=-1.
  for i in team.size():
   var member:=team[i]
   member.visible=false;member.paused_at=-1.
   if member.animator:member.animator.active=false
   counters.erase("botanist/"+str(i))

func swim(clock:float) -> void:
 for i in swimmers.size():
  var t:=fposmod(clock*(.426+i*.037)+i*TAU/3.,TAU)
  var fish_node:=swimmers[i]
  fish_node.position=REEF+Vector3(.611*cos(t),1.622+i*.819+.17*sin(t*3.),2.781*sin(t))
  fish_node.rotation.y=atan2(-.611*sin(t),2.781*cos(t))
  for j in 2:fins[i*2+j].rotation.z=(2*j-1)*.44*sin(t*9.)

func tick(world,site:int,clock:float,target:int,at:Vector3,shared:bool) -> void:
 var p:=parent.to_local(at)
 duty(p.distance_squared_to(Plan.CROSS)<76.*76.)
 if not active:return
 var hour:float=climate.hour(clock)
 evening.visible=hour>=17.5 or hour<6.25
 keeper.step(clock)
 for i in team.size():
  var member:=team[i]
  member.step(clock,climate,artist)
  var key:="botanist/"+str(i)
  if member.visible:counters[key]=member.position+U*1.036
  else:counters.erase(key)
 if p.distance_squared_to(REEF)<42.*42.:swim(clock)
 var heading:=1.163+.19*sin(clock*.037)
 if target>=0 and target<Regions.CONTACTS.size() and target!=site and Regions.CONTACTS[target].sector==Regions.CONTACTS[site].sector:
  var offset:=Regions.contact_position(target,clock)-Regions.contact_position(site,clock)
  heading=atan2(offset.x,offset.z)
 var elapsed:=clampf(clock-prev_clock,0.,.12)
 azimuth.rotation.y=rotate_toward(azimuth.rotation.y,heading,elapsed*.61) if prev_clock>=0. else heading
 prev_clock=clock
 if last_second==world.now:return
 last_second=world.now
 var output:int=world.districts[site].output
 var ready:=maxi(0,world.ports[str(site)].stock[output]-world.reserved_exports(site,output))
 stock.text="FIELD SAMPLES" if shared else "FIELD SAMPLES   /   %d READY"%ready

func nearby(at:Vector3) -> String:
 var p:=parent.to_local(at)
 for key:String in counters:
  if p.distance_to(counters[key])<(1.52 if key.begins_with("botanist/") else 1.962):return key
 return ""

func caption(action:String) -> String:
 match action:
  "sky_index":return "Observatory · Plot course"
  "sample_exchange":return "Field samples · Freight"
  "ray_atlas":return "Research missions"
  _:return "Talk to "+team[action.get_slice("/",1).to_int()].title

func interact(home,action:String) -> void:
 if action.begins_with("botanist/"):
  var member:=team[action.get_slice("/",1).to_int()]
  member.speak(parent.to_local(home.walker.global_position))
  home.walker.acknowledge(parent.to_global(counters[action]))
  var hint:=member.activity if member.activity!="Walking" else "There are four specimens and instruments to scan here."
  home.notify(member.title+" · "+hint)
  return
 home.walker.walking=false;home.walker.velocity=Vector3.ZERO;home.walker.attend(null)
 var pc=home.computer
 pc.open_terminal()
 match action:
  "sky_index":pc.desk_key=action;pc.open(pc.LOCAL,0)
  "sample_exchange":pc.open_service("news" if pc.visiting() else "stock")
  "ray_atlas":pc.desk_key=action;pc.desk.selected=2;pc.open(pc.BOARD,0)

func directory(pc,world,site:int) -> void:
 pc.nameplate.text="Horizon observatory"
 pc.latest_label.text="Local ports  ·  "+Regions.NAMES[Regions.CONTACTS[site].sector]
 var peers:=[]
 for peer:int in Regions.PORT_CONTACT:
  if peer!=site and Regions.CONTACTS[peer].sector==Regions.CONTACTS[site].sector:peers.append(peer)
 peers.sort_custom(func(a,b):return world.distance_between(site,a)<world.distance_between(site,b))
 for peer:int in peers:
  var port:Dictionary=Regions.CONTACTS[peer]
  var distance:float=world.distance_between(site,peer)
  var info:=Regions.cruise_time(distance)+" cruise"
  if world.districts.has(peer):info+="\n"+world.districts[peer].title+"   ·   "+world.districts[peer].product
  if pc.visiting():info+="\nCall your ship here to set a course."
  pc.add_entry(port.name,Regions.range_text(distance),info,"district" if pc.visiting() else "trade-link")
  pc.items.back().peer=peer
  pc.items.back().symbol="station" if port.kind=="station" else "chart"

# Table's wind-bent violet trees frame the paths. Keep them off the ship
# approach and the old collecting spots in the inlet.
func cascade(root:Vector3,scale:float,index:int) -> void:
 var elbow:=root+Vector3(.36,2.08,.218)*scale
 var crown:=root+Vector3(-.18,3.157,.194)*scale
 pipe(root-U*.331,elbow,.224*scale,"654047")
 pipe(elbow,crown,.173*scale,"654047")
 solid(root+U*1.25,Vector3(.535,2.51,.535))
 hull(root+U*2.716*scale,Vector3(5.61,5.534,5.61)*scale)
 for j in 7:
  var rot:=Basis(U,j*2.399+index)
  var reach:=2.118-j*.251
  var anchor:=crown+rot*Vector3(reach,.206*j,0)*scale
  var joint:=crown+rot*Vector3(.6*reach,.215*j+.067,0)*scale
  pipe(elbow,joint,.123*scale,TEAK)
  pipe(joint,anchor,.084*scale,"794345")
  var colors:=["463d87","714da9","8d60bc","ad76c2","d784ba","ec9db7","ffc5c2"]
  oval(anchor,Vector3(1.235,.858,1.443)*scale,colors[j],rot)
  for k in 3:
   var tip:=anchor+rot*Vector3(.769,.245,(k-1)*.813)*scale
   oval(tip,Vector3(.643,.545,.658)*scale,colors[mini(6,j+1)])
   var length:=rng.randf_range(.642,1.614)*scale
   var bud:=tip-U*length
   if k==1:
    pipe(tip,bud,.018,GOLD)
    oval(bud,Vector3(.109,.213,.109),GOLD)
    box(bud,.151*Vector3.ONE,HONEY)
   else:
    oval(tip.lerp(bud,.65),Vector3(.155,length*.574,.175),colors[j],rot*Basis(Z,.17))
 for i in 6:
  var dir:=X.rotated(U,i*2.399)
  oval(root+dir*scale*.747,Vector3(.942,.59,.916)*scale,["1a6a61","398b63","4ea076"][i%3])

func arboretum() -> void:
 var trees:=[[-68,22,1.64],[-62,26,1.328],[-62,16,1.477],[-43,14.7,1.188],[-40.4,19,1.227],
  [-72,49,1.757],[-65,51,1.372],[-54,53.5,1.127],[-75,26,1.559],[-41.076,36.686,1.077]]
 for i in trees.size():
  var tree:Array=trees[i]
  cascade(Vector3(tree[0],0,tree[1]),tree[2],i)
 for j in 88:
  var centre:=Vector3(-73.+rng.randf()*30.,.017,14.78+rng.randf()*39.)
  if centre.x> -51. or absf(centre.z-36.)<2.6 or absf(centre.z-48.)<2.78:continue
  if centre.x< -59. and centre.z>28.:continue
  if centre.z>29. and centre.z<44.:continue
  if centre.x> -59. and centre.z<29.:continue
  oval(centre,Vector3(rng.randf_range(.698,1.576),.327,.946),"447e65")
  sprig(centre+U*.21,rng.randf_range(.514,1.174),true)
 # Daylight louvers over the reef and a pair of filter drums.
 for j in 17:
  var rib:=REEF+Vector3(0,4.862,(j-8)*.589)
  box(rib,Vector3(3.79,.147,.511),JADE,0.,-.195)
 for s:float in [-1.,1.]:
  var filter:=REEF+Vector3(-2.623,0,s*2.8)
  drum(filter,.68,3.488,JADE);solid(filter+U*1.74,Vector3(1.36,3.5,1.36))
  pipe(filter+U*3.48,filter+U*4.086,.11,GOLD)
  pipe(filter+U*4.06,filter+U*4.06+X*.897,.11,GOLD)
  var cable:=REEF+U*4.45+Z*s*4.907
  pipe(cable-X*1.973,cable+X*2.03,.132,BLUE)
 for i in 6:
  # Hanging pots and lights hung from the glasshouse crown.
  var hook:=Plan.LAB+Vector3((i-3.36)*2.59,6.906,-1.1)
  if i in [3,4]:continue
  var drop:=hook-U*(2.87+.433*(i%2))
  pipe(hook,drop,.024,GOLD)
  for s in 3:
   var joint:=drop+X.rotated(U,s*TAU/3.)*.351
   pipe(joint,drop+U*.88,.019,BRASS)
   oval(joint-U*.321,Vector3(.13,.679,.126),JADE)
  oval(drop,Vector3(.413,.364,.413),IRIS)
  sprig(drop+U*.263,.783,true)
  box(drop-U*.355,Vector3(.215,.214,.215),HONEY)
