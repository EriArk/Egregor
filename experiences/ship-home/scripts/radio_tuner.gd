# SPDX-License-Identifier: GPL-3.0-or-later
extends "instrument_panel.gd"
const Band=preload("radio_band.gd")
const Siskin=preload("siskin/radio.gd")
const Pointer=preload("menu_pointer.gd")
const PAD_MOUSE:=Vector2i(Pointer.DEVICE,-1)
const H=preload("instrument_hardware.gd")
const Type=preload("station_paper.gd")
const DIAL=Vector2(964,205)
const SCREEN=Rect2(47,50,709,249)
const TINT=Color("79f8da")
const BRASS=Color("f4cd89")
const DISTRESS=Color("ff9081")
const KEY_CENTRE:=Vector2(780,165)
var scan_button:Button
var memory:Button
var saved_count:=0
var pc
var band:=Band.new()
var sound:=preload("radio_sound.gd").new()
const Search=preload("radio_search.gd")
var search:=Search.new()
var mhz:float:
 get:return search.position.x
var picked:Dictionary={}
const Filters=preload("radio_filters.gd")
var filters:=Filters.new()
var decoding:String:
 get:return filters.carrier
var elapsed:float:
 get:return filters.elapsed
# The save commits at 100%. Keep the final readout visible briefly before
# showing the offer, even when a controller button is still held.
const COMPLETE_HOLD:=.75
var showing_complete:=false
var reveal_in:=0.
var stop_until:=0.
var locked:=""
var clock:=0.
var refresh_in:=0.
var repaint:=0.
var last_pad:=false
var guide:=""

func setup(computer):
 pc=computer
 scan_button=hit(Rect2(KEY_CENTRE-Vector2.ONE*55.,Vector2.ONE*110.),"Scan 360°",activate)
 memory=hit(Rect2(493,29,227,47),"For later",func():pc.select(0))
 for b in [memory,scan_button]:
  for state in ["hover","pressed","hover_pressed"]:b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
 add_child(sound)
 hide()
 visibility_changed.connect(stop_if_hidden)

func stop_if_hidden():
 if not is_visible_in_tree():silence()

func silence():
 sound.silence()
 reset_filters()
 search.clear();locked=""

func present():
 saved_count=pc.items.filter(func(row):return row.has("signal_offer") or Siskin.ticket(row)).size()
 memory.accessibility_name="For later" if saved_count else "Traffic"
 if pc.items.any(Siskin.ticket):memory.accessibility_name=Siskin.t("Records")
 position=Vector2(60,92)
 size=Vector2(1160,496)
 scan_button.position=KEY_CENTRE-Vector2.ONE*55.+Vector2.DOWN*48.
 show()
 resample()
 update_display()

func linked()->bool:
 return pc.ship.flight.avionics.world.calls.download==filters

func resample():
 if showing_complete:return
 var a=pc.ship.flight.avionics
 var link:Filters=a.world.calls.download
 if link:
  if link!=filters or picked.get("key")!=link.carrier:
   filters=link
   search.clear();locked=""
   var kind:="siskin" if link.carrier==Siskin.KEY else "request"
   search.position.x=Band.frequency(link.sector,kind,link.carrier)
   picked={"kind":kind,"key":link.carrier,"tone":link.tone,"density":link.density,"power":1.,"mhz":mhz}
  refresh_in=.4
  return
 band.sample(a)
 refresh_in=.4
 if a.enabled[2] and a.transit<=0:search.sync(a.sector,band.channels)
 else:search.clear()
 picked=search.nearest(band) if decoding=="" and locked=="" else band.closest(mhz)
 if decoding!="" and (search.region!=a.sector or picked.get("key")!=decoding or not ready_to_lock()):
  reset_filters();pc.notice.text="Signal lost. Tune again."
 if locked!="" and (search.region!=a.sector or picked.get("key")!=locked or not ready_to_lock()):
  locked="";pc.notice.text="Signal lost. Tune again."

func ready_to_lock()->bool:
 return Band.aligned(mhz,picked)

func update_display():
 var a=pc.ship.flight.avionics
 var retry:=decoding!="" and filters.retry
 var online:bool=a.enabled[2] and a.transit<=0
 var sweeping:=search.age>=0 and search.age<Search.PULSE
 scan_button.visible=decoding=="" and locked==""
 memory.visible=scan_button.visible and pc.items.size()>1
 scan_button.disabled=not online or sweeping
 var active:=linked()
 var stopping:=clock<stop_until
 pc.action.visible=active or (online and locked!="")
 pc.action.disabled=not pc.action.visible
 pc.action.text="Retry save" if retry else "Set course" if locked!="" else ""
 if active and not retry:pc.action.text="Confirm discard" if stopping else "Stop download"
 if pc.notice.text=="" or pc.notice.text==guide:
  guide=""
  if active and not retry:
   if stopping:guide="Discard all received data?"
   elif not a.world.calls.connected(a) or filters.efficiency()<=0.:guide="Reception paused. Your progress is safe."
   else:guide="You can leave. Reception continues on the ship."
  elif scan_button.visible and online:
   var pads=pc.ship.prompts
   guide="Drag the dials or scroll over them   ·   Shift for fine steps"
   if pads.gamepad:guide="Left stick  ↔   ·   Right stick  ↕   ·   D-pad to trim"
   if pads.touch:guide="Drag each dial to tune the receiver."
  pc.notice.text=guide
 var clarity:=Band.quality(mhz,picked)
 var audible:=picked
 if decoding!="":
  var q:=filters.quality()
  clarity*=.05+.23*q.x+.72*q.y*q.x
 elif locked=="":
  clarity=search.proximity(picked)*.62
  if clarity<=0:audible={}
 if active and not a.world.calls.connected(a):sound.silence()
 else:sound.mix(a,audible,clarity)
 queue_redraw()

func reset_filters():
 showing_complete=false;reveal_in=0.
 filters.release()
 filters=Filters.new()
 stop_until=0.

func back()->bool:
 if linked():
  pc.close()
  return true
 if showing_complete:
  reset_filters();pc.refresh();pc.select(pc.items.size()-1);return true
 if locked=="" and decoding=="":return false
 reset_filters();search.clear()
 locked="";pc.notice.text="";update_display()
 return true

func stop_download():
 if not linked() or filters.retry:return
 if clock>=stop_until:
  stop_until=clock+4.;update_display();return
 var a=pc.ship.flight.avionics
 a.world.calls.download=null
 if not pc.save_order():
  a.world.calls.download=filters
  pc.ship.store.region_state=a.world.snapshot()
  pc.notice.text="Could not discard. Reception continues."
  stop_until=0.;update_display();return
 reset_filters();search.clear();resample()
 pc.notice.text="";update_display()

func activate():
 if decoding!="":
  if filters.retry:
   filters.retry=false;pc.notice.text="";advance_decode(0.)
  elif linked():stop_download()
  return
 var a=pc.ship.flight.avionics
 if not a.enabled[2] or a.transit>0:return
 var course:=locked
 resample()
 if course!="":
  if locked==course:
   var tracked:bool=a.navigate_to(picked.source)
   pc.notice.text="Course set  ·  "+Band.readout(a,picked)[0] if tracked else "Contact unavailable"
 elif search.age<0 or search.age>=Search.PULSE:
  pc.notice.text=""
  search.sweep(a.sector,band.channels)
  sound.ping()
  for row in band.channels:
   if row.kind=="request":sound.call_clip(row)
 update_display()

func acquire():
 var key:=search.tracking
 resample()
 if key=="" or search.tracking!=key or key!=picked.get("key"):return
 search.position.x=picked.mhz;pc.notice.text=""
 search.release()
 filters.begin(picked,pc.ship.flight.avionics.sector)
 update_display()

func advance_decode(delta:float):
 if decoding=="" or filters.retry or showing_complete:return
 var a=pc.ship.flight.avionics
 if filters.density>=0:
  if not linked():
   if delta<=0. or filters.efficiency()<=0.:return
   if not a.world.calls.link(a,filters):
    reset_filters();pc.notice.text="Signal lost. Tune again.";resample();update_display();return
  advance_link(a,delta,true)
  return
 filters.receive(delta)
 if not filters.complete():return
 var key:=decoding
 resample()
 if decoding==key:reset_filters();locked=key
 update_display()

# Called from one path per frame, including while the control is hidden.
# The world owns the link. Only the operator at the filters sees a ticket.
func advance_link(a,delta:float,attended:bool):
 var calls=a.world.calls
 var link:Filters=calls.download
 if not link or link.retry or not calls.connected(a):return
 link.receive(delta)
 if not link.complete():
  if link.efficiency()>0.:link.stalled=0.
  else:link.stalled+=delta
  if not attended and link.stalled>=5. and not link.warned:
   link.warned=true
   pc.ship.notify("Signals · Reception paused. Check the filters at the desk.")
  return
 var story:=link.carrier==Siskin.KEY
 if not calls.commit(a,link,pc.save_order):
  if not link.retry:return
  pc.ship.store.region_state=a.world.snapshot()
  if attended:
   pc.notice.text=Siskin.t("Could not save signal. Try again.") if story else "Could not save signal. Try again."
   update_display()
  elif story:pc.ship.notify(Siskin.t("Recording buffered. Retry saving at the scanner."))
  else:pc.ship.notify("Signals · Download buffered. Retry save at the scanner.")
  return
 if not attended:
  pc.ship.notify(Siskin.t("Siskin · Distress recording saved at the scanner") if story else "Signal decoded · Journal → For later")
  return
 showing_complete=true;reveal_in=COMPLETE_HOLD
 sound.silence();pc.notice.text=""
 pc.action.hide();pc.action.disabled=true;pc.action.text=""
 queue_redraw()

func show_message():
 var key:=decoding
 reset_filters()
 pc.refresh()
 var index:int=pc.items.find_custom(func(row):return row.get("id_check")==key)
 if index>=0:pc.select(index)

func _process(delta:float):
 if not pc or not pc.ship:return
 if not is_visible_in_tree() or pc.page!=pc.SIGNALS:
  var avionics=pc.ship.flight.avionics
  if avionics.world.calls.download and not pc.ship.paused and not pc.ship.suspended_for_focus:
   advance_link(avionics,delta,false)
  return
 if pc.ship.paused or pc.ship.suspended_for_focus:
  filters.release();sound.silence();search.release();refresh_in=0.;return
 if showing_complete:
  reveal_in-=delta
  if reveal_in<=0.:show_message()
  return
 var a=pc.ship.flight.avionics
 clock+=delta
 refresh_in-=delta
 repaint-=delta
 var pad=pc.ship.prompts
 var pointing:=Pointer.steering()
 if not pointing:_release_pad_mouse()
 if not pad.gamepad or pad.active_pad<0:search.triggers=Vector2.ZERO
 if refresh_in<=0 or (not a.enabled[2] or a.transit>0) and not band.channels.is_empty():
  resample();update_display()
 # Consuming a motion in MenuPad does not change the axes polled here.
 var sticks:=Vector2.ZERO
 if pad.gamepad and pad.active_pad>=0:
  sticks.x=Input.get_joy_axis(pad.active_pad,JOY_AXIS_LEFT_X)
  if not pointing:
   if decoding!="":sticks.y=Input.get_joy_axis(pad.active_pad,JOY_AXIS_RIGHT_X)
   else:sticks.y=-Input.get_joy_axis(pad.active_pad,JOY_AXIS_RIGHT_Y)
 if decoding!="":
  if not filters.retry:filters.steer(sticks,delta)
  if repaint<=0 or last_pad!=pad.gamepad:
   last_pad=pad.gamepad;repaint=.05;update_display()
  advance_decode(delta)
  return
 if can_search():
  search.steer(sticks,delta,picked)
  picked=search.nearest(band)
  if search.advance(delta,picked):acquire()
 if repaint<=0. or last_pad!=pad.gamepad:
  last_pad=pad.gamepad;repaint=.05
  update_display()

func can_search()->bool:
 var a=pc.ship.flight.avionics
 return locked=="" and a.enabled[2] and a.transit<=0

func input(event:InputEvent)->bool:
 if showing_complete:return not (event.is_action_pressed("cancel_ship") or event.is_action_pressed("ui_cancel"))
 if decoding!="":
  if linked() and event.is_action_pressed("pick_item"):
   stop_download();return true
  if not filters.input(event):return false
 elif not can_search() or not search.input(event):return false
 else:picked=search.nearest(band)
 if not event is InputEventJoypadMotion:update_display()
 return true

func release_pointer()->void:
 search.grips.clear()
 filters.grips.clear()

# MenuPointer can cancel a drag without sending mouse-up. A change of
# input source must not release other fingers or interrupt reception.
func _release_pad_mouse()->void:
 search.grips.erase(PAD_MOUSE)
 filters.grips.erase(PAD_MOUSE)

func pointer(event:InputEvent)->bool:
 if showing_complete or event.device==InputEvent.DEVICE_ID_EMULATION:return false
 if event.device!=Pointer.DEVICE:_release_pad_mouse()
 var p:Vector2=get_global_transform_with_canvas().affine_inverse()*event.position
 p.y-=(size.y-400.)*.5
 if decoding!="":
  if not filters.pointer(event,p):return false
 elif not can_search() or not search.pointer(event,p):return false
 else:picked=search.nearest(band)
 update_display()
 return true

func label_at(p:Vector2,s:String,w:int,px:int,ink:Color,align:=HORIZONTAL_ALIGNMENT_LEFT):
 Type.print_at(self,p,s,w,px,ink,align,800)

func _draw():
 if not is_visible_in_tree():return
 var a=pc.ship.flight.avionics
 var online:bool=a.enabled[2] and a.transit<=0
 var dial_colour:=TINT
 var y:=(size.y-400.)*.5
 # Brushed metal, inset glass and physical controls stay in the console frame.
 H.bezel(self,Rect2(Vector2.ZERO,size),25,Color("76939a"))
 H.plate(self,Rect2(12,12,1136,size.y-24),16,Color("24404a"),Color("102831"))
 for x in [29.,1131.]:
  for sy in [30.,size.y-30.]:H.screw(self,Vector2(x,sy),x+sy)
 H.vents(self,Vector2(888,32),20)
 H.vents(self,Vector2(888,size.y-46),20)
 memory_key()
 draw_set_transform(Vector2(0,y))
 if (online or showing_complete or linked()) and decoding!="":
  filter_panel(y)
  draw_set_transform(Vector2.ZERO)
  return
 if locked=="" or not online:
  search_panel(y)
  draw_set_transform(Vector2.ZERO)
  return
 H.bezel(self,SCREEN,14,Color("587d82"))
 var message:=Band.readout(a,picked)
 S.Icons.draw(self,"radio",Vector2(103,107),39,TINT)
 label_at(Vector2(141,117),message[0],412,30,S.INK)
 label_at(Vector2(537,116),"%.1f MHz"%mhz,188,22,TINT,HORIZONTAL_ALIGNMENT_RIGHT)
 draw_line(Vector2(80,144),Vector2(726,144),S.LINE,2.)
 Type.lines(self,Rect2(83,157,625,82),message[1],22,S.INK,700)
 waveform()
 var level:=Band.quality(mhz,picked)*float(picked.get("power",0.))
 H.meter(self,Rect2(59,320,377,15),level,36,TINT)
 label_at(Vector2(465,335),"Locked",141,20,dial_colour)
 label_at(Vector2(619,335),"%d %%"%roundi(level*100),123,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 label_at(Vector2(59,378),"Go back to scan another frequency.",705,19,S.MUTED)
 draw_line(Vector2(787,32),Vector2(787,368),Color("0b1e29"),2.)
 draw_line(Vector2(790,32),Vector2(790,368),Color("38535b"))
 knob(dial_colour,remap(mhz,Band.LOW,Band.HIGH,-PI*1.28,PI*.28))
 label_at(Vector2(839,343),"TUNE",250,18,BRASS,HORIZONTAL_ALIGNMENT_CENTER)
 draw_set_transform(Vector2.ZERO)

func waveform():
 # The carrier has a real waveform. Show the next tenth of a second.
 var clip:=sound.voice.stream as AudioStreamWAV
 if not clip or not sound.voice.playing:return
 var samples:=clip.data
 var start:=int(sound.voice.get_playback_position()*clip.mix_rate)
 draw_line(Vector2(83,261),Vector2(708,261),Color(TINT,.25),1.)
 for i in 156:
  var value:=0
  for j in 8:
   var sample:=(start+i*8+j)%clip.loop_end
   value=maxi(value,absi(samples.decode_s16(sample*2)))
  var h:=maxf(.7,value/1024.)
  draw_line(Vector2(83+i*4,261-h),Vector2(83+i*4,261+h),TINT,2.)

func signal_peak()->Dictionary:
 for row in band.channels:
  if row.kind=="request":return row
 return {}

func siskin_peak()->Dictionary:
 for row in band.channels:
  if row.key==Siskin.KEY:return row
 return {}

func search_panel(y:float):
 var c:=Vector2(242,200)
 var pads=pc.ship.prompts
 var online:=can_search()
 var sweeping:=search.age>=0 and search.age<Search.PULSE
 var close:=search.proximity(picked)>0.
 var centred:=search.tracking!=""
 var ink:=BRASS if search.revealed(signal_peak()) else TINT
 if search.revealed(siskin_peak()):ink=DISTRESS
 H.bezel(self,Rect2(c-Vector2.ONE*178.,Vector2.ONE*356.),176.,Color("ba9161"))
 draw_circle(c,163,Color("06181f"),true,-1,true)
 for r in range(156,0,-12):draw_circle(c,r,Color(TINT,.008))
 for i in 72:
  var d:=Vector2.from_angle(i*TAU/72.)
  draw_line(c+157*d,c+(146 if i%3==0 else 152)*d,Color(TINT,.68 if i%3==0 else .28),1.5,true)
 for i in 4:
  var dir:=Vector2.from_angle(i*PI*.5)
  draw_line(c+28*dir,c+143*dir,Color(TINT,.36),1.5,true)
  draw_line(c+14*dir,c+25*dir,S.INK,2.,true)
  draw_arc(c,20.,i*PI*.5+.18,(i+1)*PI*.5-.18,18,TINT if centred else S.INK,2.,true)
 for radius in [52.,94.,136.]:draw_arc(c,radius,0,TAU,128,Color(TINT,.26),1.2,true)
 if sweeping:
  var t:=search.age/Search.PULSE
  var front:=158.*(1.-pow(1.-t,1.65))
  draw_circle(c,front,Color(TINT,.13*(1.-t)),true,-1,true)
  for i in 16:
   if front>3*i:draw_arc(c,front-3*i,0,TAU,128,Color(TINT,(1.-i/16.)*(1.-t*.82)*.45),3.2,true)
  draw_arc(c,front,0,TAU,128,Color("ddfff5",1.-t*.66),2.,true)
  draw_circle(c,36.*(1.-t)+3.,Color(TINT,.7*(1.-t)),true,-1,true)
 elif search.age>=Search.PULSE:
  bearings(c)
 if centred:draw_arc(c,32.,-PI*.5,TAU*search.elapsed/Search.HOLD-PI*.5,64,TINT,5.,true)
 draw_line(Vector2(455,38),Vector2(455,362),Color("0b1e29"),2.)
 draw_line(Vector2(458,38),Vector2(458,362),Color("38535b"))
 for i in 2:
  var centre:Vector2=Search.CENTRES[i]
  var tint:=Color("8cccf8") if i==0 else BRASS
  var title:="Frequency" if i==0 else "Elevation"
  if not pads.touch:
   if pads.gamepad:title+="   LS" if i==0 else "   RS"
   title+="  ← →" if i==0 else "  ↑ ↓"
  label_at(Vector2(centre.x-138,54),title,276,21,tint,HORIZONTAL_ALIGNMENT_CENTER)
  var angle:=remap(mhz,Band.LOW,Band.HIGH,-PI*1.28,PI*.28) if i==0 else remap(search.position.y,-90.,90.,-PI*1.28,PI*.28)
  draw_set_transform(Vector2(0,y)+centre-DIAL*.69,0,Vector2.ONE*.69)
  knob(tint,angle)
  draw_set_transform(Vector2(0,y))
  var value:="%.2f MHz"%mhz if i==0 else "%+.1f°"%search.position.y
  label_at(Vector2(centre.x-125,277),value,250,23,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 scan_key(online,sweeping)
 var text:="Press SCAN to search for signals"
 if not online:text="Power up sensors to scan" if not pc.ship.flight.avionics.enabled[2] else "Reception resumes on arrival"
 elif sweeping:text="Scanning…"
 elif centred:text="Hold steady   ·   %.1f s"%(Search.HOLD-search.elapsed)
 elif close:text="Keep the dot inside the crosshair"
 elif search.age>=0.:
  if search.echoes.is_empty():text="No signals in range"
  elif ink==DISTRESS:text=Siskin.t("Red arrow · Distress call")
  elif ink==BRASS:text="Follow the gold arrow to a call"
  else:text="Follow a blue arrow for local traffic"
 H.plate(self,Rect2(493,300,574,58),13,Color("091b25"),Color("112d36"))
 H.lamp(self,Vector2(521,329),ink,online)
 label_at(Vector2(544,337),text,506,21,ink if online else S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)

func memory_key():
 if not memory.visible:return
 var r:=memory.get_rect()
 H.plate(self,r.grow(4),14,H.SHADOW,Color("58737a"))
 H.plate(self,r.grow(2),12,Color("030e17"),Color("0b171e"))
 H.plate(self,r,10,Color("735139"),Color("563421"))
 if not memory.button_pressed:r.position.y-=3.
 H.plate(self,r,10,Color("fedda0"),Color("b87f4b"))
 H.plate(self,r.grow(-2),8,Color("44606a") if memory.is_hovered() else Color("314b53"),Color("132631"))
 var c:=r.get_center()
 S.Icons.draw(self,"clock",c-Vector2(86,0),24,BRASS)
 label_at(c+Vector2(-64,7),memory.accessibility_name,105,19,S.INK)
 H.plate(self,Rect2(c+Vector2(49,-15),Vector2(54,30)),6,Color("041216"),Color("10272a"))
 label_at(c+Vector2(49,7),str(saved_count if saved_count else pc.items.size()-1),54,20,BRASS,HORIZONTAL_ALIGNMENT_CENTER)

func scan_key(online:bool,sweeping:bool):
 # Spring-loaded enamel cap inside a fixed brass collar. The travel and
 # return follow the same pulse clock as the wave, including on a controller.
 var down:=scan_button.button_pressed or sweeping
 var hot:=online and (down or scan_button.is_hovered())
 var depth:=1. if down else 0.
 if sweeping:depth=1.-smoothstep(.15,.47,search.age)
 var centre:=KEY_CENTRE
 var cap:=centre+Vector2.DOWN*(depth*6.-3.)
 for layer in [[56.,3.,"06141d"],[55.,0.,"06141b"],[52.,0.,"75442f"],[48.,0.,"132731"],[44.,0.,"03111b"]]:
  draw_circle(centre+Vector2.DOWN*layer[1],layer[0],Color(layer[2]),true,-1,true)
 draw_arc(centre,50.,-PI,.0,64,Color("f0c189"),4.,true)
 draw_arc(centre,50.,.0,PI,64,Color("ad714e"),4.,true)
 draw_arc(centre,53.,-2.51,-.63,36,Color("ffdfb0"),1.5,true)
 var lit:=Color("aeffeb") if hot else TINT if online else H.STEEL
 draw_arc(centre,44.,0,TAU,96,Color(lit,.36 if hot else .16),6.,true)
 draw_arc(centre,44.,0,TAU,96,lit,1.6,true)
 draw_circle(centre+Vector2.DOWN*5.,39.,Color("09242a"),true,-1,true)
 draw_circle(centre+Vector2.DOWN*4.,38.,Color("104646"),true,-1,true)
 var tint:=Color("399c90") if hot else Color("24736f") if online else Color("42595c")
 H.plate(self,Rect2(cap-Vector2.ONE*38.,Vector2.ONE*76.),37.8,tint.lightened(.32),tint.darkened(.45))
 draw_arc(cap,36.5,-PI,-.15,40,Color("b7fff0",.51),1.6,true)
 draw_arc(cap,32.,-2.47,-.85,32,Color("caffe9",.15),4.,true)
 var paint:=Color("e2fff7") if online else H.STEEL
 draw_circle(cap,4,paint,true,-1,true)
 for i in 3:
  var r:=10.+6.*i
  var part:=2.6 if i==0 else 2.25 if i==1 else 1.95
  draw_arc(cap,r,-PI*.5-part,-PI*.5+part,48,paint,2.6,true)
 if sweeping:draw_arc(centre,55.,-PI*.5,TAU*search.age/Search.PULSE-PI*.5,80,lit,3.5,true)
 label_at(centre+Vector2(-68,85),"SCAN 360°",136,18,lit,HORIZONTAL_ALIGNMENT_CENTER)

func bearings(c:Vector2):
 # Same approximate bearing can lead to several sources. Stack those arrows
 # along the radius so a quiet blue echo can never cover a gold request.
 var stack:={}
 for row in band.channels:
  if not search.revealed(row):continue
  var rel:=search.offset(row)
  var tint:=BRASS if row.kind=="request" else Color("8cdcf4")
  if row.key==Siskin.KEY:tint=DISTRESS
  if rel.length()<Search.NEAR:
   var p:=c+rel*104.
   for i in range(4,0,-1):draw_circle(p,6+i*3,Color(tint,.09),true,-1,true)
   draw_circle(p,7,tint,true,-1,true)
   draw_circle(p,3,S.INK,true,-1,true)
   continue
  var sector:=posmod(roundi(rel.angle()*24./TAU),24)
  var depth:int=stack.get(sector,0)
  stack[sector]=depth+1
  var v:=Vector2.from_angle(sector*TAU/24.)
  var tip:=c+v*(137.-depth*17.)
  var base:=tip-v*11.
  var side:=v.orthogonal()*10.
  var arrow:=PackedVector2Array([base-side,tip,base+side])
  draw_polyline(arrow,Color(tint,.14),10.,true)
  draw_polyline(arrow,tint,4.,true)

func knob(ink:Color,angle:float,circular:=false):
 var start:float=-PI*.5 if circular else -PI*1.28
 var end:float=start+TAU if circular else PI*.28
 draw_arc(DIAL,129,start,end,96,Color("0d2129"),7.,true)
 draw_arc(DIAL,129,start,angle,96,ink,3.,true)
 for i in 61:
  var dir:=Vector2.from_angle(lerpf(start,end,i/60.))
  draw_line(DIAL+dir*112.,DIAL+dir*(124. if i%5==0 else 118.),ink if i%5==0 else H.STEEL,2.)
 draw_circle(DIAL+Vector2.DOWN*9.,105,Color("05111c"),true,-1,true)
 draw_circle(DIAL,105,Color("081b23"),true,-1,true)
 draw_circle(DIAL,99,Color("81492c"),true,-1,true)
 for i in 96:
  var v:=Vector2.from_angle(TAU*i/96.)
  draw_line(DIAL+v*90.,DIAL+v*98.,Color("edbd85").lerp(Color("854a30"),v.y*.46+.5),3.)
 H.plate(self,Rect2(DIAL-Vector2(91,91),Vector2(182,182)),91,Color("ffd7a4"),Color("ae6742"))
 H.plate(self,Rect2(DIAL-Vector2(85,85),Vector2(170,170)),85,Color("47616a"),Color("0d222f"))
 for radius in range(56,82,4):draw_arc(DIAL,radius,0,TAU,96,Color("152d36"),1.3,true)
 H.plate(self,Rect2(DIAL-Vector2(55,55),Vector2(110,110)),55,Color("102330"),Color("233c46"))
 S.Icons.draw(self,"tune" if circular else "radio",DIAL,46,ink)
 var d:=Vector2.from_angle(angle)
 draw_line(DIAL+d*62.,DIAL+d*104.,Color(ink,.20),14.,true)
 draw_line(DIAL+d*62.,DIAL+d*104.,ink,5.,true)

func filter_panel(y:float):
 var q:=filters.quality()
 var a=pc.ship.flight.avionics
 var offline:bool=linked() and not a.world.calls.connected(a)
 var receiving:=not offline and filters.efficiency()>0.
 var pads=pc.ship.prompts
 var cool:=Color("8cccf8")
 var warm:=Color("ffcc78")
 var strength:float=clampf(elapsed/filters.duration,0.,1.)
 var status:="Downloading" if receiving else "Paused" if elapsed>0 else "Waiting"
 if showing_complete:status="Downloaded"
 if filters.retry:status="Buffered"
 label_at(Vector2(54,38),"Signal filters",192,26,S.INK)
 label_at(Vector2(257,37),"Both meters ≥ %d%%"%roundi(100*Filters.THRESHOLD),232,19,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
 H.lamp(self,Vector2(518,30),TINT)
 label_at(Vector2(540,38),"%.1f MHz"%mhz,139,21,TINT,HORIZONTAL_ALIGNMENT_RIGHT)
 H.bezel(self,Rect2(46,53,639,245),15,Color("587d82"))
 draw_set_transform(Vector2(0,y))
 scope_trace(q)
 for i in 2:
  var x:=73.+306*i
  var tint:Color=cool if i==0 else warm
  var ok:bool=q[i]>=Filters.THRESHOLD
  H.lamp(self,Vector2(x+6,225),TINT,ok)
  label_at(Vector2(x+24,232),"Frequency" if i==0 else "Polarization",180,19,S.INK)
  label_at(Vector2(x+188,232),"%d%%"%floori(100*q[i]),87,21,TINT if ok else tint,HORIZONTAL_ALIGNMENT_RIGHT)
  H.meter(self,Rect2(x,247,275,13),q[i],30,TINT if ok else tint)
  var cut:=x+275*Filters.THRESHOLD
  draw_colored_polygon(PackedVector2Array([Vector2(cut,264),Vector2(cut-5,272),Vector2(cut+5,272)]),S.INK)
 label_at(Vector2(57,332),status,132,20,TINT if receiving else BRASS)
 H.meter(self,Rect2(208,318,376,14),strength,42,TINT)
 label_at(Vector2(598,333),"%d%%"%floori(100*strength),74,20,S.INK,HORIZONTAL_ALIGNMENT_RIGHT)
 var tip:="Turn the angle dial until the waves line up."
 if showing_complete:tip="Download complete. Opening message…"
 elif filters.retry:tip="Download complete. Retry saving to open the message."
 elif offline:
  tip="Return to "+a.Regions.NAMES[filters.sector]+" to resume." if filters.sector!=a.sector else "Waiting for ship sensors."
 elif receiving and linked():
  var state:="Stable" if filters.density==0 else "Slow drift" if filters.density==1 else "Watch for drift"
  if filters.density>0 and filters.warning():state="Drifting · Fine-tune the weaker meter"
  tip="~%s left    ·    %s"%[filters.countdown(),state]
 elif receiving:tip="Hold steady. A closer match speeds up reception."
 elif q.y==0.:tip="No response. Try a different polarity."
 elif q.x<Filters.THRESHOLD:tip="Turn the frequency dial to match the wave spacing."
 label_at(Vector2(56,375),tip,634,19,S.MUTED)
 draw_line(Vector2(702,34),Vector2(702,369),Color("0b1e29"),2.)
 draw_line(Vector2(705,34),Vector2(705,369),Color("38535b"))
 for i in 2:
  var centre:Vector2=Filters.CENTRES[i]
  var tint:Color=cool if i==0 else warm
  var name:="Frequency" if i==0 else "Angle"
  var key:="LS" if i==0 else "RS"
  if not pads.gamepad:key="← →" if i==0 else "↑ ↓"
  if not pads.touch:name+="   "+key
  label_at(Vector2(centre.x-95,40),name,190,20,tint,HORIZONTAL_ALIGNMENT_CENTER)
  var angle:=remap(filters.setting.x,-50.,50.,-PI*1.28,PI*.28) if i==0 else deg_to_rad(filters.setting.y)-PI*.5
  draw_set_transform(Vector2(0,y)+centre-DIAL*.66,0,Vector2.ONE*.66)
  knob(tint,angle,i==1)
  draw_set_transform(Vector2(0,y))
  var value:="%+.1f kHz"%filters.setting.x if i==0 else "%03d°"%(roundi(filters.setting.y)%360)
  label_at(Vector2(centre.x-91,258),value,182,22,S.INK,HORIZONTAL_ALIGNMENT_CENTER)
 for i in 3:polarity_key(i)
 var hint:="Drag or scroll a dial  ·  Shift for fine steps"
 if pads.gamepad:hint="Turn both sticks sideways  ·  D-pad to trim"
 if pads.touch:hint="Drag the dials  ·  Tap to switch polarity"
 label_at(Vector2(718,375),hint,400,17,S.MUTED,HORIZONTAL_ALIGNMENT_CENTER)

func polarity_key(i:int):
 var r:=Filters.selector(i)
 var on:=i==filters.mode
 H.plate(self,Rect2(r.position+Vector2.DOWN*4,r.size),12,Color("07181f"),Color("06131d"))
 H.plate(self,r,12,BRASS if on else Color("658085"),Color("976747") if on else Color("273c46"))
 H.plate(self,r.grow(-2),10,Color("fce1a8") if on else Color("36525d"),Color("dbae72") if on else Color("17313e"))
 var tint:=WELL if on else S.INK
 var c:=r.position+Vector2(23,27)
 if i==Filters.Mode.LINEAR:
  draw_line(c-Vector2(10,0),c+Vector2(10,0),tint,2.5,true)
  for side in [-1,1]:
   for j in [-1,1]:draw_line(c+Vector2(10*side,0),c+Vector2(5*side,5*j),tint,2.,true)
 else:
  var side:=1. if i==Filters.Mode.RIGHT else -1.
  draw_arc(c,9.,-PI*.5*side,PI*side,26,tint,2.3,true)
  draw_colored_polygon(PackedVector2Array([c+Vector2(5*side,-9),c+Vector2(-3*side,-15),c+Vector2(-3*side,-3)]),tint)
 label_at(r.position+Vector2(40,34),Filters.MODES[i],77,18,tint)

# Short pulses, double tones and harmonics are visible before the text is
# readable. Both paths use the same oscillator, including at phase wrap.
func carrier_wave(phase:float)->float:
 match picked.tone:
  "rescue","hostile":return tanh(2.8*sin(phase))
  "power","ship":return .80*sin(phase)+.20*sin(phase*2.)
  "assay","fauna":return .78*sin(phase)-.22*sin(phase*3.)
  "recorder","echo","visitor":return .76*sin(phase)+.24*cos(phase*4.)
 return sin(phase)

func scope_trace(q:Vector2):
 # Blue is the pilot tone. Amber is its reconstruction through the filters.
 # Offset stretches the trace and angular error displaces it. A rejected
 # mode leaves only noise. No timeline, target numbers or random solution.
 var error:=filters.error()
 var reference:=PackedVector2Array()
 var received:=PackedVector2Array()
 for i in 17:
  var x:=75.+36.*i
  draw_line(Vector2(x,74),Vector2(x,199),Color(TINT,.12))
 for i in 5:
  var y:=78.+i*29.
  draw_line(Vector2(75,y),Vector2(651,y),Color(TINT,.26 if i==2 else .12))
 var phase:float=fposmod(clock*2.3,TAU)
 var spread:float=tanh(error.x/46.)*2.5
 var noise:float=(1.-q.x*q.y)*7.
 for i in 289:
  var u:=float(i)/288.
  var x:=75.+576.*u
  var t:=TAU*4.*u-phase
  var rx:=t+TAU*(u-.5)*spread+deg_to_rad(error.y)
  var jitter:=noise*(sin(x*2.7+clock*15.)+.58*sin(x*.5-clock*12.))
  reference.append(Vector2(x,136.-43.*carrier_wave(t)))
  received.append(Vector2(x,136.+jitter-(43.*carrier_wave(rx) if q.y>0. else 0.)))
 var trace:=TINT if filters.efficiency()>0 else Color("ffcc78")
 draw_polyline(reference,Color("8cccf836"),6.,true)
 draw_polyline(reference,Color("8cccf8"),2.,true)
 draw_polyline(received,Color(trace,.15),8.,true)
 draw_polyline(received,trace,2.4,true)
 var dot:Vector2=received[int(fposmod(clock*.42,1.)*288)]
 draw_circle(dot,8.,Color(trace,.25),true,-1,true)
 draw_circle(dot,3.5,trace,true,-1,true)
