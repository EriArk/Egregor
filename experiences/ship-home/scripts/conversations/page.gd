# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Only a conversation owns its voice. A drawn frame, a caption or an
## exchange price cannot advance the page. Buttons stay usable at any speed.
const L=preload("../game_language.gd")
const Flow=preload("flow.gd")
const Paper=preload("../world_paper.gd")
const Murmur=preload("../quay_speech/murmur.gd")
const PLAQUE:=Rect2(162,492,956,188)
const TEXT:=Rect2(196,528,888,104)
const TURN:=Rect2(1136,546,84,84)
const BACK:=-110
const TAP:=-3
const RATE:={"Slow":15.,"Normal":29.,"Fast":49.,"Instant":0.}
var name_tag:=""
var body:=""
var note:=""
var identity:=""
var mood:=""
var role:=-1
var species:="Citizen"
var pages:Array[String]=[]
var page:=0
var _leaves:=PackedStringArray()
var _owners:=PackedInt32Array()
var _cursor:=0
var reviewing:=false
var _type:=24
var _lines:Array[Vector2i]=[]
var _fit:=""
var locale:=""
var voice:Murmur
var _speaker:Node
var _keys:Node
var _clusters:=RegEx.new()
var _ends:=PackedInt32Array()
var _at:=0
var _remaining:=0.
var _interval:=0.
var seen:=0

func _init()->void:
 _clusters.compile(r"\X")

func active()->bool:return not body.is_empty()
func full()->bool:return seen>=body.length()
func visible()->String:return body.left(seen)

static func t(key:String)->String:
 return L.t(key,"conversation")

# Explicit line breaks separate dramatic beats. A comma or short sentence
# by itself isn't a reason to interrupt a speaker.
static func sections(text:String)->Array:
 return Array(text.strip_edges().split("\n",false))

# Keep the authored index stable for camera changes, voiced lines, and
# updates to an open offer. Only the reader tracks turns within one beat.
func _paginate(allow:=true)->void:
 _leaves.clear();_owners.clear();_cursor=0
 for i in pages.size():
  if allow:_append(i,pages[i])
  else:
   _leaves.append(pages[i])
   _owners.append(i)
 _select(0)

func _append(owner:int,line:String)->void:
 for leaf in Flow.turns(line,Paper.face(800),locale,TEXT.size):
  _leaves.append(leaf)
  _owners.append(owner)

func _select(index:int)->void:
 _cursor=index
 page=_owners[index]
 body=_leaves[index]

func restate(line:String,values:Dictionary)->void:
 # Orri's optional reply can have its own turns without changing the
 # name being entered, or making the earlier line the new source.
 var first:=_owners.find(page)
 if first<0 or line.strip_edges().is_empty():return
 _owners.resize(first);_leaves.resize(first)
 _append(page,line)
 _select(first)
 read(values)

func begin(panel:Control,ship,who:String,title:String,paragraphs:Array,options:Dictionary={})->bool:
 dismiss()
 for line in paragraphs:
  if line is String and not line.strip_edges().is_empty():pages.append(line.strip_edges())
 if pages.is_empty():return false
 var keys=ship.get("prompts")
 _keys=keys if keys is Node and keys.has_method("menu_key") else null
 locale=L.current()
 _paginate(options.get("paginate",true))
 name_tag=title
 identity=who
 role=options.get("role",-1)
 species=options.get("species","Citizen")
 note=options.get("note","")
 mood=options.get("mood","warm")
 if not is_instance_valid(voice):
  voice=Murmur.new()
  panel.add_child(voice)
  voice.bind(ship)
 voice.blocked=options.get("blocked",false)
 read(ship.preferences.values)
 return true

func last()->bool:
 return page+1>=pages.size() if _leaves.is_empty() else _cursor+1>=_leaves.size()

# Revealing the line or turning a page must never also pick an answer.
func consume(values:Dictionary)->bool:
 if not active():return false
 if not full():
  seen=body.length()
  silence()
 elif not last():
  if _leaves.is_empty():
   page+=1
   body=pages[page]
  else:_select(_cursor+1)
  read(values)
 else:return false
 return true

func read(values:Dictionary)->void:
 _ends.clear()
 for grapheme in _clusters.search_all(body):_ends.append(grapheme.get_end())
 _at=0;seen=0;_remaining=0.
 var rate:float=RATE.get(values.get("Dialogue speed","Normal"),29.)
 _interval=0. if rate==0. else 1./rate
 if _interval==0.:seen=body.length()
 elif locale in ["zh_Hans","ja"]:_interval*=1.68
 if is_instance_valid(voice):
  silence()
  voice.level=values.get("Character voices",90)*.01
  voice.start(identity,body,mood,role,species)

func advance(values:Dictionary)->void:
 if active() and not consume(values):read(values)

func animate(actor:Node)->void:
 if not active() or not is_instance_valid(voice):return
 disconnect_actor()
 if not is_instance_valid(actor) or not actor.has_method("syllable") or not actor.has_method("rest"):return
 _speaker=actor
 voice.syllable.connect(actor.syllable)
 voice.rest.connect(actor.rest)

func disconnect_actor()->void:
 if is_instance_valid(_speaker) and is_instance_valid(voice):
  voice.syllable.disconnect(_speaker.syllable)
  voice.rest.disconnect(_speaker.rest)
 _speaker=null

func silence()->void:
 if is_instance_valid(voice):voice.stop()
 if is_instance_valid(_speaker):_speaker.rest()

func dismiss()->void:
 silence()
 disconnect_actor()
 body="";name_tag="";note="";identity="";role=-1;seen=0
 _leaves.clear();_owners.clear();_cursor=0
 pages.clear();page=0;reviewing=false;species="Citizen";_fit="";_lines.clear()
 _at=0;_ends.clear()

func drop()->void:
 dismiss()
 if is_instance_valid(voice):voice.queue_free()
 voice=null

func reveal(dt:float)->void:
 if not is_finite(dt) or dt<0. or full():return
 _remaining-=minf(.15,dt)
 while _remaining<=0. and _at<_ends.size():
  seen=_ends[_at];_at+=1
  var mark:=body[seen-1]
  _remaining+=_interval
  if mark in "。！？.…!?":_remaining+=.137
  elif mark in "，、—,":_remaining+=.082
  elif mark==" ":_remaining-=.5*_interval

func step(dt:float,values:Dictionary)->void:
 if not active():return
 if values.get("Dialogue speed","Normal")=="Instant" and not full():advance(values)
 reveal(dt)
 if is_instance_valid(voice):
  voice.level=values.get("Character voices",90)*.01
  voice.tick(dt,-1 if _interval==0. else seen)

const PER_SET:=4
const RESPONSE_PITCH:=62.
const GUIDE_HEIGHT:=36.
# Reviews occupy the same envelope as a four-answer page. Both choices are
# above every regular row, including a partial final page. Even Instant text
# and a second raw touchscreen down cannot turn an old answer into consent.
const REVIEW_Y:=PLAQUE.end.y-68.-RESPONSE_PITCH*2.
const REVIEW_STRIP:=Rect2(222.,611.,836.,55.)

func ready(count:int)->bool:
 return count>0 and last() and full()

func frame(replies:=0,guide:=false)->Rect2:
 if reviewing and replies==2:return PLAQUE.grow_individual(0.,2.*RESPONSE_PITCH+GUIDE_HEIGHT,0.,0.)
 var extra:=RESPONSE_PITCH*ceili(mini(PER_SET,replies)*.5)
 if guide:extra+=GUIDE_HEIGHT
 return PLAQUE.grow_individual(0.,extra,0.,0.)

# Reserve the finished height for the portrait, not for blank answer rows.
# The text never moves when the last syllable opens the replies below it.
func visible_frame(replies:=0,guide:=false)->Rect2:
 var box:=frame(replies if last() else 0,guide and last())
 if not full() and not reviewing:box.size.y=PLAQUE.size.y
 return box

func turn_area(replies:=0,guide:=false)->Rect2:
 var result:=TURN
 if not reviewing:result.position.y+=visible_frame(replies,guide).position.y-PLAQUE.position.y
 return result

# A second tap at the old key must not close the newly opened choice.
func prompt_margin(at:Vector2,replies:int,guide:bool)->bool:
 return TURN.merge(turn_area(replies,guide)).has_point(at)

func set_start(selected:int)->int:
 return maxi(0,selected)/PER_SET*PER_SET

func answer(i:int,count:int,selected:=0)->Rect2:
 if i<0 or i>=count or set_start(i)!=set_start(selected):return Rect2()
 var start:=set_start(selected)
 var slot:=i-start
 var row:=slot/2
 var n:=mini(2,count-start-row*2)
 var w:=802. if n==2 else 496.
 # A single pair stays in place, even on the final set of a longer menu.
 var y:=PLAQUE.end.y-68.-RESPONSE_PITCH*(ceili(mini(count,PER_SET)*.5)-1-row)
 if reviewing and count==2:y=REVIEW_Y
 var area:=Paper.tab_area(Vector2(640.-w*.5,y),w,n,slot%2)
 area.size.y=54.
 return area

func edge(forward:bool,count:int,selected:int)->Rect2:
 var first:=set_start(selected)
 if (forward and first+PER_SET>=count) or (not forward and first==0):return Rect2()
 return Rect2(1049 if forward else 177,584,54,54)

func hit(where:Vector2,replies:=0,selected:=0,guide:=false)->int:
 if ready(replies):
  for i in range(set_start(selected),mini(replies,set_start(selected)+PER_SET)):
   if answer(i,replies,selected).has_point(where):return i
  return -1
 # A press in the area about to unfold can only complete the line. Never
 # reinterpret a release there as either an answer or a dismissal.
 if turn_area(replies,guide).has_point(where) or frame(replies if last() else 0,guide and last()).has_point(where):return TAP
 return -1

func move(selected:int,count:int,event:InputEvent)->int:
 if not ready(count):return selected
 var up:=event.is_action_pressed("ui_up",true)
 var down:=event.is_action_pressed("ui_down",true)
 var left:=event.is_action_pressed("ui_left",true)
 var right:=event.is_action_pressed("ui_right",true)
 if not (up or down or left or right):return selected
 if left or right or count<3:return posmod(selected+(-1 if left or up else 1),count)
 var row:=posmod(selected/2+(-1 if up else 1),ceili(count*.5))
 return mini(count-1,row*2+selected%2)

func reply(panel:Control,r:Rect2,label:String,picked:bool,hot:bool,disabled:=false,caution:=false,primary:=false)->void:
 if not r.has_area():return
 var ink:=Paper.DARK
 if reviewing:
  ink=Paper.command(panel,r,primary,picked,hot,false,caution,disabled)
 elif caution or disabled:
  Paper.row(panel,r,picked,disabled,caution,23)
  ink=Paper.MUTED if disabled else Paper.DARK
 else:
  var focused:=Paper.owns_confirm(picked,hot,preload("res://scripts/menu_pointer.gd").steering())
  ink=Paper.tab_pill(panel,r,picked,hot,focused)
 var f:=Paper.face()
 if f.get_string_size(label,0,-1,17).x>r.size.x-32.:
  Paper.lines(panel,r.grow_individual(-14.,-4.,-14.,-4.),label,17,ink,900,HORIZONTAL_ALIGNMENT_CENTER)
 else:Paper.print_at(panel,r.position+Vector2(15.,34.),label,r.size.x-30.,21,ink,HORIZONTAL_ALIGNMENT_CENTER)

func review_strip(panel:Control,keys,positive:bool,aim:bool)->void:
 Paper.pill(panel,REVIEW_STRIP,Paper.HEAD)
 Paper.legend(panel,Paper.decision_hints(keys,positive,"horizontal",aim),REVIEW_STRIP.grow_individual(-21.,0.,-21.,0.))

func reply_edges(panel:Control,count:int,selected:int,prev_hot:bool,next_hot:bool)->void:
 if count<=PER_SET:return
 for forward:bool in [false,true]:
  var area:=edge(forward,count,selected)
  if not area.has_area():continue
  var ink:=Paper.tab_pill(panel,area,false,next_hot if forward else prev_hot)
  Paper.Icons.draw(panel,"next" if forward else "back",area.get_center(),22,ink)

func symbol()->String:
 if not is_instance_valid(_keys):return "enter"
 if _keys.touch:return "touch"
 return _keys.menu_key(true) if _keys.gamepad else "enter"

func _turn(c:Control,glow:bool,area:Rect2)->void:
 # One prompt, outside the speech bubble. A drawn return key has the same
 # shape in every font. The gamepad glyph is the user's physical binding.
 var at:=area.get_center()
 var tone:=Paper.HEAD if not glow else Paper.SEA
 c.draw_circle(at+Vector2.DOWN*4.,32.,Color("132b2566"),true,-1,true)
 c.draw_circle(at,32.,Paper.HONEY if glow else Paper.CREAM,true,-1,true)
 c.draw_circle(at,27.,tone,true,-1,true)
 var glyph:=symbol()
 if glyph=="enter":
  c.draw_polyline(PackedVector2Array([at+Vector2(12,-10),at+Vector2(12,5),at+Vector2(-11,5)]),Paper.CREAM,3.8,true)
  c.draw_polyline(PackedVector2Array([at+Vector2(-3,-3),at+Vector2(-11,5),at+Vector2(-3,13)]),Paper.CREAM,3.8,true)
 elif glyph=="touch":
  c.draw_polyline(PackedVector2Array([at+Vector2(-5,-11),at+Vector2(6,0),at+Vector2(-5,11)]),Paper.CREAM,4.5,true)
 elif glyph=="×":
  c.draw_line(at-Vector2(10,10),at+Vector2(10,10),Paper.CREAM,4.5,true)
  c.draw_line(at-Vector2(10,-10),at+Vector2(10,-10),Paper.CREAM,4.5,true)
 elif glyph in ["A","B"]:
  Paper.print_at(c,at+Vector2(-20,10),glyph,40.,30,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER,1000)
 else:Paper.Icons.pad_button(c,glyph,at,tone,Paper.CREAM)

# Calculate the breaks from the complete utterance once, not the partial
# text. Last words stay on the same line throughout reveal in all six fonts.
# Measure the full line, including unrevealed words, just once per page.
# Find a balanced width within the existing plaque rather than putting a
# couple of trailing words on a line by themselves.
func _balance(text:TextParagraph,count:int)->void:
 if count<=1 or count>4 or body.contains("\n"):return
 var high:=TEXT.size.x
 var low:=high*.42
 for i in 7:
  var width:=floorf((low+high)*.5)
  text.width=width
  if text.get_line_count()<=count:high=width
  else:low=width
 text.width=high

func _layout()->void:
 if body==_fit:return
 _fit=body
 var f:=Paper.face(800)
 var best:TextParagraph
 var px_best:=26
 for px in range(26,13,-1):
  var text:=Flow.shape(body,f,px,locale,TEXT.size.x)
  var count:=text.get_line_count()
  if f.get_height(px)*count>TEXT.size.y and px>14:continue
  if not best or count<best.get_line_count():
   best=text
   px_best=px
  # Keep the largest readable type. At most two pixels can be traded
  # for removing an otherwise isolated third line.
  if count<=2 or px<=24:break
 _type=px_best
 _lines.clear()
 _balance(best,best.get_line_count())
 for i in best.get_line_count():_lines.append(best.get_line_range(i))

func paint(panel:Control,turn:=true,hot:=-1,replies:=0,guide:=false,detail:="",warning:=false)->void:
 if not active():return
 _layout()
 var box:=visible_frame(replies,guide)
 var top:=box.position.y
 Paper.card(panel,box,Color("fffbed"),46)
 # The name and the entire final line are centred before reveal. No drifting
 # back and forth when one grapheme becomes visible at a time.
 var width:=clampf(Paper.face(950).get_string_size(name_tag,0,-1,23).x+62.,126.,716.)
 var tag:=Rect2(640.-width*.5,top-19.,width,48.)
 Paper.pill(panel,tag,Paper.HEAD,Paper.CREAM,3)
 Paper.print_at(panel,tag.position+Vector2(14,32),name_tag,width-28.,23,Paper.CREAM,HORIZONTAL_ALIGNMENT_CENTER,950)
 var font:=Paper.face(800)
 var dy:=font.get_height(_type)
 var end:=PLAQUE.end.y-RESPONSE_PITCH*ceili(mini(PER_SET,replies)*.5)
 var paired:=reviewing and replies==2
 if paired:end=REVIEW_Y-10.
 elif guide:
  end-=GUIDE_HEIGHT
  if not detail.is_empty():
   var r:=Rect2(233,end-9.,814.,33.)
   Paper.pill(panel,r,Paper.PEACH if warning else Paper.SOFT)
   Paper.print_at(panel,r.position+Vector2(16,23),detail,r.size.x-32.,18,Paper.DARK,HORIZONTAL_ALIGNMENT_CENTER)
 var body_end:=end if paired else end-(44. if not note.is_empty() else 26.)
 var y:=roundf((top+32.+body_end-dy*_lines.size())*.5+font.get_ascent(_type))
 for bounds in _lines:
  if bounds.x>=seen:break
  var line:=body.substr(bounds.x,bounds.y-bounds.x).strip_edges(false,true)
  var part:=line.left(mini(seen-bounds.x,line.length()))
  var span:=font.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,_type).x
  var x:=roundf(640.-minf(TEXT.size.x,span)*.5)
  panel.draw_string(font,Vector2(x,y),part,HORIZONTAL_ALIGNMENT_LEFT,TEXT.size.x,_type,Paper.INK)
  y+=dy
 if paired:
  var explanation:=note if detail=="" else detail
  var ink:=Paper.ROSE if warning else Paper.HEAD
  if note!="" and detail!="" and note!=detail:
   Paper.print_at(panel,Vector2(232,568),note,816.,18,Paper.MUTED,HORIZONTAL_ALIGNMENT_CENTER,850)
   Paper.print_at(panel,Vector2(232,594),detail,816.,18,ink,HORIZONTAL_ALIGNMENT_CENTER,850)
  elif explanation!="":
   Paper.lines(panel,Rect2(232,550,816,54),explanation,18,ink,850,HORIZONTAL_ALIGNMENT_CENTER)
 elif not note.is_empty():
  Paper.print_at(panel,Vector2(TEXT.position.x,end-20.),note,TEXT.size.x,18,Paper.MUTED,HORIZONTAL_ALIGNMENT_CENTER,850)
 elif _leaves.size()>1:
  var count:=mini(_leaves.size(),6)
  var dot:=roundi(float(_cursor)*(count-1)/(_leaves.size()-1))
  for i in count:
   var centre:=Vector2(640.+(i-(count-1)*.5)*19.,end-23.)
   panel.draw_circle(centre,5. if i==dot else 3.5,Paper.HEAD if i==dot else Color("cabc9e"),true,-1,true)
 if turn:_turn(panel,hot==TAP,turn_area(replies,guide))
