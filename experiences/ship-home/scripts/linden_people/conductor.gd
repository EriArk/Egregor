# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## A conversation belongs to the paid leg and the physical operator. The
## council, the schedule and the original ticket all keep their own clocks.
const Words=preload("words.gd")
const Lost=preload("../meridian_watch/baggage.gd")
const Line=Words.Line
const Sheet=preload("counterfoil.gd")
const Witness=preload("witness.gd")
const Punch=preload("../ticket_punch.gd")
const Owner=preload("../supper/receipt.gd")
const Save=preload("../yard_work/desk.gd")
const ASK:="ors/show"
const BACK:="ors/return"
const SIGN:="ferry_ors"
const ID:="linden/ors"

static func mount(boat)->void:
	var frame:=Sheet.mount(boat)
	if not frame:return
	# Keep the existing portrait's near-plane sweep clear of the bow wall.
	var slip:=Marker3D.new()
	slip.name="Paper"
	frame.add_child(slip)
	slip.position=Vector3(0,0,.18)
	# Bounce from the reading lamp. One local, shadowless light, only
	# during a conversation inside the passenger's actual car.
	var glow:=OmniLight3D.new()
	glow.name="ReadingLamp"
	glow.light_color=Color("ffe2b8")
	glow.light_energy=1.42
	glow.light_specular=.16
	glow.omni_range=2.54
	glow.omni_attenuation=1.36
	glow.visible=false
	frame.add_child(glow)
	glow.position=Vector3(.75,.57,.88)

static func near(boat,foot:Vector3)->bool:
	# The bench back reaches x = -.42. Talk from the open end of the
	# aisle without squeezing between the bench and the controls. Keep
	# the outer rail for the ticket and the boarding spot for the seat.
	if foot.x< -1.2 or foot.z> -1.26 or absf(foot.y)>.55:return false
	if boat.line_id not in [Line.IRIS,Line.LINK] or not boat.is_visible_in_tree():return false
	var w=boat.home.flight.avionics.world
	if boat.line_id!=Words.duty(w) or not Line.travelling(w.passage):return false
	return boat.roster_leg==w.passage.leg and boat.operator_seat.is_visible_in_tree() \
		and foot.distance_squared_to(boat.operator_seat.position)<=1.62*1.62

static func current(boat,stamp:Dictionary)->bool:
	if not is_instance_valid(boat) or boat.is_queued_for_deletion():return false
	var h=boat.home
	if not h.outside or not Owner.owner(h) or h.store.pilot.get_instance_id()!=stamp.owner or h.profile!=stamp.profile:return false
	var w=h.flight.avionics.world
	if w!=h.store.pilot.world or w.passage!=stamp.ticket or h.ferry!=boat:return false
	if not near(boat,boat.to_local(h.walker.global_position)) or not Line.valid(w.passage,w.now):return false
	if Line.route(w.passage)!=boat.line_id or w.now>=Line.arrival(w.passage)+Line.DWELL:return false
	if boat.line_id==Line.LINK and w.passage.get("plan","")!=w.corridor:return false
	var sheet=boat.get_node_or_null("TrialCounterfoil/Paper")
	return is_instance_valid(sheet) and sheet.is_visible_in_tree() and not sheet.is_queued_for_deletion() \
		and boat.operator_seat.get_parent()==boat and boat.operator_seat.get_node_or_null("Chubrik")!=null

static func start(boat)->void:
	var h=boat.home
	if h.speech.visible or not Owner.owner(h):return
	var w=h.flight.avionics.world
	var stamp:={"owner":h.store.pilot.get_instance_id(),"profile":h.profile,
		"ticket":w.passage.duplicate(true),"shown":not w.record.punch.is_empty()}
	if not current(boat,stamp):return
	h.walker.acknowledge(boat.operator_seat.global_position+Vector3.UP)
	_tell(boat,stamp,"welcome")

static func _tell(boat,stamp:Dictionary,part:String)->void:
	var h=boat.home
	var w=h.flight.avionics.world
	var actor:Node3D=boat.operator_seat
	var run:=Line.voyage(stamp.ticket)
	var note:String=Line.NAMES[boat.line_id]+"  ·  "+Words.R.CONTACTS[run.origin].name+" → "+Words.R.CONTACTS[run.dest].name
	var options:={"alive":current.bind(boat,stamp),"done":_finish.bind(boat,stamp,part),"note":note}
	var pages:Array=[]
	match part:
		"welcome":
			var repeat:bool=not w.record.waiting_room.is_empty()
			pages=[Words.t("again" if repeat else "hello")]
			options.choices=[{"id":ASK,"title":Words.t("show" if repeat else ("rook" if stamp.shown else "ask"))},
				{"id":BACK,"title":Words.t("ticket")}]
			if Lost.offered(w):options.choices.push_front({"id":Lost.ASK,"title":Lost.Text.t("who")})
		"find":
			pages=[Lost.Letters.t("case"),Lost.Letters.t("note")]
		"case":
			actor=Lost.show(boat,options)
			if not actor:return
			pages=[Lost.Letters.t("lining")]
		"ticket":pages=[Words.ticket_help(stamp.ticket)]
		"paper":
			actor=boat.get_node("TrialCounterfoil/Paper")
			options.height=0.
			pages=[Words.t("slip"),Words.t("stub")]
		"account":pages=[Words.t("hall"),Words.t("snap"),Words.t("sound")]
		_:return
	var previous:Camera3D=h.walker.counter_camera
	if not h.speech.begin(ID,Words.t("name"),pages,actor,options):
		if part=="case":Lost.close(boat)
		return
	boat.carry_portrait(actor,previous)
	boat.get_node("TrialCounterfoil/ReadingLamp").show()
	if part=="paper":Punch.ring(h)

static func _finish(answer:String,boat,stamp:Dictionary,part:String)->void:
	if not is_instance_valid(boat):return
	boat._finish_chat(answer)
	if part=="case":Lost.close(boat)
	if answer.is_empty() or not current(boat,stamp):return
	match part:
		"welcome":
			if answer==ASK:_tell(boat,stamp,"paper")
			elif answer==BACK:_tell(boat,stamp,"ticket")
			elif answer==Lost.ASK and Lost.offered(boat.home.flight.avionics.world):_tell(boat,stamp,"find")
		"find":
			if answer=="done" and Lost.offered(boat.home.flight.avionics.world):_tell(boat,stamp,"case")
		"case":
			if answer in [Lost.TAKE,Lost.SEND]:
				var result:=Lost.accept(boat.home,answer)
				if result!="":boat.home.notify(result)
		"paper":
			if answer=="done":_tell(boat,stamp,"account")
		"account":
			if answer=="done" and not _remember(boat.home,stamp):
				boat.home.notify(Words.t("failed"))

static func _remember(h,stamp:Dictionary)->bool:
	var w=h.flight.avionics.world
	var book=w.record
	if not book.waiting_room.is_empty():return true
	var proof:={"at":w.now,"shown":stamp.shown,"ticket":stamp.ticket.duplicate(true)}
	if not h.store.writable or not Witness.valid(proof,w.now,book.punch):return false
	var pin:String=h.store.tracked_job
	if pin==Words.KEY:h.store.tracked_job=""
	book.waiting_room=proof
	if Save.save_campaign(h):return true
	book.waiting_room={}
	h.store.tracked_job=pin
	return false
