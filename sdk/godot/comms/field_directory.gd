# SPDX-License-Identifier: GPL-3.0-or-later
extends "../avatar_client.gd"
## Uses the authenticated SDK pipe. A Fluxer contact is an address, never a credential.
const World=preload("../world_session.gd")
signal updated
signal received(count:int)
signal result(action:String,reason:String)
var tickets:Array=[]
var roster:Array=[]
var player:=""
var subject:=""
var due:=0
var busy:=""
var watching:=false
var snapshot_at:=0
var _arguments:Dictionary={}
var _connected:=false

func _init():
 app_id="art.abysstail.octofox.field-link"
 unavailable.connect(_lost)

func bind(id:String,owner:String,path:String):
 if player==owner and subject==id:return
 clear()
 if id.is_empty() or owner.is_empty():return
 endpoint_override=path;player=owner;subject=id
 refresh()

func clear():
 disconnect_host()
 _connected=false;player="";subject="";due=0;busy="";_arguments={}
 tickets=[];roster=[];snapshot_at=0
 updated.emit()

func refresh():
 if subject and not busy:send({"action":"list"})

func send(signal_data:Dictionary,world:="egregore.0",visit:="")->bool:
 if busy or not player or not subject:return false
 var data=signal_data.duplicate()
 data.subject=subject
 data.heartbeat=true
 busy=data.action
 _arguments={"world":world,"visibility":"public","visit":visit if visit else World.uuid(),"protocol":1,"signal":data}
 if active and _connected:_request("world.visit",_arguments)
 else:connect_host()
 return true

func _lost(reason:String):
 _connected=false
 var action=busy
 busy="";_arguments={};due=Time.get_ticks_msec()+(5000 if roster else 30000)
 if action:result.emit(action,reason)

func _packet(p:Dictionary):
 if p.has("event"):
  if p.event in ["host.stopping","context.revoked"]:clear()
  return
 var id=str(p.get("id",""))
 if not pending.has(id):_fail("unexpected_reply");return
 var operation=pending[id].method
 pending.erase(id)
 if p.has("error"):_fail(p.error.get("code","unavailable"));return
 var data=p.get("result",{})
 if operation=="hello":
  if data.get("capabilities",{}).get("world.visit")!=1:_fail("update_required");return
  _connected=true;_request("world.visit",_arguments);return
 if data.get("player_id")!=player or not data.get("tickets") is Array or not data.get("roster") is Array:
  _fail("wrong_pilot");return
 apply(data)

func apply(data:Dictionary):
 var previous={}
 for ticket in tickets:previous[ticket.ticket]=true
 var action=busy
 busy="";_arguments={}
 tickets=data.tickets;roster=data.roster;snapshot_at=Time.get_ticks_msec()
 due=snapshot_at+(5000 if roster else (11000 if watching else 35000))
 var count=0
 for item in tickets:
  if not item.sent and not previous.has(item.ticket):count+=1
 updated.emit()
 if count:received.emit(count)
 result.emit(action,"")

func _process(delta:float):
 if active:super._process(delta)
 if subject and not busy and Time.get_ticks_msec()>=due:refresh()
