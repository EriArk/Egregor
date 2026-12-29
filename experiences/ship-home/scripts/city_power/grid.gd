# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Island microgrid, kW on the AC bus and kWh behind the inverters.
## This is a dispatch calculation, not a second economic ledger. Every
## input comes from the island clock, the port or a vehicle in this scene.
const Biome = preload("../island_biome.gd")
const Channel = preload("../nearshore/channel.gd")
const SOLAR := 1940.
const TURBINES := 650.
const BASE := 364.
const BANK := 314.
const EFF := .92
const STANDBY := 1000.
const WATER_PLANT := 117.
var weather: Biome.Weather
var _period := 0.
var _offset := 0.
var _last := -1
var _flow := Vector3i(-1,-1,-1)
var _dock := false
var _key := -1
var _running := false
var _melt := false
var state := {}
var raw := {}
var _works_revision := -1

func _init() -> void:
	var region := Biome.describe("threshold-isle","ridge")
	_period = region.cycle
	_offset = region.offset
	weather = Biome.Weather.new(region.seed,region.biome)

# A solar transfer schedule keeps the protected minimum available at dawn
# and tops up at sunset. Site lighting, production and mobile loads switch
# independently. Restarting the client cannot reset or refill the bank.
func level(second: int) -> float:
	var hour := _offset+fposmod(float(second),_period)*24./_period
	return .56-.38*cos((hour-6.)*TAU/24.)

func dispatch(second: int, residents: int, vehicles: int, batch: bool, casting: bool,
		deliveries: int, docked: bool) -> Dictionary:
	weather.advance(second+.5)
	var hour := _offset+fposmod(second+.5,_period)*24./_period
	var elevation := sin((hour-6.)*TAU/24.)
	var sun := maxf(0.,elevation)*(1.-.68*weather.cloud)
	var wind := clampf(weather.wind.length(),0.,1.)
	var wind_kw := TURBINES*wind*wind*wind
	var pv_kw := SOLAR*sun
	var power := BASE+pv_kw+wind_kw
	var delta := BANK*3600.*(level(second+1)-level(second))
	var charge := maxf(0.,delta)/EFF
	var from_bank := maxf(0.,-delta)*EFF
	var street := 52.+(1.-smoothstep(-.08,.17,elevation))*84.
	var occupied := 139.+clampi(residents,0,125)*1.15
	var line := 24.+maxi(0,vehicles)*38.+maxi(0,deliveries)*12.
	var factory := 46.+(19. if docked else 0.)
	if batch:
		factory += 287. if casting else 217.
	var base_load := street+occupied+line+factory
	# Desalination and heat recovery take the surplus first. Soft loads
	# can yield, the medical, traffic and manufacturing buses cannot.
	var balance := power+from_bank-charge-base_load
	var pump := clampf(balance,28.,WATER_PLANT)
	var backup := maxf(0.,pump-balance)
	var spill := maxf(0.,balance-pump)
	return {"wind":wind,"sun":sun,"wind_kw":wind_kw,"pv_kw":pv_kw,"fixed_kw":BASE,
		"storage":level(second+1),"reserve":backup>.001,"active":batch,"cast":batch and casting,
		"industry_kw":factory,"mobility_kw":line,"community_kw":street+occupied,
		"reserve_kw":backup,"charge_kw":charge,"draw_kw":from_bank,"recovered_kw":spill,
		"supply_kw":power+from_bank+backup,"load_kw":base_load+pump+charge,
		"water_kw":pump,"at":second}

func step(world, service, parked: bool, arrivals: int) -> bool:
	var now: int = world.now
	var cars := 0
	if service and service.line:
		for car in service.line.cars:
			cars += int(car.moving)
	var residents: int = world.districts.get(Channel.HOME,{}).get("people",0)
	var flow := Vector3i(cars,arrivals,residents)
	var port: Dictionary = world.ports[str(Channel.HOME)]
	var active: bool = port.get("batch_due",0)>now
	var casting: bool = port.get("melt",{}).get("kind") == "assembling"
	var works = world.get("harbour_works")
	var revision: int = works.revision if works else -1
	if revision == _works_revision and now == _last and flow == _flow and parked == _dock and _running == active \
			and _melt == casting and world.get_instance_id() == _key:
		return false
	_key = world.get_instance_id()
	_last = now
	_flow = flow
	_running = active
	_melt = casting
	_dock = parked
	_works_revision = revision
	raw = dispatch(now,residents,cars,active,casting,arrivals,parked)
	state = works.feed(raw,parked,arrivals) if works else raw
	return true
