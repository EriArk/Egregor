# SPDX-License-Identifier: GPL-3.0-or-later
extends "res://addons/avatar/avatar_client.gd"
## Reuse the SDK's bounded transport; checkout opens the host-owned review.
signal snapshot(method: String, value: Dictionary)
signal read_failed(method: String, reason: String)
signal connected
var world_key := "festival"
var has_counter := false
var has_festival := false
var has_checkout := false
var ready_for_reads := false

func lab_endpoint() -> String:
	var explicit := OS.get_environment("TRAINEROS_TEST_MARKET_ENDPOINT")
	if not explicit.is_empty():return explicit
	return OS.get_environment("XDG_RUNTIME_DIR").path_join("traineros-bazaar-lab/sdk/endpoint.json") if OS.has_environment("XDG_RUNTIME_DIR") else "user://market-lab/sdk/endpoint.json"

func use_lab(enabled: bool) -> void:
	use_endpoint(lab_endpoint() if enabled else "")

func use_endpoint(path: String) -> void:
	_fail("Switching market")
	endpoint_override=path
	connect_host()

func _init() -> void:
	app_id="org.traineros.bazaar.services"
	if "--test-market" in OS.get_cmdline_user_args():
		endpoint_override=lab_endpoint()
func disconnect_host() -> void:
	has_counter=false
	has_festival=false
	has_checkout=false
	ready_for_reads=false
	super.disconnect_host()
func checkout(args: Dictionary) -> bool:
	if not has_checkout or not ready_for_reads or not pending.is_empty():return false
	if world_key!="festival" and args.action in ["rent","build","weekly","buy","list","withdraw","reprice"]:
		args=args.duplicate();args.world=world_key
	_request("bazaar.checkout",args)
	pending[str(serial)].deadline=Time.get_ticks_msec()+180000
	return true

func read(method: String, args: Dictionary={}) -> bool:
	if not ready_for_reads or not pending.is_empty():return false
	if method not in ["bazaar.store","bazaar.world","bazaar.sellers","bazaar.costumes","bazaar.listings","bazaar.own_listings","bazaar.festival","bazaar.festival.attempt","bazaar.visit"]:return false
	if method=="bazaar.world" and world_key!="festival":args={"world":world_key}
	_request(method,args);pending[str(serial)].deadline=Time.get_ticks_msec()+20000;return true
func _packet(packet: Dictionary) -> void:
	if packet.has("event"):
		if packet.event in ["host.stopping","context.revoked"]:_fail("OctoFox OS account changed. Reconnect to refresh services.")
		return
	var id: String=packet.get("id","")
	if not pending.has(id):_fail("Unexpected service response");return
	var method: String=pending[id].method;pending.erase(id)
	if packet.has("error"):
		if method=="hello":_fail(str(packet.error.get("code","backend_unavailable")));return
		read_failed.emit(method,str(packet.error.get("code","backend_unavailable")));return
	var result=packet.get("result")
	if not result is Dictionary:_fail("Invalid service response");return
	if method=="hello":
		if result.get("capabilities",{}).get("bazaar.read")!=1:_fail("This OctoFox OS build has no Bazaar services yet.");return
		has_counter=result.get("capabilities",{}).get("bazaar.counter")==1
		has_festival=result.get("capabilities",{}).get("bazaar.festival")==1
		has_checkout=result.get("capabilities",{}).get("bazaar.checkout")==1
		profile_id=result.get("context",{}).get("profile","")
		if profile_id.is_empty():_fail("Choose a OctoFox OS profile first.");return
		ready_for_reads=true;connected.emit()
	else:snapshot.emit(method,result)
