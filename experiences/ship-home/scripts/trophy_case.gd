# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
const POS=Vector3(1.53,1.095,5.42)
var home:Node
var client:Node
var shown:Dictionary={}
var mesh_root:Node3D
var serial:=0
var pending:=false

func configure(ship:Node,host:Node) -> void:
 home=ship;client=host;position=POS;rotation.y=PI
 client.trophy_reply.connect(receive)
 client.trophies_disconnected.connect(reset)
 var timer:=Timer.new();add_child(timer);timer.wait_time=60
 timer.timeout.connect(restore);timer.start()

func owned() -> Array:
 return [] if shown.is_empty() else [shown]

var shelf:Array[Dictionary]=[]
var pages:Array[String]=[""]
var more:=""
var operation:=""
var requested:=""
var message:=""

func browsing()->bool:
 if not is_instance_valid(home):return false
 var pc=home.computer
 return is_instance_valid(pc) and pc.visible and pc.page==pc.TROPHIES

func connected()->bool:
 return home.profile!="" and home.profile==client.profile_id and client.trophies_supported

func reset() -> void:
 serial+=1;pending=false;operation="";requested="";more=""
 pages.assign([""]);shelf.clear();render({})
 message="Connect your account to see verified awards."
 if browsing():home.computer.refresh()

func restore() -> void:
 if pending:return
 if not home.store.trophy_key.is_empty():request("restore",home.store.trophy_key)
 elif browsing():browse()

func request(mode:String,key:="") -> void:
 if pending or not connected():return
 var args:Dictionary={"limit":4 if mode=="browse" else 1}
 if key!="":args["after" if mode=="browse" else "key"]=key
 pending=true;serial+=1;operation=mode;requested=key
 client.read_trophies(args,serial,false)

func open_gallery():
 pages.assign([""]);shelf.clear();more="";message=""
 home.computer.open(home.computer.TROPHIES,0)
 browse()

func leave_gallery():
 pages.assign([""]);shelf.clear();more=""
 if pending and operation in ["pin","browse"]:operation="closed"

func browse(direction:=0):
 if pending or not browsing():return
 if not connected():reset();return
 if direction>0:
  if more=="" or more in pages:return
  pages.append(more)
 elif direction<0:
  if pages.size()<2:return
  pages.pop_back()
 shelf.clear();more="";message=""
 request("browse",pages.back())
 home.computer.index=0;home.computer.refresh()

func exhibit(key:String):
 if pending or not browsing():return
 if not connected():reset();return
 if key=="":
  browse();return
 if not shelf.any(func(row):return row.key==key):return
 if key==home.store.trophy_key:
  if display_award({}):
   home.computer.draw_selection()
   home.computer.notice.text="Cabin shelf cleared."
  return
 request("pin",key)
 home.computer.draw_selection()

func valid(row:Variant)->bool:
 return row is Dictionary and row.get("earned")==true and row.get("shape") in ["cup","medal","plaque"] and row.get("key") is String and row.key!="" and row.get("title") is String

func receive(ticket:int,_advance:bool,result:Dictionary,error:String) -> void:
 if ticket!=serial or not pending:return
 pending=false
 var mode:=operation
 operation=""
 if not connected():reset();return
 if mode=="closed":
  if browsing():browse()
  return
 var ok:=error=="" and result.get("items") is Array
 var rows:Array=result.items if ok else []
 if mode=="browse":
  if not browsing():return
  shelf.clear()
  for row in rows:
   if valid(row):shelf.append(row)
  more=result.next if result.get("next") is String and result.next not in pages else ""
  message="No earned trophies on this shelf." if ok else "Could not load trophies. Try again."
  home.computer.refresh();return
 var row:Dictionary=rows[0] if not rows.is_empty() and valid(rows[0]) else {}
 if mode=="pin" and not browsing():return
 if not ok or (mode=="pin" and row.get("key")!=requested):
  if mode=="restore":render({})
  if browsing():
   if mode=="pin" and ok:shelf.assign(shelf.filter(func(entry):return entry.key!=requested))
   message="Award unavailable. Refresh the collection."
   home.computer.refresh();home.computer.notice.text=message
  return
 var key:String=row.get("key","")
 if mode=="restore" and (requested!=home.store.trophy_key or (key!="" and key!=requested)):return
 if not display_award(row):return
 if browsing():
  if mode=="restore":browse()
  else:
   home.computer.refresh();home.computer.notice.text="Displayed on the cabin shelf."

func display_award(row:Dictionary)->bool:
 var key:String=row.get("key","")
 if key!=home.store.trophy_key:
  var previous:String=home.store.trophy_key
  home.store.trophy_key=key
  if not home.store.save(home.rows):
   home.store.trophy_key=previous
   if browsing():
    home.computer.refresh();home.computer.notice.text=home.store.error
   else:home.notify(home.store.error)
   return false
 render(row)
 return true

func render(row:Dictionary) -> void:
 if row==shown:return
 shown=row
 if is_instance_valid(mesh_root):
  remove_child(mesh_root);mesh_root.queue_free();mesh_root=null
 if row.is_empty():return
 var art=home.art
 mesh_root=Node3D.new();add_child(mesh_root)
 art.cylinder(mesh_root,Vector3.UP*0.021,0.116,0.042,art.WALNUT)
 match row.shape:
  "cup":
   art.cylinder(mesh_root,Vector3.UP*0.085,0.041,0.090,art.BRASS,0.021)
   art.cylinder(mesh_root,Vector3.UP*0.163,0.035,0.086,art.BRASS,0.090)
   art.cylinder(mesh_root,Vector3.UP*0.207,0.076,0.002,art.WALNUT)
   for side in [-1,1]:
    var handle:Array[Vector3]=[Vector3(side*0.070,0.193,0),Vector3(side*0.112,0.192,0),Vector3(side*0.100,0.159,0),Vector3(side*0.051,0.144,0)]
    art.tube(mesh_root,handle,0.008,art.BRASS)
  "medal":
   for side in [-1,1]:
    art.beam(mesh_root,Vector3(side*0.062,0.247,0),Vector3(0,0.155,0),0.015,art.ENAMEL)
   var medal=art.cylinder(mesh_root,Vector3.UP*0.121,0.057,0.014,art.BRASS)
   medal.rotation.x=PI/2
  "plaque":
   art.box(mesh_root,Vector3.UP*0.133,Vector3(0.176,0.16,0.027),art.BRASS)
   art.box(mesh_root,Vector3(0,0.133,0.018),Vector3(0.15,0.132,0.012),art.ENAMEL)
 art.box(mesh_root,Vector3(0,0.033,0.104),Vector3(0.17,0.04,0.012),art.BRASS)
 art.batch_static(mesh_root)
 var plate:=Label3D.new();mesh_root.add_child(plate)
 plate.text=str(row.title).left(20);plate.position=Vector3(0,0.034,0.112)
 plate.font_size=24;plate.pixel_size=0.00048;plate.outline_size=0;plate.modulate=art.NIGHT
