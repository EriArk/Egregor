# SPDX-License-Identifier: GPL-3.0-or-later
extends "biome_landscape.gd"
## One unpublished island. Only the main thread touches models, materials,
## the shared width tables, and the scene tree. No work survives stop_build.
const Sprays=preload("leaf_spray.gd")
const SLICE_US:=4000 # Check between complete operations, never within a mesh.
# A grass patch uses cached meshes and uploads one small multimesh. It is
# safe to send several per covered frame, but never start a bank or canopy
# with that extended budget. Retain the existing one-job cancellation seam.
const PATCH_US:=8000
var cancel:=Semaphore.new()
var lattice:Apron
var warm_step:=0
var rings:=0
var prepared:=false

# While the main thread warms models, the worker receives only a private
# height table, a copy of the land description and the cancellation signal.
func probe_job(data:Dictionary)->Callable:
 lattice=Survey.new(true)
 return _probe.bind(lattice,data.duplicate(),cancel)

# The shelf and all surface queries already share this exact corner table.
# Fill it a radial line at a time so even a warm survey can stop promptly.
static func _probe(surface:Coast,data:Dictionary,stop:Semaphore)->bool:
 surface.shore_height(Vector2.ZERO,data.radius,data.angle,data.form)
 var rows:=surface.land_rings(data.form)+1
 for i in Coast.SEGMENTS:
  if stop.try_wait():return false
  for row in rows:surface.land_corner(i,row,data.radius,data.angle,data.form)
 return true

# During the probe pay for first use of the existing shared models in parts.
# prepare() below still determines the actual spans, phase and random seed.
func warm(e:Dictionary)->bool:
 var until:=Time.get_ticks_usec()+SLICE_US
 var id:String=e.habitat.biome
 var recipe:Dictionary=RECIPES[id]
 while warm_step<21:
  match warm_step:
   0:Rocks.width(recipe.high)
   1:Rocks.width(recipe.low)
   2:Rocks.width("bridge")
   3:Rocks.width("bench")
   4:Sprays.texture()
   5,6,7,8:Plants.model(id,"tree",warm_step-5)
   9:Sprays.blades()
   10:
    # Shelf already shares exactly three index strips per ring count.
    rings=Apron.new(true).land_rings(e.land.form)
    Shelf._strip(rings,1)
   11:Shelf._strip(rings,2)
   12:Shelf._strip(rings,4)
   13,14:Plants.model(id,"tree",warm_step-13,1)
   15:Rocks.width("worn_"+str(recipe.high))
   16:Rocks.width("worn_bench")
   17,18:Tides.piece(id,warm_step-17)
   19:Rocks.width("spur")
   20:Rocks.width("worn_spur")
  warm_step+=1
  if Time.get_ticks_usec()>=until:return false
 return true

func start(e:Dictionary)->void:
 prepare(e,e.p,preload("frontier_district.gd").reserved)
 if lattice:
  coast=lattice
  lattice=null
 prepared=true

# Keep the same numerical passes as Landscape.measure. A cancelled pass is
# always joined and discarded, never uploaded or lent to a landing.
func scan()->void:
 # Only cold starts have a separate probe. Otherwise the shelf fills
 # its corner table once and checks cancellation at every radial line.
 if not shelf.measure(coast,land,climate.id,phase,cancel):return
 if cancel.try_wait():return
 _faults()
 _keel()
 if cancel.try_wait():return
 _groves()
 _trace_channels()
 if not cancel.try_wait():_meadow()

enum Part { DIRECT, PAINT, SHORE, SHADE, CROWNS, COVER, PATCHES, BANKS }
var part:=Part.DIRECT
var leaves:ShaderMaterial
var patches:Array[Array]=[]

# First use of a shader can cost more than uploading a whole shelf.
# Give the bare, hidden mesh its own frame. Direct arrivals retain the
# exact same order and finish the entire surface synchronously.
func _dress()->void:
 if part==Part.DIRECT:super._dress()

# A fen can have over 250 ground-cover batches. Keep references to this
# island's sampled tiles only, in the exact order produced by _drifts().
# The tree visibility parents and all callers needing a node stay immediate.
func _batch(label:String,frames:Array,models:Array,material:ShaderMaterial,ends:Array,
 cover:=false,proxy:MultiMeshInstance3D=null,start:=0.)->MultiMeshInstance3D:
 if part==Part.COVER and cover and not proxy and start==0.:
  if not frames.is_empty():patches.append([label,frames,models,material,ends])
  return null
 return super._batch(label,frames,models,material,ends,cover,proxy,start)

func upload(surface:Coast,parent:Node3D,blocking:bool)->bool:
 if not ground:
  if not blocking:part=Part.PAINT
  attach(surface,parent)
  return blocking
 var until:=Time.get_ticks_usec()+SLICE_US
 while part!=Part.DIRECT:
  match part:
   Part.PAINT:
    _materials()
    part=Part.SHORE
   Part.SHORE:
    _reef()
    _outcrops()
    part=Part.SHADE
   Part.SHADE:
    coast.bake_canopy(ground,shade,radius,{})
    part=Part.CROWNS
   Part.CROWNS:
    _copses()
    part=Part.COVER
   Part.COVER:
    leaves=_leaves(true)
    _drifts(leaves)
    patches.reverse()
    part=Part.PATCHES
   Part.PATCHES:
    if patches.is_empty():
     part=Part.BANKS
     continue
    var patch:Array=patches.pop_back()
    super._batch(patch[0],patch[1],patch[2],patch[3],patch[4],true)
   Part.BANKS:
    _pools(leaves)
    _hanging_roots(leaves)
    part=Part.DIRECT
    return true
  if not blocking:
   var deadline:=until
   if part==Part.PATCHES and not patches.is_empty():deadline+=PATCH_US-SLICE_US
   if Time.get_ticks_usec()>=deadline:return false
 return true
