# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Self-contained exercise state. No live orders, connections or economic events.
const Regions=preload("egregore_regions.gd")
const Flight=preload("egregore_flight.gd")
const Level=preload("flight_assist.gd")
const LESSONS={
 "rings_sim":["Flight school","ship","Launch, steer through two rings and brake. The diamond marks your next gate."],
 "route_sim":["Plan a two-jump route","chart","Use the atlas to find Cinder Drift. Check range and fuel, then complete each jump."],
 "dock_sim":["Cruise & docking","pad","Cruise to the station, request a berth and bring the ship home."],
 "power_sim":["Engineering watch","modules","Move power into shields to survive a storm, then restore thrust."],
 "rescue_sim":["Answer a distress call","sos","Identify the escape pod, match its speed and transfer the passengers."],
 "duel_sim":["Drone encounter","shield","Track a moving hologram, break its shield and return to safe flight."],
 "sortie_sim":["Qualification flight","assigned","Link all six exercises in order. Retry just the current leg after a mistake."]}
const RUN=["rings_sim","route_sim","dock_sim","power_sim","rescue_sim","duel_sim"]
const FlightSystems=preload("ship_avionics.gd")
const Cruise=preload("school_flight/cruise_choice.gd")
const GATES=[Vector3(0,0,-55),Vector3(12,4,-123)]
const DEST=2
var drill:String
var sector:=0
var cursor:=0
var panel:=""
var route:Array[int]=[]
var fuel:=0.
var step:=0
var complete:=false
var failed:=""
var at:=Vector3.ZERO
var basis:=Basis.IDENTITY
var velocity:=Vector3.ZERO
var stick:=Vector2.ZERO
var rate:=Vector3.ZERO
var thrust:=0.
var throttle_set:=false
var cruise:=false
var pips:=[2,2,2]
var timer:=0.
var transition:=0.
var goal:=Vector3.ZERO
var shell:=100.
var integrity:=100.
var target:=100.
var deployed:=false
var locked:=false
var pulse:=0.
var hit:=0.
var impact:=0.
var report:=""
var report_time:=0.
var assisted:=true

func _init(id:String,simple:bool):
 drill=id;assisted=simple
 match drill:
  "rings_sim":goal=GATES[0]
  "route_sim":
   goal=Vector3(0,0,-120)
   fuel=FlightSystems.JUMP_COST*Regions.passage(0,DEST).size()
  "dock_sim":goal=Vector3(0,0,-1320)
  "power_sim":goal=Vector3(0,0,-170)
  "rescue_sim":goal=Vector3(5,0,-85)
  "duel_sim":goal=Vector3(0,0,-79)

func frozen() -> bool:return complete or not failed.is_empty()
func distance() -> float:return at.distance_to(goal)
func aligned() -> bool:return -basis.z.dot((goal-at).normalized())>.994

func note(text:String):
 report=text;report_time=2.3

func destination() -> String:
 if drill=="route_sim":return Regions.NAMES[route.front()] if not route.is_empty() else Regions.NAMES[sector]
 if drill=="rings_sim":return "Gate %02d"%clampi(step,1,2)
 if drill=="rescue_sim":return "Escape pod"
 if drill=="duel_sim":return "Holo drone"
 if drill=="power_sim":return "Field storm"
 return "Lantern Station"

func command(action:String):
 if frozen() or transition>0:return
 report_time=0.
 if action=="back":panel="";return
 if panel!="":
  if action==panel:panel="";return
  var signum:=1 if action in ["right","down"] else -1
  if panel=="chart":
   if action in ["left","right","up","down"]:cursor=posmod(cursor+signum,DEST+1)
   if action=="ok":
    if cursor!=DEST:note("Select Cinder Drift for this flight.");return
    route=Regions.passage(sector,cursor)
    if route.is_empty() or route.size()*FlightSystems.JUMP_COST>fuel:note("Check range and fuel.");return
    step=1;panel=""
  elif panel=="contacts":
   if action in ["left","right","up","down"]:cursor=1-cursor
   if action=="ok":
    if cursor==0:note("That transport’s just passing through. The SOS is from the pod.");return
    step=1;panel=""
  elif panel=="power":
   if action in ["up","down"]:cursor=posmod(cursor+signum,3)
   if action in ["left","right"]:
    var other:=(cursor+1)%3
    if (signum>0 and pips[other]==0) or (signum<0 and pips[other]==4):other=(cursor+2)%3
    if pips[cursor]+signum in range(5) and pips[other]-signum in range(5):
     pips[cursor]+=signum;pips[other]-=signum
    if step==0 and pips[0]>=3:step=1;transition=2.;panel=""
    elif step==2 and pips[1]>=3:panel="";complete=true
  return
 match drill:
  "rings_sim":
   if action=="act" and step==0:step=1
  "route_sim":
   if action=="chart" and step==0:panel="chart";cursor=sector
   elif action=="jump" or (action=="act" and assisted):
    if route.is_empty():note("Plot a route before jumping.");return
    if not Regions.linked(sector,route[0]) or fuel<FlightSystems.JUMP_COST:note("Check jump range.");return
    transition=2.25
  "power_sim":
   if action=="power":panel="power";cursor=0
  "dock_sim":
   if action=="cruise" and step<2 and (cruise or distance()>FlightSystems.HAIL_RANGE):cruise=not cruise
   elif action=="act":
    if step<2:
     if distance()>FlightSystems.HAIL_RANGE:note("Outside station range · close to 850 m.");return
     step=2;cruise=false
    elif step==2:
     if distance()>75 or velocity.length()>8:note("Approach within 75 m and brake to 8 m/s or less.");return
     step=3;transition=2.4
  "rescue_sim":
   if action=="contacts" and step==0:panel="contacts";cursor=0
   elif action=="act":
    if step==0:note("Identify the distress call in Contacts.")
    elif distance()>23 or velocity.length()>2:note("Approach slowly and hold position.")
    else:step=2;transition=1.6
  "duel_sim":
   if action=="deploy":
    deployed=not deployed
    if not deployed and target<=0:complete=true
   elif action=="lock" and deployed:
    if aligned():locked=true
    else:note("Centre the training drone first.")

func steer(dt:float,pad:Dictionary):
 stick=stick.move_toward(pad.axes,dt*5.)
 rate=Flight.turn_cmd(rate,stick,pad.roll,1.,dt)
 basis=(basis*Basis(Quaternion.from_euler(rate*dt))).orthonormalized()
 if assisted and is_zero_approx(pad.roll):basis=Level.level_basis(basis,dt)
 if drill=="duel_sim":return
 if pad.brake:cruise=false;thrust=0.;throttle_set=false
 elif pad.thrust>0:thrust=move_toward(thrust,pad.drive,dt*3.5);throttle_set=false
 elif pad.trim!=0:thrust=clampf(thrust+pad.trim*dt*.8,-.32,1.);throttle_set=true
 elif not throttle_set:thrust=0.
 var top:=Regions.CRUISE_SPEED if cruise else Cruise.NORMAL
 var move:=Vector3(pad.translate.x*8.,pad.translate.y*8.,-thrust*top)
 if drill=="dock_sim" and step==2:
  # The training collar limits closing speed during the final approach.
  move=move.limit_length(clampf((distance()-32.)*.45,0.,22.))
 var acceleration:=maxf(15.,velocity.length()*1.5) if pad.brake else (Cruise.CRUISE_ACCEL if cruise or velocity.length()>23 else 8.)
 velocity=velocity.move_toward(Vector3.ZERO if pad.brake else basis*move,dt*acceleration)
 at+=velocity*dt

func tick(dt:float,pad:Dictionary):
 if frozen():return
 report_time=maxf(0.,report_time-dt)
 pulse=maxf(0.,pulse-dt);hit=maxf(0.,hit-dt);impact=maxf(0.,impact-dt)
 if panel!="":return
 timer+=dt
 if transition>0:
  transition=maxf(0.,transition-dt)
  if drill=="dock_sim":at=at.lerp(goal+Vector3.BACK*10,dt/(transition+dt));velocity=Vector3.ZERO
  if transition>0:return
  match drill:
   "route_sim":
    sector=route.pop_front();fuel-=FlightSystems.JUMP_COST
    complete=route.is_empty();step+=1
   "power_sim":shell-=20;impact=.5;step=2
   _:complete=true
  return
 if drill in ["route_sim","power_sim"] or (step==0 and drill in ["rings_sim","rescue_sim"]):return
 var prev:=at
 steer(dt,pad)
 if distance()>1700:failed="Outside the practice area";return
 match drill:
  "rings_sim":
   if step<=2 and prev.z>goal.z and at.z<=goal.z:
    var crossing:=prev.lerp(at,(goal.z-prev.z)/(at.z-prev.z))
    if crossing.distance_to(goal)>9:failed="Missed the ring";return
    if step==1:goal=GATES[1]
    step+=1
   if step==3 and pad.brake and velocity.length()<1:complete=true
  "dock_sim":
   if cruise and velocity.length()>30:step=maxi(step,1)
   if step<2 and distance()<=FlightSystems.HAIL_RANGE:
    step=1;cruise=false
   if distance()<19:failed="Approach was too fast"
  "rescue_sim":
   if distance()<5:failed="Keep a little space around the pod"
  "duel_sim":
   goal=Vector3(10*sin(timer*.65),4*sin(timer*1.1),-79)
   if locked and not aligned():locked=false
   if target>0 and deployed and pad.fire>.35 and pulse<=0:
    pulse=.23
    if locked and aligned():target=maxf(0,target-12.5);hit=.2
   if target>0 and deployed and floori(timer/3.)>floori((timer-dt)/3.):
    impact=.45
    if shell>0:shell=maxf(0,shell-25.)
    else:integrity-=25.
    if integrity<=0:failed="Shields down · try again"

func cue() -> Array:
 if complete:return ["","Exercise complete","Return to the academy or repeat this lesson."]
 if failed!="":return ["retry",failed,"You can retry just this leg. Your own ship’s safe where you left it."]
 if report_time>0:return ["",report,"Try again or reset the exercise."]
 if transition>0:
  match drill:
   "route_sim":return ["","Jumping to "+destination(),"Watch the fuel reserve after each crossing."]
   "power_sim":return ["","Hold shield power","Here it comes. The shields are taking the hit."]
   "rescue_sim":return ["","Transferring the crew","Holding steady by the pod. Two seats ready for the crew."]
   _:return ["","Landing","Lantern Station has taken over for the final approach."]
 match panel:
  "chart":return ["select","Choose Cinder Drift","Too far for one jump. Check the route via Prism Shoal and the fuel for both legs."]
  "contacts":return ["select","Find the distress signal","Select the escape pod. The other contact is a passing transport."]
  "power":return ["edit","Raise shields to 3" if step==0 else "Restore engines to 3","The total stays at six. Select a row and transfer one unit."]
 match drill:
  "rings_sim":
   if step==0:return ["act","Launch from the pad","Fly through the turquoise ring, then the amber one. Brake to a stop beyond it."]
   if step<3:return ["fly","Pass through ring %d"%step,"Steer towards the diamond. Use short bursts of thrust."]
   return ["brake","Stop the ship","Hold the brake until speed drops below 1 m/s."]
  "route_sim":
   if step==0:return ["chart","Open the atlas","Plan a flight from Lantern Reach to Cinder Drift."]
   return ["jump","Jump to "+destination(),"The next leg is aligned. One command per jump."]
  "power_sim":return ["power","Open Power","Storm closing in. The shields need more power." if step==0 else "Storm’s past. Power up the engines for departure."]
  "rescue_sim":
   if step==0:return ["contacts","Open Contacts","Two contacts nearby. Which one’s calling for help? Check before you close in."]
   if distance()<=23 and velocity.length()<=2:return ["act","Transfer the survivors","Close enough. Confirm the transfer to bring both survivors aboard."]
   if distance()<=35 and velocity.length()>2:return ["brake","Match the pod’s speed","Brake below 2 m/s. Leave at least five metres of space."]
   return ["fly","Approach the escape pod","Brake about 35 m out. Stop between 5 and 23 m away."]
  "dock_sim":
   if step<2:
    if distance()<=FlightSystems.HAIL_RANGE:return ["act","Request a landing pad","The station will accept your request in range."]
    if cruise:
     if thrust<=0.:return ["fly","Apply cruise thrust","Build up speed to begin the approach."]
     return ["cruise",Cruise.t("Exit cruise"),Cruise.t("Cruise ends at 850 m. Request a pad there.")]
    if step==1:return ["fly","Close to 850 m","The station will accept your request in range."]
    var span:=distance()-FlightSystems.HAIL_RANGE
    var speed:=velocity.dot(at.direction_to(goal))
    var times:=[Cruise.clock(Cruise.seconds(span,speed,Regions.CRUISE_SPEED,Cruise.CRUISE_ACCEL)),
     Cruise.clock(Cruise.seconds(span,speed,Cruise.NORMAL,8.))]
    return ["cruise",Cruise.t("To radio range · cruise ≈%s · normal ≈%s")%times,
     Cruise.t("No fuel used in practice. Request a pad at 850 m.")]
   if distance()>75:return ["fly","Approach the pad","The collar limits speed. Brake within 75 m."]
   if velocity.length()>8:return ["brake","Slow down","Brake to 8 m/s or less."]
   return ["act","Begin landing","Lantern Station has a pad waiting for you."]
  "duel_sim":
   if target<=0:return ["deploy","Stow the emitters","The drone’s gone dark. Once the emitters are in, you’re done."]
   if not deployed:return ["deploy","Deploy the emitters","The hologram can hit your practice ship. First it wears down the shields, then it hits the hull."]
   if not locked:return ["lock","Centre and lock the drone","Keep it inside the circle. A wide turn breaks the lock."]
   return ["fire","Track the hologram","The first half of its energy is the shield. Keep the contact centred."]
 return []
