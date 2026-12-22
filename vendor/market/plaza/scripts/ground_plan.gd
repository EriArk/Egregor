# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A plot contains only catalog keys and grid coordinates. Never paths or packed nodes.
const LIMIT:=128
const DIRECTIONS:=[Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
const PORTS:=["North","East","South","West","Plaza"]
const JOBS:=["shop","lab"]
const BASE_STAFF:=12
const MAX_STAFF:=16
var sites:Array=[0,0,0,0]
var reach:=80

func centre(slot:int) -> Vector2i:
	return DIRECTIONS[slot]*reach if slot>=0 else Vector2i.ZERO

func sector(p:Vector2) -> int:
	for i in 4:
		if p.distance_to(Vector2(centre(i)))<=12:return i
	return -1

func occupied(slot:int) -> bool:
	for row in rows:
		if sector(Vector2(row[1],row[2]))==slot:return true
	return false

const ROOM_HEIGHT:=3.18
const FITTINGS:=["table","bench","rug","bed","lamp","flag","pine"]
const CATALOG:={
	"loft":["Two-storey lodge",12,10,"Stairs, lift and balcony"],
	"hall":["Meeting hall",7,6,"Crew pavilion"],
	"gallery":["Gallery",6,4,"Covered promenade"],
	"gate":["Portal arch",4,1,"Pass underneath"],
	"wall":["Bulkhead screen",4,1,"Partition"],
	"cloth":["Textile pod",4,3,"Fabric display"],
	"food":["Tea pod",4,3,"Tea room"],
	"games":["Toy pod",4,3,"Toy collection"],
	"table":["Mess table",4,2,"Dining room"],
	"bench":["Crew bench",3,1,"Two seats"],
	"pool":["Lily pond",4,4,"Garden"],
	"tree":["Blossom tree",3,3,"Garden"],
	"pine":["Jade pine",3,3,"Garden"],
	"bed":["Hydroponic bed",3,1,"Garden"],
	"lamp":["Light column",1,1,"Lighting"],
	"flag":["Clan pennant",1,1,"Decoration"],
	"path":["Guide strip",2,2,"Ground"],
	"deck":["Deck plate",4,4,"Ground"],
	"rug":["Cabin rug",4,3,"Ground"],
	"shop":["Workshop",5,4,"Mechanic   ·   parts"],
	"lab":["Research lab",5,4,"Scientist   ·   data"],
	"quarters":["Crew quarters",6,4,"Two berths"],
	"receiver":["Resource receiver",3,2,"Inventory to clan storage"]
}
const TINTS:=["258b85","c9554b","5679b8","9966a9","eba94b"]
var rows:Array=[]
var history:Array=[]
var spawn:=Vector2(0,18)

static func surface(key:String) -> bool:
	return key in ["path","deck","rug"]

static func rect(item:Array) -> Rect2:
	var info:Array=CATALOG[item[0]]
	var extent:=Vector2(info[1],info[2]) if int(item[3])%2==0 else Vector2(info[2],info[1])
	return Rect2(Vector2(item[1],item[2])-extent*.5,extent)

static func valid(item:Variant) -> bool:
	if not item is Array or item.size() not in [5,6] or not item[0] is String or not CATALOG.has(item[0]):return false
	for i in range(1,5):
		if typeof(item[i]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(item[i]) or absf(item[i])>92 or item[i]!=int(item[i]):return false
	if item.size()==6 and (item[0] not in FITTINGS or typeof(item[5]) not in [TYPE_FLOAT,TYPE_INT] or (item[5]!=0 and item[5]!=1)):return false
	return item[3]>=0 and item[3]<4 and item[4]>=0 and item[4]<TINTS.size()

func crew_limit(skip:=-1) -> int:
	var slots:=BASE_STAFF
	for i in rows.size():
		if skip!=i and rows[i][0]=="quarters":slots+=2
	return mini(slots,MAX_STAFF)

func count_key(key:String) -> int:
	var qty:=0
	for row in rows:
		if row[0]==key:qty+=1
	return qty

static func layer(row:Array) -> int:
	return int(row[5])+1 if row.size()==6 else 0

static func fits(room:Array,part:Array) -> bool:
	if room[0] not in ["loft","hall"] or not layer(part):return false
	if room[0]=="hall" and layer(part)==2:return false
	var area:=rect(part)
	var span:=(area.get_center()-Vector2(room[1],room[2])).abs()*2+area.size
	if int(room[3])%2:span=Vector2(span.y,span.x)
	return span.x<=(7 if room[0]=="loft" else 4) and span.y<=(6 if room[0]=="loft" else 4)

func contents(index:int) -> Array:
	var inside:=[]
	if index>=0 and rows[index][0] in ["loft","hall"]:
		for i in rows.size():
			if fits(rows[index],rows[i]):inside.append(i)
	return inside

func relocated(index:int,dest:Array) -> Dictionary:
	var moved:={}
	for i in contents(index):
		var row:Array=rows[i].duplicate()
		var origin:Array=rows[index]
		var offset:=Vector2i(row[1]-origin[1],row[2]-origin[2])
		var turns:=posmod(dest[3]-origin[3],4)
		for j in turns:offset=Vector2i(offset.y,-offset.x)
		row[1]=dest[1]+offset.x;row[2]=dest[2]+offset.y
		row[3]=(row[3]+turns)%4
		moved[i]=row
	return moved

func may_remove(i:int) -> bool:
	if not contents(i).is_empty():return false
	return rows[i][0]!="quarters" or count_key("lab")+count_key("shop")<=crew_limit(i)

func conflict(item:Array,skip:=-1,loading:=false) -> String:
	if not valid(item):return "Unknown piece"
	var area:=rect(item)
	var slot:=sector(area.get_center())
	if slot>=0 and not sites[slot]:return "Connect this site first"
	var end:=(area.get_center()-Vector2(centre(slot))).abs()+area.size*.5
	if end.length()>(12. if slot>=0 else 23.8):return "Outside the building circle"
	if not surface(item[0]) and area.grow(1.5).has_point(spawn):return "Keep your arrival clear"
	if layer(item) and not rows.any(func(r):return fits(r,item)):
		return "Place inside a two-storey building" if layer(item)==2 else "Place inside a hall or two-storey building"
	var staff:=0
	for i in rows.size():
		if i!=skip and rows[i][0] in JOBS:staff+=1
		if i!=skip and layer(rows[i])==layer(item) and surface(rows[i][0])==surface(item[0]) and area.intersects(rect(rows[i])):
			return "Overlaps "+CATALOG[rows[i][0]][0]
	if not loading and item[0] in JOBS and staff>=crew_limit(skip):
		return "All 16 crew assigned" if staff>=MAX_STAFF else "Add crew quarters for two more workers"
	if rows.size()>=LIMIT and skip<0:return "Plot full"
	return ""

func at(point:Vector2,level:=0) -> int:
	var floor_index:=-1
	for i in rows.size():
		if layer(rows[i])==level and rect(rows[i]).has_point(point):
			if not surface(rows[i][0]):return i
			floor_index=i
	return floor_index

func restore(data:Array,terrain:String,ports:Array=[0,0,0,0]) -> bool:
	if data.size()>LIMIT:return false
	if ports.size()!=4:return false
	var check=new()
	for i in 4:
		if typeof(ports[i]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(ports[i]) or ports[i]<0 or ports[i]>3 or ports[i]!=int(ports[i]):return false
		check.sites[i]=int(ports[i])
	check.reach=64 if terrain=="station" else 80
	check.spawn=Vector2(0,23 if terrain=="station" else 18)
	# Members of the same floor may arrive in any order from the server.
	for row in data:
		if not valid(row):return false
	for indoor in [false,true]:
		for row in data:
			if (row.size()==6)!=indoor:continue
			if check.conflict(row,-1,true)!="":return false
			var clean:=[row[0],int(row[1]),int(row[2]),int(row[3]),int(row[4])]
			if indoor:clean.append(int(row[5]))
			check.rows.append(clean)
	if check.count_key("shop")+check.count_key("lab")>check.crew_limit():return false
	rows=check.rows;sites=check.sites;reach=check.reach
	spawn=check.spawn
	return true
