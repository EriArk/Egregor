# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## One island per job. Snapshot the finished wharf footprint and actual ground
## triangles on the scene thread. A worker never receives a node or a material.
const Coast=preload("island_coast.gd")
const Plan=preload("island_plan.gd")
const Groves=preload("biome_groves.gd")
const Banks=preload("shore_ecology.gd")
const Meadow=preload("low_meadow.gd")

var task:=-1
var patches:Dictionary={}
var scatter:Array[Transform3D]=[]
var banks:=Banks.new()
var meadow:Array=[]

func start(crown:MeshInstance3D,coast,terrain:Array,trees:Array,climate,layout:Dictionary,cut:Rect2) -> void:
 var habitat:={"key":climate.key,"id":climate.id,"recipe":climate.recipe.duplicate(),"tile_seed":climate.tile_seed}
 var survey:=_plan.bind(crown.get_parent().position,crown.mesh.get_faces(),coast.market_district,
  terrain.duplicate(),trees.duplicate(),habitat,layout.duplicate(true),cut)
 task=WorkerThreadPool.add_task(survey,false,"Island cover · "+climate.key)
 if task<0:survey.call()

func _plan(origin:Vector3,faces:PackedVector3Array,market:bool,terrain:Array,trees:Array,habitat:Dictionary,layout:Dictionary,cut:Rect2) -> void:
 var heights:=Coast.new(true)
 heights.market_district=market
 if habitat.recipe.trees in ["orchard","willow"]:
  patches=heights.shore_patches(terrain[0],terrain[1],terrain[2],func(p:Vector2):return Plan.occupied(layout,p,.65))
 if habitat.recipe.trees!="orchard":
  scatter=Groves.scatter_plan(heights,terrain,habitat,layout,cut)
 banks.plan(origin,heights,terrain,habitat,layout,cut,trees)
 meadow=Meadow.plan(faces,habitat,layout,cut)

func collect(blocking:bool) -> bool:
 if task<0:return true
 if not blocking and not WorkerThreadPool.is_task_completed(task):return false
 WorkerThreadPool.wait_for_task_completion(task)
 task=-1
 return true
