extends SceneTree
var failures:Array[String]=[]
func check(ok:bool,message:String) -> void:
 if not ok:failures.append(message);push_error(message)
func _initialize() -> void:call_deferred("run")
func triangles(node:Node3D) -> int:
 var count=0
 for mesh in node.find_children("*","MeshInstance3D",true,false):
  var arrays=mesh.mesh.surface_get_arrays(0)
  var indices=arrays[Mesh.ARRAY_INDEX]
  count+=(indices.size() if indices!=null and not indices.is_empty() else arrays[Mesh.ARRAY_VERTEX].size())/3
 return count
func check_profile(art:ShipInterior,size:Vector3,steps:int) -> void:
 var mesh:=art.rounded_box(size)
 var arrays:=mesh.surface_get_arrays(0)
 var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
 var n:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
 var t:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
 check(mesh.get_aabb().size.is_equal_approx(size),"Trim stays inside its original collider")
 check(t.size()==3*(12+24*steps+8*steps*steps),"Faces, edges and eight octants")
 var links:={}
 for i in range(0,t.size(),3):
  var a:=t[i];var b:=t[i+1];var c:=t[i+2]
  if (v[c]-v[a]).cross(v[b]-v[a]).dot(n[a]+n[b]+n[c])<=0:
   check(false,"Degenerate or reversed panel");return
  for edge in [Vector2i(a,b),Vector2i(b,c),Vector2i(c,a)]:
   if links.has(edge):
    check(false,"Repeated panel edge");return
   links[edge]=true
 for edge in links:
  if not links.has(Vector2i(edge.y,edge.x)):
   check(false,"Crack in bevel");return

func run() -> void:
 var geometry=Node3D.new();root.add_child(geometry)
 var art=ShipInterior.new()
 for i in 4:check_profile(art,Vector3(1.21,.6,[.009,.05,.11,.2][i]),i+1)
 art.box(geometry,Vector3.ZERO,Vector3.ONE,ShipInterior.PAPER,true)
 art.cylinder(geometry,Vector3(2,0,0),0.5,1.0,ShipInterior.PAPER)
 var roof=Node3D.new();roof.name="HullRoof";roof.position.y=3;geometry.add_child(roof)
 var fixture=Node3D.new();fixture.position.x=1;roof.add_child(fixture)
 art.box(fixture,Vector3.ZERO,Vector3(0.4,0.1,0.4),ShipInterior.BRASS)
 var roof_before=triangles(roof)
 var before=triangles(geometry);art.batch_static(geometry)
 check(triangles(roof)==roof_before,"Batched ceiling fixtures remain owned by the hideable roof")
 check(before>0 and triangles(geometry)==before,"Batching retains both indexed and unindexed geometry")
 # The same cloth stock covers indexed and unindexed parts with different
 # seams. The batch must keep both cuts and their original local grain.
 var trim=Node3D.new();geometry.add_child(trim)
 var stock=art.finishes
 var cushion=art.box(trim,Vector3.ZERO,Vector3(.84,.66,.13),ShipInterior.PAPER,true)
 var shared=cushion.mesh
 stock.apply(cushion,stock.Surface.FABRIC,stock.Cut.RIBBED)
 stock.apply(art.cylinder(trim,Vector3.UP,.42,.1,ShipInterior.PAPER),stock.Surface.FABRIC,stock.Cut.TURNED,Vector2i(0,2))
 check(cushion.mesh!=shared and cushion.mesh.get_aabb().is_equal_approx(shared.get_aabb()),"Upholstery preserves bounds and template")
 var local_uv=cushion.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
 cushion.rotation.y=1.2
 var count=triangles(trim)
 art.batch_static(trim)
 var rolls=trim.find_children("*","MeshInstance3D",true,false)
 check(rolls.size()==1 and triangles(trim)==count and trim.find_children("*","StaticBody3D",true,false).size()==1,"Mixed cloth batch retains geometry and seating collider")
 var cloth=rolls[0].mesh.surface_get_arrays(0)
 var cuts={}
 for dye in cloth[Mesh.ARRAY_COLOR]:cuts[roundi(dye.a*16.)]=true
 check(cuts.has(stock.Cut.RIBBED) and cuts.has(stock.Cut.TURNED) and cloth[Mesh.ARRAY_TEX_UV2]!=null and cloth[Mesh.ARRAY_TEX_UV].has(local_uv[0]),"Batch preserves local texture coordinates and trim cuts")
 geometry.queue_free()
 var store=ShipLayoutStore.new();store.directory="user://checks-"+str(Time.get_ticks_usec())
 var original=store.load_home("alpha");check(store.save(original),"Initial save")
 var moved=original.duplicate(true);moved[0].x=-3.0
 check(store.save(moved),"Atomic replacement")
 check(store.load_home("alpha")[0].x==-3.0,"Saved arrangement survives reload")
 check(store.load_home("beta")[0].x==original[0].x,"Profiles have independent layouts")
 var legacy=ShipLayoutStore.ORIGINAL_FURNISHINGS.duplicate(true)
 for customized in [false,true]:
  if customized:legacy[0].angle+=0.25
  var old=FileAccess.open(store.path(),FileAccess.WRITE)
  old.store_string(JSON.stringify({"schema":1,"owner":"beta","items":legacy}));old.close()
  var restored=store.load_home("beta")
  check(is_equal_approx(restored[0].angle,legacy[0].angle if customized else original[0].angle),"Keep player edits when upgrading starter layout")
 for custom in ["","floor","wall","extra"]:
  var old_rows:=ShipLayoutStore.previous_defaults()
  match custom:
   "floor":old_rows[0].z+=0.2
   "wall":old_rows[0].y=0.6
   "extra":old_rows.append({"item":"armchair","x":-.36,"z":2.1,"angle":0.0})
  var file_v2:=FileAccess.open(store.path(),FileAccess.WRITE)
  file_v2.store_string(JSON.stringify({"schema":1,"owner":"beta","layoutRevision":2,"items":old_rows}));file_v2.close()
  var loaded:=store.load_home("beta")
  var expected:Array=original if custom.is_empty() else old_rows
  check(loaded.size()==expected.size() and is_equal_approx(loaded[0].angle,expected[0].angle),"Preserve customized v2 layout "+custom)
 var bad=original.duplicate(true);bad[0].x=NAN;check(not ShipLayoutStore.valid(bad),"Reject non-finite positions")
 bad=original.duplicate(true);bad[0].item="../../foreign";check(not store.save(bad),"Reject unknown items")
 store.load_home("alpha");var file=FileAccess.open(store.path(),FileAccess.WRITE);file.store_string("broken");file.close()
 check(store.load_home("alpha").is_empty() and not store.writable,"Corrupt layout is preserved read-only")
 check(not store.save(original),"Do not overwrite corrupt save")
 check(FileAccess.get_file_as_string(store.path())=="broken","Corrupt original untouched")
 var home=load("res://main.tscn").instantiate();root.add_child(home)
 # These checks own synthetic profiles; a live handheld host must not replace them.
 home.avatar_client.appearance_changed.disconnect(home._appearance)
 home.avatar_client.unavailable.disconnect(home._identity_lost)
 home.avatar_client.disconnect_host()
 await process_frame
 home.store.directory=store.directory+"/scene";home._load_profile("test-walker")
 home._pause(false)
 for i in 10:await physics_frame
 home._edit(true);home.item_index=2;home.placement=Vector3(0,0,5);home.mount_normal=Vector3.UP;home.placement_valid=true
 var furnished:int=home.rows.size()
 home._place();check(home.rows.size()==furnished+1,"Place in the former reserved passage")
 check(home.store.load_home("test-walker").size()==furnished+1,"Placement saved")
 home._undo();check(home.rows.size()==furnished,"Undo restores arrangement")
 home._edit(false)
 # Walk through the former dividing walls in both directions of the spine.
 for door in [Vector2(-0.85,2.3),Vector2(0.85,2.3),Vector2(-0.85,4.65),Vector2(0.85,4.65)]:
  home.walker.position=Vector3(0,0.1,door.y);home.walker.velocity=Vector3.ZERO
  home.walker.yaw=PI/2 if door.x<0 else -PI/2
  Input.action_press("walk_forward")
  for i in 42:
   await physics_frame
   if abs(home.walker.position.x)>1.6:break
  Input.action_release("walk_forward")
  check(abs(home.walker.position.x)>1.6 and abs(home.walker.position.z-door.y)<0.15,"Open studio crossing "+str(door))
 # Face the open port wall between the first workshop panel and the bench.
 var wall_yaw:=7*PI/16
 var outward:=Vector3(-sin(wall_yaw),0,-cos(wall_yaw))
 home.walker.position=Vector3(0,0.1,ShipInterior.HULL_CENTER.y)+outward*5.4
 home.walker.velocity=Vector3.ZERO;home.walker.yaw=wall_yaw
 Input.action_press("walk_forward")
 for i in 90:await physics_frame
 Input.action_release("walk_forward")
 # The walker slides along the ellipse. Check its real contact and clearance
 # instead of the x coordinate of the old, narrower cabin.
 var wall_hit:=false
 for i in home.walker.get_slide_collision_count():
  var contact=home.walker.get_slide_collision(i)
  var pos:Vector3=contact.get_position()
  if contact.get_normal().dot(-outward)>.85 and not ShipInterior.inside_hull(Vector2(pos.x,pos.z),.32):
   wall_hit=true
 var feet:Vector3=home.walker.position
 check(wall_hit and ShipInterior.inside_hull(Vector2(feet.x,feet.z),home.walker.motor.radius),"Sloping curved hull stops walking")
 home.walker.yaw=wall_yaw-PI
 for i in 15:await physics_frame
 check(home.walker.arm.get_hit_length()<1.0,"Camera retracts at curved hull")
 await process_frame
 if home.walker.arm.get_hit_length()<0.85:
  check(not home.walker.visual.visible,"Close wall camera does not render inside the avatar")
 home.walker.position=Vector3(0,0.1,-2.2);home.walker.velocity=Vector3.ZERO;home.walker.yaw=0
 Input.action_press("walk_forward")
 for i in 60:await physics_frame
 Input.action_release("walk_forward")
 check(home.walker.position.z>ShipWalker.PILOT_ORIGIN.z+0.30 and home.walker.position.z<ShipWalker.PILOT_ORIGIN.z+0.85 and home._near_pilot(),"Pilot seat blocks walking through cockpit")
 home._identity_lost("test revoke")
 check(home.profile.is_empty() and home.paused,"Profile revoke clears private layout and pauses")
 home.queue_free();await process_frame
 print("SHIP CHECKS: ","PASSED" if failures.is_empty() else str(failures));quit(0 if failures.is_empty() else 1)
