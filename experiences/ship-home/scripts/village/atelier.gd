# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://scripts/island_settlement.gd"
## The original plan owns the lane, parcel, collision and service point.
## This builder only fits building modules to its frames, in shore metres.
const Echo = preload("res://scripts/pier03/village.gd")
const Counter = preload("counter.gd")
const ART := "res://assets/village/"
const STYLES := {"cinder-garden":"terrace", "long-window":"terrace", "reedwater-delta":"estuary", "raincatch-basin":"basin"}
const TRADES := {"terrace":"nursery", "estuary":"fishery", "basin":"fishery"}

var style: String
var climate
var avionics
var contact: int
var street: Counter
var road: Array[Transform3D] = []
var joints: Array[Transform3D] = []
var previous_edge:=Vector3.ZERO
var lights: Array[Transform3D] = []
var bases: Array[Transform3D] = []
var trade := ""
var sign_frame: Transform3D

func _init(profile: String, sky=null, flight_instruments=null, site:=-1) -> void:
 style=profile
 climate=sky
 avionics=flight_instruments
 contact=site

static func supports(key: String, layout: Dictionary, district: Dictionary) -> bool:
 if not STYLES.has(key) or TRADES[STYLES[key]]!=district.get("id",""):return false
 var desks:=0
 var workshop:=false
 for lot:Dictionary in layout.plots:
  match lot.kind:
   "depot":desks+=1
   "growhouse":workshop=true
   "quarters":continue
   _:return false
 # Combined outposts carry the trade on the depot. Leave them to the
 # ordinary builder unless the caller is explicitly furnishing a parcel.
 return desks==1 and workshop

## A single pre-cleared parcel adjoining an existing lane. A caller may use
## the same lot and lane with a different kind without registering a new site.
func furnish(parent: Node3D, lot: Dictionary, lane: Vector3, walk_layer: int, district: Dictionary={}) -> Vector3:
 var parcel:=lot.duplicate()
 parcel.road_node=0
 return build(parent,{"plots":[parcel],"road":[[lane.x,lane.y,lane.z]]},null,walk_layer,district)

func build(parent:Node3D, layout:Dictionary, art:ShipInterior, walk_layer:int, district:Dictionary={}) -> Vector3:
 street=Counter.new()
 street.name="ArtisanVillage"
 street.ink=Echo.finish()
 parent.add_child(street)
 street.setup(climate,avionics,contact)
 var anchor:=super.build(street,layout,art,walk_layer,district)
 # One batch per repeating structural element. The lights have no scripts
 # or physical bodies. The original porch lights remain on the island clock.
 if not road.is_empty():
  var deck:=repeat_model("Planks",load(Echo.ROOT+"road.res"),road,210.)
  deck.lod_bias=.45 # Same reach for the nail heads as on Pier 03.
 if not joints.is_empty():repeat_model("Mitres",load(ART+"mitre.res"),joints,210.)
 if not lights.is_empty():repeat_model("Lanterns",load(ART+"bollard.res"),lights,85.)
 var footing:="masonry" if style=="terrace" else "piles"
 if not bases.is_empty():repeat_model("Footings",load(ART+footing+".res"),bases,920.)
 return anchor

func repeat_model(label:String, mesh:Mesh, frames:Array[Transform3D], limit:float) -> MultiMeshInstance3D:
 var group:=MultiMesh.new()
 group.transform_format=MultiMesh.TRANSFORM_3D
 group.mesh=mesh
 group.instance_count=frames.size()
 for i in frames.size():group.set_instance_transform(i,frames[i])
 var draw:=MultiMeshInstance3D.new()
 draw.name=label
 draw.multimesh=group
 draw.material_override=street.ink
 draw.visibility_range_end=limit
 street.add_child(draw)
 return draw

func lane_model(frame:Transform3D, size_m:Vector3, length:float, i:int) -> void:
 # Outside a turn, a pair of square-ended spans leaves a triangular slit.
 # Fit the closing board to those two exact edge points in the horizontal
 # plane. Its top sits just under the planks, inside the lane's 80 cm radius.
 var edge:=frame.basis.x
 var bend:=previous_edge.cross(edge).y
 if absf(bend)>.06:
  var radial:=(previous_edge+edge)*(-signf(bend)*.40)
  var chord:=radial.normalized().cross(Vector3.UP)*previous_edge.distance_to(edge)*.40
  var corner:=frame.origin-frame.basis.z*length*.5
  joints.append(Transform3D(Basis(radial,Vector3.UP,chord),corner))
 previous_edge=edge
 road.append(frame.scaled_local(Vector3(1.,1.,size_m.z)))
 if i%2:lights.append(frame.translated_local(Vector3(.85,0.,0.)))

func bridge_model(frame:Transform3D, size_m:Vector3) -> void:
 road.append(frame.scaled_local(Vector3(size_m.x/1.60,size_m.y/.18,size_m.z)))

# The first working parcel carries the district's trade. Keep secondary
# greenhouses, even where the counter serves a fishing fleet.
func industry(_parent:Node3D, lot:Dictionary, district:Dictionary) -> void:
 if lot.kind=="growhouse" and TRADES[style]==district.id:trade=district.id

# Preserve the staging budget on approach. The current site owns these
# jobs, so an aborted approach can discard them with its unseen root.
# Direct outpost callers get the finished models synchronously.
func assemble(job:Callable) -> void:
 # Full builds attach avionics to the flight after all islands are ready.
 if avionics and avionics.f and contact>=0 and avionics.f.active_site==street.berth:
  avionics.f.stage_region(avionics.Regions.CONTACTS[contact].sector,job)
 else:
  job.call()

func frontage(parent:Node3D, _lot:Dictionary, district:Dictionary) -> void:
 assemble(func():lettering(parent,sign_frame,district.title.to_upper()))

# Doors, false shutters and the till are in the same mesh as the house.
func facade_model(_frame:Transform3D, _lot:Dictionary, _height:float) -> void:
 pass

func house_model(frame:Transform3D, lot:Dictionary, footing:float, _height:float, display:bool) -> void:
 var key:String=lot.kind
 if display and trade!="":key="works"
 elif key=="quarters" and lot.width>3.0 and style!="basin":key="loft"
 elif key=="growhouse" and lot.depth>2.7 and style!="basin":key="frame"
 bases.append(frame.scaled_local(Vector3(lot.width/3.4,footing,lot.depth/2.7)))
 # A method Callable alone does not retain a RefCounted builder.
 var builder:=self
 assemble(func():builder.fit_house(frame,lot,key))

func fit_house(frame:Transform3D, lot:Dictionary, key:String) -> void:
 var draw:=MeshInstance3D.new()
 var model:=load(ART+style+"_"+key+".res") as ArrayMesh
 var span:Vector2=model.get_meta("span")
 var scale_m:=Vector3(lot.width/span.x,1.,lot.depth/span.y)
 var fitted:=frame.scaled_local(scale_m)
 draw.name=key.capitalize()
 draw.set_meta("parcel",lot.id)
 draw.mesh=model
 draw.material_override=street.ink
 draw.transform=fitted
 draw.visibility_range_end=1700.
 street.add_child(draw)
 # The dimensions of the joinery change, but lettering and the worker are
 # always upright and life-size, independent of the depth of the parcel.
 var front:=span.y*.5
 if key=="depot":
  sign_frame=Transform3D(frame.basis,fitted*Vector3(0,1.794,front+.779))
  street.staff(Transform3D(frame.basis,fitted*Vector3(span.x*.196,.14,front-.47)),lot.id)
  if style=="basin" and climate and avionics:
   street.gauge=MeshInstance3D.new()
   street.gauge.name="RainGauge"
   street.gauge.mesh=load(ART+"water.res")
   street.gauge.material_override=street.ink
   street.gauge.transform=Transform3D(Basis(Vector3.UP,-PI*.5),Vector3(-span.x*.5-.277,.186,0))
   street.gauge.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
   street.gauge.visibility_range_end=36.
   street.gauge.hide()
   draw.add_child(street.gauge)
 elif key=="works":
  lettering(street,Transform3D(frame.basis,fitted*Vector3(0,1.71,front+.284)),WORKS[trade],true)
  var row:Array[Transform3D]=[]
  for i in 5:
   row.append(fitted.translated_local(Vector3(span.x*.217+(i-2)*.191,.687,front+.24)))
  var goods:="fruit" if trade=="nursery" else "catch"
  street.rack=repeat_model("Produce",load(ART+goods+".res"),row,56.).multimesh
  street.rack.visible_instance_count=0
