# SPDX-License-Identifier: GPL-3.0-or-later
extends SceneTree
const Plan:=preload("res://scripts/island_plan.gd")
const R:=preload("res://scripts/egregore_regions.gd")
const D:=preload("res://scripts/region_director.gd")
const Store:=preload("res://scripts/layout_store.gd")
var coast:=Plan.Coast.new()

func write(path:String,data:Dictionary) -> bool:
 var tmp:=path+".%d.tmp"%OS.get_process_id()
 var out:=FileAccess.open(tmp,FileAccess.WRITE)
 if out==null:return false
 var ok:=out.store_string(JSON.stringify(data));out.close()
 if ok and DirAccess.rename_absolute(tmp,path)==OK:return true
 DirAccess.remove_absolute(tmp);return false

func complete(path:String,key:String) -> bool:
 if not FileAccess.file_exists(path):return false
 var reader:=JSON.new()
 if reader.parse(FileAccess.get_file_as_string(path))!=OK:return false
 var record:Variant=reader.data
 if not record is Dictionary or record.get("revision")!=Plan.VERSION:return false
 if not record.get("terrain") is Dictionary or record.terrain.get("key")!=key:return false
 if not record.get("plots") is Array or not record.get("road") is Array:return false
 var checksum:String=record.get("sha256","")
 record.erase("sha256")
 return JSON.stringify(record).sha256_text()==checksum

func batch(dir:String,seed_name:String,first:int,count:int) -> bool:
 var root:=dir.path_join("v%d"%Plan.VERSION).path_join(seed_name.sha256_text())
 if DirAccess.make_dir_recursive_absolute(root)!=OK:return false
 var generated:=0
 for i in range(first,first+count):
  var key:="%s/island/%d"%[seed_name,i]
  var folder:=root.path_join(str(i>>10))
  if DirAccess.make_dir_recursive_absolute(folder)!=OK:return false
  var path:=folder.path_join("%d.json"%i)
  if complete(path,key):continue
  var record:=Plan.compile(coast,Plan.candidate(key))
  # Canonicalise the JSON number types before hashing for later readback.
  var canonical:Dictionary=JSON.parse_string(JSON.stringify(record))
  canonical["sha256"]=JSON.stringify(canonical).sha256_text()
  if not write(path,canonical):
   printerr("Could not write ",path);return false
  generated+=1
  if generated%1024==0:print("Baked ",generated," new islands; last index ",i)
 print("Generated ",generated,", reused ",count-generated," in ",root)
 return true

func catalog(path:String) -> bool:
 # The checked-in plans of named islands are the editable source of truth.
 # Never replace a landmark with generic parcels when the frontier expands.
 var existing:Dictionary=preload("res://scripts/island_settlement.gd").catalog()
 var plans:={}
 for id:int in R.BERTH_CONTACT:
  if not R.ISLANDS.has(id):continue
  var terrain:Array=R.ISLANDS[id]
  var key:String=Store.BERTH_KEYS[R.CONTACTS[id].site]
  var geo:={"key":key,"radius":terrain[0],"angle":terrain[1],"form":terrain[2],"export":D.PORTS[id][0]}
  if id==R.Channel.HOME:
   plans[key]=preload("res://scripts/nearshore/site.gd").harbour(geo)
  elif existing.has(key) or D.districts[id].main:
   var fixed:Dictionary=existing.get(key,{})
   if fixed.get("terrain",{}).get("key")!=key or fixed.get("plots",[]).is_empty():
    printerr("Author a permanent plan for ",key," before baking the frontier")
    return false
   plans[key]=fixed
  else:
   plans[key]=Plan.outpost(coast,geo)
   if plans[key].plots.is_empty():
    printerr("No reachable trade depot for ",key)
    return false
 return write(path,plans)

func _initialize() -> void:
 var args:=OS.get_cmdline_user_args()
 var ok:=false
 if args.size()==2 and args[0]=="catalog" and args[1].is_absolute_path():ok=catalog(args[1])
 elif args.size()==5 and args[0]=="batch" and args[1].is_absolute_path() and args[2]!="" and args[3].is_valid_int() and args[4].is_valid_int() and args[3].to_int()>=0 and args[4].to_int()>0:
  ok=batch(args[1],args[2],args[3].to_int(),args[4].to_int())
 else:printerr("Use catalog ABSOLUTE_FILE or batch ABSOLUTE_DIRECTORY WORLD_SEED FIRST COUNT")
 quit(0 if ok else 1)
