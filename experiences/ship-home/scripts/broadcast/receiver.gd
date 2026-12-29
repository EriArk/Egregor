# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## An opt-in instrument, not a second helm. The fitting follows the
## right-hand cassette. It has no input, physics, timers or network peer.
const Monitor = preload("monitor.gd")
const Copy = Monitor.Programme.Copy
const GLASS := Vector2(.442,.189)
const SIZE := Vector2i(600,256)
var channel := ""
var _pilot := ""
var _source := 0
var _region := -1
var _seen := -1
var _language := ""
var _stand:Node3D
var _screen:SubViewport
var panel:Monitor

func clear()->void:
 channel=""
 _pilot=""
 _source=0
 _dark()

func _dark()->void:
 _region=-1
 _seen=-1
 _language=""
 if is_instance_valid(_stand):_stand.hide()
 if is_instance_valid(panel):panel.clear()

# Assemble only on first use. Keep the glass and muted speaker behind
# the full stroke of the drawer. The stationary lip hides its lower pivot.
func _build(helm)->void:
 var track:Node3D=helm.surfaces[1].get_parent().get_parent()
 var art=helm.f.art
 _stand=Node3D.new()
 _stand.name="RadioGlass"
 track.add_child(_stand)
 _stand.position=Vector3(0,.47,-.15)
 var post:=Vector3(.161,-.302,.0)
 art.box(_stand,post,Vector3(.024,.439,.022),art.NIGHT)
 art.box(_stand,post+Vector3(0.,.036,.012),Vector3(.011,.347,.004),art.BRASS)
 art.box(_stand,Vector3(.161,-.494,.045),Vector3(.064,.057,.14),art.TRIM)
 art.veneer_case(_stand,Vector3(0.,-.009,-.006),GLASS+Vector2(.033,.053),.031,.021)
 art.bezel(_stand,Vector3(0.,0.,-.0008),GLASS+Vector2(.006,.007),.015,.003,art.BRASS)
 art.faceplate(_stand,Vector3(0.,-.111,.0),Vector2(.322,.013),.005,art.WEAVE)
 _screen=SubViewport.new()
 _screen.name="RegionalEdition"
 _screen.size=SIZE
 _screen.disable_3d=true
 _screen.render_target_update_mode=SubViewport.UPDATE_DISABLED
 _screen.handle_input_locally=false
 _screen.gui_disable_input=true
 helm.add_child(_screen)
 panel=Monitor.new()
 _screen.add_child(panel)
 panel.size=Vector2(SIZE)
 var surface:=MeshInstance3D.new()
 var quad:=QuadMesh.new()
 quad.size=GLASS
 var phosphor:=ShaderMaterial.new()
 phosphor.shader=preload("res://shaders/instrument_glass.gdshader")
 phosphor.set_shader_parameter("display",_screen.get_texture())
 surface.mesh=quad
 surface.material_override=phosphor
 surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 _stand.add_child(surface)

# Never ask a remote world or a previous pilot's contacts for local copy.
func _local(helm):
 var ship=helm.f.get_parent()
 if not ship or ship.get("store")==null or ship.profile=="" or ship.store.owner!=ship.profile:return null
 if ship.crew.bridge.guest or helm.f.remote_helm or ship.instruments!=helm:return null
 return ship

func _station()->String:
 if channel=="news":return Copy.t("Egregore News")
 if channel=="trade":return Copy.t("Trade Network")
 return Copy.t("Receiver off")

func option(helm)->Array:
 var ship=_local(helm)
 var hint:=_station()
 if ship==null:hint=Copy.t("Local pilot only")
 elif not helm.a.world.devices.online("radio-scanner"):hint=Copy.t("Receiver board needed")
 elif not helm.a.enabled[3]:hint=Copy.t("Comms offline")
 return [Copy.t("Cabin TV"),hint,"broadcast_channel"]

func change(helm)->bool:
 var ship=_local(helm)
 if ship==null:
  clear()
  return false
 var a=helm.a
 if not a.world.devices.online("radio-scanner") or not a.enabled[3]:
  clear()
  return false
 if _pilot!=ship.profile or a.world.get_instance_id()!=_source:clear()
 var next:="news" if channel=="" else ("trade" if channel=="news" else "")
 clear()
 if not next.is_empty():
  channel=next
  _pilot=ship.profile
  _source=a.world.get_instance_id()
 return true

# Called after the existing flight display updates. Re-read only once per
# simulation second, never during a transfer or a tactical/landing view.
func tick(helm,active:bool)->void:
 if channel=="":return
 var ship=_local(helm)
 var a=helm.a
 var f=helm.f
 if ship==null or _pilot!=ship.profile or _source!=a.world.get_instance_id() \
   or not a.world.devices.online("radio-scanner") or not a.enabled[3]:
  clear()
  return
 if not active or not helm.pilot.seated or helm.page!="" or helm.extensions[1]>.0 \
   or f.mode in [f.Mode.LANDING,f.Mode.DEPARTING] or a.raid.pulling or a.deployed \
   or a.incoming>0 or a.hull<35. or a.shield<25. or a.fuel<a.JUMP_COST or a.transit>0 \
   or f.expedition.target>=0 or (f.landing.radio and f.landing.radio.visible) or helm.faces.landing:
  if _region>=0:_dark()
  return
 var region:int=f.expedition.region if f.expedition.region>=0 else Copy.Log.Atlas.chart_id(a.sector)
 var language:String=Monitor.Lang.current()
 if _seen==a.world.now and _region==region and _language==language:return
 if not is_instance_valid(_stand):_build(helm)
 if _region<0 and not panel.tune(_pilot,channel):
  clear()
  return
 var access:={"pilot":true}
 if f.expedition.region>=0:
  if not f.expedition.plan or f.expedition.plan.id!=region:
   _dark()
   return
  access.plan=f.expedition.plan
  access.book=ship.store.frontier
 else:
  access.contacts=a.contacts()
 _seen=a.world.now
 _region=region
 _language=language
 panel.present(_pilot,a.world,region,access)
 _stand.visible=not panel.info().channel.is_empty()
