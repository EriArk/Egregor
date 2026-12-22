# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## One presenter for the returning current in the harbour and the wild.
## The same three genomes leave the ring and arrive on an island branch.
const Tide=preload("res://addons/avatar/fauna/migration.gd")
const Gene=preload("res://addons/avatar/fauna/genome.gd")
const Animal=preload("res://addons/avatar/fauna/animal.gd")
const Marker=preload("scan_target.gd")
const Species=preload("field_species.gd")
const UP:=Vector3.UP
const HOME:="pale-harbour/current"
const TASKS:={"kite":"Sowing","orb":"Drawing dew","spore":"Spreading spores","bell":"Tending young"}
const COLOURS:={"kite":Color("97ffbd"),"orb":Color("80dfff"),"spore":Color("ffc983"),"bell":Color("ff97db")}
var members:Array[Animal]=[]
var family:=-1
var mist:MultiMeshInstance3D
var colour:Color
var nearby:=Vector3.INF

static func migrant(which:int,i:int)->Animal:
 var key:String=Species.ARRIVALS[which]
 var spec:=Species.specimen(key,"seeds")
 var genes:=Gene.create(spec,HOME,i)
 genes.body.growth*=[1.41,1.13,.79][i]
 var body:=Animal.new()
 body.configure(genes,null)
 body.ground.hide()
 body.set_meta("aim",Marker.attach(body,key,body.focus_point()))
 return body

func clear()->void:
 if family<0:return
 for body in members:body.free()
 members.clear()
 mist.free();mist=null;family=-1

func summon(which:int,layer:=1)->void:
 if family==which:return
 clear()
 family=which
 colour=COLOURS[Tide.RIGS[family]]
 for i in 3:
  var body:=migrant(family,i)
  add_child(body)
  for mesh in body.find_children("*","GeometryInstance3D",true,false):mesh.layers=layer
  members.append(body)
 # One draw for all the drifting seeds. No full-screen particles.
 var point:=SphereMesh.new()
 point.radius=1.;point.height=2.;point.radial_segments=6;point.rings=3
 var mat:=StandardMaterial3D.new()
 mat.albedo_color=colour;mat.emission_enabled=true;mat.emission=colour
 mat.emission_energy_multiplier=2.;mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
 point.material=mat
 var seeds:=MultiMesh.new()
 seeds.transform_format=MultiMesh.TRANSFORM_3D;seeds.mesh=point;seeds.instance_count=36
 mist=MultiMeshInstance3D.new()
 mist.layers=layer;mist.multimesh=seeds
 mist.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 add_child(mist)

func dance(dt:float,centre:Vector3,time:float,forward:Vector3,perch:float,fade:float,missing:bool)->void:
 var side:=forward.cross(UP).normalized()
 for i in members.size():
  var body:=members[i]
  body.visible=i!=2 or not missing
  var angle:=time*.68+i*TAU/3.
  var trail:=side*(1. if i==1 else -1.)*(.71 if i else .0)-forward*i*.75
  var orbit:=side*(.94*sin(angle))+forward*(.79*cos(angle))
  var heading:=forward.lerp(side*cos(angle)-forward*sin(angle),perch)
  var point:=centre+trail.lerp(orbit,perch)+UP*(.24*sin(time*1.62+i*1.7)+i*.13)
  var moved:=point.distance_to(body.position)
  body.position=point;body.scale=Vector3.ONE*maxf(.005,fade)
  if heading.length_squared()>.01:
   var yaw:=atan2(heading.x,heading.z)
   body.rotation.y=yaw if moved>3. else rotate_toward(body.rotation.y,yaw,dt*3.6)
  body.behavior=TASKS[body.genes.rig] if perch>.5 else "Migrating"
  body.animate(dt,minf(moved,dt*3.4))
  var marker=body.get_meta("aim")
  marker.position=body.focus_point()
  for j in 12:
   var x:=fposmod(time*.56+j/12.,1.)
   var curl:=j*2.4+time*.85+i
   var offset:=Vector3(cos(curl),sin(curl),sin(curl*1.7))*(.11+.32*x)
   offset-=body.basis.z*x*(1.7-perch)
   offset.y-=x*x*perch*.55
   var r:float=(.012+.014*sin(PI*x))*fade if body.visible else .0
   var seed:Vector3=body.position+body.basis*marker.position+offset*fade
   mist.multimesh.set_instance_transform(12*i+j,Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*r),seed))

func harbour(dt:float,clock:float,layer:int)->void:
 # Family flocks gather by the flowers, then thread the four hoops.
 # A short empty stretch separates the last animal from the next arrival.
 var t:=fposmod(clock,Tide.PERIOD)
 if t>=19. and t<46.:clear();return
 var next:=t>=46.
 var which:=Tide.departure(clock+(Tide.PERIOD if next else 0))
 summon(which,layer)
 var sign_x:=1. if which%2 else -1.
 var nest:=Vector3(3.57*sign_x,1.36,-2.)
 var at:=nest
 var pulse:=1.
 var hover:=1.
 var direction:=Vector3.FORWARD
 if next:
  at+=Vector3(1.,.69,2.)*(1.-smoothstep(46.,58.,t))
  pulse=smoothstep(46.,48.,t)
 else:
  var u:=smoothstep(0.,19.,t)
  at=nest.lerp(Vector3(0.,10.,-57.),u)+UP*2.1*sin(u*PI)
  hover=1.-smoothstep(0.,4.,t);pulse=1.-smoothstep(15.,19.,t)
 dance(dt,at,clock,direction,hover,pulse,false)

func island(dt:float,land,visitor:Vector3)->void:
 var map=land.model
 var flow:Tide=map.migration
 nearby=Vector3.INF
 if not flow.airborne():clear();return
 var a:Vector3=map.points[flow.first]
 var b:Vector3=map.points[flow.second]
 var t:float=flow.phase()*4.+map.since
 var crossing:=smoothstep(36.,52.,t)
 var entering:=1.-smoothstep(.0,12.,t)
 var leaving:=smoothstep(76.,88.,t)
 var bearing:Vector3=b-a;bearing.y=0.;bearing=bearing.normalized()
 var p:=a.lerp(b,crossing)+bearing*(leaving-entering)*12.
 # Arch over the treeline while crossing between generated clearings.
 var altitude:=13.*(entering+leaving)+7.*sin(crossing*PI)
 p.y+=altitude+.34
 var distance:=p.distance_squared_to(visitor)
 nearby=p+UP*.84
 if distance>pow(64. if members.is_empty() else 74.,2.):clear();return
 summon(flow.family())
 var hover:float=(smoothstep(9.,13.,t)-smoothstep(34.,38.,t))+(smoothstep(50.,54.,t)-smoothstep(74.,78.,t))
 var fade:=smoothstep(0.,2.,t)*(1.-smoothstep(86.,88.,t))
 var escaping:bool=land.escape>0. and is_instance_valid(land.prey) and land.prey.genes.key==Species.ARRIVALS[family]
 dance(dt,p,t,bearing,hover,fade,escaping or flow.fate in [Tide.CAUGHT,Tide.LOST])
 if escaping:
  # Meet the hidden third member in flight. A rescue has just one visible
  # juvenile and one scannable marker, even when the flock is leaving.
  var u:=smoothstep(0.,land.RETURN_TIME,land.RETURN_TIME-land.escape)
  var child:=members[2]
  land.prey.position=land.freed_at.lerp(child.position,u)+UP*sin(u*PI)*1.35
  land.prey.scale=child.scale
  land.prey.rotation.y=lerp_angle(land.prey.rotation.y,child.rotation.y,u)
