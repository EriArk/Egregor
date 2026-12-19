# SPDX-License-Identifier: GPL-3.0-or-later
extends HTTPRequest
## Personal custody on the native development universe. Never persist a client-side award.
signal changed
signal confirmed(pilot:String,lot:String,stage:int)
var submitted_lot:=""
var expected_stage:=-1

var profile := ""
var key := ""
var port := 0
var site := -2
var service:Dictionary = {}
var industry:Dictionary = {}
var active:Dictionary = {}
var offers:Array = []
var nearby:Array = []
var balance := 0
var busy := false
var writing := false
var ready_manifest := false
var next_poll := 0
var status := ""

func track_order(order:Dictionary) -> void:
 submitted_lot=order.get("lot","")
 expected_stage={"reserve":1,"load":2,"deliver":3,"release":0}.get(order.get("action",""),-1)

func receipt(data:Dictionary) -> void:
 var stage:=int(data.get("stage",-1))
 if not data.has("error") and stage==expected_stage and stage>=0 and submitted_lot!="" and data.get("lot",submitted_lot)==submitted_lot:
  confirmed.emit(profile,submitted_lot,stage)
 submitted_lot="";expected_stage=-1

func service_cargo() -> bool:
 return service.get("kind")=="transship" and service.get("phase")=="deliver" or service.get("kind")=="tanker" and service.get("phase") in ["meet","return"]

func _ready() -> void:
 timeout = 5
 max_redirects = 0
 body_size_limit = 2*1024*1024
 request_completed.connect(received)

func credential(identity:String) -> String:
 if identity.is_empty():return ""
 var path := "user://egregore-captain-"+identity.sha256_text()+".key"
 if FileAccess.file_exists(path):
  var existing := FileAccess.get_file_as_string(path).strip_edges()
  return existing if existing.length()==64 and existing.is_valid_hex_number(false) else ""
 var temp := path+".tmp"
 var file := FileAccess.open(temp,FileAccess.WRITE)
 if file==null:return ""
 var token := Crypto.new().generate_random_bytes(32).hex_encode()
 if token.length()!=64 or FileAccess.set_unix_permissions(temp,FileAccess.UNIX_READ_OWNER | FileAccess.UNIX_WRITE_OWNER)!=OK or not file.store_string(token):return ""
 file.close()
 return token if DirAccess.rename_absolute(temp,path)==OK else ""

func poll(identity:String,endpoint:int,berth:int) -> void:
 if profile!=identity or port!=endpoint or site!=berth:
  if busy:cancel_request()
  if profile!=identity or port!=endpoint:
   key=credential(identity) if endpoint>0 else "";active={};service={};industry={};balance=0
  profile=identity;port=endpoint;site=berth;busy=false;writing=false
  ready_manifest=false;offers=[];nearby=[];status="";next_poll=0
 if port==0 or busy or Time.get_ticks_msec()<next_poll:return
 next_poll=Time.get_ticks_msec()+5000
 if key.is_empty():
  status="Captain credential unavailable.";changed.emit();return
 start(false,{})

func start(write:bool,payload:Dictionary) -> void:
 writing=write
 if write:track_order(payload)
 var url:="http://127.0.0.1:%d/api/captain/freight"%port
 if not write and site>=0:url+="?site=%d"%site
 var headers:=PackedStringArray(["Authorization: Bearer "+key,"Content-Type: application/json"])
 busy=request(url,headers,HTTPClient.METHOD_POST if write else HTTPClient.METHOD_GET,JSON.stringify(payload) if write else "")==OK
 if not busy:
  ready_manifest=false;status="Regional freight is offline.";changed.emit()

func submit(row:Dictionary,berth:int) -> void:
 if not ready_manifest or writing or berth<0 or berth!=site:return
 if busy:cancel_request();busy=false
 status="Sending to dispatch…"
 start(true,{"action":row.freight_op,"lot":row.lot,"site":berth,"fee":int(row.fee),"attempt":row.attempt})
 changed.emit()

func received(result:int,code:int,_headers:PackedStringArray,body:PackedByteArray) -> void:
 busy=false
 var parsed:=JSON.new()
 var data:Variant=parsed.data if not body.is_empty() and parsed.parse(body.get_string_from_utf8())==OK else null
 if writing:
  writing=false;ready_manifest=false;next_poll=0
  if result==RESULT_SUCCESS and code==200 and data is Dictionary:
   receipt(data)
   status={0:"Reservation released.",1:"Consignment reserved.",2:"Freight secured aboard.",3:"Delivered. Carrier fee credited."}.get(int(data.get("stage",0)),"Dispatch updated.")
  elif data is Dictionary and data.has("error"):status=str(data.error)
  elif result==RESULT_SUCCESS and code>=400 and code<500:status="Dispatch rejected this command. Review the current quote."
  else:status="Confirmation interrupted. Checking your manifest…"
 elif result==RESULT_SUCCESS and code==200 and data is Dictionary and data.get("offers") is Array and data.has("balance"):
  service=data.service if data.get("service") is Dictionary else {}
  industry=data.industry if data.get("industry") is Dictionary else {}
  active=data.active if data.get("active") is Dictionary else {}
  nearby=data.nearby if data.get("nearby") is Array else []
  balance=int(data.balance);offers=data.offers;ready_manifest=true
  if status=="Regional freight is offline." or status=="Confirmation interrupted. Checking your manifest…":status=""
 else:
  ready_manifest=false;status="Regional freight is offline."
 changed.emit()
