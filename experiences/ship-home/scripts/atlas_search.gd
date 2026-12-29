# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Ordinary search covers the public rows in Places. A complete address
## also accepts the pilot's own logbook. Typing never builds a region.
const Landings=preload("atlas_landings.gd")
const Card=preload("atlas_card.gd")
const Parts=preload("yard_catalog.gd")
const Map=preload("atlas_catalog.gd")
const Line=preload("public_line.gd")
const Paper:=preload("res://scripts/world_paper.gd")
const BOX:=Rect2(603,13,382,47)
const LEFT:=Rect2(38,94,56,47)
const RIGHT:=Rect2(494,94,56,47)
const TYPE:=Rect2(396,94,86,47)
const FILTERS:=["All places","Current region","Stations","Islands","Ferries",Landings.TRAMS,"quartz","copper","titanium","relay","coolant","weave",Landings.REMOTE]
var landings:=Landings.new()
var field:LineEdit
var active:=false
var saved:Dictionary={}
var entries:Array[Dictionary]=[]
var filters:Array[String]=[]
var filter:=0
var corridor:=""
var language:=""
var query:=""

static func norm(value:String)->String:
 var text:=value.to_lower()
 for ch in [" ","　","–","—","-","‑","_","\t"]:text=text.replace(ch,"")
 if text.begins_with("ег"):text="eg"+text.substr(2)
 return text

func prepare(c)->void:
 if field:return
 field=LineEdit.new()
 field.name="FindPlace"
 field.max_length=64
 field.clear_button_enabled=true
 field.context_menu_enabled=false
 Paper.stationery(field,19)
 field.add_theme_color_override("font_selected_color",Paper.DARK)
 field.add_theme_color_override("clear_button_color",Paper.HEAD)
 field.add_theme_color_override("clear_button_color_pressed",Paper.SEA)
 c.add_child(field)

func start(c,typing:bool)->void:
 if active:return
 var d=c.directory
 prepare(c)
 saved={"key":d.chosen,"top":d.top,"first":d.card.first,"compare":d.comparing}
 active=true;filter=0
 field.text=""
 resize(c)
 refresh(c)
 if typing:field.grab_focus()

func close(c,leaving:=false)->void:
 if not active:return
 if c.composing():
  c.finish_typing()
  if not leaving:return
 active=false;field.release_focus();field.hide();field.text="";query=""
 entries.clear();filters.clear();landings.reset()
 var d=c.directory
 d.chosen=saved.key;d.top=saved.top;d.down=-1
 d.rebuild(c.scene.catalog)
 d.card.first=saved.first;d.comparing=saved.compare
 saved.clear()

func refresh(c)->void:
 var d=c.directory
 var a=c.helm.a
 var atlas:Map=c.scene.catalog
 var previous:="All places" if filters.is_empty() else filters[filter]
 corridor=a.world.corridor;language=Card.L.current()
 field.add_theme_font_override("font",Card.font())
 field.placeholder_text=Card.t("Name, EG code or material")
 d.rebuild(atlas,true)
 landings.register(atlas,c.helm.f.get_parent().store.frontier,d.rows)
 entries.clear();filters.clear()
 var available:={}
 for row in d.rows:
  var words:=PackedStringArray([row.title,d.display_name(row)])
  var tags:=PackedStringArray(["All places"])
  if row.key=="fragment":words.append(atlas.title(row.id))
  elif row.level>=2 and not atlas.ports.has(row.id):tags.append(Landings.REMOTE)
  elif row.level>=2 and atlas.ports[row.id]==a.sector:tags.append("Current region")
  if row.contact>=0:
   var item:Dictionary=a.CATALOG[row.contact]
   var kind:="Asteroid belt" if item.kind=="belt" else str(item.kind).capitalize()
   words.append(kind);words.append(Card.t(kind))
   if item.kind=="station":tags.append("Stations")
   if item.kind=="island":tags.append("Islands")
   if item.has("industry"):
    var industry:=str(item.industry).capitalize()
    words.append(industry);words.append(Card.t(industry))
   if a.world.districts.has(row.contact):words.append(a.world.districts[row.contact].title)
   if item.has("drift"):
    for sku:String in item.plan.resources:
     tags.append(sku)
     words.append(Parts.NAMES[sku]);words.append(Card.L.t(Parts.NAMES[sku],"devices"))
   for line in Line.ROUTES.size():
    if line==Line.LINK and corridor not in Line.PLANS:continue
    if row.contact in Line.ROUTES[line]:
     tags.append("Ferries");words.append(Line.NAMES[line])
  for tag in tags:available[tag]=true
  entries.append({"row":row,"words":norm("|".join(words)),"tags":tags})
 if not landings.civil.is_empty():available[Landings.TRAMS]=true
 for tag in FILTERS:
  if available.has(tag):filters.append(tag)
 filter=maxi(0,filters.find(previous))
 d.find_matches(field.text)

func sync(c)->void:
 # A LineEdit change signal can arrive after a second key in the same
 # frame. Read its live value before selecting a result or previewing it.
 if not active:return
 if language!=Card.L.current() or corridor!=c.helm.a.world.corridor:refresh(c)
 elif query!=field.text:c.directory.find_matches(field.text)

func matches(value:String)->Array[Dictionary]:
 query=value
 var rows:Array[Dictionary]=[]
 var key:=norm(query)
 var target:=landings.exact(key,filters[filter])
 if not target.is_empty():
  rows.append(target)
  return rows
 var code:=key.trim_prefix("eg")
 if key.begins_with("eg") and code.is_valid_int() and code.length()<=4:key="eg"+code.pad_zeros(4)
 if filters[filter]==Landings.TRAMS:
  var through:=key
  if key.begins_with("eg") and key.length()>3 and Landings.LETTERS.contains(key.right(1)):
   var digits:=code.left(-1)
   if digits.is_valid_int() and digits.length()<=4:through="eg"+digits.pad_zeros(4)+key.right(1)
  for row in landings.timetable():
   if through.is_empty() or norm(row.title).contains(through):rows.append(row)
  return rows
 for item in entries:
  if filters[filter] not in item.tags:continue
  if key.is_empty() or item.words.contains(key):rows.append(item.row)
 return rows

func cycle(c,by:int)->void:
 field.release_focus()
 filter=posmod(filter+by,filters.size())
 c.directory.find_matches(field.text)

func resize(c)->void:
 field.scale=Vector2.ONE*c.ui_scale()
 field.position=c.ui_offset()+BOX.position*c.ui_scale()
 field.size=BOX.size;field.show()

func heading(c,count:int)->void:
 var pad:bool=c.helm.prompts!=null and c.helm.prompts.gamepad
 if not active:
  var shortcut:String=c.helm.prompts.glyph("previous_item") if pad else "Ctrl+F"
  Card.surface(c,BOX,false,BOX.has_point(c.hover))
  Card.Symbols.draw(c,"scan",Vector2(630,36),24,c.SEA)
  Card.label(c,Vector2(653,41),Card.t("Find a place"),c.INK,19,243)
  Paper.pill(c,Rect2(883,21,88,31),Paper.SOFT)
  Card.caption(c,Rect2(886,21,82,31),shortcut,Paper.HEAD,17)
  return
 var tag:=filters[filter]
 var title:=Card.L.t(Parts.NAMES[tag],"devices") if Parts.NAMES.has(tag) else Card.t(tag)
 for box:Rect2 in [LEFT,RIGHT]:
  Card.surface(c,box,false,box.has_point(c.hover) and not c.composing())
  Card.Symbols.draw(c,"back" if box==LEFT else "next",box.get_center(),20,c.SEA)
 Paper.pill(c,Rect2(104,95,282,44),Paper.SOFT)
 Card.caption(c,Rect2(111,95,268,44),title+"    ·    "+str(count),Paper.HEAD,20)
 Card.surface(c,TYPE,c.composing(),TYPE.has_point(c.hover) and not c.composing(),false,false,false)
 Card.caption(c,TYPE,"ABC",Paper.HEAD,18)
