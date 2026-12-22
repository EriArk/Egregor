# SPDX-License-Identifier: GPL-3.0-or-later
extends Node3D
## The square and personal island share the SDK. Currency and sales never ride this channel.
const Session = preload("res://addons/avatar/world_session.gd")
var session:=Session.new()
var figures=preload("population.gd").new()
var visitor:CharacterBody3D
var population:Node3D
var actors:={}
var routes:Array[Dictionary]=[]
var mode:="Public"
var endpoint:=""
var clan_key:=""
var mode_button:Button
var settings:=ConfigFile.new()
const PATH:="user://world-visibility.cfg"

func _ready() -> void:
	if clan_key=="" and FileAccess.file_exists(PATH) and settings.load(PATH)==OK:
		var stored= settings.get_value("bazaar","visibility")
		if stored in Session.MODES:mode=stored
	if population:
		for actor in population.residents:
			if not actor.route.is_empty():routes.append(actor)
	session.app_id="org.traineros.bazaar.island"
	session.capture_pose=_pose
	session.valid_pose=_valid_pose
	session.capture_world=_snapshot
	session.restore_world=_restore
	add_child(figures)
	add_child(session)
	if clan_key=="":mode_button.pressed.connect(cycle_mode)

func cycle_mode() -> void:
	mode=Session.MODES[(Session.MODES.find(mode)+1)%Session.MODES.size()]
	settings.set_value("bazaar","visibility",mode)
	settings.save(PATH)
	use_endpoint(endpoint)

func use_endpoint(path:String) -> void:
	endpoint=path
	session.select_world(clan_key if clan_key!="" else "bazaar.festival" if population else "bazaar.mika-island",mode,path)

func _pose() -> Array:
	var p:=visitor.position
	return [p.x,p.y,p.z,visitor.anchor.rotation.y]

func _valid_pose(value:Variant) -> bool:
	# Interiors use a separate strip of world space (the outfit store is at X=230).
	return Session.numbers(value,4,320) and absf(value[1])<20 and absf(value[2])<120

func _snapshot() -> Dictionary:
	var walkers:=[]
	for actor in routes:
		var p:Vector3=actor.node.position
		walkers.append([snappedf(p.x,.01),snappedf(p.z,.01),snappedf(actor.node.rotation.y,.01),
			actor.next,snappedf(actor.wait,.01),int(actor.clip=="Walk")])
	# Preserve the seven established routes on the wire for older clients.
	var result:={"walkers":walkers}
	if not routes.is_empty() and routes.back().get("waterfront",false):
		result.pier=walkers.pop_back()
	return result

func _restore(snapshot:Dictionary) -> bool:
	var rows:Variant=snapshot.get("walkers")
	if not rows is Array:return false
	if not routes.is_empty() and routes.back().get("waterfront",false):
		if rows.size()!=routes.size()-1:return false
		if snapshot.has("pier"):rows=rows+[snapshot.pier]
	elif rows.size()!=routes.size():return false
	# Validate every route before changing a single actor. The path, ground level
	# and speed all come from the installed square, never from the host.
	for i in rows.size():
		var row:Variant=rows[i]
		if not Session.numbers(row,6,115 if routes[i].get("waterfront",false) else 100):return false
		var route:Array=routes[i].route
		var index:=int(row[3])
		if row[3]!=index or index<0 or index>=route.size() or row[4]<0 or row[4]>4:return false
		var a:Vector3=route[posmod(index-1,route.size())]
		var b:Vector3=route[index]
		var point:=Vector2(row[0],row[1])
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point,Vector2(a.x,a.z),Vector2(b.x,b.z)))>.18:return false
	for i in rows.size():
		var row:Array=rows[i]
		var actor:=routes[i]
		actor.next=int(row[3]);actor.wait=row[4]
		var target:Vector3=population.ground(Vector3(row[0],0,row[1]))
		if not actor.has("shared_position") or actor.node.position.distance_to(target)>1.2:
			actor.node.position=target
		actor.shared_position=target
		actor.shared_yaw=row[2]
		population.play(actor,"Walk" if row[5]==1 else "Idle")
	return true

func _process(delta:float) -> void:
	var count:=session.poses.size()+1
	var detail:=("%d here"%count) if count>1 else session.status
	if clan_key!="" and detail in ["Transport missing","Offline","Update required"]:detail="Plan sync only"
	mode_button.text=detail if clan_key!="" else mode if mode=="Solo" else mode+"  ·  "+detail
	if population:
		population.shared_guests=session.poses if session.is_host() else {}
		population.follow_routes=session.linked and not session.is_host()
		for actor in routes:
			if not population.follow_routes:
				if actor.has("shared_position"):
					actor.node.position=actor.shared_position
					actor.node.rotation.y=actor.shared_yaw
					actor.erase("shared_position")
				continue
			if actor.has("shared_position"):
				actor.node.position=actor.node.position.lerp(actor.shared_position,minf(1,delta*12))
				actor.node.rotation.y=lerp_angle(actor.node.rotation.y,actor.shared_yaw,minf(1,delta*12))
	for peer in actors.keys():
		if not session.poses.has(peer):
			actors[peer].node.queue_free()
			actors.erase(peer)
	for peer in session.poses:
		var pos:Array=session.poses[peer]
		var target:=Vector3(pos[0],pos[1],pos[2])
		if not actors.has(peer):
			actors[peer]=figures.figure("Casual_Female" if str(peer).hash()%2==0 else "Casual_Male",target,.48,-1,"visitor/"+str(peer))
			var caption:=Label3D.new()
			caption.text=session.members[peer];caption.pixel_size=.004;caption.billboard=BaseMaterial3D.BILLBOARD_ENABLED
			caption.position.y=1.7;caption.visibility_range_end=18;caption.outline_size=6
			actors[peer].node.add_child(caption)
		var actor:Node3D=actors[peer].node
		var gap:=actor.position.distance_to(target)
		actor.position=target if gap>4 else actor.position.lerp(target,minf(1,delta*12))
		actor.rotation.y=lerp_angle(actor.rotation.y,float(pos[3]),minf(1,delta*12))
		figures.play(actors[peer],"Walk" if gap>.045 else "Idle")

func leave() -> void:
	await session.shutdown()
