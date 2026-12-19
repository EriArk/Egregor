# SPDX-License-Identifier: GPL-3.0-or-later
extends "island_trail.gd"
## The research gardens share the old Table Isle landing pad and inlet.
const AREA:=Rect2(-76.,14.,36.,42.)
const LAB:=Vector3(-48.,0.,24.)
const FLOWER:=Vector3(-54.,0.,26.)
const TANK:=Vector3(-56.,0.,48.)
const POOL:=Vector3(-48.,0.,48.)
const CROSS:=Vector3(-48.,0.,36.)
const LOWER:=Vector3(-52.,0.,36.)
const UPPER:=Vector3(-60.,2.,36.)
const SCOPE:=Vector3(-61.5,2.,36.)
const DOME:=Vector3(-68.,2.,36.)

static func foundation(p:Vector2,h:float) -> float:
 var distance:=p.distance_to(p.clamp(AREA.position,AREA.end))
 return lerpf(minf(h,0.),h,smoothstep(5.,16.,distance))

static func height(x:float,z:float) -> float:
 if absf(z-36.)>2.:return 0.
 return clampf((-x-52.)*.25,0.,2.)

func project(p:Vector3) -> Vector2:
 var d:=p-CROSS
 return Vector2(d.x+.13*d.z,d.z-d.y*.48)

func connect_path(a:int,b:int) -> void:
 var start:Vector3=nodes[a].p
 var end:Vector3=nodes[b].p
 var steps:=ceili(start.distance_to(end)*1.5)
 var path:=PackedVector3Array()
 for i in steps+1:path.append(start.lerp(end,float(i)/steps))
 link(a,b,path,"stair" if start.y!=end.y else "walk")

func build(area:Node3D) -> void:
 frame=area;key="table";title="Table Isle  ·  Research gardens"
 places={"scope":"Use the observatory to plot a course to a nearby port.",
  "samples":"Pick up field samples at the laboratory freight desk.",
  "botany":"Find the flowering lanterns at the west end of the greenhouse.",
  "rays":"Study ribbon rays in the gallery and check the field work terminal.",
  "pad":"Follow the brass stripe back to your ship."}
 add_node("Landing pad",PAD,0.,"pad")
 add_node("Observatory",SCOPE,0.,"scope")
 add_node("Sample lab",LAB,0.,"samples")
 add_node("Botany",FLOWER,0.,"botany")
 add_node("Ray gallery",TANK,0.,"rays")
 add_node("",POOL,0.,"entry")
 add_node("",CROSS,0.,"turn")
 add_node("",LOWER,0.,"junction")
 add_node("",UPPER,0.,"loop")
 connect_path(stops.pad,stops.entry)
 connect_path(stops.entry,stops.rays)
 connect_path(stops.entry,stops.turn)
 connect_path(stops.turn,stops.junction)
 connect_path(stops.junction,stops.loop)
 connect_path(stops.loop,stops.scope)
 connect_path(stops.turn,stops.samples)
 connect_path(stops.samples,stops.botany)
