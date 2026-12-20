# SPDX-License-Identifier: GPL-3.0-or-later
extends RefCounted
## Search the same public rows as Places. A typed code never indexes the
## atlas, reads an unrevealed signal, or generates a distant region plan.
const Card=preload("atlas_card.gd")
const Parts=preload("yard_catalog.gd")
const Map=preload("atlas_catalog.gd")
const Line=preload("public_line.gd")
const BOX:=Rect2(609,14,376,41)
const LEFT:=Rect2(38,94,56,47)
const RIGHT:=Rect2(494,94,56,47)
const FILTERS:=["All places","Current region","Stations","Islands","Ferries","quartz","copper","titanium","relay","coolant","weave","Flybys"]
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
 return text

func prepare(c)->void:
 if field:return
 field=LineEdit.new()
 field.name="FindPlace"
 field.max_length=64
 field.clear_button_enabled=true
 field.context_menu_enabled=false
 field.add_theme_font_size_override("font_size",18)
 field.add_theme_color_override("font_color",c.INK)
 field.add_theme_color_override("font_placeholder_color",c.DIM)
 field.add_theme_color_override("caret_color",c.GOLD)
 var normal:=StyleBoxFlat.new()
 normal.bg_color=c.PANEL;normal.border_color=c.BORDER
 normal.set_border_width_all(1);normal.content_margin_left=12;normal.content_margin_right=10
 var focus:StyleBoxFlat=normal.duplicate()
 focus.bg_color=Color.TRANSPARENT;focus.border_color=c.GOLD
 field.add_theme_stylebox_override("normal",normal)
 field.add_theme_stylebox_override("focus",focus)
 c.add_child(field)

func start(c,typing:bool)->void:
 var d=c.directory
 prepare(c)
 saved={"key":d.chosen,"top":d.top,"first":d.card.first}
 active=true;filter=0
 field.text=""
 resize(c)
 refresh(c)
 if typing:field.grab_focus()

func close(c)->void:
 if not active:return
 active=false;field.hide();field.text="";query=""
 entries.clear();filters.clear()
 var d=c.directory
 d.chosen=saved.key;d.top=saved.top;d.down=-1
 d.rebuild(c.scene.catalog)
 d.card.first=saved.first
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
 entries.clear();filters.clear()
 var available:={}
 for row in d.rows:
  var words:=PackedStringArray([row.title,d.display_name(row)])
  var tags:=PackedStringArray(["All places"])
  if row.key=="fragment":words.append(atlas.title(row.id))
  elif row.level>=2 and not atlas.ports.has(row.id):tags.append("Flybys")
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
 var code:=key.trim_prefix("eg")
 if key.begins_with("eg") and code.is_valid_int() and code.length()<=4:key="eg"+code.pad_zeros(4)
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
  var shortcut:String=c.helm.prompts.button_name(JOY_BUTTON_LEFT_SHOULDER) if pad else "Ctrl+F"
  c.draw_rect(BOX,c.PANEL);c.draw_rect(BOX,c.BORDER,false,1.4)
  Card.Symbols.draw(c,"scan",Vector2(632,34),24,c.SEA)
  Card.label(c,Vector2(653,41),Card.t("Find a place"),c.INK,19,243)
  Card.label(c,Vector2(903,41),shortcut,c.DIM,18,66,HORIZONTAL_ALIGNMENT_RIGHT)
  return
 var tag:=filters[filter]
 var title:=Card.L.t(Parts.NAMES[tag],"devices") if Parts.NAMES.has(tag) else Card.t(tag)
 for box:Rect2 in [LEFT,RIGHT]:
  c.draw_rect(box.grow(-4),c.BORDER,false,1.)
  Card.Symbols.draw(c,"back" if box==LEFT else "next",box.get_center(),20,c.SEA)
 Card.label(c,Vector2(100,125),title+"    ·    "+str(count),c.INK,21,388,HORIZONTAL_ALIGNMENT_CENTER)
